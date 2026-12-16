<p align="center">
  <img src="./assets/imgs/app icon/nigate.png" alt="Nigate" width="150" height="150" />
</p>

<h3 align="center"> Nigate(Free-NTFS-for-Mac)</h3>

<h4 align="center">Nigate is a free, open-source tool that makes it easy to read and write to NTFS drives on your Mac.</h4>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/blob/main/LICENSE"><img src="https://img.shields.io/github/license/hoochanlon/Free-NTFS-for-Mac?style=flat-square" alt="License"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-联系我-blue?style=flat-square&logo=gmail&logoColor=white" alt="Email"></a>
  <a href="https://gitranks.com/repo/hoochanlon/Free-NTFS-for-Mac"><img src="https://gitranks.com/badge/repo/hoochanlon/Free-NTFS-for-Mac/language-rank.svg?scheme=violet" alt="hoochanlon/Free-NTFS-for-Mac on GitRanks: Swift rank #555 · of 67,429"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> &nbsp;|&nbsp;
  <a href="README.en.md">English</a> &nbsp;|&nbsp;
  <a href="README.ja.md">日本語</a>
</p>

> [!IMPORTANT]
> **Nigate now supports 11 languages!**
>
> The app interface and built-in user guide are available in:
>
> 简体中文 · 繁體中文 · 日本語 · 한국어 · English · Deutsch · Русский · Українська · Español (México) · Português (Brasil) · Français
>
> Nigate uses your system language by default. To switch languages, go to **Settings → Language**.

## Quick start

Download from https://github.com/hoochanlon/Free-NTFS-for-Mac/tags and use it.

<img width="1318" height="892" alt="demo" src="https://github.com/user-attachments/assets/3e4edd8a-4101-4619-9a30-59a832b6617f" />

> The demo shows a version older than 1.6.1; the interface may change as features evolve.

> [!WARNING]
> Notes for Intel Macs:
> * Homebrew stopped publishing official bottles for macFUSE / `ntfs-3g` in **September 2026**
> * Homebrew will stop running on Intel in or after **September 2027**
> * Intel Macs stop at macOS 26; **macOS 28 does not apply to Intel**
> * Rosetta 2 remains a general translator through **macOS 27**; from **macOS 28** it no longer runs ordinary Intel apps (legacy games only).

## Features

- SwiftUI app: live NTFS device detection, dependency checks, one-click mount, auto RW mount, status logs, sleep prevention, safety lock
- Multilingual UI: Simplified/Traditional Chinese, Japanese, English, German, and more
- **Dual mount backend**
  - **ntfs-3g (default / compatibility)**: MacFUSE + `ntfs-3g`; primary path for most users and unsigned builds
  - **FSKit (optional / native)**: Nigate FSKit extension with embedded NTFS engine; pick in **Settings → Mount Backend**

## Mount backends

| Backend | Needs | Notes |
| --- | --- | --- |
| ntfs-3g | MacFUSE, `ntfs-3g` | Default. Works with ad-hoc / local builds. |
| FSKit | macOS 15.4+, Nigate FSKit extension installed & enabled | Optional. No silent fallback to ntfs-3g on failure. |

Enable FSKit:

1. Build/install `Nigate.app` into `/Applications` (`./macos/Scripts/build.sh`); extension is under `Contents/Extensions`
2. **Without an Apple code-signing identity**, System Settings → File System Extensions **usually will not list Nigate** (ad-hoc builds are filtered there even if `pluginkit` already registered them)
3. Verify registration: `pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate`
4. With Developer ID / Development Team signing, the Settings row can appear; then set **Mount Backend** to **FSKit (Native)** in the app

Programmatic `FSClient.mountSingleVolume` needs a trusted signature with `com.apple.developer.fskit.mount`. Without a signing identity, keep **ntfs-3g** as the primary path.

## Other FSKit-based NTFS software

More apps in this category will look similar; the differences are mostly UI and workflow. Snapshot from [#68](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/68); the list is not kept exhaustive.

| Name | Price | Link |
| --- | --- | --- |
| xntfs | App Store ¥8 | https://github.com/HuanchuanTech/xntfs |
| NTFS Explorer Pro | App Store ¥68 | https://appagg.com/macos/utilities/ntfs-explorer-pro-43459914.html |
| ttntfs | Free | https://github.com/dr-kbadawi/ttntfs |
| LightNTFS Beta | Free | https://macadmin.hu/#apps |
| volisle | Free | https://github.com/qsw745/volisle |
| ntfskit | Build from source, free & open source | https://github.com/whereteam/ntfskit |

There is also a VM-passthrough path with a different mount model; see [anylinuxfs](#anylinuxfs) below.

## Technical comparison

From [#68](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/68). Nigate defaults to the first-generation compatibility path; FSKit (third generation) is optional on macOS 15.4+.

| | 1st gen (FUSE + NTFS-3G) | 2nd gen (commercial kext) | 3rd gen (userspace FSKit) |
| --- | --- | --- | --- |
| Speed | Lower | Very high | High (closing on 2nd gen) |
| Stability | Weaker | Very high | High (better future compatibility) |
| Safety | Medium | Medium–low (high privilege) | Very high |
| Setup | Higher (needs FUSE) | Medium (manual extension allow) | Very low (install and use) |
| macOS compatibility | Poor | Good (needs timely updates) | Excellent (Apple’s recommended model) |
| Large-file copies | Easy to interrupt | Stable | Stable |
| Examples | NTFS-3G, some free tools | Paragon, Tuxera, Chiyou NTFS | xntfs, ttntfs, Chiyou NTFS |

## Important notes

> [!important]
> Stability depends on the storage device. Prefer reliable USB media.

> [!important]
> Without a stable Developer ID, Touch ID should not be used for privilege escalation.
>
> Touch ID can prove that the Mac’s owner is present. It cannot produce the administrator password. Mount, repair, and format go through `sudo -S`, which needs the password in clear text.
>
> Common workarounds are unstable:
> - The system authorization dialog: success only yields an “authorized” token, not a password, so it cannot feed `sudo -S`
> - Storing the password in a Touch ID–gated Keychain item: that is disk persistence again; without a developer signature the app identity will not match after a rebuild or update, and prompts return
> - A privileged helper: the helper identity is also bound to the signature, so every ad-hoc build would need to be re-authorized
>
> Remembering the password for this session only (in memory, gone on quit) is the most reliable path today. After a stable signing identity exists, switching to system authorization or a privileged helper is the point where Touch ID becomes a system feature instead of something the app has to fake.

- Mounting needs administrator privileges.
- Windows Fast Startup or hibernation leaves NTFS inconsistent. When `ntfs-3g` sees the hibernation flag, it **forces read-only** so Windows cannot overwrite later writes with stale cache and damage the volume. **Fully shut down** Windows first (no hibernate / Fast Startup), then plug the drive into the Mac. See [#68](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/68).
- FUSE + `ntfs-3g` runs in userspace, so it is usually slower than in-kernel drivers and large copies may interrupt more easily. It is still the long-lived default because it would rather go read-only than corrupt the volume. On macOS 15.4+ you can switch to FSKit in Settings.
- Gatekeeper may block unsigned builds; allow the app in **Privacy & Security**, do not disable Gatekeeper globally.
- Formatting permanently erases all data on the disk. Nigate can format only an entire external physical disk that is not the startup disk. It rejects internal disks, virtual disks, disk images, and individual partitions. It also refuses to format a disk if its type is unknown, device information is incomplete, validation fails, or any safety flag indicates a risk.
- Back up before a manual repair, as it can cause data loss. `ntfsfix` can fix only a limited range of NTFS problems and is not a substitute for Windows `chkdsk`. After a successful repair, the volume is remounted read-only. To write to it, enable read-write access manually.

## APFS basics

Reports like [#77](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/77) — the disk never appears in Nigate on the Mac, but Windows (including a Parallels VM) opens it — are often a **format** mix-up, not a failed mount. Nigate only handles NTFS. macOS itself defaults to APFS.

**APFS (Apple File System)** has been the default on Apple devices since macOS High Sierra (2017), including iOS / iPadOS. Versus NTFS:

| | APFS | NTFS |
| --- | --- | --- |
| Designed by | Apple | Microsoft |
| Typical home | Macs, Apple devices, Time Machine | Windows, most “Windows + Mac” USB disks |
| macOS | Native read/write | Native is usually read-only; writing is what Nigate is for |
| Windows | Not recognized natively | Native read/write |

APFS is not “one disk, one partition”:

- **Container**: one partition whose volumes **share free space**
- **Volume**: System, Data, Preboot, and so on can live in the same container; an external disk often shows a single user volume
- **Snapshots / clones**: copies cost almost no space until the content actually changes (copy-on-write)
- Disk Utility’s erase sheet often defaults an external disk to **APFS**. Finder still opens it and the name looks like a normal USB stick, but it will not show up in Nigate

How to check:

1. In Disk Utility, select the volume and see whether the format is APFS / APFS (Encrypted), or NTFS / ExFAT
2. In Terminal: `diskutil info diskXsY` — if `File System Personality` is `APFS`, it is not a Nigate target
3. If both Windows and the Mac must **write** the same disk: format the external drive **ExFAT** (native on both), or **NTFS** and use Nigate on the Mac

Nigate **does not mount APFS**. macOS already reads and writes APFS without this app.

### Opening APFS on Windows

The other direction: an APFS USB stick from a Mac usually shows nothing in Windows Explorer. Open-source option: [APFS Explorer](https://github.com/enesilhaydin/apfs-explorer) (GPL-3.0).

- Mounts APFS volumes as a drive letter on Windows 10/11 via [WinFsp](https://winfsp.dev/)
- Download `apfs-explorer-setup.exe` from [Releases](https://github.com/enesilhaydin/apfs-explorer/releases) and run it as administrator; the installer can bundle WinFsp
- **Read-only by default**. Write support is still experimental and can corrupt a volume; keep backups and do not make it the only copy of data you care about
- FileVault, sealed system volumes, and Fusion Drive are out of scope

Mirror of Nigate: Nigate lets a Mac write NTFS; APFS Explorer lets Windows read APFS.

## anylinuxfs

[anylinuxfs/issues/86](https://github.com/nohajc/anylinuxfs/issues/86) already spelled this out: it is **not the same mount path as Nigate**, so it will not be folded into Nigate’s device cards.

[anylinuxfs](https://github.com/nohajc/anylinuxfs) uses a [libkrun](https://github.com/containers/libkrun) microVM plus NFS on **Apple Silicon** to hand Linux-supported filesystems to macOS. No kernel extension, and SIP stays on.

How data moves:

```text
Physical partition / disk image
        ↓ attached to a Linux microVM (real Linux drivers)
Mounted in the VM as ext4 / btrfs / xfs / NTFS / …
        ↓ exported over NFS to localhost
macOS sees a network share (NFS / WebDAV-like)
        not a local /dev/disk volume
```

Nigate watches DiskArbitration and the local mount table: one card, one local NTFS volume. anylinuxfs looks like a network path, so the list, busy state, and RO↔RW switching do not line up; the GUI cannot wrap it. Separate UIs: [anylinuxfs-gui](https://github.com/fenio/anylinuxfs-gui), [ntfsmac](https://github.com/khr898/ntfsmac).

Good for:

- Read/write **ext4 / btrfs / xfs / ZFS** on a Mac, plus LVM, Linux RAID, LUKS, and BitLocker (NTFS / FAT32)
- External disks, internal disks, raw / qcow2 images
- Several drives at once (each volume starts a microVM; default RAM cap 512 MB, typical use ~256 MB)

Limits:

- **Apple Silicon only**
- Finder shows a network disk; Microsoft Word cannot edit files directly on it
- Default NTFS driver inside the VM is `ntfs-3g`; long copies of many files can hit I/O errors (try `-t ntfs3`; see their [NTFS notes](https://github.com/nohajc/anylinuxfs/blob/main/docs/important-notes.md#ntfs))
- Hibernate / dirty volumes are still the Linux driver’s problem; this does not replace Nigate’s on-host NTFS path

Install:

```sh
brew tap nohajc/anylinuxfs
brew trust nohajc/anylinuxfs
brew install anylinuxfs
```

Typical use: `anylinuxfs list`, `anylinuxfs mount /dev/diskXsY`; eject in Finder, or `anylinuxfs unmount`.

## Run & build

**Release app**: download from [tags](https://github.com/hoochanlon/Free-NTFS-for-Mac/tags), move `Nigate.app` to Applications.

**From source** (macOS 14+, Swift 6 toolchain):

Run the tests and build from the repository root. To launch the app, choose one of the last three commands.

```sh
git clone https://github.com/hoochanlon/Free-NTFS-for-Mac.git
cd Free-NTFS-for-Mac
swift test
swift build
swift run Nigate
./dev.sh
./macos/Scripts/dev.sh
```

Disk operations also require integration tests with physical drives.

**App bundle / DMG**:

```sh
./macos/Scripts/build.sh          # → dist/Nigate.app (ad-hoc signed)
./macos/Scripts/package-dmg.sh    # → dist/Nigate-<version>.dmg
```

By default, `build.sh` creates a local app bundle without submitting it for notarization or publishing a release.

Optional: to sign with a Developer ID and submit the app for notarization, set all three variables as shown:

```sh
DEVELOPER_ID_APPLICATION="Developer ID Application: Example" \
NOTARY_PROFILE="your-notary-profile" \
NOTARIZE=1 \
./macos/Scripts/build.sh
```

## Command-line scripts (ninja)

`ninja/` is a terminal toolkit separate from Nigate.app; it does not go through the Swift app. One-liners: [ninja/README.md](ninja/README.md).

| Script | Role |
| --- | --- |
| `nigate.sh` | Watch for NTFS volumes and remount them read-write |
| `kamui.sh` | Mount Linux filesystems (ext2/3/4, btrfs, xfs, zfs, …) |
| `kunai.sh` | Install MacFUSE, ntfs-3g, and related dependencies |
| `ninpo.sh` | Uninstall those dependencies (leaves Xcode Command Line Tools) |
| `shuriken.sh` | System permission helpers (Gatekeeper, SIP, …) |

`kamui-lang.sh` and `shuriken-lang.sh` are locale files for those scripts; do not run them alone.

## Layout

```text
Package.swift                         Only Swift Package Manager entry point (repository root)
macos/Sources/Nigate/                 Native Swift/SwiftUI app
  Domain/                             Data models and disk safety rules
  Infra/                              Shell commands, privilege escalation, paths, session passwords, and settings
  NTFS/                               Disk scanning, monitoring, mounting, repair, formatting, and dependency management
  App/                                SwiftUI app state, lifecycle, and menu bar coordination
  UI/                                 SwiftUI views, dialogs, and user interactions
macos/Sources/Nigate/Resources/Help/  Multilingual in-app user guide
macos/Sources/NigateFSKitCore/        Shared FSKit identity & mount-backend policy
macos/Sources/NigateFSKitExtension/   FSKit data plane (appex)
macos/Sources/NigateNTFSEngine/       Static-linked NTFS engine for the extension
Tests/NigateTests/                    Tests for disk safety rules and automatic mount decisions
ninja/                                CLI scripts (separate from the app)
```

## Acknowledgements

| Contact the author on WeChat | Make a voluntary donation |
| :---: | :---: |
| <img src="assets/imgs/support/Wechat.png" alt="QR code to add the author on WeChat" width="200"> | <img src="assets/imgs/support/Sponsor%20Code.png" alt="QR code to donate to Nigate" width="200"> |
| Scan to add the author on WeChat and report a problem or suggest an improvement. | Scan to buy the author a coffee and support Nigate’s development and maintenance. |

Thanks to all the volunteers. See [ACKNOWLEDGMENTS.md](ACKNOWLEDGMENTS.md).
