### Nigate 安裝說明

#### 一、安裝

1. 將 `Nigate.app` 拖到右側的「應用程式」檔案夾。
2. 首次打開 Nigate 時，若 macOS 顯示「已損壞」或「無法驗證開發者」，請依照下列方法處理。

#### 二、解除限制

##### 方法一（建議）

1. 按兩下此 DMG 中的 `提示損壞？點我.command`。
2. 安裝後，也可以將這個指令稿與 `Nigate.app` 放在同一個檔案夾中，再執行指令稿。
3. 完成後，請重新打開 Nigate。

##### 方法二（終端機）

打開「終端機」，執行以下指令：

```bash
xattr -cr /Applications/Nigate.app
```

若將 Nigate 安裝在其他位置，請改用實際的安裝路徑。以下以桌面為例：

```bash
xattr -cr ~/Desktop/Nigate.app
```

##### 方法三（僅限前兩種方法皆無效時使用，請謹慎操作）

在「終端機」執行以下指令：

```bash
sudo spctl --master-disable
```

接著打開「系統設定」→「隱私權與安全性」，選擇「任何來源」。

#### 三、取得協助

https://github.com/hoochanlon/Free-NTFS-for-Mac

---

###  Nigate · Installation Guide

#### 1. Install

1. Drag `Nigate.app` to the Applications folder on the right.
2. If macOS says the app is damaged or the developer cannot be verified, use one of the methods below.

#### 2. Unlock the app

##### Method 1 (recommended)

1. Double-click `提示損壞？點我.command` in this DMG.
2. After install, you can also run it next to `Nigate.app`.
3. Then open Nigate again.

##### Method 2 (Terminal)

Open Terminal and run:

```bash
xattr -cr /Applications/Nigate.app
```

If installed elsewhere, change the path. Example (Desktop):

```bash
xattr -cr ~/Desktop/Nigate.app
```

##### Method 3 (last resort; use with care)

In Terminal run:

```bash
sudo spctl --master-disable
```

Then go to **System Settings → Privacy & Security** and choose **Anywhere**.

#### 3. Help

https://github.com/hoochanlon/Free-NTFS-for-Mac
