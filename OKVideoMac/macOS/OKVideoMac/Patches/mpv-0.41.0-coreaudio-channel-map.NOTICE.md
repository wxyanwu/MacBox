# mpv v0.41.0 CoreAudio channel-map modification

- Upstream: https://github.com/mpv-player/mpv/tree/v0.41.0
- Related upstream reports: https://github.com/mpv-player/mpv/issues/18384
- Related API review: https://github.com/mpv-player/mpv/pull/18637
- Resulting build license: GPL-2.0-or-later
- Modified file: audio/out/ao_coreaudio.c
- Patch SHA-256: 42ff66937aadbfa0b41c26497ef947632036b4fc18e4b9d40c9bb8463973d728
- Added: 2026-10-19

CoreAudio's ChannelMap property requires an array of SInt32 source indexes,
one per destination channel, on Input/Output scope. The old call passes an
AudioChannelLayout on Global scope. On the validation host (macOS 27.2), the
original media's audio fails with OSStatus -50 and automatically falls back to
AVFoundation. The corrected isolated library initializes the same audio through
CoreAudio without that error.

The change reads the output channel count, preserves mpv's selected device order
with an identity index map, silences unused outputs, and lets AudioUnit perform
its normal mono remix. CurrentDevice remains on its documented Global scope.
An unavailable optional channel map produces a warning without discarding an
otherwise initialized audio unit. Existing hotplug ownership and teardown fences
are unchanged. Physical Bluetooth and multichannel speaker routing still require
separate acceptance.

The implementation follows the API contract in the Apple SDK and takes account
of the mono and scope issues raised in the related upstream review. This is a
local adaptation, not a claim that the unmerged upstream PR has been adopted
unchanged. Build recipes apply the patch and packaging includes this notice and
the patch in Legal/ModifiedSources.
