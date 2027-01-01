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

## Special feature: acknowledgments and copyright notice

Thank you to CD PROJEKT RED (CDPR), TRIGGER, the musicians and everyone who worked behind the scenes on *Cyberpunk 2077* and *Cyberpunk: Edgerunners*. My thanks also go to the creators who document everyday life online through images and words.

*Cyberpunk 2027*, a special feature in Nigate’s user guide, is an unofficial fan work. It draws on imagery, music, and the setting of both works to bring Night City’s stories into our everyday lives. “Cyberpunk” becomes “deliverypunk,” and the legends of Night City give way to a rider on our streets who dreams of becoming the “King of Deliveries.” I wanted to portray the ordinary people racing to make ends meet as algorithms push them to work ever faster—our real-life “edgerunners.”

My thanks to the filmmakers and crews behind the three films whose stills and footage appear in the feature:

- *Modern Times* (1936, directed by Charlie Chaplin): a still of the Tramp being pulled into the gears of a machine.
- *Blade Runner* (1982, directed by Ridley Scott): a clip of Roy Batty’s final monologue, “Tears in Rain.”
- *Blade Runner 2049* (2017, directed by Denis Villeneuve): stills of K recognizing Joi’s face in a holographic ad and of a scene in the rain.

I also pay tribute to the poet Xu Lizhi, whose poem “I Swallowed a Moon Made of Iron” is quoted in the feature.

The views expressed are mine alone and do not represent the original creators or rights holders.

I’ve credited online images and GIFs wherever possible, but some sources remain unknown. Copyrights and trademarks in third-party works belong to their respective owners and are not covered by this project’s [MIT License](./LICENSE). If you’re a creator or rights holder, or know the original source, please [email me](mailto:hoochanlon@outlook.com). I’ll promptly review the details and add credit, correct the source, or remove the material as appropriate.

All translations of *Cyberpunk 2027* and the images, videos, music, lyrics, and other assets used only in this feature are in the following directory:

`macos/Sources/Nigate/Resources/Help/cyberpunk2027/`

**Delete this directory to remove the entire feature from the next app package.** No other source files or build settings need to change. The app still builds and packages normally, and the first seven chapters of the guide remain intact.

To keep the source files but omit the feature from a release, change `IncludeCyberpunk2027` in [`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L7) from the default `<true/>` to `<false/>`, then repackage the Full edition.

## Feedback and support

<div align="center" markdown="1">

| Contact the author on Telegram | Support Nigate |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="Telegram QR code for the author" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="QR code for donations to Nigate" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">Thanks to all our <a href="ACKNOWLEDGMENTS.md">contributors</a>.</p>
