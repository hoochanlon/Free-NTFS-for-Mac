# 🥷 Ninja

<img src="./fkcn/beatrix.jpg" height="450" width="1080">

**English** · [简体中文](README_CN.md)

Ninja is a set of Bash scripts for mounting NTFS and Linux volumes on macOS. Use `nigate.sh` to watch for NTFS drives, or `kamui.sh` to work with Linux filesystems through `anylinuxfs`.

## Before you start


<img align="right" src="./fkcn/kiddo.jpg" width="350">

> [!WARNING]
> Some operations require administrator privileges. Both `nigate.sh` and `kunai.sh` attempt to disable Gatekeeper, a system-wide security setting. Review the scripts before running them, especially when downloading and executing code in one command.

Run the local examples from the `ninja/` directory. From the repository root, run `cd ninja` first. Keep each `-lang.sh` file beside its matching script. Neither language file needs to be run separately. Without it, some prompts display message keys instead of instructions.

The scripts check `LANG`, then `LC_ALL`, then the preferred macOS language. Chinese locales select Simplified Chinese; other locales select English. Prefix a command with `LANG=en` or `LANG=zh` to override the selection.

## Read/write access

### NTFS

Run `bash nigate.sh` locally, or use this one-line command:

```bash
LANG=en /bin/bash -c "$(curl -fsSL https://cdn.statically.io/gh/hoochanlon/Free-NTFS-for-Mac/main/ninja/nigate.sh)"
```

Leave the terminal open to watch for new drives. Press **Ctrl+C** to stop monitoring.

### Linux filesystems and other volumes

`kamui.sh` uses `anylinuxfs` to work with ext2/3/4, Btrfs, XFS, ZFS, NTFS, and exFAT. It also supports LUKS-encrypted volumes, LVM, and RAID. Run it locally with `kamui-lang.sh` in the same directory:

```bash
LANG=en bash kamui.sh
```

## Dependency management

### Install dependencies

Run `bash kunai.sh` locally, or use:

```bash
LANG=en /bin/bash -c "$(curl -fsSL https://cdn.jsdelivr.net/gh/hoochanlon/Free-NTFS-for-Mac@main/ninja/kunai.sh)"
```

### Remove dependencies

Run `bash ninpo.sh` locally, or use:

```bash
LANG=en /bin/bash -c "$(curl -fsSL https://cdn.jsdelivr.net/gh/hoochanlon/Free-NTFS-for-Mac@main/ninja/ninpo.sh)"
```

Keep Homebrew if you use it to manage other software.

## System permissions

To open the security settings menu, run `shuriken.sh` locally with `shuriken-lang.sh` in the same directory:

```bash
LANG=en bash shuriken.sh
```

## Script reference

| Function File | Purpose |
| --- | --- |
| [`nigate.sh`](nigate.sh) | Checks dependencies, watches for NTFS volumes, and remounts them for read/write access with macFUSE and `ntfs-3g`. |
| [`kamui.sh`](kamui.sh) | Uses `anylinuxfs` to list devices, mount and unmount volumes, and show mount status. |
| [`kunai.sh`](kunai.sh) | Checks the macOS version, sets up Xcode Command Line Tools, Homebrew, macFUSE, and `ntfs-3g-mac`, and offers to install `fswatch`. |
| [`ninpo.sh`](ninpo.sh) | Removes NTFS dependencies. Removing Homebrew is optional; Xcode Command Line Tools stay installed. |
| [`shuriken.sh`](shuriken.sh) | Opens a menu for checking Gatekeeper and System Integrity Protection (SIP) status, reviewing SIP guidance, and managing Gatekeeper and app permissions. |


Languages File

* [`kamui-lang.sh`](kamui-lang.sh)  Detects the language and provides English and Simplified Chinese messages for `kamui.sh`. 
* [`shuriken-lang.sh`](shuriken-lang.sh) Detects the language and provides English and Simplified Chinese messages for `shuriken.sh`. 

For test results and discussion, see [Ninja toolkit testing (issue #39)](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/39).

