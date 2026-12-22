# Nigate v5.6.7

## 自 v5.0.5 以来的修复 / Fixes since v5.0.5

- 修复了托盘与主窗口操作冲突可能导致的推出失败。卷已卸载时，也可直接重试推出。<br>
  Fixed conflicts between the menu bar panel and main window that could prevent ejection. You can now retry without remounting the volume.
- 避免批量操作、自动挂载和后台刷新干扰手动挂载、卸载或读写模式切换。<br>
  Batch operations, auto-mounting, and background scans no longer interfere with manual mounts, unmounts, or access mode changes.
- 修复了拔盘后设备卡片重新出现、刷新时误播插拔动画的问题。<br>
  Fixed disconnected drives reappearing in the list and refreshes triggering false connection or disconnection animations.
- 修复了灵动岛重复提示设备断开、批量操作进度闪烁及格式化进度提前消失的问题。<br>
  Fixed duplicate disconnect alerts in Dynamic Island, flickering batch progress, and formatting progress disappearing too early.
- 修复了部分语言下托盘按钮和状态文字意外换行、面板高度随磁盘活动变化的问题。<br>
  Fixed unexpected wrapping of buttons and status text in some languages and prevented the menu bar panel from resizing during disk activity.
