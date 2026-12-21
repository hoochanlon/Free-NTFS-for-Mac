<p align="center">
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/hwuchenglung.svg" width="80" height="44" />
    <img src="./assets/images/badges/hwuchenglung.svg" alt="作者胡成龍的簽名" width="112" height="62" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/icons/nigate.svg" width="108" height="108" />
    <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/madeintaiwan-2.svg" width="80" height="45" />
    <img src="./assets/images/badges/madeintaiwan-2.svg" alt="台灣製造" width="112" height="63" align="middle" />
  </picture>
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免費開源的 NTFS 讀寫工具，適用於 macOS 14 以上版本。</p>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT 授權條款"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-聯絡我-blue?style=flat-square&logo=gmail&logoColor=white" alt="聯絡作者"></a>
</p>

<div class="language-switcher" align="center" markdown="1">

[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文（台灣）](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW"><img src="./assets/images/downloads/download-macos.svg" alt="下載 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="下載 Nigate Lite 精簡版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版與 Lite 精簡版的 NTFS 讀寫功能相同。只有完整版提供內建指南手冊和「賽博義眼」換膚功能。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新說明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">歷代版本</a>
</p>

## 快速入門

1. 按一下上方的 Full 或 Lite 按鈕，下載最新版 DMG。打開後，將 `Nigate.app`（完整版）或 `Nigate-Lite.app`（精簡版）拖移到「應用程式」檔案夾。
2. 開啟 Nigate，在「系統相依項目」中按一下「檢查相依項目」。預設的讀寫方式需要 macFUSE 和 `ntfs-3g`。若有缺少的元件，請按一下「一鍵安裝相依項目」，依照系統提示核准延伸功能後再檢查一次。
3. 接上 NTFS 磁碟，在「NTFS 卷宗」中找到要使用的卷宗，按一下「讀寫」，再依提示以管理者身分授權。掛載成功後，就能在 Finder 中寫入檔案。

Nigate 也能自動掛載磁碟、一次切換多個卷宗的讀寫模式，並在傳輸檔案時防止 Mac 進入睡眠。應用程式介面和[完整版內建指南](macos/Sources/Nigate/Resources/Help/help.zh-TW.md)支援正體中文（台灣）等 11 種語言。預設會跟隨系統語言，也可以在「設定 → 語言」中切換。

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>示範動畫使用舊版介面，按鈕名稱與位置請以目前版本為準。</em>
</p>

## 掛載後端

平常讀寫 NTFS 磁碟時，請在「設定 → 掛載後端」中保留預設的 **ntfs-3g（相容）**，搭配 macFUSE 即可。

**為什麼「FSKit（原生）」呈現灰色，無法選取？**

Nigate 是由個人維護的免費開源專案。目前專案預算不足以支付 Apple Developer Program 的年費，因此暫時無法提供具備 FSKit 模組簽署權限的發行版。感謝你的體諒。

將使用 FSKit 的應用程式發佈給其他 Mac 使用者時，開發者是否需要用 Developer ID 簽署？xntfs 專案作者 kkHAIKE 在 [Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8) 中[回覆](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)，理論上需要，因為 FSKit 需要授權。

這是目前發行版的限制，與你的 Mac 設定無關。你不需要加入開發者計畫，也不必反覆開關檔案系統延伸功能。使用 `ntfs-3g` 讀寫不受此限制。

如果你已加入 Apple Developer Program 並取得 FSKit 模組授權，可以自行修改並編譯 Nigate，再用自己的開發者憑證簽署應用程式和延伸功能。

如果你使用的版本已取得授權並完成簽署，請在 macOS 15.4 以上版本中啟用 Nigate 檔案系統延伸功能。等 Nigate 確認延伸功能已就緒後，才能選取 FSKit。掛載失敗時不會自動切換到 `ntfs-3g`。

## 常見問題與資料安全

### 找不到磁碟？

請在「磁碟工具程式」中確認卷宗格式。Nigate 只會列出 NTFS 卷宗，macOS 可直接讀寫 APFS 和 exFAT。

### 從 Windows 接回 Mac 後仍是唯讀？

Windows 的休眠或快速啟動功能可能讓 NTFS 卷宗無法寫入。請先將 Windows 完全關機，再把磁碟接回 Mac。

### macOS 阻擋應用程式開啟？

確認來源可信後，請到「系統設定 → 隱私權與安全性」，只允許開啟這個應用程式，不要停用整個系統的 Gatekeeper。

> [!WARNING]
> 操作前請先備份重要資料，等檔案傳輸完成後再退出磁碟。**格式化會永久清除整顆磁碟上的所有分割區和資料**，僅適用於非啟動磁碟的外接實體磁碟。
>
> 手動修復也可能造成資料遺失。`ntfsfix` 只能處理部分問題，無法取代 Windows 的 `chkdsk`。修復成功後，卷宗會以唯讀模式重新掛載。若要寫入，請再按一次「讀寫」。

## 從原始碼執行與建置

請在專案根目錄使用 Swift 6 工具鏈。封裝需要 Xcode；FSKit 延伸功能的建置設定會用到 `/opt/homebrew` 下的 `libntfs-3g.a` 和 `libintl.a`（gettext）。

```sh
swift run nigate                 # 執行主程式（完整版）
swift run nigate --lite          # 執行 Lite 版（不含指南和換膚功能）
swift test                       # 執行測試
./macos/Scripts/build.sh         # 產生 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 建置應用程式並產生 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只產生精簡版
./macos/Scripts/package-dmg.sh all    # 同時產生完整版和精簡版
./macos/Scripts/package-dmg.sh release lite   # 舊版語法：只產生精簡版
./macos/Scripts/package-dmg.sh release both   # 舊版語法：同時產生兩個版本
```

`build.sh` 和 `package-dmg.sh` 可直接指定 `lite` 或 `all`（同時建置兩個版本），預設建置 `release full`。原有的 `[release|debug] [full|lite|both]` 參數格式仍可使用。

完整版保留所有語言的指南手冊和「賽博義眼」換膚功能。精簡版封裝時不包含指南、內建桌布和換膚圖示，輸出檔案為 `dist/Nigate-Lite.app` 和 `dist/Nigate-Lite-<版本>.dmg`。

完整版 DMG 中的應用程式為 `Nigate.app`，精簡版則為 `Nigate-Lite.app`。兩個版本共用設定，精簡版不會套用或清除完整版儲存的外觀偏好設定。封裝指令稿預設使用臨時簽章，不會送交 Apple 公證。

## 在本機預覽網頁

安裝 Python 3.9 以上版本後，在專案根目錄執行：

```sh
./preview.sh
```

第一次執行時，指令稿會在 `.cache/preview-venv` 建立虛擬環境，並連上網路安裝 `Markdown` 和 `PyYAML`。之後只要執行相同的指令即可，不必手動啟用虛擬環境。

用瀏覽器開啟 `http://127.0.0.1:4173/`，即可在頁面頂端切換簡體中文、正體中文（台灣）、英文和日文。儲存 `README*.md`、`assets/css/theme.css` 或 `assets/js/theme.js` 後，頁面會自動重新整理。在「終端機」按下 `Ctrl+C` 即可停止預覽。

## ninja 命令列指令稿

`ninja/` 目錄下的 Bash 指令稿可以獨立執行，不需要開啟 Nigate。詳情請參閱 [Ninja 使用說明（簡體中文）](ninja/README_CN.md)。

| 指令稿 | 用途 |
| --- | --- |
| [`nigate.sh`](ninja/nigate.sh) | 持續偵測新接上的 NTFS 卷宗，透過 macFUSE 和 `ntfs-3g` 重新掛載為可讀寫模式。 |
| [`kamui.sh`](ninja/kamui.sh) | 透過 `anylinuxfs` 掛載或卸載 Linux 分割區，查看掛載狀態。 |
| [`kunai.sh`](ninja/kunai.sh) | 安裝 macFUSE、`ntfs-3g-mac` 等 NTFS 讀寫所需的相依項目。 |
| [`ninpo.sh`](ninja/ninpo.sh) | 移除 NTFS 相關的相依項目，可選擇保留 Homebrew。 |
| [`shuriken.sh`](ninja/shuriken.sh) | 查看 Gatekeeper 和系統完整性保護（SIP）的狀態，管理應用程式的執行權限。 |

`kamui-lang.sh` 和 `shuriken-lang.sh` 分別為對應的主指令稿提供簡體中文和英文提示。請將兩者與各自的主指令稿放在同一個目錄，不必單獨執行。

> [!WARNING]
> `nigate.sh` 和 `kunai.sh` 會嘗試停用整個系統的 Gatekeeper。執行前請先檢查指令稿內容。

## 意見回饋與支持

<div align="center" markdown="1">

| 透過 Telegram 聯絡作者 | 自由贊助 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者的 Telegram QR Code" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="贊助 Nigate 的 QR Code" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感謝所有<a href="ACKNOWLEDGMENTS.md">貢獻者</a>。</p>
