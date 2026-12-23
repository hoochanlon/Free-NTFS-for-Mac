<p align="center">
  <img src="./assets/images/icons/nigate.svg" alt="Nigate" width="150" height="150" />
</p>

<h1 align="center">Nigate (Free-NTFS-for-Mac)</h1>

<p align="center">免费开源的 NTFS 读写工具，适用于 macOS 14 及以上版本。</p>

<div class="language-switcher" align="center" markdown="1">

**国家／语言：** [<img src="./assets/images/flags/tw.svg" alt="" width="18" height="18" align="texttop" />&nbsp;正體中文](README.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/cn.svg" alt="" width="18" height="18" align="texttop" />&nbsp;简体中文](README.zh-CN.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/us.svg" alt="" width="18" height="18" align="texttop" />&nbsp;English](README.en.md) &nbsp;·&nbsp;
[<img src="./assets/images/flags/jp.svg" alt="" width="18" height="18" align="texttop" />&nbsp;日本語](README.ja.md)

</div>

<p align="center">
  <span class="download-buttons">
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN"><img src="./assets/images/downloads/download-macos.svg" alt="下载 Nigate Full 完整版（macOS DMG）" width="164" height="56" /></a>
    <a href="https://hoochanlon.github.io/Free-NTFS-for-Mac/download.html?lang=zh-CN&amp;edition=lite"><img src="./assets/images/downloads/download-macos-lite.svg" alt="下载 Nigate Lite 精简版（macOS DMG）" width="164" height="56" /></a>
  </span><br />
  <span class="download-note">Full 完整版和 Lite 精简版均支持 NTFS 读写和换肤。仅完整版提供内置指南手册。</span><br />
  <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest">更新说明</a> &nbsp;·&nbsp; <a href="https://github.com/hoochanlon/Free-NTFS-for-Mac/releases">历史版本</a>
</p>

<p class="author-badges" align="center">
  <a href="./LICENSE"><img src="./assets/images/license/mit-license.svg" alt="MIT 许可证" width="56" height="56" align="middle" /></a>
  &emsp;
  <a href="mailto:hoochanlon@outlook.com"><img src="./assets/images/badges/hwuchenglung.svg" alt="作者胡成龙的签名（点击发送邮件）" width="88" align="middle" /></a>
  &emsp;
  <img src="./assets/images/badges/madewithlove-2.svg" alt="用爱制作" width="100" align="middle" />
</p>

<p class="special-thanks" align="center"><strong>特别感谢</strong>国立台中教育大学那位在课程网页上留下台语歌曲《海海人生》的朋友。</p>

## 快速开始

1. 下载 **Full** 或 **Lite**，打开 DMG，将应用拖到「应用程序」。
2. 打开 Nigate，在「系统依赖」中点「一键安装依赖」。
3. 接入 NTFS 磁盘，在「NTFS 卷」中点「读写」并按提示授权。

安装依赖或批准 macFUSE 扩展时遇到问题？查看使用指南（[简体中文](macos/Sources/Nigate/Resources/Help/help.zh-CN.md) · [正体中文](macos/Sources/Nigate/Resources/Help/help.zh-TW.md)）。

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

<p align="center">
  <img width="720" height="487" alt="demo" src="./assets/images/demo.gif" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async" /><br />
  <em>演示图使用旧版界面，按钮名称和位置以当前版本为准。</em>
</p>

## NTFS 挂载与读写授权

Nigate 默认使用 `ntfs-3g` 和 macFUSE 读写 NTFS 磁盘，采用**密码授权**。Nigate 将管理员密码交给 macOS 验证。在「设置」→「操作与安全」中，可选择以下两种密码保存方式：

- **本次运行记住密码**（默认）：密码仅加密保存在内存中，完全退出 Nigate 时清除。只关闭窗口不算退出。
- **永久记住密码**：只有明确选择此项，Nigate 才会将密码保存到 macOS 钥匙串。系统可能会请求授权。

也可在密码弹窗中勾选「记住密码」并选择保存方式。取消勾选后，密码仅用于当前操作，不缓存，也不写入钥匙串。

两种方式下，锁屏都不会清除密码。可随时点「忘记当前密码」手动清除。`--fresh` 下不提供「永久记住密码」。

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
swift test                       # 运行测试
./macos/Scripts/build.sh         # 生成 dist/Nigate.app
./macos/Scripts/package-dmg.sh   # 构建应用并生成 dist/Nigate-<版本>.dmg
./macos/Scripts/package-dmg.sh lite   # 只生成精简版
./macos/Scripts/package-dmg.sh all    # 同时生成完整版和精简版
```

使用 `--fresh` 前请先按 ⌘Q 完全退出 Nigate。每次启动都使用独立的临时设置和自定义背景库，正常退出时清理，不影响原配置。此模式不修改系统登录项，也不自动将 NTFS 卷转为读写；手动磁盘操作仍对真实设备生效。

`build.sh` 和 `package-dmg.sh` 默认构建完整版。使用 `lite` 只构建精简版，使用 `all` 同时构建两个版本。

完整版保留所有语言的指南手册和「赛博义眼」换肤图标。精简版不含指南，换肤时 T 恤图标常亮，不闪烁。精简版输出为 `dist/Nigate-Lite.app` 和 `dist/Nigate-Lite-<版本>.dmg`。

完整版 DMG 中的应用为 `Nigate.app`，精简版为 `Nigate-Lite.app`。两版共用设置。选择第二张内置壁纸时，完整版播放「iPhone 11 Green」，精简版则显示「Anthem of the Heart」静态图片。打包脚本默认使用临时签名，不提交公证。

## `nigate` 命令行工具

**从源码运行**：在项目根目录执行 `swift run nigate --help` 查看用法，或执行 `swift run nigate -s` 打开设置。无需安装全局命令。源码版不支持 `--uninstall-cli` 和 `--uninstall`，但 `-i` 和 `-u` 操作的是系统共享的读写依赖。

将 Nigate 拖入「应用程序」文件夹后首次打开时，应用会尝试在 `/usr/local/bin/nigate` 创建软链接。如果终端提示找不到 `nigate`，请在 Nigate 的「设置 → 操作与安全 → 命令行工具」中点击「安装」。

在终端运行 `nigate -d` 可打开「NTFS 卷」页面。要将卷切换为读写模式，请在页面中点击「读写」；命令行工具不直接挂载卷。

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

安装或卸载依赖时**不要加 `sudo`**。卸载依赖前，请先推出所有 FUSE 卷。

使用 `nigate --uninstall` 卸载最后一份 Nigate 时，还会清除当前用户的设置、自定义背景、缓存和登录项。终端会另行询问是否卸载读写依赖，直接回车即可保留。

## 反馈与支持

<div align="center" markdown="1">

| 通过 Telegram 联系作者 | 自愿赞助 |
| :---: | :---: |
| <img src="assets/images/support/telegram.png" alt="作者的 Telegram 二维码" width="200" height="199" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> | <img src="assets/images/support/Sponsor%20Code.png" alt="Nigate 赞助二维码" width="200" height="200" loading="{% if site.lazy_loading_enabled != false %}lazy{% else %}eager{% endif %}" decoding="async"> |

</div>

<p align="center">感谢所有<a href="ACKNOWLEDGMENTS.md">贡献者</a>。</p>
