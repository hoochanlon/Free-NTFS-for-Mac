# Nigate v5.6.7

## 自 v5.0.5 以来的修复 / Fixes since v5.0.5

- 修复托盘与主窗口操作冲突导致的推出失败。卷已卸载时可直接重试推出。<br>
  Fixed ejection conflicts between the menu bar panel and main window. You can retry without remounting.
- 避免批量操作、自动挂载和后台刷新干扰手动挂载、卸载或读写模式切换。<br>
  Batch operations, auto-mounting, and background scans no longer interrupt manual mounts, unmounts, or access mode changes.
- 修复拔盘后设备重新出现和插拔动画误播的问题。刷新失败时不再误判卷已卸载。<br>
  Fixed disconnected drives reappearing and false connection animations. Failed scans no longer mark volumes as unmounted.
- 修复并行命令卡住、超时后误报成功或立即重试的问题。<br>
  Fixed hangs during parallel commands, false success reports, and immediate retries after timeouts.
- 防止多个应用实例同时操作磁盘，避免快速切换防休眠模式时重复启动后台进程。<br>
  Prevented simultaneous disk access by multiple app instances and duplicate processes when switching sleep prevention modes.
- 修复灵动岛重复提示、进度闪烁或提前消失，以及托盘文字换行和面板高度跳动的问题。<br>
  Fixed duplicate Dynamic Island alerts, flickering or disappearing progress indicators, and unexpected text wrapping and resizing in the menu bar panel.
