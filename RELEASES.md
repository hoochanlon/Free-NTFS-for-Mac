# Nigate v5.6.8

### What’s new since v5.6.7

- **Password storage:** Nigate now encrypts remembered passwords in memory until you quit. You can also save your password in macOS Keychain across restarts or uncheck “Remember password” to use it just once.
- **Command-line tools:** Use `nigate -i` to install NTFS dependencies or `nigate -u` to remove them. You can also remove just the command-line link (`--uninstall-cli`) or uninstall the app (`--uninstall`).
- **Experimental features:** The new Experimental section in Settings explains why FSKit and system authorization are unavailable in this release. You can still read and write NTFS volumes with `ntfs-3g` and macFUSE.
- **Dynamic Island notifications:** Device disconnection alerts now use the same mint green icon as other routine notifications. Only errors appear in red.
