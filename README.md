<p align="center">
  <img src="./web/assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免费开源的 NTFS 读写工具，适用于 macOS 14 及以上版本。</p>

<div class="language-switcher" align="center" markdown="1">

**国家／语言：** [<img src="./web/assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./web/assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN"><img src="./web/assets/images/downloads/download-macos.svg" alt="下载 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN&amp;edition=lite"><img src="./web/assets/images/downloads/download-macos-lite.svg" alt="下载 Nigate Lite 精简版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版和 Lite 精简版均支持 NTFS 读写和换肤。仅完整版提供内置指南手册。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新说明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">历史版本</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./web/assets/images/license/mit-license.svg" alt="MIT 许可证" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./web/assets/images/badges/hwuchenglung.svg" alt="作者胡成龙的签名（点击发送邮件）" width="88" align="middle" /></a>
  &emsp;
  <img src="./web/assets/images/badges/madewithlove-2.svg" alt="用爱制作" width="100" align="middle" />
</p>


## 快速开始

1. 下载 **Full** 或 **Lite**，打开 DMG，将应用拖到「应用程序」。
2. 打开 Nigate，在「系统依赖」中点「一键安装依赖」。
3. 接入 NTFS 磁盘，在「NTFS 卷」中点「读写」并按提示授权。

<p align="center">
  <img width="720" height="487" alt="demo" src="./web/assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>演示图使用旧版界面，按钮名称和位置以当前版本为准。</em>
</p>

### 手动安装更新

在 Nigate 菜单或「关于」中点「检查更新」。若有新版，可查看发布说明、下载对应的 Full 或 Lite 磁盘映像。收起面板后下载会继续，点击标题栏进度即可返回。验证通过的 DMG 保存在「下载」文件夹，不会覆盖已有文件。未提供可验证安装包时请查看[发布页](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases)。

点「打开安装包」只会打开 DMG。请等待磁盘操作完成，退出旧版并保留备份，再手动将新版拖到「应用程序」。安装包验证不等同于 Apple 公证；若系统提示损坏或有害，请停止安装并核实来源。参见 [Apple 安全打开 App 说明](https://support.apple.com/zh-cn/102445)。

## 软件特性

- **Finder 读写**：直接在 NTFS 磁盘上新建、修改和删除文件，无需重新格式化。
- **自动挂载与批量操作**：接入磁盘后可自动挂载，也能一次切换多个卷的读写模式。
- **菜单栏管理**：无需打开主窗口，即可查看磁盘读写状态或推出磁盘。
- **智能防休眠**：传输文件时让 Mac 保持唤醒，传输结束后自动允许休眠。
- **密码管理**：密码可只用一次、加密保留到退出，或存入 macOS 钥匙串。
- **界面定制**：支持 11 种语言，可用自己的图片或视频作为背景。

<details>
<summary><strong>Lite 换肤彩蛋：最终决战奥义·无式</strong></summary>

<p>Lite 默认隐藏换肤图标。在主窗口的「NTFS 卷」页看到「未检测到 NTFS 卷」时，选一组按键，快速搓出一招<strong>下前下前拳</strong>：</p>

<p><kbd>↓</kbd> <kbd>→</kbd> <kbd>↓</kbd> <kbd>→</kbd> <kbd>A</kbd> 或 <kbd>S</kbd> <kbd>D</kbd> <kbd>S</kbd> <kbd>D</kbd> <kbd>J</kbd>&emsp;招式参考：<a href="https://occhi-games.com/2020/01/03/1290/#%E8%8D%89%E8%96%99%E4%BA%AC">草薙京出招表（日文）</a></p>

<p>相邻两键的间隔不能超过 0.2 秒，超时就从头再来。出招成功后，标题栏和托盘面板会同时出现 T 恤图标。一次解锁，重启后也会保留。</p>

</details>

## NTFS 挂载与读写授权

Nigate 默认用 `ntfs-3g` 和 macFUSE 读写 NTFS，管理员密码由 macOS 验证。

- **仅用一次**：在密码弹窗中取消勾选「记住密码」。
- **本次运行记住密码**（默认）：仅在内存中加密保存，退出 Nigate（⌘Q）时清除。
- **永久记住密码**：存入 macOS 钥匙串（`--fresh` 下不可用）。

锁屏不会清除密码。可在「设置 → 操作与安全」中更改保存方式或点击「忘记当前密码」。

**为什么 FSKit 和「系统授权」都不可用？**

要在发布版中提供这两项实验性功能，开发者需要付费加入 Apple Developer Program。项目目前无力承担年费，因此两项功能暂不可用。

- **FSKit**：项目尚未取得 FSKit 模块授权。参见 [xntfs Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8)。
- **系统授权**：开发者需使用 Developer ID 证书为应用和授权辅助服务签名。此模式由 macOS 直接验证身份，Nigate 不接收密码。

## 从源码运行与构建

在仓库根目录使用 Swift 6 工具链。打包需要 Xcode；FSKit 扩展的构建配置使用 `/opt/homebrew` 下的 `libntfs-3g.a` 和 `libintl.a`（gettext）。

```sh
swift run nigate                 # 运行主应用（完整版）
swift run nigate --lite          # 运行 Lite 版（支持换肤，不含指南）
swift run nigate --fresh         # 全新配置启动完整版
swift run nigate --lite --fresh  # 全新配置启动 Lite 版
swift run nigate --preview-alerts  # 打开窗口预览
swift test                       # 运行测试
./macos/Scripts/build.sh         # 生成 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 构建应用并生成 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只生成精简版
./macos/Scripts/package-dmg.sh all    # 同时生成完整版和精简版
```

- **`--fresh`**：请先退出 Nigate（⌘Q）。此模式使用临时配置，不自动启用 NTFS 读写。手动操作仍会影响实际磁盘。
- **`--preview-alerts`**：用模拟数据预览主窗口和菜单栏的弹窗，或播放灵动岛提示动画。可切换语言、外观和背景，不会操作真实磁盘或保存设置更改。仅限 SwiftPM 调试构建，不能与 `--lite` 或 `--fresh` 同用。
- **构建与打包**：两个脚本默认构建完整版，也可传入 `lite` 或 `all`。产物位于 `dist/`。打包默认使用临时签名，不提交公证。

### 发布应用内更新

`macos/BuildConfig.plist` 的 `UpdateMode` 默认是 `download`；`browser` 保留旧版跳转发布页的行为。请用与 `CFBundleShortVersionString` 一致的数字版本发布正式版（如 `v6.2.4`），上传原名的 `Nigate-6.2.4.dmg`、`Nigate-Lite-6.2.4.dmg`。`UpdatePublicKey` 为空时只核对 GitHub 发布资产的 SHA-256 和大小，不验证发布者；缺少摘要时不提供应用内下载。

若要独立验证发布者，**在分发首个支持更新的版本前**，在受信任的发布机运行 `swift macos/Scripts/sign-update.swift init`，把输出的 Base64 **公钥**填入 `UpdatePublicKey`。私钥保存在该 Mac 的登录钥匙串，重复执行会读取同一把密钥。请妥善保管，勿提交私钥。运行 `macos/Scripts/package-dmg.sh all` 后，将两个 DMG 和各自的 `.dmg.sig` 一起上传，不要改名。已内置公钥的客户端拒绝缺签、错签的更新；遗失私钥或更换公钥后，需要用户手动安装带新公钥的版本。

## `nigate` 命令行工具

若终端找不到 `nigate`，请在 Nigate 的「设置 → 操作与安全 → 命令行工具」中点击「安装」。

| 命令 | 用途 |
| --- | --- |
| `nigate` | 打开主窗口 |
| `nigate -d` 或 `nigate --devices` | 打开「NTFS 卷」 |
| `nigate -s` 或 `nigate --settings` | 打开「设置」 |
| `nigate -i` 或 `nigate --install-deps` | 在当前终端安装 NTFS 读写依赖 |
| `nigate -u` 或 `nigate --uninstall-deps` | 卸载 `ntfs-3g`、macFUSE 和 `fswatch`，默认保留 Homebrew 和 Xcode 命令行工具 |
| `nigate -h` 或 `nigate --help` | 查看用法 |
| `nigate -v` 或 `nigate --version` | 查看版本号 |
| `nigate --uninstall-cli` | 仅移除当前版本的命令链接，保留应用、设置和依赖 |
| `nigate --uninstall` | 完全退出 Nigate 后运行，确认后将对应的应用移入废纸篓并移除命令链接 |

- `-i` 和 `-u` **不要加 `sudo`**。执行 `-u` 前请先推出所有 FUSE 卷。
- 用 `--uninstall` 卸载最后一份 Nigate 时，会清除设置、自定义背景、缓存和登录项。询问是否卸载依赖时，按回车保留。

## 追加内容（DLC）｜赛博朋克 2027

《赛博朋克 2027》是 Nigate 指南手册的可选下载内容（DLC）。Full 完整版用户可在手册末尾按需下载，安装后可离线阅读、独立更新或移除。Lite 精简版不提供此内容。

### 创作缘起

从“赛博朋克”到“外卖朋克”，从夜之城的传奇到街头巷尾的“传奇单王”。

特别篇以《赛博朋克 2077》和《赛博朋克：边缘行者》为引，将夜之城的故事延伸至现实生活，描绘那些在算法、效率与生存压力之间奔波的普通人——现实中的“边缘行者”。

### 致谢与版权声明

感谢 CD PROJEKT RED、TRIGGER 及参与创作的音乐人和幕后工作者，感谢《摩登时代》《银翼杀手》《银翼杀手2049》的主创团队，向诗人许立志致敬。也感谢那些用影像与文字记录日常生活的创作者。

《赛博朋克 2027》为非官方同人创作，未经 CD PROJEKT RED 批准或背书。文中观点仅代表作者个人。

Nigate 的源代码采用 [MIT 许可证](./LICENSE) 发布。特别篇所引用的游戏、动画、电影、音乐、歌词、诗歌、摄影及其他第三方作品，其著作权及相关权利归各自权利人所有，不属于本项目 MIT 许可证的授权范围。

部分素材因多次转载，原作者及最初出处尚待确认。如需补充署名、更正来源或移除相关内容，欢迎[来信联系](mailto:hoochanlon@outlook.com)。

相关说明：[CDPR 同人创作准则](https://www.cdprojektred.com/en/fan-content) · [用户协议](https://www.cyberpunk.net/user-agreement/) · [特别篇致谢](./macos/Sources/Nigate/Resources/Help/cyberpunk2027/special.zh-CN.md#致谢)

<details markdown="1">
<summary><strong>DLC 构建与发布</strong></summary>

特别篇正文及专用资源位于 `macos/Sources/Nigate/Resources/Help/cyberpunk2027/`。

通过 [`macos/BuildConfig.plist`](./macos/BuildConfig.plist#L5-L11) 配置：

| 配置项 | 说明 |
| --- | --- |
| `Cyberpunk2027Mode` | `download`（默认，按需下载）、`bundled`（内置）、`disabled`（禁用） |
| `Cyberpunk2027Version` | 独立版本号，格式为 `X.Y.Z` |

Lite 始终禁用特别篇。单次打包可通过 `CYBERPUNK_2027_MODE` 和 `CYBERPUNK_2027_VERSION` 覆盖配置。

- **构建**：完整版默认另生成 `dist/Nigate-Cyberpunk2027-<版本>.zip`。
- **删除**：可直接删除源码中的 `cyberpunk2027/` 文件夹。构建脚本会自动跳过特别篇，不影响 Nigate 主程序的编译与打包。
- **发布**：仅发布有分发授权的资源。将 ZIP 及对应的 `.zip.sig`（配置 `UpdatePublicKey` 时必需）上传至标签为 `cyberpunk2027` 的非草稿 GitHub Release，不要标记为应用最新版本。
- **验证**：客户端选择版本号最高的 ZIP，核对 GitHub 提供的 SHA-256，并在配置公钥时验证签名。
- **安装**：内容包保存在 `~/Library/Application Support/Nigate/ContentPacks/cyberpunk2027/`，不会修改应用包。

</details>

## 反馈与支持

<div align="center" markdown="1">

| 通过 Telegram 联系作者 | 自愿赞助 |
| :---: | :---: |
| <img src="web/assets/images/support/telegram.png" alt="作者的 Telegram 二维码" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="web/assets/images/support/Sponsor%20Code.png" alt="Nigate 赞助二维码" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感谢所有<a href="ACKNOWLEDGMENTS.md">贡献者</a>。</p>
