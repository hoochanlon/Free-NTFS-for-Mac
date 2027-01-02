<p align="center">
  <img src="./web/assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">A free, open-source app for reading and writing NTFS drives on macOS 14 or later.</p>

<div class="language-switcher" align="center" markdown="1">

**Country / Language:** [<img src="./web/assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en"><img src="./web/assets/images/downloads/download-macos.svg" alt="Download Nigate Full (macOS DMG)" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=en&amp;edition=lite"><img src="./web/assets/images/downloads/download-macos-lite.svg" alt="Download Nigate Lite (macOS DMG)" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full and Lite both support NTFS read/write and custom skins. Only Full includes the built-in guide.</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">Release notes</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">All releases</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./web/assets/images/license/mit-license.svg" alt="MIT License" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./web/assets/images/badges/hwuchenglung.svg" alt="Signature of Hwu Cheng-lung (click to email the author)" width="88" align="middle" /></a>
  &emsp;
  <img src="./web/assets/images/badges/madewithlove-2.svg" alt="Made with Love" width="100" align="middle" />
</p>

## Quick start

1. Download **Full** or **Lite**, open the DMG, and drag the app to **Applications**.
2. In Nigate, go to **System Dependencies** and click **Install Missing Dependencies**.
3. Connect your NTFS drive. Under **NTFS Devices**, click **Read-Write** and authorize when prompted.

<p align="center">
  <img width="720" height="487" alt="demo" src="./web/assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>The demo shows an earlier version. Button labels and locations may differ.</em>
</p>

### Installing updates manually

Choose **Check for Updates** from the Nigate menu or **About**. If an update is available, you can read the release notes and download the disk image for your edition (Full or Lite). The download continues when you collapse the panel. Click the progress indicator in the title bar to reopen it. Nigate saves the verified DMG to **Downloads** without overwriting existing files. If no verifiable package is available, see the [releases page](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases).

**Open Disk Image** only opens the DMG. Wait for disk operations to finish, quit the old version, and keep a backup before dragging the new version to **Applications**. Package verification is not Apple notarization. If macOS warns that the app is damaged or harmful, stop and verify its source. See [Apple’s guide to safely opening apps](https://support.apple.com/en-us/102445).

## Features

- **NTFS in Finder**: Create, edit, and delete files on NTFS drives without reformatting them.
- **Automatic mounting and batch actions**: Mount drives on connection or switch several volumes between read-only and read-write at once.
- **Menu bar controls**: Check disk activity and eject drives without opening the main window.
- **Smart sleep prevention**: Keep your Mac awake during file transfers and let it sleep normally afterward.
- **Password storage**: Use your password once, keep it encrypted in memory until you quit, or save it in macOS Keychain.
- **Customization**: Choose from 11 languages and set your own image or video as the background.

<details>
<summary><strong>Lite skins Easter egg — Final Showdown Secret Art: Mu Shiki</strong></summary>

<p>Lite hides the skins icon by default. Open <strong>NTFS Devices</strong> in the main window. When you see “No NTFS devices detected”, pull off a <strong>down, forward, down, forward, punch</strong> combo with either sequence:</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> or <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;Move reference: <a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">Kyo Kusanagi’s move list (in Japanese)</a></p>

<p>Press each key within 0.2 seconds of the previous one. If you pause longer, start over. Land the combo once and the T-shirt icon appears in both the title bar and the menu bar popover. It stays unlocked after you restart Nigate.</p>

</details>

## NTFS mounting and read-write authorization

Nigate uses `ntfs-3g` and macFUSE for NTFS read-write access by default. macOS verifies your administrator password.

- **Use once**: Uncheck **Remember Password** in the password dialog.
- **Remember Password for This Session** (default): Nigate keeps the password encrypted in memory until you quit (⌘Q).
- **Remember Password Permanently**: Saves it in the macOS Keychain. Unavailable with `--fresh`.

Locking the screen doesn’t clear the password. Go to **Settings → Operations & Safety** to change how it’s stored or click **Forget Password**.

**Why are both FSKit and System Authorization unavailable?**

To include either experimental feature in a release, the developer needs a paid Apple Developer Program membership. The project can’t currently afford the annual fee, so neither feature is available.

- **FSKit**: The project hasn’t obtained the FSKit module entitlement. See [xntfs Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8).
- **System Authorization**: The developer must sign the app and its authorization helper with a Developer ID certificate. In this mode, macOS verifies your identity directly, and Nigate never receives your password.

## Run and build from source

Run these commands from the repository root with the Swift 6 toolchain. Packaging requires Xcode. The FSKit extension links against `libntfs-3g.a` and `libintl.a` (gettext) under `/opt/homebrew`.

```sh
swift run nigate                 # Run the Full app
swift run nigate --lite          # Run Lite with skins but without the guide
swift run nigate --fresh         # Run Full with a fresh temporary profile
swift run nigate --lite --fresh  # Run Lite with a fresh temporary profile
swift run nigate --preview-alerts  # Open Alert Preview
swift test                       # Run tests
./macos/Scripts/build.sh         # Build dist/Nigate.app
./macos/Scripts/package-dmg.sh   # Build the app and create dist/Nigate-<version>.dmg
./macos/Scripts/package-dmg.sh lite   # Lite only
./macos/Scripts/package-dmg.sh all    # Full and Lite
```

- **`--fresh`**: Quit Nigate first (⌘Q). This mode uses a temporary profile and skips automatic read-write mounting. Manual operations still affect real disks.
- **`--preview-alerts`**: Preview main window and menu bar alerts or play Dynamic Island animations using sample data. Try different languages, themes, and backgrounds without affecting real disks or saving changes. Available only in SwiftPM debug builds. Use this flag without `--lite` or `--fresh`.
- **Building and packaging**: Both scripts build Full by default, accept `lite` or `all`, and write to `dist/`. Packaging uses ad hoc signing and skips notarization by default.

### Publishing in-app updates

In `macos/BuildConfig.plist`, `UpdateMode` defaults to `download`. Set it to `browser` to open the releases page instead. For a stable release, use a numeric version matching `CFBundleShortVersionString` (for example, tag `v6.2.4`) and upload `Nigate-6.2.4.dmg` and `Nigate-Lite-6.2.4.dmg` without renaming them. If `UpdatePublicKey` is empty, Nigate checks only the size and SHA-256 digest reported by GitHub, not the publisher’s identity. Without a digest, in-app downloads are unavailable.

To verify the publisher independently, **before distributing the first version that supports updates**, run `swift macos/Scripts/sign-update.swift init` on a trusted release Mac and paste the Base64 **public key** into `UpdatePublicKey`. The private key stays in that Mac’s login keychain. Running the command again reuses the same key. Keep it safe and never commit it. After running `macos/Scripts/package-dmg.sh all`, upload both DMGs and their `.dmg.sig` files without renaming them. Clients with an embedded public key reject updates with missing or invalid signatures. If you lose the private key or change the public key, users must manually install a version with the new public key.

## The `nigate` command-line tool

If Terminal can’t find `nigate`, open **Settings** → **Operations & Safety** → **Command Line Tool** in Nigate and click **Install**.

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

- **Don’t use `sudo`** with `-i` or `-u`. Eject all FUSE volumes before running `-u`.
- Removing the last copy with `--uninstall` also clears your Nigate settings, custom backgrounds, caches, and login items. Press Return when prompted to keep dependencies.

## Downloadable content (DLC) — Cyberpunk 2027

*Cyberpunk 2027* is an optional download for Nigate’s user guide. In Full, you can download it at the end of the guide, read it offline, and update or remove it independently of the app. It’s not available in Lite.

### Behind the story

From “cyberpunk” to “deliverypunk.” From the legends of Night City to the “King of Deliveries” racing down our streets.

Drawing on *Cyberpunk 2077* and *Cyberpunk: Edgerunners*, I wanted to bring Night City’s stories into everyday life and portray the ordinary people racing to make ends meet as algorithms push them to work ever faster—our real-life “edgerunners.”

### Acknowledgments and copyright

My thanks to CD PROJEKT RED, TRIGGER, the musicians and everyone behind the scenes, and the teams behind *Modern Times*, *Blade Runner*, and *Blade Runner 2049*. I also pay tribute to the poet Xu Lizhi and thank the creators who document everyday life in images and words.

*Cyberpunk 2027* is an unofficial fan work. CD PROJEKT RED has not approved or endorsed it. The views expressed are mine alone.

Nigate’s source code is released under the [MIT License](./LICENSE). Copyright and related rights in the games, animation, films, music, lyrics, poetry, photographs, and other third-party works used in this feature remain with their respective rights holders. Nigate’s MIT license does not cover these works.

Some material has been reposted so often that I haven’t yet been able to verify who created it or where it first appeared. Please [email me](mailto:hoochanlon@outlook.com) to add a credit, correct a source, or request removal.

See also: [CDPR Fan Content Guidelines](https://www.cdprojektred.com/en/fan-content) · [User Agreement](https://www.cyberpunk.net/user-agreement/) · [Cyberpunk 2027 acknowledgments](./macos/Sources/Nigate/Resources/Help/cyberpunk2027/special.en.md#acknowledgments)

<details markdown="1">
<summary><strong>Building and publishing the DLC</strong></summary>

The text and assets are in `macos/Sources/Nigate/Resources/Help/cyberpunk2027/`.

Configure the DLC in [`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L11):

| Key | Description |
| --- | --- |
| `Cyberpunk2027Mode` | `download` (default, on demand), `bundled` (included in the app), or `disabled` (no content or download option) |
| `Cyberpunk2027Version` | Version in `X.Y.Z` format, independent of the app version |

Lite always disables the DLC. To override these settings for a single build, set `CYBERPUNK_2027_MODE` and `CYBERPUNK_2027_VERSION`.

- **Build**: By default, packaging Full also creates `dist/Nigate-Cyberpunk2027-<version>.zip`.
- **Delete**: You can delete the `cyberpunk2027/` folder from the source tree. The build script automatically skips the DLC, and Nigate still compiles and packages normally.
- **Publish**: Only publish assets you have permission to distribute. Upload the ZIP and its `.zip.sig` file (required if `UpdatePublicKey` is set) to a non-draft GitHub Release tagged `cyberpunk2027`. Don’t mark it as the latest release.
- **Verify**: Nigate selects the ZIP with the highest version number, checks its SHA-256 against GitHub’s digest, and verifies the signature if a public key is set.
- **Install**: Nigate saves the content pack in `~/Library/Application Support/Nigate/ContentPacks/cyberpunk2027/` without modifying the app bundle.

</details>

## Feedback and support

<div align="center" markdown="1">

| Contact the author on Telegram | Support Nigate |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="Telegram QR code for the author" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="QR code for donations to Nigate" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">Thanks to all our <a href="ACKNOWLEDGMENTS.md">contributors</a>.</p>
