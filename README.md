<p align="center">
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/hwuchenglung.svg" width="80" height="44" />
    <img src="./assets/images/badges/hwuchenglung.svg" alt="作者胡成龙的签名" width="112" height="62" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/icons/nigate.svg" width="108" height="108" />
    <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" align="middle" />
  </picture>
  <picture>
    <source media="(max-width: 480px)" srcset="./assets/images/badges/madeintaiwan-2.svg" width="80" height="45" />
    <img src="./assets/images/badges/madeintaiwan-2.svg" alt="台湾制造" width="112" height="63" align="middle" />
  </picture>
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免费开源的 NTFS 读写工具，适用于 macOS 14 及以上版本。</p>

<p align="center">
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac"><img src="https://img.shields.io/github/stars/hoochanlon/Free-NTFS-for-Mac?logo=github&style=flat-square" alt="Stars"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT 许可证"></a>
  <a href="mailto:hoochanlon@outlook.com"><img src="https://img.shields.io/badge/Email-联系我-blue?style=flat-square&logo=gmail&logoColor=white" alt="联系作者"></a>
</p>

<div class="language-switcher" align="center" markdown="1">

[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文（台灣）](README.zh-TW.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN"><img src="./assets/images/downloads/download-macos.svg" alt="下载 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="下载 Nigate Lite 精简版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版和 Lite 精简版的 NTFS 读写功能相同。仅完整版提供内置指南手册和「赛博义眼」换肤功能。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新说明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">历史版本</a>
</p>

## 快速开始

1. 点击上方的 Full 或 Lite 按钮下载最新版 DMG。打开后，将 `Nigate.app`（完整版）或 `Nigate-Lite.app`（精简版）拖到「应用程序」。
2. 打开 Nigate，在「系统依赖」中点击「检查依赖」。默认读写方式需要 macFUSE 和 `ntfs-3g`。如有缺失，点击「一键安装依赖」，按系统提示批准扩展后重新检查。
3. 接入 NTFS 磁盘，在「NTFS 卷」中找到目标卷，点击「读写」，按提示进行管理员授权。挂载成功后即可在 Finder 中写入文件。

Nigate 也支持自动挂载、批量切换读写模式，并可在传输文件时防止 Mac 休眠。应用界面和[完整版内置指南](macos/Sources/Nigate/Resources/Help/help.zh-CN.md)支持简体中文、[正体中文（台湾）](macos/Sources/Nigate/Resources/Help/help.zh-TW.md)等 11 种语言，默认跟随系统，可在「设置 → 语言」中切换。

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>演示图使用旧版界面，按钮名称和位置以当前版本为准。</em>
</p>

## 挂载后端

日常读写 NTFS 磁盘，请在「设置 → 挂载后端」中使用默认的 **ntfs-3g（兼容）**，配合 macFUSE 即可。

**为什么 FSKit（原生）是灰色的？**

Nigate 是一个由个人维护的免费开源项目。目前项目预算不足以支付 Apple Developer Program 的年费，因此暂时无法提供带有 FSKit 模块授权签名的发布版。感谢你的理解。

将使用 FSKit 的应用分发给其他 Mac 用户时，开发者是否需要用 Developer ID 签名？xntfs 项目作者 kkHAIKE 在 [Issue #8](https://github.com/HuanchuanTech/xntfs/issues/8) 中[回复道](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)：「理论上是的，fskit 需要授权」。

这是当前发布版的限制，不是你的 Mac 设置有误。你不需要加入开发者计划，也不必反复开关文件系统扩展。使用 `ntfs-3g` 读写不受此限制。

如果你已加入 Apple Developer Program 并获得 FSKit 模块授权，可以自行修改和编译 Nigate，再用自己的开发者证书为应用和扩展签名。

如果你使用的是带有相应签名授权的构建，需在 macOS 15.4 或更高版本上启用 Nigate 文件系统扩展，待检测就绪后才能选择 FSKit。挂载失败时不会自动切换到 `ntfs-3g`。

## 常见问题与数据安全

### 找不到磁盘？

在「磁盘工具」中确认卷格式。Nigate 只列出 NTFS 卷，macOS 可直接读写 APFS 和 exFAT。

### 从 Windows 转接后仍是只读？

休眠或快速启动可能让 NTFS 卷无法写入。请先在 Windows 中完全关机，再将磁盘接回 Mac。

### macOS 阻止打开应用？ 

确认来源可信后，仅在「系统设置 → 隐私与安全性」中放行该应用，不要全局关闭 Gatekeeper。

> [!WARNING]
> 操作前请备份重要数据，传输完成后再推出磁盘。**格式化会永久清除整块磁盘上的所有分区和数据**，仅限非启动的外置物理磁盘。
>
> 手动修复也可能导致数据丢失。`ntfsfix` 只能处理部分问题，不能替代 Windows 的 `chkdsk`。修复成功后，卷会以只读方式重新挂载，如需写入请再次点击「读写」。

## 从源码运行与构建

在仓库根目录使用 Swift 6 工具链。打包需要 Xcode；FSKit 扩展的构建配置使用 `/opt/homebrew` 下的 `libntfs-3g.a` 和 `libintl.a`（gettext）。

```sh
swift run nigate                 # 运行主应用（完整版）
swift run nigate --lite          # 运行 Lite 版（不提供指南和换肤）
swift test                       # 运行测试
./macos/Scripts/build.sh         # 生成 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 构建应用并生成 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只生成精简版
./macos/Scripts/package-dmg.sh all    # 同时生成完整版和精简版
./macos/Scripts/package-dmg.sh release lite   # 兼容旧写法：只生成精简版
./macos/Scripts/package-dmg.sh release both   # 兼容旧写法：同时生成两个版本
```

`build.sh` 和 `package-dmg.sh` 支持直接指定 `lite` 或 `all`（同时构建两版），默认构建 `release full`。原有的 `[release|debug] [full|lite|both]` 参数形式仍可使用。

完整版保留所有语言的指南手册和「赛博义眼」换肤功能。精简版打包时不包含指南、内置壁纸和换肤图标，输出为 `dist/Nigate-Lite.app` 和 `dist/Nigate-Lite-<版本>.dmg`。

完整版 DMG 中的应用为 `Nigate.app`，精简版为 `Nigate-Lite.app`。两版共用设置，精简版不会应用或清除完整版保存的皮肤偏好。打包脚本默认使用临时签名，不提交公证。

## 本地预览网页

安装 Python 3.9 或更高版本后，在仓库根目录运行：

```sh
./preview.sh
```

首次运行时，脚本会在 `.cache/preview-venv` 创建虚拟环境并联网安装 `Markdown`。之后运行同一条命令即可，无需手动激活环境。

用浏览器打开 `http://127.0.0.1:4173/`，可在页面顶部切换简体中文、正体中文（台湾）、英文和日文。保存 `README*.md`、`assets/css/theme.css` 或 `assets/js/theme.js` 后，页面会自动刷新。在终端按 `Ctrl+C` 停止预览。

## ninja 命令行脚本

`ninja/` 下的 Bash 脚本可独立于 Nigate 应用运行。具体用法见 [Ninja 使用说明](ninja/README_CN.md)。

| 脚本 | 用途 |
| --- | --- |
| [`nigate.sh`](ninja/nigate.sh) | 持续检测新接入的 NTFS 卷，通过 macFUSE 和 `ntfs-3g` 重新挂载为可读写模式。 |
| [`kamui.sh`](ninja/kamui.sh) | 通过 `anylinuxfs` 挂载或卸载 Linux 分区，查看挂载状态。 |
| [`kunai.sh`](ninja/kunai.sh) | 安装 macFUSE、`ntfs-3g-mac` 等 NTFS 读写依赖。 |
| [`ninpo.sh`](ninja/ninpo.sh) | 卸载 NTFS 相关依赖，可选择保留 Homebrew。 |
| [`shuriken.sh`](ninja/shuriken.sh) | 查看 Gatekeeper 和系统完整性保护（SIP）的状态，管理应用运行权限。 |

`kamui-lang.sh` 和 `shuriken-lang.sh` 为各自的主脚本提供简体中文和英文提示，请与主脚本放在同一目录，无需单独运行。

> [!WARNING]
> `nigate.sh` 和 `kunai.sh` 会尝试在整个系统范围内关闭 Gatekeeper。运行前请先检查脚本内容。

## 反馈与支持

<div align="center" markdown="1">

| 通过 Telegram 联系作者 | 自愿赞助 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者的 Telegram 二维码" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="Nigate 赞助二维码" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感谢所有<a href="ACKNOWLEDGMENTS.md">贡献者</a>。</p>