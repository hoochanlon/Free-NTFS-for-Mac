<p align="center">
  <img src="./assets/imgs/app%20icon/nigate.png" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">A free, open-source app for reading and writing NTFS drives on macOS 14 or later.</p>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT License"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-Contact-blue?style=flat-square&logo=gmail&logoColor=white" alt="Email the author"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> &nbsp;|&nbsp;
  <a href="README.en.md">English</a> &nbsp;|&nbsp;
  <a href="README.ja.md">日本語</a>
</p>

## Quick start

1. Download the DMG from [GitHub Releases](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases), open it, and drag `Nigate.app` to Applications.
2. In Nigate, open **System Dependencies** and click **Check Dependencies**. The default backend requires macFUSE and `ntfs-3g`. If either is missing, click **Install Missing Dependencies**, approve the extension when macOS prompts you, then check again.
3. Connect your NTFS drive. Under **NTFS Devices**, click **Read-Write** for the volume you want to use and provide administrator credentials when prompted. Once the volume is mounted, you can write files in Finder.

Nigate can also mount volumes automatically, switch multiple volumes between read-only and read-write modes, and keep your Mac awake during transfers. The interface and [built-in guide](macos/Sources/Nigate/Resources/Help/help.en.md) support 11 languages. Nigate uses your system language by default. To change it, go to **Settings → Language**.

<p align="center">
  <img width="720" alt="demo" src="https://github.com/user-attachments/assets/3e4edd8a-4101-4619-9a30-59a832b6617f" /><br />
  <em>The demo shows an earlier version. Button labels and locations may differ.</em>
</p>

## Mount backends

For everyday NTFS read and write access, use the default **ntfs-3g (Compatibility)** with macFUSE in **Settings → Mount Backend**.

**Why is FSKit (Native) grayed out?**

I maintain Nigate as a free, open-source project. The annual Apple Developer Program fee is currently beyond my budget, so I can’t yet distribute a release with the FSKit entitlement in the extension’s signature. Thank you for understanding.

This is a limitation of the current release, not a problem with your Mac. You don’t need to join the developer program or toggle the extension in System Settings. You can still read and write NTFS volumes with `ntfs-3g`.

If you’re a member of the Apple Developer Program and have been granted the FSKit module entitlement, you can modify and build Nigate yourself, then sign the app and extension with your own developer certificate.

If your build includes the required entitlement, enable the Nigate file system extension on macOS 15.4 or later. You can select FSKit once Nigate confirms it’s ready. If mounting fails, Nigate won’t automatically switch to `ntfs-3g`.

## Troubleshooting and data safety

### Drive missing?

Check the volume format in Disk Utility. Nigate lists only NTFS volumes. macOS can read and write APFS and exFAT volumes without Nigate.

### Drive still read-only after using Windows?

Hibernation or Fast Startup can prevent writes to NTFS volumes. Shut Windows down completely before reconnecting the drive to your Mac.

### macOS blocked the app?

 If you trust the source, allow only this app in **System Settings → Privacy & Security**. Do not disable Gatekeeper system-wide.

> [!WARNING]
> Back up important files first and wait for transfers to finish before ejecting the drive. **Formatting permanently erases every partition and all data on the entire drive.** Nigate only formats external physical drives that are not startup disks.
>
> Manual repair can also cause data loss. `ntfsfix` can fix only some NTFS issues and does not replace Windows `chkdsk`. After a successful repair, Nigate remounts the volume read-only. Click **Read-Write** to enable writing again.

## Run and build from source

Run these commands from the repository root with the Swift 6 toolchain. Packaging requires Xcode. The FSKit extension links against `libntfs-3g.a` and `libintl.a` (gettext) under `/opt/homebrew`.

```sh
swift run Nigate                 # Run the main app
swift test                       # Run tests
./macos/Scripts/build.sh         # Build dist/Nigate.app
./macos/Scripts/package-dmg.sh   # Build the app and create dist/Nigate-<version>.dmg
```

By default, the packaging scripts use ad hoc signing and skip notarization.

## ninja command-line scripts

The Bash scripts in `ninja/` run independently of the Nigate app. See the [Ninja guide](ninja/README.md) for usage examples.

| Script | Purpose |
| --- | --- |
| [`nigate.sh`](ninja/nigate.sh) | Watches for newly connected NTFS volumes and remounts them for read/write access using macFUSE and `ntfs-3g`. |
| [`kamui.sh`](ninja/kamui.sh) | Uses `anylinuxfs` to mount and unmount Linux partitions and check their mount status. |
| [`kunai.sh`](ninja/kunai.sh) | Installs dependencies for NTFS read/write access, including macFUSE and `ntfs-3g-mac`. |
| [`ninpo.sh`](ninja/ninpo.sh) | Removes NTFS dependencies and lets you keep Homebrew. |
| [`shuriken.sh`](ninja/shuriken.sh) | Checks the status of Gatekeeper and System Integrity Protection (SIP) and manages app launch permissions. |

`kamui-lang.sh` and `shuriken-lang.sh` provide Simplified Chinese and English prompts. Keep each file alongside its main script. You don’t need to run it separately.

> [!WARNING]
> `nigate.sh` and `kunai.sh` attempt to disable Gatekeeper system-wide. Review these scripts before running them.

## Feedback and support

| Contact the author on WeChat | Support Nigate |
| :---: | :---: |
| <img src="assets/imgs/support/Wechat.png" alt="WeChat QR code for the author" width="200"> | <img src="assets/imgs/support/Sponsor%20Code.png" alt="QR code for donations to Nigate" width="200"> |

Thanks to all our [contributors](ACKNOWLEDGMENTS.md).
