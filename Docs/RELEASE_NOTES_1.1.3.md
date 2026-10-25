# MacBox 1.1.3（Build 107）

Build 107 是本地播放性能修复候选：打包时检查 libmpv 的 macOS 硬件帧互操作及 Apple OpenGL 计时查询补丁，采用专用 Core Animation OpenGL 图层提交画面，并增加持续播放的帧率、缓存和掉帧诊断采样。Apple Silicon 的 Apple OpenGL 驱动停用存在同步等待开销的可选 GPU 耗时查询，实际帧统计仍保留。修复 macOS 27 部分音轨无法初始化 CoreAudio 的问题，保留单声道默认混音。播放窗口被系统判定为遮挡时仍处理新帧；最小化、隐藏或图层未绘制时确认跳过该帧。本地媒体中继维持原有缓存上限，取消仅剩三秒才恢复预读的低水位等待。Bridge 0.3.45 修复上游提前断流被错误标记为正常 EOF、阻止播放器 Range 续传的问题。完整应用的流畅性、长时播放、睡眠唤醒和蓝牙切换仍需按本次测试记录分别验收。

此版本将 macOS Bundle ID 更新为 `com.MacBox.MacBox`，用户数据改存于 `~/Library/Application Support/MacBox`。按全新安装处理，不导入旧版配置、历史和网盘登录；Android Bridge 与模拟器使用新的 MacBox 身份。网盘需要重新登录。

本地构建与安装并不等于公证或公开发布。升级后请检查订阅、百度与夸克登录和实际播放。
