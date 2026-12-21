<p align="center">
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/hwuchenglung.svg" width="80" height="44" />
    <img src="./assets/images/badges/hwuchenglung.svg" alt="Signature of Hwu Cheng-lung" width="112" height="62" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/icons/nigate.svg" width="108" height="108" />
    <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/madeintaiwan-2.svg" width="80" height="45" />
    <img src="./assets/images/badges/madeintaiwan-2.svg" alt="Made in Taiwan" width="112" height="63" align="middle" />
  </picture>
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">A free, open-source app for reading and writing NTFS drives on macOS 14 or later.</p>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT License"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-Contact-blue?style=flat-square&logo=gmail&logoColor=white" alt="Email the author"></a>
</p>

<div class="language-switcher" align="center" markdown="1">

[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文（台灣）](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en"><img src="./assets/images/downloads/download-macos.svg" alt="Download Nigate Full (macOS DMG)" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="Download Nigate Lite (macOS DMG)" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full and Lite offer the same NTFS read/write. Only Full includes the built-in guide and the Cyber Eye skin switcher.</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">Release notes</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">All releases</a>
</p>

## Quick start

1. Click **Full** or **Lite** above to download the latest DMG. Open it and drag `Nigate.app` (Full) or `Nigate-Lite.app` (Lite) to Applications.
2. In Nigate, open **System Dependencies** and click **Check Dependencies**. The default backend requires macFUSE and `ntfs-3g`. If either is missing, click **Install Missing Dependencies**, approve the extension when macOS prompts you, then check again.
3. Connect your NTFS drive. Under **NTFS Devices**, click **Read-Write** for the volume you want to use and provide administrator credentials when prompted. Once the volume is mounted, you can write files in Finder.

Nigate can also mount volumes automatically, switch multiple volumes between read-only and read-write modes, and keep your Mac awake during transfers. The interface and the [built-in guide](macos/Sources/Nigate/Resources/Help/help.en.md) in Nigate Full support 11 languages. Nigate uses your system language by default. To change it, go to **Settings → Language**.

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>The demo shows an earlier version. Button labels and locations may differ.</em>
</p>

## Mount backends

For everyday NTFS read and write access, use the default **ntfs-3g (Compatibility)** with macFUSE in **Settings → Mount Backend**.

**Why is FSKit (Native) grayed out?**

Nigate is a free, open-source project maintained by one person. The project’s budget doesn’t currently cover the annual Apple Developer Program fee, so Nigate can’t yet ship with its extension signed with the required FSKit module entitlement. Thank you for understanding.

Do developers need to sign an app that uses FSKit with a Developer ID certificate before distributing it to other Mac users? In [Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8), kkHAIKE, the author of xntfs, [replied](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539): “In theory, yes. FSKit requires an entitlement.”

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
swift run nigate                 # Run the Full app
swift run nigate --lite          # Run Lite without the guide or the Cyber Eye skin switcher
swift test                       # Run tests
./macos/Scripts/build.sh         # Build dist/Nigate.app
./macos/Scripts/package-dmg.sh   # Build the app and create dist/Nigate-<version>.dmg
./macos/Scripts/package-dmg.sh lite   # Lite only
./macos/Scripts/package-dmg.sh all    # Full and Lite
./macos/Scripts/package-dmg.sh release lite   # Legacy form: Lite only
./macos/Scripts/package-dmg.sh release both   # Legacy form: Full and Lite
```

Both `build.sh` and `package-dmg.sh` accept `lite` or `all` directly (`all` builds both Full and Lite), and default to `release full`. The original `[release|debug] [full|lite|both]` argument form remains supported. Full includes the Cyber Eye skin switcher and the guide in all languages, with all images and videos. Lite omits the guide, its menu entries, and the skin switcher. Its outputs are `dist/Nigate-Lite.app` and `dist/Nigate-Lite-<version>.dmg`.

The Full DMG contains `Nigate.app`, and the Lite DMG contains `Nigate-Lite.app`. Both editions share the same settings. Install one edition at a time. By default, the packaging scripts use ad hoc signing and skip notarization.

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

<div align="center" markdown="1">

| Contact the author on Telegram | Support Nigate |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="Telegram QR code for the author" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="QR code for donations to Nigate" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">Thanks to all our <a href="ACKNOWLEDGMENTS.md">contributors</a>.</p>
