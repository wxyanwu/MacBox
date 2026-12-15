# Changelog

## [1.1.4] - 2026-12-15

- Start the first eligible load immediately and refill up to three consecutive HLS episodes during playback.
- Look beyond a numbered first source for an exact previously watched direct preview. Keep showing retry progress while checking a backup.
- Retain skip settings across episodes of the same title and show loading while reading a different title.

## [1.1.3] - 2026-12-15

- Share detail requests between the source picker and playback page. Keep resolved direct loads on the player timeout.
- Buffer up to two consecutive HLS episodes, reuse in-flight requests and recover eligible failed routes using a matched episode.
- Measure outro skips by remaining time, including seeks into the outro. Improve SDR mapping, Android startup and search scheduling.

- Adopt the independent `com.MacBox.MacBox` macOS identity and `MacBox` data directories.
- Start with fresh subscriptions, preferences and Android login data; previous OKVideoMac state is not imported.
- Give the Android Bridge and managed AVD new MacBox identities.

## [1.1.2] - 2026-09-30

- Treat an empty Android/DEX result as a valid outcome in aggregate search instead of rebuilding the Spider and loading its home page for every site.
- Bound concurrent Android Bridge searches and search only the first page per site during aggregate search. Standalone site search keeps its recovery behavior.
- Preserve existing subscriptions, preferences, viewing history, and the Android Bridge APK.

## [1.1.1] - 2026-09-29

- Bound unattended Android/DEX playback resolution to 45 seconds and recover the owned Bridge if a provider ignores cancellation.
- Require actual media startup for TVBox lines; report lines that load directly at EOF instead of silently advancing through episodes.
- Include the source line and episode in playback failures and center intro/outro timecodes vertically.
- Preserve the existing Android Bridge APK, subscriptions, preferences, and viewing history.

## [1.1.0] - 2026-09-29

- Add per-show intro/outro capture and second-precise editing across episodes.
- Add opt-in skipping for complete, explicitly marked VOD HLS ad breaks.
- Recover Android/DEX searches when a stale Bridge request blocks all providers; exclude providers marked non-searchable from progress.
- Preserve the existing signed Android Bridge APK and user data.

## [1.0.0] - 2026-09-28

- Start the independently maintained MacBox product branch and version series (Build 102).
- Rename the app display name and installer outputs while retaining data identity and upstream attribution.
- Include the existing subscription, playback, layout, sleep, and compressed-runtime improvements.
- Preserve historical upstream release notes below; they are not MacBox release attestations.

## [0.6.1] - 2026-09-09

### Added

- Categorized Android Compatibility storage reporting for managed components,
  installation cache, user data and backups.
- Safe uninstall of recognized Android components managed by OKVideoMac, with
  estimated reclaimed space and later component reinstallation.

### Safety / Changed

- Preserve Android AVD/user data and login state, backing/encryption files, Android
  home, private ADB keys, user-data backups and runtime selection during component uninstall.
  External SDKs are excluded; Android user-data deletion is not offered.
- Require the OKVideoMac Android session to stop before uninstall, including External
  mode. Revalidate short-lived, single-use plans and use a separate Maintenance
  transaction for interrupted-operation recovery and pending cleanup.
- Preserve AVD backups when repair rollback cannot restore their contents; explicit
  External mode does not inherit a coexisting Managed generation's AVD context.

### Documentation

- Synchronize English and Simplified Chinese README facts and release metadata.
- Give existing Native Xtream support first-screen, provider-table and compatibility
  visibility. Xtream was introduced in 0.6.0 and is not a new feature in this patch.
- Document managed component storage, uninstall boundaries and retained user data.

See [0.6.1 release notes](Docs/RELEASE_NOTES_0.6.1.md). Apple Silicon / arm64,
macOS 12.0+. The Developer ID signed DMG passed Apple notarization (`Accepted`),
stapling, Gatekeeper and installation smoke tests; see the
[validation record](Docs/RELEASE_VALIDATION_0.6.1.md).

## [0.6.0] - 2026-09-09

### Added

- Native Xtream-compatible account authentication, Movies, Series, season/episode
  navigation, combined catalog search and Basic Live. Credentials stay in Keychain;
  persisted playback references and exports exclude account secrets.
- English and Simplified Chinese String Catalog UI, persistent language selection
  and restart/relaunch support.

### Playback and fixes

- Isolated Native Live static HTTP proxy/HTTPS CONNECT handling, normal 302 media
  redirects, bounded 60-second startup and conservative backup-HLS master selection
  preserving audio/subtitles. Existing imported Live and VOD startup policies remain.
- Request ownership and player-instance boundaries protect cancellation, switching
  and closing from stale events and transport-state contamination.
- Empty VOD metadata arrays now use existing catalog details; malformed metadata
  remains rejected.
- Grouped source configuration, content-sized player utility panels across window
  sizes, and reliable browser back-button hit targets and route updates.

- Android shutdown normalizes system directory aliases on both sides of its
  private-AVD check while retaining strict process ownership boundaries.

### Compatibility

- Existing TVBox/CatVod, CatPaw-style Node, QuickJS, Android csp_, direct/local media
  and imported Live retain their documented scope.
- Native Xtream EPG, catch-up/timeshift and direct_source remain unsupported; proxy
  and HLS support is deliberately bounded, not universal.
- Apple Silicon / arm64, macOS 12.0+. See Docs/RELEASE_NOTES_0.6.0.md for details.

## [0.5.0] - 2026-09-07

### Managed Android Runtime

- Added explicit **Managed Runtime** and **External SDK** modes. Managed remains
  the recommended default; existing and advanced users can explicitly retain a
  compatible Android SDK without being forced through a Managed download.
- Added versioned, atomic `runtime-selection.json` persistence and one-time
  migration of the historical SDK preference. Ambient `PATH`, `ANDROID_HOME`,
  Homebrew, and Android Studio discovery never silently change the selected
  mode.
- Added an on-demand Android compatibility component installer inside
  OKVideoMac. The first actual Java/Dex request is suspended while the user
  reviews licenses and installs; success resumes that same request.
- Added a production, immutable API 35 Google APIs arm64 profile with pinned
  Google Android artifacts and Azul Zulu JRE 17, exact sizes, SHA-256 hashes,
  license links, host allowlisting, and archive-layout limits.
- Added resumable downloads, truthful byte progress, disk preflight, staging,
  structure/version validation, immutable Runtime Generations, and atomic
  `current-runtime.json` activation. Failure and cancellation preserve the
  active Runtime and the separate AVD userdata.
- Added an installation single-flight independent of the existing Emulator
  startup single-flight. Concurrent Settings and Dex requests join one
  installation, then pass the Managed Environment Purity gate before Session.
- Added Settings install/update/repair states, explicit External SDK
  selection/confirmation, and path-free diagnostic output. External validation
  separates existing-AVD launch capability from Java/`avdmanager`-dependent
  create/repair capability.
- Added a strict compatibility fingerprint for the shared private AVD. Runtime
  source/identity, API, ABI, system image, schema, and Emulator compatibility
  mismatches fail closed without silently deleting or rebuilding userdata.
- API 35 remains an `evaluation` candidate and the shipped default managed
  profile. Real Emulator E2E is verified only on M1 / macOS 14.8.8; other
  supported macOS versions are not represented as field-verified.

### Fixed

- Replaced the Android Runtime's approximately 60-second ADB admission loop
  with a separate 180-second monotonic transport window; the existing Android
  guest boot wait begins only after the serial reaches `device`.
- Added a 20-second transient-offline grace period and one bounded, targeted
  reconnect whose result is retained independently in diagnostics.
- Isolated every OKVideoMac ADB operation and Emulator launch on a private,
  selected-SDK ADB server instead of sharing the global port 5037 daemon.
- Added one bounded host-to-software GPU fallback for an owned Emulator that
  stays offline for the complete transport window, and persist the backend
  that successfully reaches Runtime readiness.
- Added a recoverable private-AVD rebuild in Settings. It backs up only
  `OKVideoMac_Runtime` and never wipes userdata automatically or modifies other
  AVDs, Android Studio, global ADB, favorites, history, or normal settings.
- Includes the Emulator's official ADB-auth compatibility switch only for
  the private headless API 24–29 runtime, whose legacy boot-property path cannot
  provision a newly generated private host key. API 30+ authentication is
  unchanged.
- Replaced the custom primary sidebar with an AppKit source list on the native
  sidebar material, including semantic blue symbols, neutral selection, native
  search control sizing, and active/inactive window appearance.
- Matched App Store search cancellation: Escape first clears a non-empty query
  without dropping focus; a second Escape on the empty field exits search.

### Diagnostics and safety

- Record private ADB server identity, transport summaries, Emulator/port
  liveness, reconnect evidence, GPU fallback, and startup/cleanup milestones.
- Record the selected guest ADB authentication mode, whether compatibility was
  actually enabled, and why it was selected without logging key material.
- Preserve the 0.4.1 process ownership, PID birth identity, single-flight,
  port-conflict, stale-lock, adoption, and owned-only shutdown guarantees.
- Managed mode never invokes External Android tools; External mode never enters
  Managed installation admission. Switching modes requires a stopped Session.

### Quit and lifecycle

- Visible windows now leave the screen immediately after a confirmed App Quit,
  while required Player, history, Node, and owned Android Runtime cleanup
  continues in the background before AppKit completes process termination.
- Preserved the full healthy `adb emu kill` grace period. Only later fallback
  polling and escalation are shortened; `SIGTERM` and `SIGKILL` remain bounded
  last-resort paths after strict ownership validation.
- Repeated Quit requests share one termination operation. Cleanup remains
  limited to OKVideoMac-owned Emulator and private ADB processes and never
  targets unrelated Android Studio or user AVDs.

### Validation scope

- The complete macOS suite passes 649 tests (643 passed, 6 intentionally
  skipped); Android Runtime tests cover delayed transport, ADB isolation,
  bounded fallback, repair isolation, and 10-way concurrent startup.
- The local API 35 private-ADB A/B reaches `device`, and this release does not add
  the compatibility switch to API 30+. The user-specific API 24 / Emulator
  37.1.11 / M1 recovery result remains a real-machine validation item.

## [0.4.1] - 2026-09-06

### Fixed

- Fixed cases where an OKVideoMac-managed Android Runtime was mistaken for an
  unrelated Emulator after an App restart.
- Existing healthy or still-booting private runtimes are now adopted instead
  of launching a second instance of the same AVD.
- Concurrent Java/Dex requests now share one process-wide startup operation.
- Improved recovery when ADB is still starting, offline, or temporarily
  missing the expected Emulator transport.
- Normal App termination now closes the private Android Runtime, while a later
  launch can safely recover a runtime left by a crash or forced termination.

### Safety and release engineering

- Strengthened runtime ownership checks so Android Studio Emulators and other
  user AVDs are never targeted by OKVideoMac cleanup.
- Added PID-reuse protection and bounded, identity-verified shutdown fallback.
- Expanded Android Runtime lifecycle, adoption, shutdown, and concurrency
  regression coverage.
- Removed maintainer-machine paths from current public source and release
  tooling examples.

### Known limitations

- Apple Silicon (`arm64`) only; macOS 12 or later is required.
- Java/Dex compatibility remains Experimental and requires an external Android
  SDK, Emulator, and compatible arm64 system image.
- Third-party Spider and cloud interfaces can change independently.

## [0.4.0] - 2026-09-05

### Added

- Expanded selected TVBox/FongMi, QuickJS, CatPawOpen/Node, and Java/Dex
  compatibility while keeping Android Bridge optional and Experimental.
- Added portable configuration and history backup and restore.
- Added structured cloud authorization handoff so playback can resume after a
  required account sign-in.
- Added a native macOS window-sheet flow for configuration and authorization.
- Added deterministic Demo Source fixtures and original scenic media for
  privacy-safe documentation screenshots.

### Improved

- Search now isolates concurrent source sessions, preserves results when a
  running search is stopped, and gives Back, Escape, and Command-[ consistent
  navigation behavior.
- Detail loading and history replay retain the originating configuration,
  site, and request identity so late responses cannot replace newer content.
- Player lifecycle, buffering feedback, seeking, window restoration, and
  natural end-of-file auto-advance are more reliable.
- Long-series detail pages now paginate large episode sets and isolate stale
  detail responses during rapid navigation.
- Cloud configuration uses native macOS sheets with system focus, dimming,
  keyboard, and accessibility behavior.
- Live and on-demand transitions, configuration switching, favorites, and
  history restoration have stronger stale-request isolation.
- Live-TV grouping, channel switching, multi-line selection, and XMLTV EPG
  loading have clearer ownership and feedback.
- Toolbar placement, search progress, buttons, and page transitions use native
  macOS interaction semantics and honor Reduce Motion.

### Fixed

- Fixed missing or expired cloud credentials being shown as a generic player
  failure instead of opening the matching authorization flow.
- Fixed Quark reauthorization and Cookie rotation being mistaken for a new
  account, including safe discovery and reuse of existing transfer folders.
- Preserved exact transfer receipts so cleanup remains limited to the recorded
  saved file identifier and never scans or clears a whole cloud folder.
- Fixed structured authorization events being lost when the Node HTTP response
  and host-message channel completed at nearly the same time.
- Fixed search Back button visibility and reliability during rapidly updating
  aggregate searches.
- Fixed repeated or late search/detail/playback callbacks reclaiming a newer
  page, configuration, site, or player request.
- Fixed selected player teardown, seek confirmation, EOF, reopening, and live
  channel-switching edge cases.
- Fixed history and favorite restoration losing the source configuration that
  originally produced an item.

### Security and release engineering

- Hardened runtime, nested-code signing, source/SBOM verification, sensitive
  information scanning, and Android Bridge version/signature contracts remain
  enforced by the Release package gate.
- The public artifact pipeline now produces a minimal Developer ID-signed DMG
  and binds it to the exact source release, SBOMs, notices, and checksums.
- The final 0.4.0 Build 94 DMG was accepted by Apple notarization, stapled, and
  passed Gatekeeper. The release set is bound to exact commit
  `f93d74fed86e3e2ffcfa4888c521a10f8e3e86f3` and tag `v0.4.0`.
- Four SPDX/CycloneDX SBOMs, required notices, the internal ZIP identity carrier,
  the public DMG, and corresponding source are included in the outer manifest.

### Known limitations

- Apple Silicon (`arm64`) only; macOS 12 or later is required.
- Java/Dex compatibility requires an external Android SDK and emulator
  environment and remains experimental.
- Third-party Spider and cloud interfaces can change independently and may
  require future compatibility updates.
- TMDB metadata and detail enhancements are deferred to a future release.
- Large legacy database migrations can cause a one-time startup pause.
