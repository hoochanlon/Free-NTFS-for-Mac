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

### 手動安裝更新

在 Nigate 選單或「關於」中按一下「檢查更新」。若有新版本，可查看版本說明並下載對應的 Full 或 Lite 磁碟映像檔。收合面板後下載仍會繼續，按一下標題列上的進度即可返回。通過驗證的 DMG 會儲存在「下載項目」檔案夾，不會覆寫現有檔案。若沒有可供驗證的安裝檔，請查看[發佈頁面](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases)。

按一下「打開安裝檔」只會打開 DMG。請等磁碟作業完成，結束舊版並保留備份，再手動將新版拖到「應用程式」檔案夾。安裝檔驗證不等於 Apple 公證。若系統提示 App 已損毀或可能造成危害，請停止安裝並確認來源。請參閱 [Apple 安全打開 App 的說明](https://support.apple.com/zh-tw/102445)。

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

### 發佈 App 內更新

`macos/BuildConfig.plist` 中的 `UpdateMode` 預設為 `download`，設為 `browser` 則沿用舊版開啟發佈頁面的方式。發佈正式版時，請使用與 `CFBundleShortVersionString` 一致的數字版本號碼（例如標籤 `v6.2.4`），並以原檔名上傳 `Nigate-6.2.4.dmg` 和 `Nigate-Lite-6.2.4.dmg`。若 `UpdatePublicKey` 留空，Nigate 只會核對 GitHub 提供的 SHA-256 摘要與檔案大小，不會驗證發佈者身分。若缺少摘要，則不提供 App 內下載。

若要獨立驗證發佈者身分，請在**首次發佈支援更新的版本之前**，於可信任的發佈用 Mac 上執行 `swift macos/Scripts/sign-update.swift init`，將輸出的 Base64 **公鑰**填入 `UpdatePublicKey`。私鑰儲存在該 Mac 的登入鑰匙圈，重複執行會讀取同一把金鑰。請妥善保管私鑰，切勿提交至版本庫。執行 `macos/Scripts/package-dmg.sh all` 後，請將兩個 DMG 和各自的 `.dmg.sig` 一併上傳，不要更改檔名。已內建公鑰的用戶端會拒絕缺少簽章或簽章無效的更新。若遺失私鑰或更換公鑰，使用者須手動安裝內建新公鑰的版本。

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

## 追加內容（DLC）｜電馭叛客 2027

《電馭叛客 2027》是 Nigate 指南手冊的選用下載內容（DLC）。Full 完整版使用者可在手冊末尾視需要下載，安裝後可離線閱讀、單獨更新或移除。Lite 精簡版不提供此內容。

### 創作緣起

從「電馭叛客」到「外送叛客」，從夜之城的傳奇到穿梭大街小巷的「傳奇單王」。

特別篇以《電馭叛客 2077》和《電馭叛客：邊緣行者》為引，將夜之城的故事延伸到現實生活，描繪那些在演算法的催促下，得不斷提高效率才能維持生計的平凡人——現實中的「邊緣行者」。

### 致謝與版權聲明

感謝 CD PROJEKT RED、TRIGGER 及參與創作的音樂人與幕後團隊，感謝《摩登時代》《銀翼殺手》《銀翼殺手2049》的主創團隊，向詩人許立志致敬。也感謝那些用影像與文字記錄日常生活的創作者。

《電馭叛客 2027》為非官方同人創作，未經 CD PROJEKT RED 核准或背書。文中觀點僅代表作者個人。

Nigate 的原始碼採用 [MIT 授權條款](./LICENSE) 發布。特別篇所引用的遊戲、動畫、電影、音樂、歌詞、詩歌、攝影及其他第三方作品，其著作權及相關權利歸各自的權利人所有，不在本專案的 MIT 授權範圍內。

部分素材因多次轉載，原作者及最初出處尚待確認。如需補上署名、更正來源或移除相關內容，歡迎[來信聯絡](mailto:hoochanlon@outlook.com)。

相關說明：[CDPR 同人創作準則](https://www.cdprojektred.com/en/fan-content) · [使用者協議](https://www.cyberpunk.net/user-agreement/) · [特別篇致謝](./macos/Sources/Nigate/Resources/Help/cyberpunk2027/special.zh-TW.md#致謝)

<details markdown="1">
<summary><strong>DLC 建置與發佈</strong></summary>

特別篇正文及專用資源位於 `macos/Sources/Nigate/Resources/Help/cyberpunk2027/`。

在 [`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L11) 中設定：

| 設定項目 | 說明 |
| --- | --- |
| `Cyberpunk2027Mode` | `download`（預設，視需要下載）、`bundled`（內建）、`disabled`（停用） |
| `Cyberpunk2027Version` | 獨立版本號碼，格式為 `X.Y.Z` |

Lite 一律停用特別篇。單次封裝可透過 `CYBERPUNK_2027_MODE` 和 `CYBERPUNK_2027_VERSION` 覆寫設定。

- **建置**：封裝完整版時，預設會另外產生 `dist/Nigate-Cyberpunk2027-<版本>.zip`。
- **刪除**：可直接刪除原始碼中的 `cyberpunk2027/` 資料夾。建置腳本會自動略過特別篇，不影響 Nigate 主程式的編譯與封裝。
- **發佈**：僅發佈已取得散布授權的資源。將 ZIP 及對應的 `.zip.sig`（設定 `UpdatePublicKey` 時必備）上傳至標籤為 `cyberpunk2027` 的非草稿 GitHub Release，請勿標示為 App 最新版。
- **驗證**：Nigate 會選取版本號碼最高的 ZIP，核對 GitHub 提供的 SHA-256，並在已設定公鑰時驗證簽章。
- **安裝**：內容包儲存在 `~/Library/Application Support/Nigate/ContentPacks/cyberpunk2027/`，不會修改 App 套件。

</details>

## 意見回饋與支持

<div align="center" markdown="1">

| 透過 Telegram 聯絡作者 | 自由贊助 |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="作者的 Telegram QR Code" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="贊助 Nigate 的 QR Code" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感謝所有<a href="ACKNOWLEDGMENTS.md">貢獻者</a>。</p>
