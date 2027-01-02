# Nigate DLC 01 发布指南：赛博朋克 2027

**首次发布**：构建 ZIP → 创建 `cyberpunk2027` 预发布版 → 验证下载。  
**后续更新**：提高 DLC 版本号 → 重新构建 → 向[同一个 Release](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/tag/cyberpunk2027) 追加附件。不要为每个版本创建新 Tag。

本文适用于 Nigate Full 的「指南手册 → 特别篇：赛博朋克 2027」。Lite 不提供此入口。DLC 版本与主程序版本独立，无需为内容更新修改主程序的 [RELEASES.md](RELEASES.md)。

## 1. 发布前准备

| 项目 | 要求 |
| --- | --- |
| GitHub 仓库 | `hoochanlon/Free-NTFS-for-Mac` |
| 固定 Tag | `cyberpunk2027`，全小写，不加 `v` 或版本号 |
| Release 标题 | `Nigate DLC 01 — Cyberpunk 2027` |
| 发布状态 | 公开的 **Pre-release**，不是 Draft，不设为 Latest |
| ZIP 文件名 | `Nigate-Cyberpunk2027-X.Y.Z.zip`，例如 `Nigate-Cyberpunk2027-1.0.0.zip` |
| 客户端大小限制 | ZIP 不超过 128 MiB，解压后总计不超过 256 MiB |

发布前确认文字、图片、音乐、视频等素材均有公开分发授权。**Pre-release 也是公开发布**，不是私密测试。

### 构建内容包

在 [macos/BuildConfig.plist](macos/BuildConfig.plist) 中确认以下配置。`X.Y.Z` 必须是三段非负整数，不带前导零。

```xml
<key>Cyberpunk2027Mode</key>
<string>download</string>
<key>Cyberpunk2027Version</key>
<string>1.0.0</string>
```

在项目根目录执行：

```bash
bash macos/Scripts/build.sh
```

确认本次构建输出包含 `Built .../dist/Nigate-Cyberpunk2027-1.0.0.zip`。如果没有生成新包，检查特别篇源目录 `macos/Sources/Nigate/Resources/Help/cyberpunk2027/` 是否完整，不要误传 `dist/` 中的旧文件。

### 选择要上传的附件

- **`UpdatePublicKey` 为空**：只上传本次生成的 ZIP。在线安装时，客户端核对 GitHub 提供的文件大小和 SHA-256 摘要。
- **已配置发布公钥**：上传 ZIP 和同次构建生成的 `Nigate-Cyberpunk2027-1.0.0.zip.sig`。签名文件必须是 64 字节。保留原始文件名，不要重新压缩或修改 ZIP。
- 不上传主程序 APP、DMG、应用内的 `Cyberpunk2027Hashes.json` 或任何私钥。

> **在线更新与离线导入的区别**：未配置公钥时，已发布的客户端可以在线获取新版 DLC，但离线导入只接受与该客户端内置校验表匹配的内容。配置公钥后，离线导入新版时需将配套的 `.zip.sig` 与 ZIP 放在同一目录。

## 2. 首次发布：网页和命令行二选一

先查看 [DLC 发布页](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/tag/cyberpunk2027)。如果已发布，直接跳到第 3 节；如果已有草稿，继续编辑该草稿。

### 方法 A：GitHub 网页

1. 打开[新建 Release](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/new)。
2. 点击 **Choose a tag**，输入 `cyberpunk2027`。已有同名 Tag 就选它；否则选择 **Create new tag: cyberpunk2027 on publish**，Target 选仓库默认分支。
3. **Release title** 填写 `Nigate DLC 01 — Cyberpunk 2027`。正文可复制下方模板。
4. 将第 1 节列出的附件拖到 **Attach binaries** 区域，等所有附件上传完成。
5. 勾选 **Set as a pre-release**，不要勾选 **Set as the latest release**，以免影响主程序的最新版入口。
6. 点击 **Publish release**。只保存为 **Draft** 时，普通客户端无法获取内容包。

#### 可复制的 Release 正文

```markdown
## Cyberpunk 2027 · v1.0.0

> 听夜之城的电台，读普通人的故事。

Nigate Full 指南手册特别篇 · DLC 01 · macOS · 11 种语言

### 在线安装

打开 Nigate 完整版 → 指南手册 → 特别篇：赛博朋克 2027，
选择下载源，点击「下载特别篇」。安装完成后点击「开始阅读」。

### 离线安装

在 Assets 中下载 `Nigate-Cyberpunk2027-1.0.0.zip`，保留文件名，不要解压。
如有同名 `.zip.sig`，也请下载并与 ZIP 放在同一目录。
在支持本地安装的完整版中，点击「从本地安装」或将 ZIP 拖到 DLC 卡片上。
如果当前客户端无法离线验证此版本，请改用应用内下载。

### 注意事项

- 安装后可以离线阅读。此内容为可选项，不影响 NTFS 读写。
- Nigate Lite 不支持特别篇。
- 16+ · 含暴力场景和快速闪烁效果。
```

### 方法 B：GitHub CLI

确认已安装 `gh`，并使用对仓库有发布权限的账号登录。以下命令均在项目根目录执行。

```bash
gh auth status
```

以下示例适用于未配置公钥的首次发布。若启用了签名，在 ZIP 路径后再传入对应的 `.zip.sig` 路径。

```bash
gh release create cyberpunk2027 \
  "dist/Nigate-Cyberpunk2027-1.0.0.zip" \
  --repo hoochanlon/Free-NTFS-for-Mac \
  --title "Nigate DLC 01 — Cyberpunk 2027" \
  --notes "特别篇：赛博朋克 2027 · v1.0.0。请在 Nigate 完整版的指南手册中下载安装。16+，含暴力场景和快速闪烁效果。" \
  --prerelease \
  --latest=false
```

## 3. 后续更新：以 1.0.1 为例

1. 更新特别篇内容，将 `Cyberpunk2027Version` 改为 `1.0.1`，保持模式为 `download`。
2. 按第 1 节重新构建，确认生成 `dist/Nigate-Cyberpunk2027-1.0.1.zip`。
3. 打开[原 Release](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/tag/cyberpunk2027)，点击 **Edit**，追加新版附件，更新正文中的版本号、文件名和变更说明，保留 Pre-release 设置并保存。也可以用下面的命令追加附件。

```bash
gh release upload cyberpunk2027 \
  "dist/Nigate-Cyberpunk2027-1.0.1.zip" \
  --repo hoochanlon/Free-NTFS-for-Mac
```

若启用了签名，先上传新版 `.zip.sig`，再上传 ZIP，避免客户端发现新版 ZIP 时还找不到签名。命令行上传附件不会自动修改 Release 正文。

**保留旧版附件，不覆盖同名 ZIP。** 客户端按数值选择最高版本，例如 `1.10.0` 高于 `1.9.0`。发现已发布内容有误时，应提高版本号并发布修正版；已安装新版的客户端不接受降级。

> 如果该 Release 已被 GitHub 锁定为不可变（Immutable），就不能追加附件。不要直接改用新 Tag：当前客户端只查询 `cyberpunk2027`。需要先调整客户端的版本发现方式，再迁移发布流程。

## 4. 每次发布后验证

打开 [Release 页面](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/tag/cyberpunk2027) 和 [GitHub API](https://api.github.com/repos/hoochanlon/Free-NTFS-for-Mac/releases/tags/cyberpunk2027)，或运行以下只读命令：

```bash
gh api repos/hoochanlon/Free-NTFS-for-Mac/releases/tags/cyberpunk2027 \
  --jq '{tag_name, draft, prerelease, assets: [.assets[] | {name, state, size, digest}]}'
```

- [ ] `tag_name` 为 `cyberpunk2027`，`draft` 为 `false`，`prerelease` 为 `true`。
- [ ] 最新 ZIP 的 `state` 为 `uploaded`，`size` 在 1 至 134217728 字节之间，`digest` 为 `sha256:` 加 64 位十六进制摘要。
- [ ] 启用签名时，存在文件名完全匹配的 64 字节 `.zip.sig`。
- [ ] 首次安装：在 Nigate Full 的「指南手册 → 特别篇：赛博朋克 2027」中点击「下载特别篇」，安装后能开始阅读。
- [ ] 已安装旧版：在「管理特别篇 → 检查内容更新」中确认版本，点击「下载更新」，重启后可离线阅读。
- [ ] [主程序 Latest](https://github.com/hoochanlon/Free-NTFS-for-Mac/releases/latest) 仍指向 Nigate 稳定版。

## 5. 常见问题

| 现象 | 优先检查 |
| --- | --- |
| API 返回 404 或提示「暂未找到兼容的内容包」 | 检查 Tag 大小写、是否仍为草稿、仓库能否公开访问，以及附件是否使用规范文件名。仅创建 Git Tag 不等于发布 Release。 |
| 提示「内容包校验失败」 | 检查最高版本 ZIP 的大小、摘要、包内版本和签名。最新包校验失败时，客户端不会自动改装旧包。 |
| 切换 GH-Proxy 后仍无法获取版本 | 代理只传输附件，版本和摘要仍从 `api.github.com` 获取。先确认 API 可以访问。 |
| 看不到下载卡片 | 确认使用 Full 版且 `Cyberpunk2027Mode` 为 `download`。已经安装时，请从目录旁的「管理特别篇」进入。 |

相关实现：[版本与附件识别](macos/Sources/Nigate/Domain/GuidePackRelease.swift) · [打包脚本](macos/Scripts/package-guide.swift) · [安装与回滚](macos/Sources/Nigate/Infra/GuidePackStore.swift) · [离线校验](macos/Sources/Nigate/Infra/LocalGuidePack.swift)
