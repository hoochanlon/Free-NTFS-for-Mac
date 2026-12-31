# Nigate v6.1.8

### What’s new since v6.1.6

- **Dynamic Island progress for batches and concurrent tasks:** Nigate shows how many items it has processed across drives and partitions and summarizes tasks running at the same time. Automatic read/write mounting uses one notification per drive. Failures take priority and identify affected volumes by name, adding partition identifiers when names match. Successes in quick succession appear in one summary.
- **Alert Preview (SwiftPM debug builds only):** Run `swift run nigate --preview-alerts` to preview main window and menu bar alerts and play Dynamic Island animations with sample data. You can switch languages, appearance, and backgrounds without connecting a drive or changing your saved settings.
- **Automatic read/write on reconnect:** Fixed an issue that could leave NTFS volumes read-only after you quickly unplugged and reconnected a drive. Nigate now retries read/write mounting even if macOS reuses the same disk identifier. Volumes you set to read-only stay read-only.
- **More time for slower drives:** Nigate now waits up to 30 seconds instead of 10 for `ntfs-3g` to mount an NTFS volume in read/write mode.
- **Localized error alerts:** The main window and menu bar now use the same alert design in all 11 supported languages. Alerts identify the affected volume and suggest next steps for common issues such as a busy drive or missing permissions.
- **More precise failure messages:** If a repair, rename, or format succeeds but the volume fails to remount, Nigate now tells you which step succeeded and which failed instead of showing a raw error code or command output.
