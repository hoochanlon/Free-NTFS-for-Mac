# Nigate v6.1.8

### What’s new since v6.1.6

- **Grouped Dynamic Island notifications:** When you connect a drive and Nigate automatically switches multiple NTFS volumes to read/write mode, the Dynamic Island now shows one progress notification for the drive instead of one per volume.
- **Clearer results:** A single summary shows how many volumes switched successfully (for example, `2/2`). It lists the drive identifier once and adds partition identifiers to tell identically named volumes apart.
- **Automatic read/write on reconnect:** Fixed an issue that could leave NTFS volumes read-only after you quickly unplugged and reconnected a drive. Nigate now retries read/write mounting even if macOS reuses the same disk identifier. Volumes you set to read-only stay read-only.
- **More time for slower drives:** Nigate now waits up to 30 seconds instead of 10 for `ntfs-3g` to mount an NTFS volume in read/write mode.
- **Localized error alerts:** The main window and menu bar now use the same alert design in all 11 supported languages. Alerts identify the affected volume and suggest next steps for common issues such as a busy drive or missing permissions.
- **More precise failure messages:** If a repair, rename, or format succeeds but the volume fails to remount, Nigate now tells you which step succeeded and which failed instead of showing a raw error code or command output.
