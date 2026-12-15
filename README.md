# MacBox

**A TVBox-compatible player for Mac**

**Supports Android TVBox subscription configurations**

English | [简体中文](README_zh-CN.md)

MacBox is an independently maintained project based on
[OKVideoMac](https://github.com/yaolin-dev/OKVideoMac), focused on Android TVBox
configuration compatibility, playback stability, and a native Mac experience.
OKVideoMac is the code origin; Android TVBox is the compatibility target.
MacBox is maintained and released independently and is not an official upstream build.

![macOS 12+](https://img.shields.io/badge/macOS-12%2B-000000?logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-000000?logo=apple&logoColor=white)
[![GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue)](LICENSE)

## Current status

- Current app version: 1.1.4 (Build 126)
- Upstream baseline: OKVideoMac 0.6.1, commit `9970e2c`.
- Product branch: `main`. The application and installers are named MacBox with independent version numbering; a new MacBox icon is included.
- Development and device validation currently focus on Apple Silicon Macs; the minimum deployment target is macOS 12.0.
- Intel Macs, iPhone, and iPad have not completed adaptation and validation.

## Features and improvements

- VOD and live TV with Android TVBox configurations and inherited Xtream and M3U/XMLTV support.
- Native Swift/SwiftUI/AppKit interface and libmpv playback; selected JavaScript providers use QuickJS or Node.
- Java/DEX providers use a local Android Bridge and compatibility runtime on demand.
- Improved Gson-style configuration parsing, subscription requests, Android media format detection, and fresh playback retries.
- Per-show intro and outro times with one-row capture controls and second-precise editing; settings carry across episodes.
- Optional skipping of complete, explicitly marked VOD HLS ad breaks, disabled by default.
- Android/DEX search recovery for a stalled Bridge operation, bounded concurrent aggregate searches, and clearer search progress for searchable sites.
- Settings layout fixes, isolated live-source validation progress, and prevention of idle display sleep during playback.
- CoreAudio callback lifetime protection for potential crashes during audio device changes.
- Losslessly compressed complete Android components: approximately 5.35 GiB to 1.82 GiB in the verified installation.
  This excludes Android user data, backups, and temporary installation space, and is not the initial download size.

Compatibility depends on each provider, plugin, network, and media service. Selected real samples
have passed search, detail, and playback checks; this does not guarantee every Android TVBox configuration or provider.

## Installation and use

Current builds are locally verified Release builds with ad-hoc signing. They are not
Developer ID signed or Apple-notarized upstream releases. Upstream downloads do not contain
this project's modifications.

[Download MacBox 1.1.4 for Apple Silicon Macs](https://github.com/wxyanwu/MacBox/releases/download/v1.1.4/MacBox-1.1.4.dmg) · [Release notes, checksums, and corresponding source](https://github.com/wxyanwu/MacBox/releases/tag/v1.1.4)

1. Use a Release build made from this project.
2. Import your own TVBox configuration in Settings → VOD Sources; manage live sources in Settings → Live Sources.
3. Prepare Android compatibility components when prompted for Java/DEX providers. Android Studio is not required.
4. Select a provider, search or browse, and choose a playback line and episode.

Android components are not fully bundled for offline installation. Initial setup requires
network downloads and acceptance of the component licenses.
**Upgrading from 1.1.2 or earlier** — MacBox now uses its own app identifier and data directory.
Save your configuration before upgrading. Reimport subscriptions and sign in to cloud providers again.
The app does not import earlier history or preferences. Existing MacBox 1.1.3 builds share the same data directory.

With autoplay enabled, MacBox can request media from a previously used source in the source picker
and buffer up to three following episodes on compatible playlists. Private mode disables this preloading.

## Development and provenance

- Project repository: [wxyanwu/MacBox](https://github.com/wxyanwu/MacBox).
- Upstream repository: [yaolin-dev/OKVideoMac](https://github.com/yaolin-dev/OKVideoMac).
- `origin` is the independently maintained repository; `upstream` tracks the original project.
  Existing Git history and attribution are retained.
- [Build instructions](MacBox/macOS/MacBox/Docs/BUILDING.md)
- [Architecture](MacBox/macOS/MacBox/Docs/ARCHITECTURE.md)
- [Android compatibility setup](MacBox/macOS/MacBox/Docs/ANDROID_BRIDGE_SETUP_zh-CN.md)
- [Android storage and uninstall](Docs/ANDROID_MANAGED_UNINSTALL.md)
- [Historical changelog](CHANGELOG.md)

The app, Xcode scheme and executable are named MacBox. The test target is MacBoxTests.
Historical releases, screenshots, and validation reports describe their recorded versions;
they are not automatically release or validation claims for the current MacBox project.

## Content and privacy

MacBox does not bundle media subscriptions, videos, accounts, cookies, parsing services, or DRM keys.
Only import configurations, scripts, and media that you trust and are entitled to use.
Third-party subscription plugins can execute code and access the network.

## License and copyright

Upstream-owned code is licensed under [GPL-3.0-only](LICENSE); this project continues under that license.
Copyright and license notices for Yao Lin, other contributors, and third-party components are retained.
Renaming the product does not change ownership of the original code.

See [source and modification notices](MacBox/NOTICE.md),
[third-party notices](MacBox/THIRD_PARTY_NOTICES.md), and
[binary/source mappings](Docs/BINARY_SOURCE_MAPPING.md).
