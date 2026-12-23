<p align="center">
  <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">A free, open-source app for reading and writing NTFS drives on macOS 14 or later.</p>

<div class="language-switcher" align="center" markdown="1">

**Country / Language:** [<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.zh-CN.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en"><img src="./assets/images/downloads/download-macos.svg" alt="Download Nigate Full (macOS DMG)" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="Download Nigate Lite (macOS DMG)" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full and Lite both support NTFS read/write and custom skins. Only Full includes the built-in guide.</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">Release notes</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">All releases</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./assets/images/license/mit-license.svg" alt="MIT License" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./assets/images/badges/hwuchenglung.svg" alt="Signature of Hwu Cheng-lung (click to email the author)" width="88" align="middle" /></a>
  &emsp;
  <img src="./assets/images/badges/madewithlove-2.svg" alt="Made with Love" width="100" align="middle" />
</p>

<p class="special-thanks" align="center"><strong>Special thanks</strong> to the person at National Taichung University of Education who shared the Taiwanese Hokkien song “海海人生” on a course page.</p>

## Quick start

1. Click **Full** or **Lite** above to download the latest DMG. Open it and drag `Nigate.app` (Full) or `Nigate-Lite.app` (Lite) to Applications.
2. In Nigate, open **System Dependencies** and click **Check Dependencies**. The default backend requires macFUSE and `ntfs-3g`. If either is missing, click **Install Missing Dependencies**, approve the extension when macOS prompts you, then check again.
3. Connect your NTFS drive. Under **NTFS Devices**, click **Read-Write** for the volume you want to use and provide administrator credentials when prompted. Once the volume is mounted, you can write files in Finder.

Nigate can also mount volumes automatically, switch multiple volumes between read-only and read-write modes, and keep your Mac awake during transfers. The interface and the [built-in guide](macos/Sources/Nigate/Resources/Help/help.en.md) in Nigate Full support 11 languages. Nigate uses your system language by default. To change it, go to **Settings → Language**.

<details>
<summary><strong>Lite skins Easter egg — Final Showdown Secret Art: Mu Shiki</strong></summary>

<p>Lite hides the skins icon by default. Open <strong>NTFS Devices</strong> in the main window. When you see “No NTFS devices detected”, pull off a <strong>down, forward, down, forward, punch</strong> combo with either sequence:</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> or <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;Move reference: <a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">Kyo Kusanagi’s move list (in Japanese)</a></p>

<p>Press each key within 0.2 seconds of the previous one. If you pause longer, start over. Land the combo once and the T-shirt icon appears in both the title bar and the menu bar popover. It stays unlocked after you restart Nigate.</p>

</details>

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
swift run nigate --lite          # Run Lite with skins but without the guide
swift run nigate --fresh         # Run Full with a fresh temporary profile
swift run nigate --lite --fresh  # Run Lite with a fresh temporary profile
swift test                       # Run tests
./macos/Scripts/build.sh         # Build dist/Nigate.app
./macos/Scripts/package-dmg.sh   # Build the app and create dist/Nigate-<version>.dmg
./macos/Scripts/package-dmg.sh lite   # Lite only
./macos/Scripts/package-dmg.sh all    # Full and Lite
```

Quit Nigate completely (⌘Q) before using `--fresh`. Each run uses its own temporary settings and custom backgrounds, removed on normal exit without affecting your regular profile. This mode leaves login items alone and skips automatic read-write mounting. Manual disk operations still affect real devices.

Both `build.sh` and `package-dmg.sh` build the Full edition by default. Use `lite` for Lite only or `all` for both editions. Full includes the guide in all languages and uses the Cyber Eye icon for skins. Lite omits the guide and uses a T-shirt icon that glows steadily while the skin picker is open. The second built-in background is the “iPhone 11 Green” video in Full and the “Anthem of the Heart” still image in Lite. Lite outputs are `dist/Nigate-Lite.app` and `dist/Nigate-Lite-<version>.dmg`.

The Full DMG contains `Nigate.app`, and the Lite DMG contains `Nigate-Lite.app`. Both editions share the same settings. Install one edition at a time. By default, the packaging scripts use ad hoc signing and skip notarization.

## NTFS authorization

Under **Settings → Operations & Safety**, the default is **Password Authorization (Compatibility)**. Nigate receives the password and passes it to macOS for verification. If you choose to remember it, Nigate reuses it only in its own process memory. Turn off that option, forget the password, or quit the app to clear it. Closing the window leaves the menu bar app running.

With **system authorization (experimental)**, macOS verifies your identity and Nigate never receives the password. Install the helper under **Settings → Advanced**, approve it in macOS, then select this mode. It supports only read-write mounting, unmounting and restoring read-only access to identifiable external NTFS partitions with `ntfs-3g`. You can keep authorization until you quit, disconnect from the helper or revoke it. macOS may ask again. Failures never trigger an automatic switch to password authorization.

`swift run` and default ad hoc builds do not support system authorization. Experimental builds require `DEVELOPER_ID_APPLICATION`, `DEVELOPMENT_TEAM` and `NIGATE_SIGNED_NTFS_DRIVER` (a separately supplied, audited standalone driver signed by the same team as `io.hoochanlon.github.NTFSDriver`). Install in `/Applications` with the app and relevant components owned by root and not writable by ordinary users. Do not use a Homebrew executable as the helper's driver.

## The `nigate` command-line tool

**Running from source:** From the project root, run `swift run nigate --help` for usage or `swift run nigate -s` to open Settings. No global command is needed. Source builds do not support `--uninstall-cli` or `--uninstall`, but `-i` and `-u` affect system-wide read-write dependencies.

The first time you open Nigate after dragging it into Applications, it tries to create a symbolic link at `/usr/local/bin/nigate`. If Terminal can’t find `nigate`, open **Settings** → **Advanced** → **Command Line Tool** in Nigate and click **Install**.

Run `nigate -d` in Terminal to open **NTFS Devices**. To enable writing, click **Read-Write** next to the volume. The command-line tool doesn’t mount volumes directly.

| Command | What it does |
| --- | --- |
| `nigate` | Opens the main window |
| `nigate -d` or `nigate --devices` | Opens **NTFS Devices** |
| `nigate -s` or `nigate --settings` | Opens **Settings** |
| `nigate -i` or `nigate --install-deps` | Installs the dependencies for NTFS read-write access in the current Terminal session |
| `nigate -u` or `nigate --uninstall-deps` | Removes `ntfs-3g`, macFUSE, and `fswatch`. Keeps Homebrew and Xcode Command Line Tools by default |
| `nigate -h` or `nigate --help` | Shows usage information |
| `nigate -v` or `nigate --version` | Shows the version number |
| `nigate --uninstall-cli` | Removes only the symbolic link to the current edition. Keeps the app, settings, and dependencies |
| `nigate --uninstall` | Quit Nigate completely before running this command. Once you confirm, it moves the linked app to the Trash and removes the symbolic link |

**Don’t use `sudo`** when installing or removing dependencies. Eject all FUSE volumes before removing dependencies.

When you use `nigate --uninstall` to remove the last copy of Nigate, it also clears your Nigate settings, custom backgrounds, caches, and login items. Terminal asks separately whether to remove the dependencies for NTFS read-write access. Press Return to keep them.

## Feedback and support

<div align="center" markdown="1">

| Contact the author on Telegram | Support Nigate |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="Telegram QR code for the author" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="QR code for donations to Nigate" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">Thanks to all our <a href="ACKNOWLEDGMENTS.md">contributors</a>.</p>
