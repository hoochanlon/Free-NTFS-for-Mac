# Nigate Guide

## Chapter 1. Getting started

Start with what Nigate does and the risks involved, then check that dependencies are ready.

### About and safety

Nigate is a native macOS app built with Swift and SwiftUI. It uses macOS disk services to identify NTFS volumes. For everyday read-write access, use the default `ntfs-3g` backend with macFUSE.

| Mount Backend | System | Requirements |
| --- | --- | --- |
| ntfs-3g (Compatibility), default | macOS 14+ | macFUSE and `ntfs-3g`; `fswatch` is optional. |
| FSKit (Experimental) | macOS 15.4+ | The current release lacks the signing entitlement required for the FSKit module, so this option is grayed out and can’t be selected. |

FSKit changes only how volumes are mounted. Repair and formatting may still require external tools.

> [!IMPORTANT]
> Mounting, repairing, and formatting can affect disk data. Back up important files first; do not disconnect a drive or force-quit the app during transfers. `ntfsfix` handles only a limited set of NTFS issues and is not a replacement for Windows `chkdsk`.

Nigate does not disable Gatekeeper or change global security settings. Verify the source before installing macFUSE or a system extension.

With **Password Authorization (Default)**, Nigate receives your administrator password and passes it to macOS for verification. With **System Authorization**, macOS verifies your identity directly. Nigate never receives your password in this mode. Builds from source and ad hoc–signed builds don’t support system authorization.

### First use and dependencies

1. In **System Dependencies**, select **Check Dependencies**. For the default backend, choose **Install Missing Dependencies** and follow the Terminal and macOS prompts to install missing components, including Xcode Command Line Tools and Homebrew if needed.
2. After installing macFUSE or approving its extension, select **Check Dependencies** again. Confirm that macFUSE and `ntfs-3g` are ready. You don’t need to enable FSKit.
3. Connect the drive, select **Refresh** in **NTFS Devices**, and check the volume name and identifier. To write to a read-only volume, select **Read-Write** and authorize the operation when prompted.

## Chapter 2. Preparing your Mac

> [!IMPORTANT]
> The screenshots and animation in this chapter show older versions. They are not installation instructions. Do not copy the commands or security settings shown.

### Check for Updates

You can check for a new version of Nigate in any of these ways:

- **Menu bar:** Choose **Nigate → Check for Updates** at the top of the screen.
- **About:** Click {sf:info.circle} in the upper-right corner of the main window, then click **Check for Updates**.
- **Title bar:** Press and hold the **Nigate icon** in the upper-left corner of the main window for about 3.5 seconds. When the icon starts changing color, keep holding until the check starts. Holding down the app name won’t work.

Nigate lets you know if you’re up to date. If an update is available, review the release notes in the update panel, then follow these steps:

1. Choose GitHub for a direct download or GH-Proxy to use a third-party proxy, then click **Download Update**. Switching sources restarts the download. You can dismiss the panel without interrupting the download. Click the progress indicator in the title bar to reopen it.
2. Nigate verifies the DMG for your edition and saves it in Downloads. Clicking **Open Disk Image** opens the DMG without quitting or replacing Nigate.
3. Wait for all file transfers and disk operations to finish, then press `⌘Q` to quit Nigate. Back up the old version and drag the new one from the disk image into Applications.

Matching the SHA-256 checksum from GitHub doesn’t establish the publisher’s identity. Verifying a release signature isn’t the same as Apple notarization. See [Apple’s guide to opening apps safely](https://support.apple.com/102445).

### If Nigate won’t open

Check where you downloaded Nigate. If you don’t trust the source or macOS says the app is damaged, stop and download a fresh copy from the official releases page. Verify the download. If the warning persists, don’t force the app to open.

![](images/1.jpg)

If macOS only says it can’t verify the developer and you’ve confirmed the app is trustworthy, try opening it once, then go to **System Settings → Privacy & Security**. If **Open Anyway** is available, use it for Nigate only. Keep Gatekeeper enabled.

![](images/2.jpg)

![](images/3.jpg)

![](images/4.jpg)

### Approving the macFUSE extension

If macOS blocks the extension during installation, check the installer’s source and developer against the official macFUSE release. Only then follow the current macOS prompts to approve that extension. Save your work before restarting if prompted.

![](images/5.jpg)

![](images/6.jpg)

![](images/7.jpg)

#### Startup security on Macs with Apple silicon

**Reduced Security is not the same as disabling System Integrity Protection (SIP). It’s not a standard step in installing Nigate.** Only if your version of macFUSE needs to load a kernel extension should you consult Apple’s and macFUSE’s official guidance to decide whether to change the startup security policy. Keep SIP enabled.

![](images/8.jpg)

![](images/9.gif)

![](images/10.jpg)

![](images/11.jpg)

![](images/12.jpg)

![](images/13.jpg)

**These older macOS Recovery screens are for reference only. Don’t change settings to match them.**

![](images/14.jpg)

![](images/15.jpg)

![](images/16.jpg)

![](images/17.jpg)

### Enabling the Nigate FSKit extension

**Skip this step in the current release.** Enabling the extension can’t add the missing signing entitlement.

Follow these steps only on macOS 15.4 or later with a Nigate build signed with the required FSKit module entitlement:

1. Go to **System Settings → General → Login Items & Extensions → File System Extensions** and enable **Nigate**.
2. Return to Nigate and select **System Dependencies → Check Dependencies**. Once the FSKit status shows **Available**, you can switch manually under **Settings → Experimental → Mount Backend → FSKit**.

![](images/18.jpg)

## Chapter 3. Understanding disks

**Two volume cards can belong to one device.** For example, `Untitled` (`disk6s2`) and `Untitled 1` (`disk6s3`) are both on the external disk `disk6`. To stop using just the first volume, choose **Unmount**. To unplug the drive, choose **Eject**. Both volumes will disconnect.

### What does a volume card tell you?

| Term | Example | Meaning |
| --- | --- | --- |
| Device (whole disk) | `disk6` | The entire external drive connected to your Mac. It can contain several partitions. |
| Partition map | GPT | A record of the partitions on the disk, where each starts, and how much space it takes up. |
| Partition | `disk6s2` | A region of the disk. This is partition 2. |
| File system | NTFS | The way files and folders are organized. Other formats include exFAT and APFS. |
| Volume | `Untitled` | A storage unit you can mount separately. Here it is the NTFS volume on partition 2. |
| Volume name (label) | `Untitled` | The display name. You can change it, and different volumes can have the same name. |
| Identifier | `disk6s2` | The ID macOS currently assigns to a disk or partition. The card shows the ID for the disk or partition holding the volume. |
| Mount point | `/Volumes/Untitled` | The path to the files while the volume is mounted. Unmounting leaves the volume and its files on the disk. |

**Mounting** makes the volume accessible through a folder on your Mac so you can open it in Finder. Both read-only and writable volumes are mounted. An unmounted volume is not the same as a read-only volume, and its device can still be connected.

**Check the format** in Disk Utility. APFS is common on Macs, and exFAT is often used to share files with Windows. Neither is NTFS, so Nigate doesn’t list them separately. **Don’t format a disk just to make it appear in Nigate.**

### How to read /dev/disk4, disk4s1, and disk4s2

| Notation | How to read it |
| --- | --- |
| `disk4`, `/dev/disk4` | The whole disk's identifier and its device path. macOS assigns the number `4`; it is not a USB port number. |
| `disk4s1` | On a normally partitioned disk, `s1` means partition 1. This might be an EFI system partition rather than a place for your files. |
| `disk4s2`, `/dev/disk4s2` | Partition 2 on the same disk and its device path. `s2` does not mean “second NTFS volume” or tell you the file system. |
| `/dev/disk6 (external, physical)` | A different disk. `external` means it is connected externally, and `physical` means it is a physical drive. The parentheses describe the disk and are not part of the path. |

Paths under `/dev/` refer to disks and partitions. To open files, use the mount point under `/Volumes/`. **Disk numbers can change.** After you reconnect a drive or restart your Mac, `disk4` might become `disk6`, and another drive could take its old number.

Partitions and volumes do not always match one to one. An NTFS volume can occupy a whole disk without a partition map. An APFS container can hold several volumes that share space. If you see `synthesized`, macOS has created a logical disk. Its number alone does not identify the physical drive behind it.

### How can I tell if two volumes share a disk?

**In Disk Utility:** Choose **View > Show All Devices** and expand the external drive. Check whether both volumes are under the same top-level device. Verify its model and total capacity. The size on a volume card is for that volume, not necessarily the whole disk.

**In Terminal:** Run `diskutil list`. This only displays information. Here is a simplified example; the numbers and sizes on your Mac will differ.

```text
/dev/disk6 (external, physical):
   #: TYPE                  NAME         SIZE       IDENTIFIER
   0: GUID_partition_scheme             *128.0 GB   disk6
   1: EFI                   EFI           209.7 MB  disk6s1
   2: Microsoft Basic Data  Untitled       70.0 GB  disk6s2
   3: Microsoft Basic Data  Untitled 1     57.8 GB  disk6s3
```

1. Find `disk6s2` from the card in the `IDENTIFIER` column on the right. Both `disk6s2` and `disk6s3` appear under `/dev/disk6`. A volume on `disk5s2` belongs to a different disk, even if it has the same name.
2. Row `0` shows the partition scheme and capacity of the whole disk, not another volume. Row `1` is the EFI system partition and normally does not appear in the NTFS list.
3. `Microsoft Basic Data` is a partition type, not proof of NTFS. Run `diskutil info disk6s2`, substituting the identifier from your card. Look for `Part of Whole` (`disk6` here), `File System Personality`, and `Mount Point`. This command also only reads information.

### What else is affected when I select one volume?

Suppose you select `Untitled` (`disk6s2`). The other volume is `Untitled 1` (`disk6s3`).

| Goal | Choose | What happens |
| --- | --- | --- |
| Change write access | Read-Write / Restore Read-Only | Only the selected volume changes mount mode. |
| Stop using one volume | Unmount | Only `Untitled` is unmounted. `Untitled 1` stays available and the drive remains connected. |
| Unplug the drive | Eject | Every volume on `disk6` disconnects. Close files and let transfers finish first. Wait for ejection to succeed before unplugging. |
| Erase the entire disk | Format | Nigate rebuilds the partition map on `disk6`. **All partitions and data are erased. This cannot be undone.** Back up important files from the entire disk first. |

**The Eject and Format dialogs list the data partitions detected on the same disk and their formats, when recognized.** Check the whole-disk ID in the title and the volume names below it before confirming. To unmount just one volume, cancel and choose **Unmount**. **If you want to format only one partition, cancel.** Use Disk Management in Windows and carefully check which partition you select.

### Mixed partitions

A disk can have both NTFS and non-NTFS data partitions. For example, `disk5` contains Ventoy (disk5s1 · ExFAT) and SanDisk (disk5s2 · NTFS). Reserved partitions such as EFI alone don’t make a disk mixed.

`Windows_NTFS` is a partition type. To check the actual file system, look at the `File System Personality` field in the output of `diskutil info` for each partition.

Only NTFS volumes get action cards, so only SanDisk has one here. The shared border and `disk5` badge group cards by physical disk. The **ExFAT** badge refers to another partition on that disk (Ventoy), not to SanDisk’s format or access permissions. When the group is collapsed, the space used includes only NTFS volumes.

Switching to **Read-write** or choosing **Unmount** affects only SanDisk. **Eject** disconnects the entire device, including Ventoy. **Format permanently erases all partitions and data on `disk5`, even partitions missing from the list. Back up the entire disk first.** In either dialog, check that the target is the whole disk (`disk5`), not a partition such as `disk5s2`.

### What’s the difference between memory and storage? <!-- toc: Memory vs. storage -->

The available space on a Nigate volume card tells you **how much room is left on that volume for files**, not how much free memory your Mac has. When you open a photo, the app processes it in memory. Save your edits to an external drive, quit the app, then eject the drive. The next time you connect it, you can open the edited photo again.

<!-- carousel -->
![Memory (RAM) is a temporary workspace, while a drive stores files long term](images/19.jpg)
![Speed, capacity, and durability of HDDs, SATA SSDs, M.2 NVMe SSDs, and external drives](images/20.jpg)
![Common uses and typical transfer rates for WD Green, WD Blue, WD Black, WD Red, and WD Purple drives](images/21.jpg)
![SSD buying guide: brand tiers and NAND flash types compared](images/22.jpg)

| Feature | Memory (RAM) | Storage (SSD / HDD) |
| --- | --- | --- |
| **Purpose** | Temporarily holds the programs and data the CPU is using | Stores the operating system, apps, and files long term |
| **When power is off** | Data in memory is lost | Saved data is retained |
| **Read/write speed** | Access times are typically measured in nanoseconds | NVMe SSDs can read and write sequentially at several thousand MB/s. HDDs are usually slower. |
| **Typical capacity** | 16 GB, 32 GB | 512 GB, 1 TB, 2 TB or more |
| **Main impact** | How smoothly multiple apps run at once | How fast your Mac starts up and loads apps, how many apps you can install, and how many files you can store |
| **Common types** | DDR4 or DDR5 modules, or onboard memory | M.2 NVMe SSD, SATA SSD, HDD |

### What do the colors on hard drives mean? <!-- toc: WD drive colors -->

Western Digital (WD) uses colors to distinguish its product lines. These colors are unrelated to Nigate’s status lights. **The drive label tells you what the drive is designed for. The volume card tells you whether you can write to it right now.**

| Series | Focus | Typical speed | Workload | Common uses | Relative price |
| --- | --- | --- | --- | --- | --- |
| **WD Green** | Energy efficiency | About 5,400 rpm | Light, occasional use | Rarely accessed files, downloads | Low |
| **WD Blue** | General home use | 5,400 or 7,200 rpm | Everyday reads and writes | Home and office computers | Low |
| **WD Red / Red Plus / Red Pro** | NAS | About 5,400 to 7,200 rpm | 24/7 operation, optimized for RAID | Multi-bay NAS systems from Synology, QNAP, and others | Mid to high |
| **WD Black** | High performance | Usually 7,200 rpm | Frequent reads and writes of large files | Gaming, video editing, workstations | High |

WD Purple, shown in the third slide of the carousel above, is designed for continuous writes, such as recording surveillance video. Speeds and prices are approximate. Check the specific model for its rotational speed and warranty period. **Color alone can’t tell you how long a drive will last.**

## Chapter 4. Interface and status

The title bar, menu bar, and volume cards share the same icons and colors.

### Cyber Eye

Click {icon:cyber-eye} **Cyber Eye** in the top toolbar to open **Background Settings**. To apply this skin, go to **Built-in Backgrounds** and select the night scene outlined in blue below. To use your own image or video as the background, click **Add Image or Video**.

![](images/cyber-eye.jpg)
<figcaption>The backgrounds included in early versions came from a video by [{icon:bilibili} @保安队长叶大宝 ↗](https://www.bilibili.com/video/BV1pSkmzYE1e) and its comments.</figcaption>

### Icon guide

**Navigation**

<!-- icon-grid -->
- {sf:puzzlepiece.extension} Dependencies
- {sf:externaldrive} NTFS Devices
- {sf:questionmark.circle} Help
- {sf:gearshape} Settings

**Title bar**

<!-- icon-grid -->
- {sf:cup.and.saucer.fill} Prevent sleep
- {sf:lock.shield} Status protection
- {sf:power} Quit
- {sf:heart.fill} Support
- {icon:cyber-eye} Cyber Eye
- {sf:info.circle} About
- {sf:sun.max.fill} Light appearance
- {sf:moon.fill} Dark appearance

Click the cup to cycle through sleep-prevention modes. Press and hold the shield or drag it to turn status protection on or off.

**Status dot**: the small indicator next to the title.

<!-- status-legend -->
- {sf:circle.fill:green} Green: all mounted volumes are read-write
- {sf:circle.fill:orange} Orange: all mounted volumes are read-only
- {sf:circle.fill:gray} Gray: nothing is mounted (no NTFS volumes recognized or all unmounted)
- {sf:circle.fill:red} Red: a core dependency is missing (title bar only; the menu-bar icon does not turn red for this)

Multiple states appear in equal-width segments from left to right: green, orange, then gray, regardless of volume count. Menu-bar coloring is described in the next section.

**Device actions**

<!-- icon-grid -->
- {sf:arrow.clockwise} Refresh
- {sf:externaldrive} Mount
- {sf:pencil} Read-write
- {sf:eye} Restore read-only
- {sf:eject} Unmount volume
- {sf:externaldrive.badge.xmark} Eject entire device
- {sf:wrench.and.screwdriver} Repair
- {sf:character.cursor.ibeam} Rename
- {sf:internaldrive} Format entire disk

Each action icon has a text label. The drive icon and status label on each card are green for read-write, orange for read-only, and gray for unmounted.

### Dynamic Status Indicator

The Nigate icon in the menu bar changes color to show disk mount status. Equal-width bands run from left to right across the icon in the same order as the title-bar dots. When data is read, written, or deleted, the corresponding band gently brightens and dims. Click the icon to open the volume list. Closing the main window leaves the app in the menu bar.

If **Dynamic Menu Bar Status** is turned off in **Settings → Status and Hints**, or the list has no NTFS volumes yet, the icon stays its original color. With **Reduce Motion** enabled in Accessibility, the icon still changes color but does not pulse.

- **White**: every mounted volume is read-write, and nothing is transferring.
- **Green pulse** (white to green): a read-write volume is reading, writing, or copying.
- **Orange**: every mounted volume is read-only. Activity on a read-only volume pulses that orange band light-to-dark; it does not turn green.
- **Gray**: no NTFS volume is mounted.
- **Green / orange / gray bands**: mixed mount states share equal-width segments from left to right, regardless of volume count. Active bands pulse.
- **Red pulse** (white to red): files are being deleted. If a transfer is also in progress, the icon is green on the left and red on the right, and both bands pulse. Title-bar red means a missing core dependency; it is not the same as tray red.

### Progress ring

During mounting, copying, or unmounting, Nigate shows progress in the main window and a short arc moves around the hole in the menu bar icon.

**Menu Bar Progress Ring** is on by default in **Settings → Status and Hints**. Turning it off hides only the arc. It doesn’t affect progress indicators in the main window, the disk activity indicator, or the operation itself.

Formatting works a little differently:

- After you click **Format**, **the ring appears as soon as the confirmation dialog does**. The disk is not being erased yet; the ring only means Nigate is waiting for confirmation.
- Cancel, dismiss the dialog, or close the window, and the ring stops. If both Dynamic Island hints and cancellation notices are enabled, the top of the window briefly shows which operation you cancelled. This only confirms you dismissed the prompt; it doesn’t undo anything already done.
- Confirm, and the ring stays until the whole-disk format finishes.

## Chapter 5. Using the volume list

After you connect a drive, Nigate displays one card per recognized NTFS volume on **NTFS Devices**. Each card shows the volume name, identifier, mount point, and available/total capacity. Select **Refresh** to scan again. Batch actions can mount eligible volumes, restore read-only mode, unmount volumes, or eject the devices that contain them.

**Collapsed groups** show counts and space usage for NTFS volumes only. Expanding or collapsing a group doesn’t change which volumes an action affects. **Eject All disconnects every volume on each target drive, including non-NTFS volumes.** Save your files and wait for transfers to finish first.

### What each action does

- **Read-only**: Files can be read but not changed. Windows Fast Startup or hibernation can leave a filesystem in an unsafe state; fully shut Windows down before reconnecting the drive to your Mac.
- **Read-Write**: Close apps using the volume, select **Read-Write**, and authorize the operation when prompted. Nigate remounts the volume using the selected backend. If FSKit fails to mount it, Nigate won’t automatically switch to `ntfs-3g`.
- **Restore to Read-Only**: The current backend remounts the selected volume read-only. This neither repairs the volume nor undoes previous writes.
- **Unmount**: Removes the filesystem mount while leaving the device connected. Refresh the device list to mount it again.
- **Eject**: Asks macOS to eject the device. Wait for the system operation to succeed before disconnecting it. Close apps that are using the drive first.
- **Repair**: Back up first. Repair can cause data loss. With administrator authorization, Nigate unmounts the volume, interrupting reads and writes, then runs `ntfsfix` for basic repairs. On success, the volume is always remounted read-only. To write to it, select **Read-Write** manually. If repair fails, note the error and avoid repeated attempts on important data.
- **Rename**: Enter a new volume label. Nigate unmounts the device, updates the NTFS label and partition name, then restores the previous read-only or read-write mode. The name must contain 1–32 characters and cannot include `\\ / : * ? " < > |`. Do not transfer files during this operation.

### Unmount vs. eject

| Action | Filesystem mount | Device connection | Use again |
| --- | --- | --- | --- |
| Unmount | Removed | Remains connected | Refresh, then mount again |
| Eject | Removed with the device | System asked to disconnect it | Reconnect the device |

Unmounting is not the same as safely disconnecting a drive. Use **Eject** and wait for confirmation before unplugging.

### Formatting

Formatting erases every partition and all data on the entire disk. It cannot be undone. Nigate recreates the whole disk with a GPT partition map and an NTFS filesystem; it does not merely clear the selected volume. Back up first and verify the target drive and its capacity.

For safety, formatting is allowed only when macOS confirms that the target is an external physical whole disk, not the startup disk, and not internal, virtual, an image, or synthesized. Device, partition, and protocol information must be present and consistent. Missing, unknown, or conflicting information blocks formatting. Do not disconnect the drive, shut down, or force-quit the app while formatting.

### Automatic read-write mounting

Nigate checks for eligible volumes during scans, even when the window is closed. Review the operation if macOS requests administrator authorization.

| NTFS volume state | Automatic read-write mounting |
| --- | --- |
| Mounted read-only | Tries to remount it read-write. |
| Already writable or unmounted | Skips it without changing its state. |
| Manually restored to read-only or successfully repaired by hand | Stays read-only for this connection unless you select **Read-Write**. |

## Chapter 6. App settings

Login launch, language, appearance, and sleep prevention are here.

### Settings

Under **General**, choose the interface language, set **Launch at Login**, and select the **Startup Tab**.

Under **Status and Hints**, turn on **Dynamic Island Hints** to see progress and brief messages at the top of the main window. Nigate shows how many items it has processed out of the batch total and summarizes tasks running at the same time. Failures take priority and name the affected volumes. Successes in quick succession appear in one message.

**Show Cancellations in the Dynamic Island** is off by default and requires hints to be on. It briefly names the cancelled operation. **Menu Bar Progress Ring** (on by default) and **Dynamic Menu Bar Status** control the ring and the icon’s activity colors independently.

In **Settings → Operations & Safety**, choose how Nigate saves your administrator password:

- **Remember Password for This Session** (default): Nigate keeps the password encrypted in memory and clears it when you quit Nigate. Closing the window doesn’t quit the app.
- **Remember Password Permanently**: Nigate saves the password in the macOS Keychain only if you explicitly select this option. macOS may ask for authorization.

You can also check **Remember Password** in the password dialog and choose how to save it. If you uncheck it, Nigate uses the password only for the current operation, without caching it or saving it to the Keychain.

Locking the screen doesn’t clear the password with either option. Click **Forget Password** to clear it at any time. Permanent storage isn’t available with `--fresh`.

System authorization requires a protected installation in Applications, signed with a valid Developer ID certificate and bundled with the dedicated driver and **Authorization Helper**. Install and manage the helper in **Settings → Experimental**. After macOS approves the helper, go to **Authorization Method** in the same section and select **System Authorization** again. Switching clears any remembered password.

This mode only supports external NTFS partitions with verifiable identifiers. With `ntfs-3g`, you can mount them for reading and writing, unmount them, or restore read-only mode. Nigate never switches to password authorization automatically.

**Keep Authorization for This Session** lasts until you quit Nigate completely or the helper disconnects. You can click **Revoke Authorization** at any time. macOS may still ask you to verify your identity again.

**Confirm Batch Actions** is also under **Operations & Safety**. It’s on by default and asks for confirmation only when multiple devices are involved. Several volumes on one device count as one device.

Under **Operations & Safety → Sleep Mode**, choose **Allow Sleep**, **Smart Sleep Prevention**, or **Never Sleep**. Nigate remembers your choice.

**Status Lock** prevents changes to the sleep mode in Settings, the title bar, and the menu bar. By default, the lock lasts until you quit Nigate. To lock the mode every time you open Nigate, turn on **Restore Status Lock at Launch** below it.

Turning off just that option leaves the current lock in place. Turning off **Status Lock** or unlocking with the shield in the main window’s title bar or the menu bar panel also turns off automatic locking at launch.

**Mount Backend** defaults to `ntfs-3g` (Compatibility). **FSKit (Unavailable)** is grayed out in the current release. You can switch to FSKit manually only on macOS 15.4 or later, once the build has the required signing entitlement and the extension is ready.

**Command Line Tool: the built-in `nigate` launcher**

When running from source, run `swift run nigate --help` from the project root to see available commands. No global link is needed. `-i` and `-u` affect system-wide dependencies. The `--uninstall-cli` and `--uninstall` options below require an installed app.

**Alert Preview** (SwiftPM debug builds only): Run `swift run nigate --preview-alerts` on its own to see sample alerts in the main window and menu bar, plus Dynamic Island hints.

Run one command at a time in Terminal. `nigate` doesn’t mount volumes.

| Command | Action |
| --- | --- |
| `nigate` | Open the main window. |
| `nigate -d` or `nigate --devices` | Open **NTFS Devices**. |
| `nigate -s` or `nigate --settings` | Open **Settings**. |
| `nigate -i` or `nigate --install-deps` | Install NTFS read/write dependencies in the current terminal. |
| `nigate -u` or `nigate --uninstall-deps` | Remove `ntfs-3g`, macFUSE and `fswatch`. Keep Homebrew and Xcode Command Line Tools. |
| `nigate --uninstall-cli` | Remove only the `/usr/local/bin/nigate` symlink, and only if it points to this edition. Keep the app, settings and dependencies. |
| `nigate --uninstall` | First quit Nigate completely from the menu bar. Confirm in Terminal to move the current edition from its standard location to the Trash and remove its command symlink. |
| `nigate -h` or `nigate --help` | Print usage in Terminal. |
| `nigate -v` or `nigate --version` | Print the version. |

Both Full and Lite support these commands. Their standard locations are `/Applications/Nigate.app` (Full) and `/Applications/Nigate-Lite.app` (Lite).

If the other edition is still installed, `nigate --uninstall` keeps shared data and dependencies. Removing the last copy clears the current user’s Nigate settings, custom backgrounds, caches and login item. A separate prompt asks whether to remove `ntfs-3g`, macFUSE and `fswatch`. Press Return to keep them.

Eject all FUSE volumes before removing dependencies. Run `nigate -u` without `sudo`. `--uninstall` keeps Homebrew and standalone Xcode Command Line Tools. To remove them, run `nigate -u` before uninstalling the app, adding `--with-homebrew` for Homebrew or `--with-clt` for the tools. You can combine them: `nigate -u --with-homebrew --with-clt`. At each prompt, type `y` to remove that item or press Return to keep it.

**Warning:** Removing Homebrew also deletes other packages it installed. Removing Xcode Command Line Tools may affect Homebrew, Git and builds, but doesn’t remove Xcode itself.

`nigate -i` uses the app’s installer to set up Xcode Command Line Tools, Homebrew, macFUSE, and `ntfs-3g` as needed. It also tries to install the optional `fswatch` utility. Run it without `sudo`, follow the system prompts, then check dependencies again in Nigate.

On first launch from its standard location, Nigate tries to create the symlink at `/usr/local/bin/nigate` if the launcher is executable and the path is free. Opening the app from a disk image doesn’t count. If installing the command-line tool requires administrator approval, macOS asks separately. Nigate doesn’t receive your password for this installation.

In **Settings** → **Operations & Safety** → **Command Line Tool**, choose **Install** to add the command. If it’s already installed, you can remove it there too. Dragging the app out of its standard location leaves a broken link. After reinstalling Nigate, you can repair a broken link left by the other edition in the same settings pane. Nigate never overwrites other commands.

For an old alias, choose **Install and Repair** or **Repair Alias**. Repair comments out the old alias pointing to `nigate.shortcut` in `~/.zshrc`. Reopen Terminal afterward.

Closing the window keeps Nigate in the menu bar instead of quitting. Use the menu-bar icon to reopen the window or manage NTFS devices. Language and appearance choices are saved automatically. Sleep prevention can also be controlled from the title bar.

**Custom Backgrounds**: Click {icon:cyber-eye} **Cyber Eye** in the top toolbar, then choose **Add Image or Video** in **Background Settings**. Each image can be up to 10 MB and each video up to 200 MB. You can have up to 11 custom backgrounds in total, excluding built-in backgrounds. The app won’t import an image twice if the file contents are identical, even if you rename it. At the limit, use **Delete Background** to remove an old custom background first.

To delete several backgrounds at once, click **Select Multiple** under **Custom Backgrounds**. Check the images or videos you want to delete, or click **Select All**. Click **Delete Selected** and confirm. Only the copies in the app are deleted. The original files stay intact.

### Sleep prevention and status protection

Click the title-bar coffee-cup icon to cycle through **Allow Sleep → Never Sleep → Smart Prevent Sleep → Allow Sleep**. Smart Prevent Sleep is the default. Status protection locks this control.

- **Allow Sleep**: Nigate does not prevent system sleep.
- **Never Sleep**: Continuously prevents idle sleep, including when the drive is idle. Use it for long-running work.
- **Smart Prevent Sleep**: Monitors only mounted NTFS volumes. Reads and writes prevent sleep until about 20 seconds after activity stops. With no NTFS volumes mounted, this mode doesn’t keep your Mac awake.

Sleep prevention stops when the app quits. Status Lock uses Slide by default. In the main window’s title bar or the menu bar panel, drag the shield right to lock sleep mode or left to unlock it. To use a long press instead, choose Hold for 3 Seconds in Settings → Status and Hints. This helps prevent accidental changes; it does not protect disks from failure or data loss.

## Chapter 7. Troubleshooting

### Why can I see a volume in Finder but not in Nigate?

Check the format in Disk Utility. Only recognized NTFS volumes get cards, not APFS or exFAT volumes. For NTFS, select **Refresh** and expand the drive’s group.

### Why is my volume read-only?

macOS mounts NTFS read-only by default. Check that the selected backend is ready, then select **Read-Write**. If Windows used Fast Startup or hibernation, reconnect the drive to Windows and shut it down fully first.

### Mount fails or times out

Let transfers finish, select **Refresh**, then **Check Dependencies**. Check for apps using the volume and any pending authorization requests. If FSKit is unavailable, verify that macFUSE and `ntfs-3g` are ready, then manually choose **Settings → Experimental → Mount Backend → ntfs-3g (Compatibility)**.

### Why can’t I select FSKit?

The current release lacks the signing entitlement for the FSKit module. Enabling the extension alone won’t fix that. You don’t need a paid developer account. For everyday use, stick with `ntfs-3g` and macFUSE.

#### FSKit developer notes

The project budget doesn’t currently cover the annual Apple Developer Program fee. [FSKit signing discussion (xntfs #8)](https://github.com/HuanchuanTech/xntfs/issues/8#issuecomment-6810632539)

The build script omits the FSKit extension by default. To include it, you need Apple Developer Program membership, a Developer ID signing certificate, and an installed provisioning profile with the FSKit module entitlement. Ad-hoc signing is not sufficient.

1. Set `DEVELOPER_ID_APPLICATION`, `DEVELOPMENT_TEAM`, and `FSKIT_PROVISIONING_PROFILE_SPECIFIER` to the signing identity, team ID, and profile name or UUID, respectively.
2. Run `FSKIT_RESTRICTED_ENTITLEMENTS=1 macos/Scripts/build.sh` from the repository root. Install the resulting `Nigate.app` in `/Applications`. The extension is in `Contents/Extensions` inside the app bundle.
3. Check macOS registration records in Terminal:

```sh
pluginkit -m -v -p com.apple.fskit.fsmodule | grep -i nigate
```

No registration record doesn’t mean the extension is missing from the bundle. Registration alone doesn’t verify signing, entitlements, or whether the extension is enabled. On macOS 15.4 or later, return to Nigate and select **System Dependencies → Check Dependencies**.

- **Extension not detected:** Check the bundled extension, its signature, and its registration.
- **Not enabled:** Enable Nigate in **File System Extensions** (Chapter 2).
- **Missing signing entitlement:** Check the FSKit module entitlement in the profile and the extension’s signature. Enabling the extension won’t add it.

### `Resource busy` or `umount: Operation not permitted`

Close Finder windows and apps using the volume. The second message doesn’t necessarily mean the password is wrong. If macOS explicitly reports an access restriction, check only the removable volume permission needed for this operation. If it still fails, record the full error rather than repeatedly forcing an unmount.

### Why is the volume read-only after repair?

After a successful manual repair, select **Read-Write** to write again. `ntfsfix` can only fix some problems. If necessary, check the drive with `chkdsk` in Windows. **If important data is inaccessible, stop writing to the drive and prioritize data recovery.**

### Why is macFUSE unavailable if Homebrew says it’s installed?

Homebrew’s installation record doesn’t guarantee that the macFUSE runtime is intact. Update or reinstall a compatible release from the official source, check extension approval (Chapter 2), then select **Check Dependencies**.

### Where is my device after unmounting?

Unmounting only removes the filesystem mount; the device remains connected. Refresh the device list to mount it again. Use **Eject** before disconnecting it.

### Does closing the window quit Nigate?

No. Nigate stays in the menu bar. Wait for disk operations to finish, then choose **Quit** there.

### Why does `nigate` still run an old shortcut?

An old alias can take precedence over the launcher. Check **Command Line Tool** (Chapter 6), repair the alias, and reopen Terminal.

For more help, see the [troubleshooting center](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues). When reporting an issue, include the macOS version, device details, operation, and full error message; never include passwords or personal file contents.
