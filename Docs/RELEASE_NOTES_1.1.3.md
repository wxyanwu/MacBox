# MacBox 1.1.3（Build 125）

适用于 Apple Silicon Mac，最低 macOS 12。请下载 `MacBox-1.1.3.dmg`，将 MacBox 拖入「应用程序」。本项目独立维护，采用 ad-hoc 签名，未经 Apple 公证。安装包、对应源码及依赖清单可用同版本的 SHA256SUMS 校验。

## 升级前请保存订阅配置

从 1.1.2 或更早版本升级时，新版使用独立的应用标识 `com.MacBox.MacBox` 和数据目录。请重新导入订阅、登录网盘。旧版历史与偏好不会自动迁移。此前已安装 1.1.3 的用户可继续使用现有 MacBox 数据。

## 本次更新

- 开启自动连播后，选择来源时可提前准备看过的直连站点。打开同一详情时复用请求，首集直连已经开始加载后，避免因解析超时再次发起请求。
- 支持在同一线路提前缓冲后续两集，连续换集时复用播放器，减少从旧进度跳回开头的等待。预载会使用流量，无痕模式下关闭。
- 部分编号线路播放失败时，尝试已播放过的同剧来源。切换前核对剧名、年份、季、集数和集号，保留手动选线。
- 片尾按剩余时间设置。播放时直接拖入片尾区间也会自动换集。片头和片尾设置按剧保存。
- 改进 Android 组件快速恢复、跨站搜索、播放列表跳转、音频设备切换与 HDR 转 SDR 显示。
- Mac 工程、应用、可执行文件和测试目标统一使用 MacBox 名称。

首次打开、异常线路恢复和未命中预载时的速度取决于站点、网络与媒体响应。Android 兼容组件首次安装仍需联网。

## English

Apple Silicon, macOS 12 or later. This independent build is ad-hoc signed and has not been notarized by Apple.
Save your configuration before upgrading from 1.1.2 or earlier. Version 1.1.3 uses a separate data directory.
Reimport subscriptions and sign in again. Earlier history and preferences are not imported.

This release improves HLS preloading, matching of fallback episodes, Android startup, search, audio and SDR rendering.
Seeking into the configured remaining outro time now triggers autoplay. Private mode disables speculative episode loading.
