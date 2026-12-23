<p align="center">
  <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免費開源的 NTFS 讀寫工具，適用於 macOS 14 以上版本。</p>

<div class="language-switcher" align="center" markdown="1">

**國家／語言：** [<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.zh-CN.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW"><img src="./assets/images/downloads/download-macos.svg" alt="下載 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="下載 Nigate Lite 精簡版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版與 Lite 精簡版都支援 NTFS 讀寫和換膚。只有完整版提供內建指南手冊。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新說明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">歷代版本</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./assets/images/license/mit-license.svg" alt="MIT 授權條款" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./assets/images/badges/hwuchenglung.svg" alt="作者胡成龍的簽名（點此寄信給作者）" width="88" align="middle" /></a>
  &emsp;
  <img src="./assets/images/badges/madewithlove-2.svg" alt="用愛製作" width="100" align="middle" />
</p>

<p class="special-thanks" align="center"><strong>特別感謝</strong>國立臺中教育大學那位在課程網頁上留下台語歌曲《海海人生》的朋友。</p>

## 快速入門

1. 下載 **Full** 或 **Lite**，打開 DMG，將 App 拖到「應用程式」檔案夾。
2. 開啟 Nigate，在「系統相依項目」中按一下「一鍵安裝相依項目」。
3. 接上 NTFS 磁碟，在「NTFS 卷宗」中按一下「讀寫」，依提示授權。

安裝相依項目或核准 macFUSE 延伸功能時遇到問題？請參閱[使用指南](macos/Sources/Nigate/Resources/Help/help.zh-TW.md)。

## 軟體特色

- **Finder 讀寫**：直接在 NTFS 磁碟上新增、修改及刪除檔案，無須重新格式化。
- **自動掛載與批次操作**：接上磁碟後可自動掛載，也能一次切換多個卷宗的讀寫模式。
- **選單列管理**：不必開啟主視窗，就能查看磁碟讀寫狀態或退出磁碟。
- **智慧防止睡眠**：傳輸檔案時讓 Mac 保持喚醒，傳輸結束後便可正常進入睡眠。
- **密碼管理**：密碼可只用一次、加密保留至結束 Nigate，或儲存到 macOS 鑰匙圈。
- **自訂介面**：支援 11 種語言，可用自己的圖片或影片當背景。

<details>
<summary><strong>Lite 換膚彩蛋：最終決戰奧義·無式</strong></summary>

<p>Lite 預設會隱藏換膚圖示。在主視窗的「NTFS 卷宗」頁面看到「未偵測到 NTFS 卷宗」時，選一組按鍵，快速使出一招<strong>下前下前拳</strong>：</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> 或 <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;招式參考：<a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">草薙京出招表（日文）</a></p>

<p>相鄰兩次按鍵的間隔不能超過 0.2 秒，超時就從頭再來。出招成功後，標題列和選單列的彈出面板會同時出現 T 恤圖示。只需解鎖一次，重新啟動後仍會保留。</p>

</details>

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>示範動畫使用舊版介面，按鈕名稱與位置請以目前版本為準。</em>
</p>

## NTFS 掛載與讀寫授權

Nigate 預設使用 `ntfs-3g` 和 macFUSE 讀寫 NTFS 磁碟，並採用**密碼授權**。Nigate 會將管理員密碼交由 macOS 驗證。在「設定」→「操作與安全」中，你可以選擇以下兩種密碼儲存方式：

- **記住密碼直到結束 Nigate**（預設）：密碼只會加密儲存在記憶體中，完全結束 Nigate 時清除。只關閉視窗並不會結束 Nigate。
- **永久記住密碼**：只有明確選取此項，Nigate 才會將密碼儲存到 macOS 鑰匙圈。系統可能會要求授權。

你也可以在密碼對話框中勾選「記住密碼」並選擇儲存方式。取消勾選後，密碼只用於這次操作，不會暫存，也不會寫入鑰匙圈。

無論選擇哪一種方式，鎖定螢幕都不會清除密碼。你可以隨時按一下「忘記目前的密碼」手動清除。使用 `--fresh` 時無法選擇「永久記住密碼」。

**為什麼 FSKit 和「系統授權」都無法使用？**

若要在發行版中提供這兩項實驗性功能，開發者必須付費加入 Apple Developer Program。目前專案無力負擔年費，因此暫時無法提供這兩項功能。

- **FSKit**：專案尚未取得 FSKit 模組授權。參見 [xntfs Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8)。
- **系統授權**：開發者必須使用 Developer ID 憑證簽署應用程式和授權輔助服務。此模式由 macOS 直接驗證身分，Nigate 不會收到密碼。

## 從原始碼執行與建置

請在專案根目錄使用 Swift 6 工具鏈。封裝需要 Xcode；FSKit 延伸功能的建置設定會用到 `/opt/homebrew` 下的 `libntfs-3g.a` 和 `libintl.a`（gettext）。

```sh
swift run nigate                 # 執行主程式（完整版）
swift run nigate --lite          # 執行 Lite 版（支援換膚，不含指南）
swift run nigate --fresh         # 以全新設定啟動完整版
swift run nigate --lite --fresh  # 以全新設定啟動 Lite 版
swift test                       # 執行測試
./macos/Scripts/build.sh         # 產生 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 建置應用程式並產生 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只產生精簡版
./macos/Scripts/package-dmg.sh all    # 同時產生完整版和精簡版
```

使用 `--fresh` 前請先按 ⌘Q 完全結束 Nigate。每次啟動都使用獨立的暫存設定和自訂背景庫，正常結束時清除，不影響原本的設定。此模式不修改系統登入項目，也不自動將 NTFS 卷宗改為可讀寫；手動操作仍會影響實際磁碟。

`build.sh` 和 `package-dmg.sh` 預設建置完整版。使用 `lite` 只建置精簡版，使用 `all` 同時建置兩個版本。

完整版保留所有語言的指南手冊和「賽博義眼」換膚圖示。精簡版不含指南，換膚時 T 恤圖示會持續亮起，不會閃爍。精簡版的輸出檔案為 `dist/Nigate-Lite.app` 和 `dist/Nigate-Lite-<版本>.dmg`。

完整版 DMG 中的應用程式為 `Nigate.app`，精簡版則為 `Nigate-Lite.app`。兩個版本共用設定。選取第二張內建桌布時，完整版會播放「iPhone 11 Green」，精簡版則顯示「Anthem of the Heart」靜態圖片。封裝指令稿預設使用臨時簽章，不會送交 Apple 公證。

## `nigate` 命令列工具

**從原始碼執行**：在專案根目錄執行 `swift run nigate --help` 查看用法，或執行 `swift run nigate -s` 開啟設定。無須安裝全域指令。原始碼版不支援 `--uninstall-cli` 和 `--uninstall`，但 `-i` 和 `-u` 會變更系統共用的讀寫相依項目。

將 Nigate 拖入「應用程式」檔案夾後第一次開啟時，App 會嘗試在 `/usr/local/bin/nigate` 建立符號連結。如果「終端機」提示找不到 `nigate`，請在 Nigate 的「設定」→「操作與安全」→「命令列工具」中按一下「安裝」。

在「終端機」執行 `nigate -d` 即可開啟「NTFS 卷宗」。若要將卷宗切換為讀寫模式，請在該卷宗旁按一下「讀寫」。命令列工具不會直接掛載卷宗。

| 指令 | 用途 |
| --- | --- |
| `nigate` | 開啟主視窗 |
| `nigate -d` 或 `nigate --devices` | 開啟「NTFS 卷宗」 |
| `nigate -s` 或 `nigate --settings` | 開啟「設定」 |
| `nigate -i` 或 `nigate --install-deps` | 在目前的終端機視窗中安裝 NTFS 讀寫所需的相依項目 |
| `nigate -u` 或 `nigate --uninstall-deps` | 移除 `ntfs-3g`、macFUSE 和 `fswatch`，預設保留 Homebrew 和 Xcode 命令列工具 |
| `nigate -h` 或 `nigate --help` | 查看使用說明 |
| `nigate -v` 或 `nigate --version` | 查看版本號碼 |
| `nigate --uninstall-cli` | 僅移除指向目前版本的指令連結，保留 App、設定和相依項目 |
| `nigate --uninstall` | 請先完全結束 Nigate 再執行。確認後，工具會將對應的 App 移到垃圾桶並移除指令連結 |

安裝或移除相依項目時，**請勿加上 `sudo`**。移除前，請先退出所有 FUSE 卷宗。

使用 `nigate --uninstall` 移除最後一份 Nigate 時，工具也會清除目前使用者的 Nigate 設定、自訂背景、快取和登入項目。「終端機」會另外詢問是否移除讀寫所需的相依項目，直接按 Return 即可保留。

## 意見回饋與支持

<div align="center" markdown="1">

| 透過 Telegram 聯絡作者 | 自由贊助 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者的 Telegram QR Code" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="贊助 Nigate 的 QR Code" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感謝所有<a href="ACKNOWLEDGMENTS.md">貢獻者</a>。</p>
