<p align="center">
  <img src="./web/assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免費開源的 NTFS 讀寫工具，適用於 macOS 14 以上版本。</p>

<div class="language-switcher" align="center" markdown="1">

**國家／語言：** [<img src="./web/assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW"><img src="./web/assets/images/downloads/download-macos.svg" alt="下載 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-TW&amp;edition=lite"><img src="./web/assets/images/downloads/download-macos-lite.svg" alt="下載 Nigate Lite 精簡版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版與 Lite 精簡版都支援 NTFS 讀寫和換膚。只有完整版提供內建指南手冊。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新說明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">歷代版本</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./web/assets/images/license/mit-license.svg" alt="MIT 授權條款" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./web/assets/images/badges/hwuchenglung.svg" alt="作者胡成龍的簽名（點此寄信給作者）" width="88" align="middle" /></a>
  &emsp;
  <img src="./web/assets/images/badges/madewithlove-2.svg" alt="用愛製作" width="100" align="middle" />
</p>

## 快速入門

1. 下載 **Full** 或 **Lite**，打開 DMG，將 App 拖到「應用程式」檔案夾。
2. 開啟 Nigate，在「系統相依項目」中按一下「一鍵安裝相依項目」。
3. 接上 NTFS 磁碟，在「NTFS 卷宗」中按一下「讀寫」，依提示授權。

<p align="center">
  <img width="720" height="487" alt="demo" src="./web/assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>示範動畫使用舊版介面，按鈕名稱與位置請以目前版本為準。</em>
</p>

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

## NTFS 掛載與讀寫授權

Nigate 預設使用 `ntfs-3g` 和 macFUSE 讀寫 NTFS，管理員密碼由 macOS 驗證。

- **僅限本次操作**：在密碼對話框中取消勾選「記住密碼」。
- **記住密碼直到結束 Nigate**（預設）：僅加密儲存在記憶體中，結束 Nigate（⌘Q）時清除。
- **永久記住密碼**：存入 macOS 鑰匙圈（`--fresh` 模式下無法使用）。

鎖定螢幕不會清除密碼。可在「設定」→「操作與安全」中變更儲存方式或按一下「忘記目前的密碼」。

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
swift run nigate --preview-alerts  # 開啟視窗預覽
swift test                       # 執行測試
./macos/Scripts/build.sh         # 產生 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 建置應用程式並產生 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只產生精簡版
./macos/Scripts/package-dmg.sh all    # 同時產生完整版和精簡版
```

- **`--fresh`**：請先結束 Nigate（⌘Q）。此模式使用暫存設定，不會自動啟用 NTFS 讀寫。手動操作仍會影響實際磁碟。
- **`--preview-alerts`**：用模擬資料預覽主視窗和選單列的對話框，或播放動態島提示動畫。可切換語言、外觀和背景，不會操作實體磁碟或儲存變更。僅適用於 SwiftPM 的 Debug 版本，不能與 `--lite` 或 `--fresh` 併用。
- **建置與封裝**：兩個指令稿預設建置完整版，也可指定 `lite` 或 `all`。輸出檔案位於 `dist/`。封裝預設使用臨時簽章，不送交公證。

## `nigate` 命令列工具

若「終端機」找不到 `nigate`，請在 Nigate 的「設定」→「操作與安全」→「命令列工具」中按一下「安裝」。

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

- `-i` 和 `-u` **請勿加上 `sudo`**。執行 `-u` 前請先退出所有 FUSE 卷宗。
- 用 `--uninstall` 移除最後一份 Nigate 時，會清除設定、自訂背景、快取和登入項目。詢問是否移除相依項目時，按 Return 即可保留。

## 特別篇致謝與版權聲明

感謝 CD PROJEKT RED（CDPR）、TRIGGER 及參與《電馭叛客 2077》與《電馭叛客：邊緣行者》的音樂人與幕後團隊，也感謝在網路上用影像與文字記錄日常的創作者。

指南手冊特別篇《電馭叛客 2027》是非官方二次創作，借用兩部作品的部分畫面、音樂與世界觀設定，將夜之城的故事延伸到現實生活。從「電馭叛客」到「外送叛客」，從夜之城的傳奇到穿梭大街小巷的「傳奇單王」，特別篇想描繪的，是那些在演算法的催促下，得不斷提高效率才能維持生計的平凡人——現實中的「邊緣行者」。

特別篇也引用了以下三部電影的劇照、截圖與影片片段，在此向各片的主創團隊致謝：

- 《摩登時代》（1936，查理·卓別林執導）：夏爾洛被捲入機器齒輪的劇照。
- 《銀翼殺手》（1982，雷利·史考特執導）：羅伊·巴蒂在生命盡頭的「雨中淚水」獨白片段。
- 《銀翼殺手2049》（2017，丹尼·維勒納夫執導）：K 在全息廣告中認出 Joi 的畫面，以及片中的雨景截圖。

特別篇也引用了詩人許立志的《我嚥下一枚鐵做的月亮》，謹向他致敬。

文中觀點僅代表作者個人，不代表原作團隊或相關權利人。

部分圖片與動圖取自網路，已盡可能標註來源，仍有部分出處未明。第三方作品的著作權與商標權歸各自權利人所有，不在本專案的 [MIT 授權](./LICENSE) 範圍內。歡迎原作者、權利人或知悉出處者[來信](mailto:hoochanlon@outlook.com)，我會儘速查證，補上署名、更正來源或移除相關內容。

《電馭叛客 2027》各語言版本的正文及專用圖片、影片、音樂、歌詞等資源都在以下目錄：

`macos/Sources/Nigate/Resources/Help/cyberpunk2027/`

**刪除這個目錄，即可從重新封裝的 App 中徹底移除特別篇**，不必修改其他原始檔或建置設定，也不影響 App 的編譯、封裝及指南前七章的正常使用。

若想保留原始檔，只在發行時排除特別篇，可將 [`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L7) 中的 `IncludeCyberpunk2027` 從預設的 `<true/>` 改為 `<false/>`，再重新封裝完整版。

## 意見回饋與支持

<div align="center" markdown="1">

| 透過 Telegram 聯絡作者 | 自由贊助 |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="作者的 Telegram QR Code" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="贊助 Nigate 的 QR Code" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感謝所有<a href="ACKNOWLEDGMENTS.md">貢獻者</a>。</p>
