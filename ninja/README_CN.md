# 🥷 Ninja

<img src="./fkcn/gogo.webp" height="450" width="1080">

[English](README.md) · **简体中文**

Ninja 是一组在 macOS 上挂载 NTFS 和 Linux 文件系统的 Bash 脚本。要自动识别接入的 NTFS 设备，请使用 `nigate.sh`；要通过 `anylinuxfs` 挂载 Linux 分区，请使用 `kamui.sh`。


## 运行前须知

<img align="right" src="./fkcn/O-Ren Ishii.jpg" width="350">

> [!WARNING]
> 部分操作需要管理员权限。`nigate.sh` 和 `kunai.sh` 都会尝试关闭 Gatekeeper，这会影响整个系统的安全设置。请先检查脚本内容，尤其是在使用一键下载并执行的命令时。

本地运行示例均以 `ninja/` 为当前目录。如果你在仓库根目录，请先执行 `cd ninja`。将两个 `-lang.sh` 语言文件分别与对应的主脚本放在同一目录下，无需单独运行。缺少语言文件时，部分提示会显示为消息键名。

脚本依次检查 `LANG`、`LC_ALL` 和 macOS 首选语言。中文环境默认显示简体中文，其他环境默认显示英文。也可以在命令前加 `LANG=zh` 或 `LANG=en` 手动指定提示语言。

## 文件系统读写

### NTFS

在本地运行 `bash nigate.sh`，或使用以下一键命令：

```bash
LANG=zh /bin/bash -c "$(curl -fsSL https://cdn.jsdelivr.net/gh/hoochanlon/Free-NTFS-for-Mac@refs/heads/main/ninja/nigate.sh)"
```

保持终端窗口打开，脚本会持续检测新接入的设备。按 **Ctrl+C** 停止监测。

### Linux 文件系统及其他卷

`kamui.sh` 通过 `anylinuxfs` 支持 ext2/3/4、Btrfs、XFS、ZFS、NTFS 和 exFAT，也支持 LUKS 加密卷、LVM 和 RAID。请将 `kamui-lang.sh` 放在同一目录下，然后在本地运行：

```bash
LANG=zh bash kamui.sh
```

## 依赖管理

### 安装依赖

在本地运行 `bash kunai.sh`，或使用以下命令：

```bash
LANG=zh /bin/bash -c "$(curl -fsSL https://cdn.jsdelivr.net/gh/hoochanlon/Free-NTFS-for-Mac@main/ninja/kunai.sh)"
```

### 卸载依赖

在本地运行 `bash ninpo.sh`，或使用以下命令：

```bash
LANG=zh /bin/bash -c "$(curl -fsSL https://cdn.jsdelivr.net/gh/hoochanlon/Free-NTFS-for-Mac@main/ninja/ninpo.sh)"
```

如果还在使用 Homebrew 管理其他软件，请保留 Homebrew。

## 系统权限设置

请将 `shuriken-lang.sh` 与 `shuriken.sh` 放在同一目录下，然后在本地运行以下命令打开安全设置菜单：

```bash
LANG=zh bash shuriken.sh
```

## 脚本一览

| 功能文件 | 作用 |
| --- | --- |
| [`nigate.sh`](nigate.sh) | 检查依赖，持续检测 NTFS 卷，并通过 macFUSE 和 `ntfs-3g` 将其重新挂载为可读写模式。 |
| [`kamui.sh`](kamui.sh) | 通过 `anylinuxfs` 列出设备、挂载或卸载卷，以及查看挂载状态。 |
| [`kunai.sh`](kunai.sh) | 检查 macOS 版本，安装 Xcode 命令行工具、Homebrew、macFUSE 和 `ntfs-3g-mac`，可选装 `fswatch`。 |
| [`ninpo.sh`](ninpo.sh) | 卸载 NTFS 相关依赖，可选择是否卸载 Homebrew，保留 Xcode 命令行工具。 |
| [`shuriken.sh`](shuriken.sh) | 提供交互式菜单，用于检查 Gatekeeper 和系统完整性保护（SIP）的状态、查看 SIP 说明，以及管理 Gatekeeper 和应用权限。 |

语言文件

* [`kamui-lang.sh`](kamui-lang.sh)  为 `kamui.sh` 检测语言并提供简体中文和英文提示。 
* [`shuriken-lang.sh`](shuriken-lang.sh) 为 `shuriken.sh` 检测语言并提供简体中文和英文提示。 


测试记录和讨论见[忍者工具集测试（议题 #39）](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/39)。
