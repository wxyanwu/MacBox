# mpv v0.41.0 Apple OpenGL GPU timer query modification

- Upstream: https://github.com/mpv-player/mpv/tree/v0.41.0
- Resulting build license: GPL-2.0-or-later
- Modified file: video/out/opengl/ra_gl.c
- Patch SHA-256: 165a05314efa37226cd69113c9e6fd9a12803a40a4c6039f017ba66a15a56a47
- Added: 2026-10-19

On Apple Silicon with an Apple OpenGL renderer, optional GPU timer creation
returns unavailable. This avoids per-pass timer queries that synchronously
submit or wait for GPU work through Apple's OpenGL-on-Metal driver. Rendering,
hardware decoding, audio clocks and actual frame-drop counters remain enabled.
Other renderer vendors and architectures retain upstream query behavior.
The diagnostic GPU pass timing values are unavailable on the affected driver.

A controlled same-file 4K60 test used the product renderer, real libmpv and a
bounded prefilled cache. Two query-enabled segments dropped 5.87 and 8.64 frames
per second; query-disabled segments dropped 1.53 and 1.21. Begin/end query calls
consumed about 167-171 ms per second when enabled. This establishes a contributor
to stutter; remaining drops and physical visual acceptance require separate
verification of the rebuilt library and complete app.

Both libmpv build recipes apply this patch. The package guard requires its
compiled marker, and the app includes this patch and notice in
Legal/ModifiedSources. Existing CoreAudio lifetime fixes are retained.
