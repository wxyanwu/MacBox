import AppKit
import Darwin
import OpenGL
import OpenGL.GL3
import QuartzCore
import SwiftUI

extension Notification.Name {
    static let mpvPlayerWillShutdown = Notification.Name(
        "com.macbox.player.will-shutdown"
    )
}

/// Serializes playback startup against the native render-surface lifecycle.
/// AppState owns this gate on the main actor while MPVOpenGLView is the only
/// component allowed to publish readiness.
@MainActor
final class PlayerRenderSurfaceReadinessGate {
    private struct PendingWait {
        let requestID: UUID
        let renderOwnerID: UUID
        let continuation: CheckedContinuation<Void, Error>
    }

    private(set) var readyRenderOwnerID: UUID?
    private(set) var pendingRequestID: UUID?
    private var pendingWait: PendingWait?

    func waitUntilReady(
        requestID: UUID,
        renderOwnerID: UUID
    ) async throws {
        try Task.checkCancellation()
        if readyRenderOwnerID == renderOwnerID {
            return
        }

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if readyRenderOwnerID == renderOwnerID {
                    continuation.resume()
                    return
                }
                pendingWait?.continuation.resume(
                    throwing: CancellationError()
                )
                pendingWait = PendingWait(
                    requestID: requestID,
                    renderOwnerID: renderOwnerID,
                    continuation: continuation
                )
                pendingRequestID = requestID
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancel(requestID: requestID)
            }
        }
    }

    func markReady(renderOwnerID: UUID) {
        readyRenderOwnerID = renderOwnerID
        guard let pendingWait,
              pendingWait.renderOwnerID == renderOwnerID else { return }
        self.pendingWait = nil
        pendingRequestID = nil
        pendingWait.continuation.resume()
    }

    func markUnavailable(renderOwnerID: UUID) {
        if readyRenderOwnerID == renderOwnerID {
            readyRenderOwnerID = nil
        }
    }

    func reset() {
        readyRenderOwnerID = nil
        pendingWait?.continuation.resume(throwing: CancellationError())
        pendingWait = nil
        pendingRequestID = nil
    }

    private func cancel(requestID: UUID) {
        guard pendingWait?.requestID == requestID else { return }
        pendingWait?.continuation.resume(throwing: CancellationError())
        pendingWait = nil
        pendingRequestID = nil
    }
}

/// Collapses render callbacks while a frame is already waiting on the main
/// thread. libmpv may produce callbacks faster than AppKit can draw a 4K
/// surface; queueing every callback makes buttons and sliders wait behind an
/// ever-growing list of `needsDisplay` blocks.
final class PlayerDisplayUpdateGate {
    private let lock = NSLock()
    private var isUpdateScheduled = false
    private var needsFollowUpUpdate = false
    private var isSuspended = false

    /// Returns true only when the caller should schedule a new display block.
    func requestUpdate() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isSuspended else { return false }
        if isUpdateScheduled {
            needsFollowUpUpdate = true
            return false
        }
        isUpdateScheduled = true
        return true
    }

    /// Completes one main-thread scheduling block and returns true when one
    /// coalesced follow-up block is still needed. This deliberately does not
    /// wait for `draw(_:)`: AppKit may consume `needsDisplay` while a view is
    /// being resized or hidden without invoking a draw. Tying the reset to a
    /// draw can therefore wedge the gate until an unrelated UI redraw occurs.
    func finishScheduling() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if needsFollowUpUpdate {
            needsFollowUpUpdate = false
            return true
        }
        isUpdateScheduled = false
        return false
    }

    /// AppKit already owns display-region bookkeeping during a live window
    /// resize. Suspending mpv invalidations avoids racing that private region
    /// transaction; the view requests one fresh frame when resizing ends.
    func setSuspended(_ suspended: Bool) {
        lock.lock()
        isSuspended = suspended
        if suspended {
            isUpdateScheduled = false
            needsFollowUpUpdate = false
        }
        lock.unlock()
    }
}

private final class MPVRenderCallbackBox {
    weak var view: MPVOpenGLView?
    let openGLHandle: UnsafeMutableRawPointer?
    private let updateGate = PlayerDisplayUpdateGate()

    init(view: MPVOpenGLView) {
        self.view = view
        openGLHandle = dlopen(
            "/System/Library/Frameworks/OpenGL.framework/OpenGL",
            RTLD_NOW | RTLD_LOCAL
        )
    }

    deinit {
        if let openGLHandle {
            dlclose(openGLHandle)
        }
    }

    func requestDisplay() {
        guard updateGate.requestUpdate() else { return }
        scheduleDisplay()
    }

    func setDisplaySuspended(_ suspended: Bool) {
        updateGate.setSuspended(suspended)
    }

    private func scheduleDisplay() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.view?.window?.inLiveResize != true {
                // libmpv's update callback is a wake-up signal: consume it
                // promptly on the OpenGL render thread instead of waiting for
                // AppKit to eventually call draw(_:). A detail sheet can be
                // dismissed while this persistent surface is still becoming
                // visible; AppKit may coalesce that first needsDisplay without
                // drawing. If renderUpdate is deferred until draw, libmpv can
                // then wait for an acknowledgement and video advances only on
                // unrelated UI redraws while audio continues normally.
                self.view?.consumeRenderUpdateAndRequestDisplay()
            }
            if self.updateGate.finishScheduling() {
                self.scheduleDisplay()
            }
        }
    }
}

private let mpvOpenGLGetProcAddress: MPVGetProcAddress = {
    rawContext,
    rawName in
    guard let rawContext, let rawName else { return nil }
    let box = Unmanaged<MPVRenderCallbackBox>
        .fromOpaque(rawContext)
        .takeUnretainedValue()
    guard let handle = box.openGLHandle else { return nil }
    return dlsym(handle, String(cString: rawName))
}

private let mpvRenderUpdateCallback: MPVRenderUpdateCallback = { rawContext in
    guard let rawContext else { return }
    let box = Unmanaged<MPVRenderCallbackBox>
        .fromOpaque(rawContext)
        .takeUnretainedValue()
    box.requestDisplay()
}

private let mpvRenderUpdateFrame: UInt64 = 1 << 0

enum MPVRenderSafetyPolicy {
    static func framebufferSize(
        backingBounds: NSRect,
        isInLiveResize: Bool,
        isAttachedToWindow: Bool
    ) -> (width: Int32, height: Int32)? {
        guard isAttachedToWindow,
              !isInLiveResize else { return nil }
        let width = backingBounds.width.rounded()
        let height = backingBounds.height.rounded()
        guard width.isFinite,
              height.isFinite,
              width > 0,
              height > 0,
              width <= CGFloat(Int32.max),
              height <= CGFloat(Int32.max) else {
            return nil
        }
        return (Int32(width), Int32(height))
    }
}

enum MPVRenderSurfaceReadinessPolicy {
    static func isReady(
        isAttachedToWindow: Bool,
        hasSuperview: Bool,
        hasOpenGLContext: Bool,
        hasRenderContext: Bool,
        drawableWidth: Int32,
        drawableHeight: Int32
    ) -> Bool {
        isAttachedToWindow
            && hasSuperview
            && hasOpenGLContext
            && hasRenderContext
            && drawableWidth > 0
            && drawableHeight > 0
    }
}

enum MPVRenderVisibilityPolicy {
    static func shouldRequestDisplay(
        isAttachedToWindow: Bool,
        isWindowVisible: Bool,
        isMiniaturized: Bool,
        isOcclusionVisible _: Bool
    ) -> Bool {
        // Window capture can remain visible to the user while macOS reports
        // the underlying window as occluded. Skipping those frames freezes
        // shared/captured playback. Only actual hiding or minimization may
        // suspend drawable updates.
        isAttachedToWindow
            && isWindowVisible
            && !isMiniaturized
    }
}

/// Core Animation owns the drawable. Rendering into its current framebuffer
/// avoids the synchronous WindowServer flush used by a window-bound GL view.
private final class MPVOpenGLLayer: CAOpenGLLayer {
    weak var renderView: MPVOpenGLView?
    private let contextOwner: NSOpenGLContext
    private let formatOwner: NSOpenGLPixelFormat
    private let glContext: CGLContextObj
    private let glPixelFormat: CGLPixelFormatObj

    init(view: MPVOpenGLView, context: NSOpenGLContext, format: NSOpenGLPixelFormat) {
        renderView = view
        contextOwner = context
        formatOwner = format
        glContext = context.cglContextObj!
        glPixelFormat = format.cglPixelFormatObj!
        super.init()
        isAsynchronous = false
        isOpaque = true
        autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        actions = ["bounds": NSNull(), "position": NSNull(), "contents": NSNull()]
    }

    override init(layer: Any) {
        let source = layer as! MPVOpenGLLayer
        renderView = source.renderView
        contextOwner = source.contextOwner
        formatOwner = source.formatOwner
        glContext = source.glContext
        glPixelFormat = source.glPixelFormat
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func copyCGLPixelFormat(forDisplayMask mask: UInt32) -> CGLPixelFormatObj {
        CGLRetainPixelFormat(glPixelFormat)
    }

    override func copyCGLContext(forPixelFormat format: CGLPixelFormatObj) -> CGLContextObj {
        CGLRetainContext(glContext)
    }

    override func draw(
        inCGLContext context: CGLContextObj,
        pixelFormat: CGLPixelFormatObj,
        forLayerTime time: CFTimeInterval,
        displayTime: UnsafePointer<CVTimeStamp>?
    ) {
        // This layer is synchronous; all mpv GL work stays on the main thread.
        guard Thread.isMainThread else { return }
        CGLSetCurrentContext(context)
        var viewport: [GLint] = [0, 0, 0, 0]
        var framebuffer: GLint = 0
        glGetIntegerv(GLenum(GL_VIEWPORT), &viewport)
        glGetIntegerv(GLenum(GL_DRAW_FRAMEBUFFER_BINDING), &framebuffer)
        let didRender = MainActor.assumeIsolated {
            renderView?.renderLayerFrame(
                framebuffer: framebuffer,
                width: viewport[2],
                height: viewport[3]
            ) ?? false
        }
        guard didRender else { return }
        // CAOpenGLLayer owns presentation: its documented superclass draw
        // flushes the layer context. Do not swap a window drawable here.
        super.draw(
            inCGLContext: context,
            pixelFormat: pixelFormat,
            forLayerTime: time,
            displayTime: displayTime
        )
        MainActor.assumeIsolated {
            renderView?.completeLayerFrame(width: viewport[2], height: viewport[3])
        }
    }
}

final class MPVOpenGLView: NSView {
    let openGLContext: NSOpenGLContext?
    private var renderLayer: MPVOpenGLLayer?
    private var isPresentingFrame = false
    private var renderedFrameCount: UInt64 = 0
    private let player: MPVPlayerClient
    private let renderOwnerID: UUID
    private var onError: (Error) -> Void
    private var onSurfaceReady: (UUID) -> Void
    private var onSurfaceUnavailable: (UUID) -> Void
    private var renderContext: OpaquePointer?
    private var callbackBox: MPVRenderCallbackBox?
    private var didReportRenderError = false
    private var isSurfaceReady = false
    private var cadenceStart: UInt64 = 0
    private var cadencePrevious: UInt64 = 0
    private var cadenceSubmissions = 0
    private var cadenceMaxGap: UInt64 = 0
    private var cadenceReports = 0

    init(
        player: MPVPlayerClient,
        onError: @escaping (Error) -> Void,
        onSurfaceReady: @escaping (UUID) -> Void,
        onSurfaceUnavailable: @escaping (UUID) -> Void
    ) {
        self.player = player
        renderOwnerID = player.renderOwnerID
        self.onError = onError
        self.onSurfaceReady = onSurfaceReady
        self.onSurfaceUnavailable = onSurfaceUnavailable
        let attributes: [NSOpenGLPixelFormatAttribute] = [
            99,     // NSOpenGLPFAOpenGLProfile
            0x3200, // NSOpenGLProfileVersion3_2Core
            73,     // NSOpenGLPFAAccelerated
            5,      // NSOpenGLPFADoubleBuffer
            8,      // NSOpenGLPFAColorSize
            24,
            11,     // NSOpenGLPFAAlphaSize
            8,
            0
        ]
        let format = NSOpenGLPixelFormat(attributes: attributes)
        openGLContext = format.flatMap { NSOpenGLContext(format: $0, share: nil) }
        super.init(frame: .zero)
        if let format, let openGLContext {
            let surface = MPVOpenGLLayer(view: self, context: openGLContext, format: format)
            renderLayer = surface
            wantsLayer = true
            layer = surface
        }
        prepareOpenGL()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(playerWillShutdown(_:)),
            name: .mpvPlayerWillShutdown,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var hasRenderContext: Bool { renderContext != nil }

    func bind(to surface: MPVRenderView) {
        onError = surface.onError
        onSurfaceReady = surface.onSurfaceReady
        onSurfaceUnavailable = surface.onSurfaceUnavailable
    }

    func prepareOpenGL() {
        guard renderContext == nil else { return }
        openGLContext?.makeCurrentContext()
        var swapInterval: GLint = 1
        openGLContext?.setValues(
            &swapInterval,
            for: NSOpenGLContext.Parameter.swapInterval
        )
        let box = MPVRenderCallbackBox(view: self)
        callbackBox = box
        do {
            let opaque = Unmanaged.passUnretained(box).toOpaque()
            let context = try player.makeRenderContext(
                getProcAddress: mpvOpenGLGetProcAddress,
                context: opaque
            )
            renderContext = context
            player.setRenderUpdateCallback(
                renderContext: context,
                callback: mpvRenderUpdateCallback,
                context: opaque
            )
            evaluateSurfaceReadiness()
        } catch {
            report(error)
        }
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        evaluateSurfaceReadiness()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateWindowObservers()
        guard window != nil else {
            markSurfaceUnavailable()
            return
        }
        renderLayer?.frame = bounds
        renderLayer?.contentsScale = window?.backingScaleFactor ?? 1
        callbackBox?.requestDisplay()
        evaluateSurfaceReadiness()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        synchronizeDrawableAfterWindowLayout()
    }

    override func layout() {
        super.layout()
        renderLayer?.frame = bounds
        renderLayer?.contentsScale = window?.backingScaleFactor ?? 1
        evaluateSurfaceReadiness()
    }

    override func viewWillStartLiveResize() {
        super.viewWillStartLiveResize()
        callbackBox?.setDisplaySuspended(true)
    }

    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        callbackBox?.setDisplaySuspended(false)
        needsDisplay = true
        // A callback received while live resize was suspended was deliberately
        // ignored. Consume any pending render update now so libmpv can resume
        // issuing frame notifications without requiring another AppKit redraw.
        callbackBox?.requestDisplay()
    }

    /// Window chrome changes (notably toggling `fullSizeContentView`) can move
    /// the render surface without producing the same drawable update as an
    /// ordinary user resize. Keep the OpenGL drawable in lockstep with the
    /// final AppKit layout instead of waiting for a full-screen round trip.
    func synchronizeDrawableAfterWindowLayout() {
        guard window?.inLiveResize != true else { return }
        renderLayer?.frame = bounds
        renderLayer?.contentsScale = window?.backingScaleFactor ?? 1
        callbackBox?.requestDisplay()
        evaluateSurfaceReadiness()
    }

    @discardableResult
    private func presentLayerFrame(acknowledgeSkippedFrame: Bool = false) -> Bool {
        guard !isPresentingFrame, let renderLayer, let context = openGLContext?.cglContextObj else { return false }
        isPresentingFrame = true
        defer { isPresentingFrame = false }
        CGLLockContext(context)
        defer { CGLUnlockContext(context) }
        CGLSetCurrentContext(context)
        let previousCount = renderedFrameCount
        renderLayer.display()
        // AppKit commits the layer at its normal display-cycle boundary.
        // Forcing a transaction here also synchronously lays out SwiftUI
        // controls on every video frame and delays the next render callback.
        let didRender = renderedFrameCount != previousCount
        if !didRender, acknowledgeSkippedFrame, let renderContext {
            // Core Animation can omit a layer draw while it is detached or
            // covered. Advanced render control still requires acknowledgement
            // of the announced frame, otherwise the video output can stall.
            do {
                try player.skipRender(renderContext)
            } catch {
                report(error)
            }
        }
        return didRender
    }

    override func draw(_ dirtyRect: NSRect) {
        presentLayerFrame()
    }

    fileprivate func renderLayerFrame(framebuffer: GLint, width: GLint, height: GLint) -> Bool {
        // AppKit can deliver one final layer-backed draw after this view has
        // detached from its drawable. At that point NSGraphicsContext has no
        // current CGContext, so even a fallback NSColor fill traps. A nil mpv
        // context means teardown owns the surface and there is nothing left
        // for this view to draw.
        guard let renderContext,
              let openGLContext,
              let framebufferSize = MPVRenderSafetyPolicy.framebufferSize(
                backingBounds: NSRect(x: 0, y: 0, width: Int(width), height: Int(height)),
                isInLiveResize: window?.inLiveResize == true,
                isAttachedToWindow: window != nil
              ) else { return false }
        openGLContext.makeCurrentContext()
        do {
            try player.render(
                renderContext,
                framebuffer: framebuffer,
                width: framebufferSize.width,
                height: framebufferSize.height,
                flipY: true
            )
            return true
        } catch {
            report(error)
            return false
        }
    }

    fileprivate func completeLayerFrame(width: GLint, height: GLint) {
        guard let renderContext else { return }
        renderedFrameCount &+= 1
        markSurfaceReadyAfterRenderProbe(framebufferSize: (width: width, height: height))
        player.reportSwap(renderContext)
    }

    /// Consumes libmpv's render wake-up on the main OpenGL thread.
    ///
    /// All mpv render functions for the OpenGL backend must run with the same
    /// OpenGL context current. The callback itself can arrive on an arbitrary
    /// native thread, so `MPVRenderCallbackBox` always invokes this method on
    /// the main render thread rather than calling into libmpv directly.
    fileprivate func consumeRenderUpdateAndRequestDisplay() {
        // A paused preloaded client has a context but no attached window.
        // Acknowledge its frame without touching an offscreen drawable.
        if window == nil, player.prerollView === self,
           let renderContext, let openGLContext {
            openGLContext.makeCurrentContext()
            if player.renderUpdate(renderContext) & mpvRenderUpdateFrame != 0 {
                try? player.skipRender(renderContext)
            }
            return
        }
        guard window != nil,
              window?.inLiveResize != true,
              let renderContext,
              let openGLContext else { return }
        openGLContext.makeCurrentContext()
        let flags = player.renderUpdate(renderContext)
        guard flags & mpvRenderUpdateFrame != 0 else { return }
        if MPVRenderVisibilityPolicy.shouldRequestDisplay(
            isAttachedToWindow: window != nil,
            isWindowVisible: window?.isVisible == true,
            isMiniaturized: window?.isMiniaturized == true,
            isOcclusionVisible:
                window?.occlusionState.contains(.visible) == true
        ) {
            // Submit the announced frame on the main OpenGL thread. A second
            // AppKit invalidation can defer it beyond the intended swap.
            if presentLayerFrame(acknowledgeSkippedFrame: true) {
                recordVisibleSubmission()
            }
        } else {
            // Advanced render control requires every announced frame to be
            // acknowledged. Skip it without touching the drawable so hidden
            // or miniaturized playback cannot block the mpv core.
            do {
                try player.skipRender(renderContext)
            } catch {
                report(error)
            }
        }
    }

    private func recordVisibleSubmission() {
        guard cadenceReports < 10 else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        if cadenceStart == 0 {
            cadenceStart = now
            cadencePrevious = now
            return
        }
        cadenceSubmissions += 1
        cadenceMaxGap = max(cadenceMaxGap, now - cadencePrevious)
        cadencePrevious = now
        let seconds = Double(now - cadenceStart) / 1_000_000_000
        guard seconds >= 30 else { return }
        // Submission cadence is separate from source FPS and cumulative mpv
        // drops. Pauses, seeks and hidden-window intervals can lower this rate.
        PlayerExperimentLogger.performance(
            "phase=render_cadence window_s=\(String(format: "%.2f", seconds))"
                + " submissions=\(cadenceSubmissions)"
                + " submissions_per_s=\(String(format: "%.2f", Double(cadenceSubmissions) / seconds))"
                + " max_gap_ms=\(String(format: "%.2f", Double(cadenceMaxGap) / 1_000_000))",
            playerID: renderOwnerID,
            requestID: nil,
            mode: player.teardownMode
        )
        cadenceReports += 1
        cadenceStart = now
        cadenceSubmissions = 0
        cadenceMaxGap = 0
    }

    func tearDown() {
        markSurfaceUnavailable()
        guard let renderContext else { return }
        // Fence both queued libmpv wake-ups and AppKit draws before freeing the
        // native render context. `draw(_:)` may still be called once by the
        // backing layer, but it will observe nil and return without touching
        // an already-detached NSGraphicsContext.
        callbackBox?.setDisplaySuspended(true)
        needsDisplay = false
        self.renderContext = nil
        openGLContext?.makeCurrentContext()
        player.setRenderUpdateCallback(
            renderContext: renderContext,
            callback: nil,
            context: nil
        )
        player.destroyRenderContext(renderContext)
        callbackBox = nil
        NSOpenGLContext.clearCurrentContext()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        tearDown()
    }

    @objc private func playerWillShutdown(_ notification: Notification) {
        guard notification.userInfo?["renderOwnerID"] as? String
                == renderOwnerID.uuidString else { return }
        tearDown()
    }

    @objc private func windowVisibilityChanged(_ notification: Notification) {
        guard notification.object as? NSWindow === window,
              MPVRenderVisibilityPolicy.shouldRequestDisplay(
                  isAttachedToWindow: window != nil,
                  isWindowVisible: window?.isVisible == true,
                  isMiniaturized: window?.isMiniaturized == true,
                  isOcclusionVisible:
                      window?.occlusionState.contains(.visible) == true
              ) else { return }
        needsDisplay = true
        callbackBox?.requestDisplay()
        evaluateSurfaceReadiness()
    }

    private func updateWindowObservers() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            NSWindow.didChangeOcclusionStateNotification,
            NSWindow.didDeminiaturizeNotification
        ]
        for name in names {
            center.removeObserver(self, name: name, object: nil)
            if let window {
                center.addObserver(
                    self,
                    selector: #selector(windowVisibilityChanged(_:)),
                    name: name,
                    object: window
                )
            }
        }
    }

    private func evaluateSurfaceReadiness() {
        guard !isSurfaceReady,
              openGLContext != nil,
              renderContext != nil,
              MPVRenderSafetyPolicy.framebufferSize(
                  backingBounds: convertToBacking(bounds),
                  isInLiveResize: window?.inLiveResize == true,
                  isAttachedToWindow: window != nil
              ) != nil else { return }
        // Only an actual layer framebuffer render may release loadfile.
        presentLayerFrame()
    }

    private func markSurfaceReadyAfterRenderProbe(
        framebufferSize: (width: Int32, height: Int32)
    ) {
        guard !isSurfaceReady,
              openGLContext != nil,
              renderContext != nil,
              MPVRenderSurfaceReadinessPolicy.isReady(
                  isAttachedToWindow: window != nil,
                  hasSuperview: superview != nil,
                  hasOpenGLContext: true,
                  hasRenderContext: true,
                  drawableWidth: framebufferSize.width,
                  drawableHeight: framebufferSize.height
              ) else { return }
        isSurfaceReady = true
        PlayerExperimentLogger.lifecycle(
            "render surface ready after render probe "
                + "drawable=\(framebufferSize.width)x\(framebufferSize.height)",
            playerID: renderOwnerID,
            mode: player.teardownMode
        )
        onSurfaceReady(renderOwnerID)
    }

    private func markSurfaceUnavailable() {
        guard isSurfaceReady else { return }
        isSurfaceReady = false
        PlayerExperimentLogger.lifecycle(
            "render surface unavailable",
            playerID: renderOwnerID,
            mode: player.teardownMode
        )
        onSurfaceUnavailable(renderOwnerID)
    }

    private func report(_ error: Error) {
        guard !didReportRenderError else { return }
        didReportRenderError = true
        DispatchQueue.main.async {
            self.onError(error)
        }
    }
}

struct MPVRenderView: NSViewRepresentable {
    let player: MPVPlayerClient
    let onError: (Error) -> Void
    let onSurfaceReady: (UUID) -> Void
    let onSurfaceUnavailable: (UUID) -> Void

    func makeNSView(context: Context) -> MPVOpenGLView {
        if let view = player.prerollView {
            player.prerollView = nil
            view.bind(to: self)
            return view
        }
        return MPVOpenGLView(
            player: player,
            onError: onError,
            onSurfaceReady: onSurfaceReady,
            onSurfaceUnavailable: onSurfaceUnavailable
        )
    }

    func updateNSView(_ nsView: MPVOpenGLView, context: Context) {}

    static func dismantleNSView(
        _ nsView: MPVOpenGLView,
        coordinator: ()
    ) {
        nsView.tearDown()
    }
}
