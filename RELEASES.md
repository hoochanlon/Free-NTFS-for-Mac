# Nigate v5.6.7

### Fixes since v5.0.5

- Fixed ejection conflicts between the menu bar panel and main window. You can retry without remounting.
- Batch operations, auto-mounting, and background scans no longer interrupt manual mounts, unmounts, or access mode changes.
- Fixed disconnected drives reappearing and false connection animations. Failed scans no longer mark volumes as unmounted.
- Fixed hangs during parallel commands, false success reports, and immediate retries after timeouts.
- Prevented simultaneous disk access by multiple app instances and duplicate processes when switching sleep prevention modes.
- Fixed duplicate Dynamic Island alerts, flickering or disappearing progress indicators, and unexpected text wrapping and resizing in the menu bar panel.
