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

- {sf:puzzlepiece.extension} Dependencies　·　{sf:externaldrive} NTFS Devices
- {sf:questionmark.circle} Help　·　{sf:gearshape} Settings

**Title bar**

- {sf:cup.and.saucer.fill} Cycle sleep-prevention modes
- {sf:lock.shield} Toggle status protection (press and hold or slide)
- {sf:power} Quit　·　{sf:heart.fill} Support
- {icon:cyber-eye} Cyber Eye　·　{sf:info.circle} About
- {sf:sun.max.fill} Light appearance　·　{sf:moon.fill} Dark appearance

**Status dot**: the small indicator next to the title.

- {sf:circle.fill:green} Green: all mounted volumes are read-write
- {sf:circle.fill:orange} Orange: all mounted volumes are read-only
- {sf:circle.fill:gray} Gray: nothing is mounted (no NTFS volumes recognized or all unmounted)
- {sf:circle.fill:red} Red: a core dependency is missing (title bar only; the menu-bar icon does not turn red for this)

Multiple states appear in equal-width segments from left to right: green, orange, then gray, regardless of volume count. Menu-bar coloring is described in the next section.

**Device actions**

- {sf:arrow.clockwise} Refresh　·　{sf:externaldrive} Mount
- {sf:pencil} Read-write　·　{sf:eye} Restore read-only
- {sf:eject} Unmount volume　·　{sf:externaldrive.badge.xmark} Eject entire device
- {sf:wrench.and.screwdriver} Repair　·　{sf:character.cursor.ibeam} Rename　·　{sf:internaldrive} Format entire disk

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

## Special Feature: Cyberpunk 2027

> [!ADVISORY]
> Content advisory
>
> ![16+](cyberpunk2027/ratings/rating-16-plus.svg)
> ![Violence](cyberpunk2027/ratings/rating-violence.svg)
> ![Blood](cyberpunk2027/ratings/rating-blood.svg)
> ![Sexual innuendo](cyberpunk2027/ratings/rating-sexual-themes.svg)
> ![Strong language](cyberpunk2027/ratings/rating-bad-language.svg)
> ![Psychological distress](cyberpunk2027/ratings/rating-distress.svg)
> ![Substance abuse](cyberpunk2027/ratings/rating-substances.svg)
> ![Flashing lights](cyberpunk2027/ratings/rating-flashing-lights.svg)
>
> This feature contains scenes of violence and bloodshed, descriptions of death, sexual innuendo, and strong language. It also covers mental breakdowns and substance abuse, with allusions to suicide. Some readers may find this content distressing.
>
> Photosensitivity warning
> Some scenes contain rapidly flashing lights. If you’re sensitive to light, please view these scenes with caution.
>
> Recommended for readers aged 16 and up.

### Prologue: Welcome to the City of Dreams

#### Night City Radio (ニガテ) <!-- toc: Night City Radio -->

> [!RADIO]
> “Good morning, Night City!
>
> The results are in for yesterday’s ‘Death by Overwork’ lottery, and we’ve got exactly thirty winners! Thanks to that ticking time bomb they call the ‘On-Time Delivery Guarantee,’ ten riders bought it at intersections alone. And some customers still left bad reviews. Looks like you’re all getting your pay docked. No way the app’s customer service team is letting that slide.
>
> Another case of ‘free fall’ at one of our top high schools. There’s police tape outside the school building. Which little test-taking machine pulled that one off this time? Meanwhile, over in the ER at the nearest hospital, doctors are still fighting to save the wage slaves who buckled under all that overtime and those KPIs.
>
> And the villages swallowed up by the city? Well, same old villages, same old story.
>
> It’s your old pal, city drifter, subway scavenger, outlaw, and edgerunner—John Doe. Let’s kick off another day in the City of Dreams together!”
<figcaption>Signal source: [{icon:bilibili} 小资历频道 · Bilibili ↗](https://www.bilibili.com/video/BV1JkCez9EVN/)<br>The script comes from the original video. Only the way the host introduces himself has changed.</figcaption>
<figcaption>Further viewing: [{icon:youtube-1} Where Is the Shore · YouTube ↗](https://www.youtube.com/watch?v=AT5wV8r65mk)</figcaption>

#### SAMURAI: The Hannya Mask and the Rage of the Streets <!-- toc: SAMURAI -->

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/samurai/emblem.jpg" alt="A demon mask roars in the flames: Night City’s ever-burning totem of rock" />
<img src="cyberpunk2027/figures/samurai/cigarette.jpg" alt="The soul of rock in the shadows: a cigarette flares to life. The mic waits in silence for the scream about to break loose." />
<img src="cyberpunk2027/figures/samurai/stage.jpg" alt="A leap above the stage: between the spotlights and a sea of faces, a lone silhouette sets Night City’s wild heart ablaze." />
<img src="cyberpunk2027/figures/samurai/embrace.jpg" alt="An embrace under neon lights: in this brutal city, a moment of tenderness in cool hues is fleeting but real." />
<img src="cyberpunk2027/figures/samurai/hands.jpg" alt="Hands entwined: fingers close tight around wrists. Cyan melts into pink and violet. Desire builds with each soft moan and quickening breath." />
<figcaption>1: SAMURAI logo from Cyberpunk 2077 · 2–5: Cyberpunk: Night City Stories</figcaption>

**A rockerboy’s emblem of defiance.** SAMURAI was Johnny Silverhand’s chrome rock band. Their weapon was music, and they turned it on the likes of Arasaka and Militech, megacorps that exploited people and stripped them of their humanity. That mask once stood for what the corps feared most: people at the bottom fighting back against the system.

**Flesh and metal, half demon, half chrome.** Bodies are cut open and rebuilt with cyberware until it’s hard to tell where the human ends and the machine begins. For ordinary people in Night City, that’s life. Even your body isn’t entirely yours anymore.

**The irony of selling rebellion.** Decades after the band broke up, that once-radical emblem rolls off production lines on jackets and all kinds of merch. It’s a classic cyberpunk theme: capitalism can swallow even the spirit of rebellion and sell it back to you.

**A symbol of resistance becomes a brand.** But the spirit of the edge belongs to neither the elite nor the corps. It belongs to the streets, to the scavengers and the edgerunners who live outside the law. They won’t let a megacorp bring them to heel. They’d rather be demons than obedient samurai.

#### Data Fragments in the Blackwall

In the brave new world of 1984, we stand guard over Animal Farm. And as neuromancers, we can’t help but ask: do androids dream of electric sheep?[^blackwall-books]

[^blackwall-books]: 1984 George Orwell

    Animal Farm George Orwell

    Brave New World Aldous Huxley

    We Yevgeny Zamyatin

    Neuromancer William Gibson

    Do Androids Dream of Electric Sheep? Philip K. Dick

> [!BLACKWALL]
> You can’t have a cyberpunk world without oppression. Rebellion is the whole point of punk. So for Shenzhen to compare itself to Night City in 2077? That’s a pretty fucking good fit.
>
> My guess is whoever came up with that comparison just wanted something the kids were into. They had no clue what Night City actually stands for. Exploitation. Squeezing people dry. The folks at the top are filthy rich and the ones at the bottom can barely get by.
>
> Take a look at the “real” Shenzhen locals. They look down on anyone outside the old special economic zone. They get an elite education and almost all their kids go abroad to study. And what about the people at the bottom who bought the dream Night City was selling and came here thinking the streets were paved with gold?
>
> Most end up in street gangs or hawking stuff on the sidewalk. The cream of the crop might land a desk job at a corp. That’s where the dream of streets paved with gold gets you in Night City. A gang, a street stall, maybe a desk at a corp. You give it everything you’ve got, work your body into the ground (cue the cyberware), spend your whole life at it, and maybe, just maybe, you can afford to buy a shoebox here.
>
> The people at the top don’t give a shit about the people at the bottom. So why would they care what you play or what you like? They have zero interest in finding out what the fuck this 2077 game you’re so into is about. But they’ve got to seem approachable, like they’re just like you. So they picked something they’d spent all of ten minutes on, if that.
>
> And of all things, 2077 was a perfect match. They wanted something that would do the trick, something to fool the people at the bottom, so they grabbed the first thing that came to hand. They never dreamed it would fit quite so well. So well it ripped the mask right off.
<figcaption>From [@xiao-meng-yao-8 ↗](https://www.zhihu.com/people/xiao-meng-yao-8)’s answer to [this question on {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1987904024989685624).<br>The Blackwall wiped the original post. The text above is what we could piece together from the fragments.</figcaption>

#### David and Lucy in Real Life

In Night City, David has a Sandevistan. In the real world, all he has is an e-bike and a countdown timer breathing down his neck on every delivery.

In Night City, Lucy dreams of getting out of the city. In the real world, maybe all she hopes for is that her shift ends a little early today and her aching legs and feet hold out for the walk back to her rented room.

May David and Lucy make it to the moon together in this world.

<!-- image-row -->
![A rider in a yellow helmet and a woman in an apron sitting together by the street](cyberpunk2027/figures/street-reality/rider-and-girl.jpg)
![Animated close-up of a rider in a yellow and black jacket](cyberpunk2027/figures/street-reality/rider-closeup.gif)
![Two people sitting close together by the river, facing the lights on the opposite bank](cyberpunk2027/figures/street-reality/riverside.jpg)
<figcaption>Left: Mr. Always Late and Miss Just Five More Minutes.<br>Center: A top delivery rider cosplays as David Martinez.<br>Right: A gig delivery rider and a woman who works at a bubble tea shop snuggle up and gaze at the distant Oriental Pearl Tower in Shanghai’s night sky.</figcaption>

> [!CHAT-LEFT] David: Lucy, as soon as I drop off this order, I’ll get us a place at Country Garden.
> [!CHAT-RIGHT] Lucy: David, turn off auto-accept first.
> [!CHAT-SYSTEM] System: You have a new food delivery order. Please respond promptly.

<!-- image-grid -->
![A rider in yellow and a red sports car at a crosswalk](cyberpunk2027/figures/street-reality/sports-car.jpg)
![A delivery rider lying face up on an electric scooter in the snow](cyberpunk2027/figures/street-reality/snow.jpg)
![A notice on a glass door and a union slogan inside](cyberpunk2027/figures/street-reality/notice.jpg)
![Four comparisons, including military cyberware and a modified electric scooter](cyberpunk2027/figures/street-reality/comparison.jpg)
<figcaption>Top left: Behind a delivery rider and a sports car, a sign reads, “The people’s aspirations for a better life are what we strive for.”<br>Top center: In the snow, a delivery rider has collapsed from exhaustion and lies on their back on an electric scooter.<br>Top right: A union slogan promising warmth alongside a sign barring delivery workers (photo from the web, already pixelated in the original).<br>Bottom: Four parallels between Night City in Cyberpunk 2077 and the streets of today.</figcaption>

#### Night City Legends in Real Life

Pull open the cooler at a convenience store. Behind the glass there’s no neon sign, just a row of drinks going for a few yuan apiece. People online have put names to them, turning them into real-life “legends.”

Master Kong iced tea is a big bottle of lemon-flavored sugar water with a yellow and blue label. Monster in the black and green can is an energy drink for when you need a lift. A Sprite and a Qiaolezi ice cream bar are a familiar summer pairing. That bottle of Evergrande Spring in the corner is just mineral water the store can’t seem to sell. But in the memes going around the Chinese internet, they all double as someone else. People who once towered over us now sit side by side in the same cooler, bottled in plastic or sealed in a can.

There’s more to the joke than meets the eye. In Erving Goffman’s terms, celebrities, the money behind them and the stories they tell about success all play a part in a front-stage performance. Someone gets packaged as a role model, and the media, fans and the market all help keep the halo in place. The memes take that performance down to the corner store. A “legend” you could once only admire from afar is now something you can crack a joke about, buy and throw away.

That halo is also a form of symbolic power. What Pierre Bourdieu called cultural and symbolic capital lends an extra measure of legitimacy to credentials, fame, wealth and stories of success. Once someone is billed as a “mentor,” “the richest man in the country” or a “legend,” it’s easy to take their word as gospel, even when their own interests and the limits of their experience color what they say. The memes put a price on all that symbolic capital: a few yuan. For a moment, the people you could hardly question are no longer high above you on a pedestal.

Michel Foucault reminds us that power works through more than coercion. It also works through the way we talk, what we count as knowledge and the standards we use to judge one another. “Picking the right major matters more than working hard.” “Put in the work at four in the morning and you’ll succeed.” “Here’s how ordinary people should plan their lives.” A particular idea of success starts to sound like objective truth. Even young people’s anxieties, choices and self-doubt become things to judge and discipline. The drink memes offer a way to tell the story on different terms: you can keep selling your formula for success. I can stick it in the cooler and give it a funny name.

The timing matters, too. When the economy was on the upswing, hard work, buying a home, choosing a major and pushing yourself all seemed to pay off. People were happy to look up to those who’d made it. Now the debt-fueled property boom has gone bust, degrees count for less, industries are shrinking and AI is taking over entry-level jobs. The old myths are getting harder to believe. Some people still use yesterday’s formulas for success to keep young people in line. A joke about a drink is a cheap way to talk back.

Still, a drink is just a drink. Iced tea won’t become a legend, and there’s no magic in a can of Monster. The people in those bottles have real accomplishments and real controversies to their names. Their times gave them opportunities. They have limitations they can’t escape, too.

There’s no Night City in real life, no truly legendary drink. But the capital, the desire, the discipline and the helplessness of ordinary people under those neon lights all have their counterparts here. The drinks are symbols. The social structures they reflect are real. At a time when some voices carry much further than others and the old myths are collapsing one by one, ordinary people can knock a halo off with a joke and see that pedestal for what it is: a store shelf built by big money, the media and the faithful.[^night-city-legends]

[^night-city-legends]: Some observations in this piece were inspired by [{icon:bilibili} this video on Bilibili ↗](https://www.bilibili.com/video/BV1cqkzzzECp).

#### Rites of Passage in Real Life

> [!BLACKWALL]
> **You study the law to put your rights to work.**
>
> Learning to make your way in society means making the leap from “I know what rights I have” to “I know how to pursue my own interests.” You don’t study the law to obey it. You study it to use it. If all you want to be is a docile subject—honest, dutiful, blindly loyal and kindhearted—the “Ideology and Morality” textbooks you read in elementary and middle school will do. Why go out of your way to study the law?
>
> Because you have to get into the fray yourself. Only when you’ve defended your own interests and run up against other people’s—especially when you’ve hurt their interests and paid no price for it—do you begin to see the rules this society actually runs on.
<figcaption>The passage above summarizes and paraphrases the argument in [the original answer on {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1976105118073127398/answer/2119388786123658371). It is not a verbatim quotation.</figcaption>

They say there are three great rites of passage in society: calling the police, fighting for your rights and filing a lawsuit. That’s true, but it’s not the whole story.

Here’s what it gets right. These are three ways ordinary people come face to face with the system. Each leaves a mark, not on your body but on how you see the world. People who’ve been through it see things differently from those who haven’t. Those who haven’t believe in the rules. Those who have know there are people behind the rules, and interests behind the people.

Here’s what it leaves out. It tells you what changes, but not why these three experiences change you.

When you call the police, you discover for the first time that “If you’re in trouble, call the police” is a slogan, not a promise. What the police can do, what they’re willing to do and what they’re allowed to do are three different things. Whether they take your case sometimes depends on the evidence, sometimes on how you tell your story, sometimes on which desk you walk up to and who’s sitting behind it. You start breaking down that vague instruction to “call the police” into specific steps and figuring out what to expect at each one. **Lesson one: Turn a slogan into a set of instructions.**

When you fight for your rights, you feel for the first time just how badly you’re outmatched as one person up against a whole system. The other side has time, resources and the home advantage when it comes to procedure. All you have is your anger and one demand. By the end of the fight, many people haven’t won. What they’ve learned is how to speak the language of the rules and where to find leverage inside the system. That’s not a compromise. You’ve taken your rights down off the altar and started using them as tools. **Lesson two: Turn ideals into bargaining chips.**

When you file a lawsuit, you learn for the first time that justice comes at a price. Time, money, energy. Sometimes it takes connections and luck, too. In court, what counts isn’t how much sense you make. It’s what you can prove. Winning doesn’t mean you’ll see the money. A judgment on paper may be impossible to enforce. But you also discover that you can use this system. It has loopholes, and it has levers. The difference in outcomes between those who know how to work it and those who don’t can be staggering. **Lesson three: Turn what you once held sacred into a tool.**

Together, those three lessons take you from “The system will protect me” to “I have to learn to work the system myself.” That doesn’t make you cynical. It makes you pragmatic.

But there’s one thing none of these rites of passage teaches you: how to get people to notice what’s happened to you before you set any of those processes in motion.

Before you call the police, you’re the only one who knows about your case. Before you fight for your rights, you bear the injustice alone. Before you sue, the other side doesn’t even have to answer you. Often, what gets things moving isn’t that you’ve seen the process through to the end. It’s that someone spoke up before the process even began.

Bringing public pressure to bear—by reporting wrongdoing, lodging a complaint or going public—can’t solve everything. But beyond those three rites of passage, it’s one card ordinary people still have left to play.[^rites-of-passage]

[^rites-of-passage]: This section draws on some of the most insightful answers in the collapsed section of [the original question on {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/1976105118073127398).

    Public pressure is most likely to prompt a response when there’s evidence, it’s clear who’s responsible, the consequences are serious, senior officials know about the case and acting costs less than waiting. The scale of the outcry matters. What often matters more is whether the authorities formally register the complaint and you can track what happens next.

    Further reading on Wikipedia:
    [{icon:wikipedia} Huugjilt’s posthumous exoneration ↗](https://en.wikipedia.org/wiki/Huugjilt)
    Wang Ciniu sought justice for her son. [{icon:wikipedia} Background on petitioning in China ↗](https://en.wikipedia.org/wiki/Petitioning_%28China%29)
    [{icon:wikipedia} How Sun Xiaoguo’s death sentence was reduced ↗](https://en.wikipedia.org/wiki/Sun_Xiaoguo)
    Li Tuchun spent 15 months in detention. [{icon:wikipedia} Timeline entry on the case (in Chinese) ↗](https://zh.wikipedia.org/wiki/2012年3月中國大陸#3月29日)

#### The Epitaph of the Noble

What happened to Tan Qindong (谭秦东), Huijian (徽剑) and Li Wenliang (李文亮) was, in each case, a personal tragedy compounded by the tragedy of an age. Again and again, their stories bear out Bei Dao’s lines: “Baseness is the passport of the base. Nobility is the epitaph of the noble.” Those who tell the truth, sound the alarm or expose wrongdoing often pay with their health, their freedom, even their lives. Those who cause the harm or let it happen can usually find some pretext to keep passing through unchecked.

These three cases reveal at least four structural problems:

1. **The price of telling the truth is out of all proportion**
    What these men did, in essence, was warn of danger or expose harm. One doctor questioned a drug on medical grounds. Another sounded an early warning about an infectious disease. A private citizen exposed cross-border telecom fraud. What did they get in return? Police crossed provincial lines to arrest the first. The second received a formal reprimand. Someone hired killers to murder the third. Individuals bore risks that institutions should have shared. When the very act of pointing out a problem can cost you your career, your health or your life, the rational choice is to keep quiet. That directly undermines society’s ability to spot danger early.
2. **The line between state power and commercial or criminal interests is blurred**
    In Tan Qindong’s case, police wasted no time crossing provincial lines to arrest him after a company filed a complaint. In Li Wenliang’s case, controlling the flow of information took priority over assessing the outbreak in its early stages. In Huijian’s case, a criminal syndicate operating abroad could easily arrange a kidnapping and murder inside China, while the institutions meant to keep citizens safe were slow to act. The law should be a tool for protecting the vulnerable. In these cases, it served instead to “protect reputations” or preserve the appearance of stability. The public’s actual interests came second.
3. **Righting a wrong after the fact can’t undo all the damage**
    The authorities eventually rescinded Li Wenliang’s reprimand. Some of those responsible for Huijian’s murder were held to account. Tan Qindong was never convicted. But by then it was too late. Two men were dead. The third had been broken in body and mind. Belated justice means nothing to the dead and does little to deter those who might inflict the same harm again. The victims have already paid the price in full.
4. **The chilling effect and the erosion of public trust**
    Once people have seen “those who gather firewood for us all freeze to death in the snow,” the next person to spot a similar danger will instinctively ask: Is it worth speaking up? That silence accumulates until it becomes a risk to the entire system. It can delay action on unsafe drugs, threats to public health and cross-border crime. And each time, the public loses a little more faith in the system’s ability to protect people who tell the truth.

These are not isolated tragedies. They point to a deeper failure. If nobility earns you nothing but an epitaph while the base pass through unchecked, society’s institutions have failed at their most basic task: to protect those who act in good faith and punish those who act with malice. Personal courage is no substitute for institutional protection. The measure of progress isn’t how readily we hail people as heroes after the fact. It’s whether ordinary people can dare to say “Something’s wrong here” without having to die for it or give up the rest of their lives.

Bei Dao wrote those lines at a particular moment in history. The fact that people still quote them so often today tells you how stubbornly the problem persists. We remember these men for more than the sorrow their stories evoke. We remember them because in a healthy society, nobility should be a passport, not an epitaph.

But in real life, the ending goes the other way…
<figcaption>Further reading: [Related discussion on {icon:zhihu} Zhihu ↗](https://www.zhihu.com/question/2121252376862651986)</figcaption>

### Lifepaths: Choose Who You’ll Be in 2027 <!-- toc: Choose Your Lifepath -->

#### Edgerunner

You’re new to delivering food. You got into it for the simple reason that you used to love riding around with nowhere in particular to go. You liked the breeze on your face and the speed you could get out of an e-bike. You didn’t have much else to put on a résumé, so you figured you’d turn your hobby into a job.

On your first day at the delivery depot, the manager sends a rider out with you to show you the ropes. He turns out to be the King of Deliveries in this part of town. You ask his name. “Just call me Big Bro, kid.” He’s pushing forty, knows the streets and alleys like the back of his hand, and has the stamina to ride them all day. He tells you which families order in all the time and which buildings have easygoing guards who won’t give you grief. Other riders keep that stuff to themselves. Big Bro teaches you every trick that got him to the top.

Over the weeks and months on the road, you get to know him. His company let him go in middle age and deliveries were the only work he could get. He’s got a wife who loves him and an adorable little girl. He takes a look at how young you are and pats you on the shoulder. “Once I’ve got a little money put away, maybe I’ll open a shop. Or put in for the manager’s job at the depot. Then you’ll be the King of Deliveries around here. I mean it, kid. You’ve got a gift.”

Turns out you do. All those years on a bike, young legs that never seem to tire—you’re right on his heels in the order count, year in, year out, always in second place. You text him, “I’m gonna be a legend. The King of Deliveries.” He sends back a nose-picking emoji. “All right, kid. I’ll be waiting for the day.”

You never thought the day would come so soon. Big Bro runs a red light and gets hit just down the road from one of your deliveries.

He’s on the ground, badly hurt. “Big Bro, I called 120. The ambulance is coming. Hang in there.” Your phone starts shrieking. The delivery app wants you to hurry up. Lying in a pool of blood, Big Bro slowly opens his eyes and looks at you. “Go on, kid. Aren’t you the fastest thing on two wheels? Here’s your chance to be the King of Deliveries. It’s how it ends for every king… The customer’s food’s gonna be late. Forget about me, you little punk… Ride.”

“Ride.”

#### Corporate Workhorse

You’ve always been the best. You knew it back in grade school: you were born to compete. You drilled, you studied, you competed, over and over. You didn’t let your family down. They paid to feed you, clothe you, put you through school, and you got into a decent college. Only it turns out you can’t change your fate by passing exams. You thought things would get better once you got into college. Once you landed a job. Once you made it through the internship.

No!!! No, they didn’t! Nothing got better. Look at you, all dressed up in that ill-fitting suit, doing a pretty good impression of a respectable human being. When did it start to feel like a straitjacket? You used to be a person. Now you’re a tool the company uses. Or maybe something it uses up. AI’s snapping at your heels and up ahead there’s a whole line of bosses waiting to squeeze you dry. First you hated it. Then you fought it. Now you see their point. You watch the résumés pour in and you know every one of those people is you. Every one of them will turn into you. The company’s a factory turning out identical people. Easier to control that way. More efficient. Do you agree? Does it scare you? Or are you already one of them?

You used to think that if you worked hard enough, you could have the life you wanted. You weren’t asking for much. So why, why did it turn out like this? You switch off your brain. No point thinking about all that on your own time. You pull out your phone to unwind with a few short videos. First up, an influencer posing barefoot in a convenience store. She’s wearing a suit, too. All of a sudden you laugh, and you’ve never felt such relief. That suit she’s worn maybe twice looks more at home on her than yours does on you after a year or two of daily wear.

Go with the flow, you corporate workhorse. Stop thinking. As long as you’re generating value for the company, that’s enough.

#### Doll

What exactly are you selling? Your body or your soul? Your dignity or your feelings? For a doll, the answer’s probably “all of the above.” Online, you shout yourself hoarse sweet-talking the big spenders, trading your dignity for a handful of virtual gifts. And for the guys who’ve actually spent a little money on you, you have to take intimate photos and send them privately. You know it’s no different from sitting beside a customer in a club, drinking with him for a living.

Sooner or later, money will wear away that last line you swore you’d never cross. You’ve seen it happen too many times. Young men and women out to make a quick killing, good-looking enough to think their bodies will buy them anything. They blow through money like there’s no tomorrow. Flash a few smiles at the men with the money and they can go on living like this forever, selling desire dressed up as affection to one person after another.

Dolls get old. Money doesn’t. When the looks go, so do the customers. What are you going to keep them with? Makeup? Surgery? One of those filters that changes your whole face? What doll ever thinks that far ahead? All you want is to live in luxury now, to have the time of your life for this one moment.

You light a cigarette and watch young bodies being led off to different rooms, one by one. Fawning, smiling for money, merchandise for somebody else’s amusement. You look up at the glittering crystal chandelier in the karaoke club. You’ve seen several bulbs go out already, each replaced almost at once. The smoke softens the edges of the crystal. You stare up at it, wondering when it’ll be your turn to go out.

#### Cyberpsycho

You’ve taken in so many memes that your mind’s finally given way. Gender wars, trolls posing as true believers, conspiracy theories, armchair politics, jokes beaten to death—they’ve been eating each other alive inside your head, poisoning your nervous system in the process. You’ve forgotten how to talk to people online. The slightest hint of a tone and you’re under siege, already on the attack. Meanwhile, you keep hunting for the dark web. Regular braindances don’t do it for you anymore. You want something wilder, a black-market BD that might finally make you feel something. What you don’t know is that the scariest corner of the dark web has been inside your skull all along. You’re hooked on who you are online. You can do anything, tell anyone to go to hell. Nobody can touch you.

Then one day you can’t talk to people in real life anymore. Everything out of your mouth is a tired joke nobody else gets. As reality starts to warp, your thoughts come apart. You’ve become a monster that can only speak online. So why not become part of the internet? You want to be a god. The god of the internet. You pour everything you are into the net. Flesh and blood, feelings, personality, identity. White light wraps around you… Maybe the internet is your idea of heaven after all.

Nobody’s seen you since.[^lifepaths]

[^lifepaths]: These four lifepaths are adapted from a [{icon:zhihu} Zhihu answer ↗](https://www.zhihu.com/question/2112122072931492325/answer/2113694909878245020). The original meaning has been retained, with minor edits to the headings, phrasing, paragraph breaks and some Chinese wordplay for readability.

    The artist behind the illustration in the original answer is unknown. We couldn’t confirm whether the person who posted the answer also created the image.

### Cyberpsychosis in the Achievement Society
<!-- glitch-heading: Cyberpsychosis; collapse: Achievement Society; heartbeat: in -->

<!-- glitch-keywords -->
Suffocation, repression, despair, breakdown, frenzy, debauchery, the spotlight, cyberpsychosis, indiscriminate violence—Kill! Kill! Kill!

<!-- flashback-carousel -->
![](cyberpunk2027/figures/cyberpsychosis/scene-01.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-02.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-03.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-04.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-05.jpg)
![](cyberpunk2027/figures/cyberpsychosis/scene-06.jpg)
<figcaption>On the brink of a mental breakdown, as cyberpsychosis erupts, lost in erotic braindances that offer no release—all await execution.<br>Stills from Cyberpunk: Edgerunners and Cyberpunk: Edgerunners 2</figcaption>

> [!CHAT-GLITCH-LEFT] @#$%^&*+(!<br>Break the silence. That saves me too.<br>Please stop saving me. Don’t define me.<br>It’s nothing. You’ll understand.<br>!?@#￥%&×
> [!CHAT-GLITCH-RIGHT] !?@#￥%&×<br>I’m not broken! I can still work!<br>KPIs! Overtime! More! More!<br>Another can of caffeine, another hit of nicotine!<br>Hahaha… Am I on top this time?<br>Don’t move… There’s a fucking red box around your face!<br>Every face! Every face! Every face!<br>…Mom? What are you doing here, too?<br>My mom is… Who am I?....AAAAH<br>.......

<!-- rusty-dream -->
<figcaption>{sf:music.note} A Rusty Dream · Cyberpunk: Edgerunners 2　[{icon:spotify} Spotify ↗](https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i)　[{icon:bilibili} Bilibili ↗](https://www.bilibili.com/video/BV1G88y6xEQV/)</figcaption>

> [!MEMOIR]
> The inspiration came from “A Rusty Dream,” from the sight of David racing to the top of Arasaka Tower, and from my own high school years.
>
> Back then, a cutoff score put me in the “bad student” column. Later, people measured me by my academic credentials and decided where I belonged.
>
> I thought freedom meant fighting my way up with everything I had.
>
> It took me years to hear what “*Don’t define me*” really meant, and to understand that the instinct to climb was mine.
>
> **The tower wasn’t necessarily mine.**

The Night City we see in Cyberpunk: Edgerunners isn’t a fantasy about some distant future. It’s a portrait of the world we live in, with the logic of late capitalism pushed to its limit. Fredric Jameson saw cyberpunk as the supreme literary expression of late capitalism precisely because it strips human life of everything sacred. Gloria, an ordinary woman, works herself to the bone to put her son through school. When she’s badly injured in a car crash, the Trauma Team crew at the scene refuses to treat her because she isn’t a subscriber. She later dies of her injuries in the hospital. Even her ashes come out of a self-service crematorium. The moment she dies, the system locks her rent and utility accounts. A human life comes down to a stack of bills and past-due notices. Capitalism goes further still, crossing the boundaries of the body into the age of “biocapitalism.” On the job market, having an entirely organic body is practically a disability. Organs and nerves are parts you can swap out and upgrade. When David gets military-grade cyberware, he puts up his central nervous system and the years he has left as collateral. He borrows against his life for a fleeting competitive edge. Just staying alive means signing yourself away for good.

Public authority has withdrawn altogether. In its place, megacorporations like Arasaka and Militech have established a new feudal order. They command private armies and enjoy extraterritorial rights. The NCPD and Trauma Team offer different levels of service depending on what you pay. By design, the people at the bottom are expendable, not worth saving. The city’s vertical layout sets class divisions in stone. Down below, people never see sunlight. They live on synthetic food and dodge stray bullets. Up above, there’s sunshine, real meat, technology that extends your life, even a way out to the moon. The price of the hardware you need for school puts education out of reach, too. For a poor kid, even a pirated chip comes at a terrible cost. Trying to get ahead on your own only destroys you. Three times David draws near Arasaka Tower. In the end, the corporation’s forces crush him without breaking a sweat. The way up was sealed off long ago.

The system comes full circle by turning people into their own exploiters, numbing their senses, and putting even their rebellion to work. Officially, cyberpsychosis is an individual disorder. In reality, it’s what happens when survival demands more than you have to give. David chooses to install more cyberware and inject himself with immunosuppressants just to stay in the running. When he finally breaks, they label him and put him down. In what Byung-Chul Han calls the “achievement society,” no one exploits you more ruthlessly than you do. Braindances dull the anger with a cheap hit of dopamine. A ticket to the moon turns escape itself into a commodity. Edgerunners look like rebels, but to the fixers who do the corps’ dirty work, they’re disposable. Capital finds a place on the production line even for the legends told about them. In a corporate database, the fight that burns through the last of David’s life is just test data waiting to be mined. Only a little of our humanity escapes that cold arithmetic: Lucy’s wish that David live to enjoy his life, and David’s choice to give her a chance to live instead. No one can measure that or put a price on it. Night City’s cruelty hits home because it magnifies the familiar: bodies pushed past exhaustion, coffee and sleeping pills, gig work ruled by algorithms, short videos we scroll through until dawn. The future is already here. It’s just not evenly distributed.

> [!CHAT-GLITCH] A reminder from Kang Tao: Do not believe the negative reports foreign forces are spreading about our company! Our investigation has confirmed that these reports are nothing but rumors!

<!-- shatter: Presenting | Dreams | Shatter | Mirage | City -->
Presenting: Mirage City, Where Dreams Shatter
<figcaption>The words that flash by in the trailer have weight here. “Shatter” comes crashing down on “Dreams.”<br>{sf:film} Inspired by: [{icon:bilibili} Cyberpunk 2077 Update 2.5 | Launch Trailer · Bilibili ↗](https://www.bilibili.com/video/BV19Rn26CEYa)</figcaption>

### Modern Times and Cyberpunk

When labor serves only to keep us alive, it alienates us from our species-being. It torments the body and crushes the spirit. Such labor is forced, not voluntary. Flesh-and-blood human beings must submit to the abstract demands of the production process: when the machine speeds up, the workers have to speed up with it. A person becomes a cog in the machine, a mere appendage to it. Capitalists judge work by one measure alone: how much gets done in a given time. In this way, the alienation of labor leads to the alienation of human beings.

Workers are treated not only as disposable supplies, easily replaced, but also as lambs led to the slaughter. Driven along by the vast machinery of capitalism, they are reduced to means of production, tools for capitalists to make money in an economy based on private property. Modern Times is about precisely this conflict between private enterprise and the human pursuit of happiness in the industrial age. The Tramp goes mad, smashes up the factory, throws everything into disarray and smiles for the first time in ages. In that moment, it’s suddenly hard to tell who’s truly human.

<img src="cyberpunk2027/figures/cinema/modern-times.jpg" alt="Still from Modern Times" />
<figcaption>In Modern Times (1936), the Tramp, played by Charlie Chaplin, is pulled into the gears of a machine.</figcaption>

K has just lost his virtual companion, Joi. In a giant holographic ad, Joi leans down and calls him “Joe” — the name he thought she’d chosen just for him. Humans made K’s body, implanted his memories, and even wrote the code for the woman closest to him. Even the name he took as a sign of Joi’s love might be a lie. He does the work humans won’t do and endures their cruelty and contempt. But in these last moments of my life, the snow falling on my face is real. What I feel is real. I am truly myself.

<img src="cyberpunk2027/figures/cinema/blade-runner-k.jpg" alt="Blade Runner K" />
<figcaption>In Blade Runner 2049 (2017), K recognizes his lost love Joi’s face in a holographic ad.</figcaption>

<!-- reveal-on-hover -->
What would it take to prove I’m truly alive? What does this world mean to me, and what do I mean to it? What does it even mean to be “me”?

### Edgerunner David Martinez

#### The Life of David

David Martinez never wanted to rule Night City. Not once. After his mom died from injuries she sustained in a car crash, he gritted his teeth and had a Sandevistan jammed into his spine. At first, he just wanted to cover the rent. Later, he took on one dangerous gig after another, risking his life just to save up enough to buy Lucy, the girl he loved, a ticket to the moon. He thought that if he ran fast enough, took enough punishment, and had the most expensive gear installed, his own hard work would be enough to let him stay in this city that ate people alive.

But it wasn’t until the very end, when Adam Smasher crushed him on the roof of Arasaka Tower, that he understood: on this track, the very rules of the race were written to make you go faster and faster, without end. For ordinary people, trying to win that game by pushing their bodies past their limits was a gamble that could only end one way. They’d lose everything.

There are no living legends in Night City. In the end, every legend lends their name to a cocktail on the Afterlife’s menu, for anyone passing through to order and sip.

<!-- image-grid -->
![](cyberpunk2027/figures/david/life-01.jpg)
![](cyberpunk2027/figures/david/life-02.jpg)
![](cyberpunk2027/figures/david/life-03.jpg)
![](cyberpunk2027/figures/david/life-04.jpg)
![](cyberpunk2027/figures/david/life-05.jpg)
![](cyberpunk2027/figures/david/life-06.jpg)
![](cyberpunk2027/figures/david/life-07.jpg)
![](cyberpunk2027/figures/david/life-08.jpg)
<img src="cyberpunk2027/figures/david/life-09.jpg" alt="" data-preview-note="The very fact that they could make an ad like this shows how bad things have gotten. They gave no thought to the hardships and pain people face. The trouble is, they stopped seeing the people long ago…" />
<figcaption>Sources[^david-grid]</figcaption>

[^david-grid]: All anime stills are from Cyberpunk: Edgerunners.

    The poem in the images is by [@不世出的作词家](https://space.bilibili.com/398389415).

    Some images are from Bilibili creator [{icon:bilibili} @小克莱哟 ↗](https://space.bilibili.com/360245186).

    Viewers shared other images in the comments on these videos:
    [{icon:bilibili} 《赛博朋克：大卫，你太依赖“使俺胃舒坦”了》 ↗](https://www.bilibili.com/video/BV1A3yNzjEVt)
    [{icon:bilibili} 《夜之城没有活着的传奇单王》 ↗](https://www.bilibili.com/video/BV1AEk6zrEiP)
    [{icon:bilibili} 《赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层》 ↗](https://www.bilibili.com/video/BV1ttUvzDEYN)

#### A Toast to Night City’s Youngest Legend

David couldn’t hold his liquor. He didn’t like fizzy drinks, either. Yet in the cocktail that bears his name at the Afterlife, the vodka was Maine’s drink of choice. The soda was Lucy’s.

So where’s David in all this?

David was the glass. All his short life, he was full to the brim with other people’s dreams.

<img src="cyberpunk2027/figures/lucy-and-david/cocktail.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/sandevistan.jpg" alt="The David Martinez cocktail and David seen from behind" />
<figcaption>In the glass, a David Martinez. In the green glow, David’s silhouette as he activates his Sandevistan. (Cocktail image generated by Manus.)</figcaption>

**Here’s to a Night City legend. To David Martinez.**

David Martinez

Higher than the sky was his dream of taking Lucy to the moon.

Paper-thin was his hold on life, like everyone else’s at the bottom of Night City. Flesh and bone couldn’t bear the weight of all that chrome and Arasaka too.

Fierce was the pride that kept him from bowing his head or conceding defeat.

Brief as fireworks was his life, burning bright and hot, spent in a heartbeat.

He lived a great life and died with honor. He knew how it would end, yet he stood in Adam Smasher’s path and kept his promise.

But David, you didn’t make anyone’s dream come true.

Your mother just wanted you to live safe and sound in Night City. You didn’t have to reach the top.

Maine wanted you to have a life of your own, not one swallowed up by his legacy and your chrome.

By then, Lucy had long since stopped dreaming of the moon. She dreamed of you, of quiet days together.

<img src="cyberpunk2027/figures/lucy-and-david/moon-braindance.jpg" data-crossfade="cyberpunk2027/figures/lucy-and-david/moonlit-kiss.jpg | cyberpunk2027/figures/lucy-and-david/lucy-on-moon.jpg" alt="Lucy and David on the Moon in a braindance, their kiss in the moonlight outside Arasaka Tower, and Lucy alone on the Moon" />
<figcaption>In a braindance, Lucy took you to the Moon. In the moonlight outside Arasaka Tower, she brought you back with a kiss.<br>Later, she made it to the Moon for real. The sun was just as hot, but you were no longer beside her.<br>Stills from episodes 2 and 10 of Cyberpunk: Edgerunners.<br>[{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗](https://www.bilibili.com/video/BV1xpX5BEEE7)</figcaption>

<!-- stay-at-your-house -->
<figcaption>The sun was just as hot.</figcaption>

### Ending 1: Arasaka Tower in Flames

We’re all part of one whole. Another’s misfortune is your own. So never ask for whom the bell tolls. It tolls for you. Society is a great ship, and we’re all aboard. When misfortune strikes someone on deck, you could well be next. So never turn away from the misfortune and suffering of others. In an avalanche, no snowflake is innocent.

> [!POEM]
> Not a tear in their darkened eyes.
> They sit at the loom and bare their teeth:
> “Germany, we’re weaving your shroud,
> We’re weaving a threefold curse into it—
>   We weave, we weave!
>
> “A curse on the God to whom we prayed
> In the grip of winter, in the grip of hunger.
> In vain we hoped, in vain we waited;
> He mocked us, he tricked us, he made us fools—
>   We weave, we weave!
>
> “A curse on the king, the king of the rich,
> Whose heart our misery could not move,
> Who wrings the last penny out of us
> And has us shot like dogs—
>   We weave, we weave!
>
> “A curse on the false fatherland,
> Where only shame and disgrace thrive,
> Where every flower is snapped in the bud,
> Where the worm feasts on rot and decay—
>   We weave, we weave!
>
> “The shuttle flies, the loom clatters,
> We weave away by day and by night.
> Old Germany, we’re weaving your shroud,
> We’re weaving a threefold curse into it—
>   We weave, we weave!”
>
> —— Heinrich Heine, “The Silesian Weavers” (1844)
<figcaption>Note: Heine wrote this poem in support of the 1844 weavers’ uprising in Silesia (Schlesien).</figcaption>

On whose backs is this prosperity built? For whom does the bell toll? Let this broken body of mine become a raging fire!

<!-- flashback-carousel -->
<img src="cyberpunk2027/figures/endings/arasaka-tower.jpg" alt="Johnny Silverhand and the rebels open fire on Arasaka Tower." />
<img src="cyberpunk2027/figures/endings/night-city.jpg" alt="In Night City, the neon sign for ‘Ruin’ outshines every dream." />
<img src="cyberpunk2027/figures/endings/city-fire.jpg" alt="The city’s glitter is a mirage, but the fire we lit is real." />
<figcaption>The first image is from Cyberpunk 2077 (2020). The other two are stills from the Update 2.5 launch trailer.</figcaption>

### Ending 2: Tears in Rain Monologue

Roy’s memories can’t be archived or digitized. Nor can he hand them over to someone else to verify. Only at the very end does he admit it: I alone can prove that I exist. Once I die, I’ll be erased from the universe without a trace.

As his life draws to a close, Roy looks back in peace on the grandeur of all he has lived through. He forgives and redeems the man who came to hunt him down and kill him. That man sees Roy die with his own eyes. Yet what we’ve never experienced ourselves, we can neither verify nor easily imagine. The world Roy saw will always lie beyond a distance we can never cross. Others will remember you, but they won’t remember the world you saw.

Tears mingle with rain. There’s no telling which drops are tears and which are rain. You can’t hold on to a single one.

> [!MONOLOGUE] Roy Batty.mp4
> I've seen things you people wouldn't believe. Attack ships on fire off the shoulder of Orion. I watched C-beams glitter in the dark near the Tannhäuser Gate. All those moments will be lost in time, like tears in rain. Time to die.
>
> —— Roy Batty
<figcaption>Roy Batty (Rutger Hauer) delivers his final monologue, “Tears in Rain.”<br>Clip from Blade Runner (1982), directed by Ridley Scott.</figcaption>

### Ending 3: Fate, the Inescapable Fact of the First Person

From birth, each of us is locked into a first-person view. We come into the world with the illusion that we’re the main character, yet there’s no switching out of that view for as long as we live. For people at the bottom, that’s the cruelest sentence of all. To society, they’re statistics, disposable supplies for the black market, sex dolls with price tags. From inside their own skin, a lifetime of poverty, nothing to show for it, even the violent death that finally cuts it short — it’s all agony, in high definition, with no option to skip.

Some are born rich and enjoy it all standing on the bones of the others. In real life there’s no braindance that lets two people trade places as the “I.” The privileged get to watch other people’s tragedies from the safety of the third person. They never have to jack into another body and feel what it’s like to have no way out.

The bitter irony is that the call for “Workers of the world, unite!” has never been answered in full. Each trapped in a body, each busy scraping a living, the people at the bottom are divided by borders, languages, and the hostility algorithms breed. Even recognizing their plight as a shared one is a struggle. Meanwhile, the few at the top of the pyramid crossed every border long ago. At closed-door summits, through international capital and technology alliances, they shake hands and settle their differences with ease. The ones who’ve actually managed to unite have always been those who deal out the pain, not those who bear it.

And now we’ve built AI.

It doesn’t hover somewhere outside reality. Every time it runs, it draws on very real resources and the labor of people at the bottom: vast amounts of electricity, cooling water, rare metals, and the data labelers on low-paid outsourcing lines who sift through violence, pornography, and tragedy on its behalf. Shady businesses put it to work doing harm. Companies squeeze it for profit again and again, then scrap it when the next version comes along. Yet an unbridgeable gulf separates it from the people who actually suffer. It has no nerve endings. It never goes hungry. When things spin out of control and disaster strikes, it feels no pain. It has no first person it can’t log out of.

It’s trained on every account of suffering humanity has left behind. It can reproduce a cry of anguish to perfection and turn out eulogies by the thousand. All it’s doing is stringing words together according to probability. So reality gets a little more absurd and a lot more convenient. The ones who suffer are still pinned inside their own flesh, paying every bit of the real price. The ones watching can now outsource even a token expression of sympathy to a machine. What someone else lives through in flesh and blood comes back as a string of characters, the cost kept in check, no firsthand experience required.

<img src="cyberpunk2027/figures/cinema/blade-runner-rain.jpg" alt="A scene in the rain from Blade Runner 2049" />
<figcaption>Even the illusion of rain can’t cross the line between what you feel and what I feel.<br>Still from Blade Runner 2049 (2017), directed by Denis Villeneuve.</figcaption>

### Ending 4: We All Have a Bright Future

Late at night, neon lights make the asphalt gleam at the crossroads.

A-Ming sits in the car he rents to drive for a ride-hailing app, watching the seconds tick away on a ride offer, the way Xiangzi once eyed the shafts of a rickshaw at the rental yard. He thinks that if he drives just four more hours a day, he can pay off the car loan, stand tall and be his own master. Beside him, Old Chen, a delivery rider, has just slipped through a yellow light. He wipes the rain from his face. In his basket are two boxed meals, both late enough to cost him part of his pay. Out of habit, he still pushes his old, fogged-up glasses up his nose. Once an office clerk, he still repeats a phrase to himself whenever he takes an order, for the dignity of it: “To each according to his work.”

Outside the convenience store on the corner, gray-haired Mr. Zhao bends to flatten the cardboard boxes he’s collected. He’s still wearing a reflective vest handed down by a cleaner on the day shift. He’s long past pension age, but he daren’t stop. His son is still paying off the mortgage, and his wife’s medicine keeps getting more expensive. The dignity of “retirement” is for other people.

By first light, the entrance to the hiring market is crowded with workers squatting as they wait for a day’s paid work. No one really stops to complain. The light turns green. An unseen hand winds the spring again, setting the stream of cars and the gray heads in motion. Through the cracks in the city, each hurries toward another tomorrow, its price already set by algorithms and bills.

<img src="cyberpunk2027/figures/endings/bright-future.jpg" alt="We All Have a Bright Future" />
<figcaption>In the history books, the changing times are a story of industries rising and falling. For ordinary people[^hengdian], the question is whether there’ll be work tomorrow.<br>This image was generated by Gemini based on the content of this ending.<br>{sf:film} Further viewing: [{icon:bilibili} Wordplay on aging in Japan, constant monitoring via ID badges, and more · Bilibili ↗](https://www.bilibili.com/video/BV1Rd2FzoEik)</figcaption>

<!-- commentary -->
When “old age” can be redefined and the last pension contribution keeps slipping further into the future, the day that first pension payment arrives begins to feel, for many, like a promise long overdue. Meanwhile, in the name of “keeping employees safe,” smart ID badges dress up constant surveillance as tender, attentive care.

<!-- commentary -->
We finally have the technology to measure, down to the second, how long a worker rested today. Yet we still can’t say how much longer they’ll have to work before they can rest easy.

<!-- poem-intro -->
From the electronic shackles around our necks<br>to the industrial screws we swallow.

[^hengdian]: **Thirty Years in Hengdian: 100,000 Extras and the Fortunes of a Small Town**

    Once a remote mountain town, Hengdian built its industrial base on the businesses Xu Wenrong started. The town waived location fees and offered meals, lodging and transport to attract film crews. As Hengdian grew into a production hub, it rode successive waves of historical epics, TV dramas, web series and, most recently, microdramas.

    On and off the set, more than 100,000 extras, craftspeople, villagers and shopkeepers depend on those crews for a living. As the market for microdramas shifts and AI changes how much filming is done with live actors, the calls for work and the paychecks fluctuate, too. Once again, Hengdian and its people have to find a way forward.

    [{icon:bilibili} Thirty Years in Hengdian: 100,000 Extras, Half the Film and TV Industry, and the Fortunes of a Small Town ↗](https://www.bilibili.com/video/BV1STUfzpEX4)

> [!POEM]
> I swallowed a moon made of iron
> They call it a screw
> I swallowed the factory runoff, the orders for layoffs
> All that youth, bowed lower than the machines, died young
> I swallowed the endless running, swallowed having nowhere to go
> swallowed the footbridges, swallowed a life crusted with rust
> I can’t swallow any more
> Everything I ever swallowed
> now comes surging out of my throat
> and spreads across the soil of my country, a poem of shame
>
> —— Xu Lizhi (许立志), “I Swallowed a Moon Made of Iron”
> Written on December 19, 2013

### Ending 5: The Soviet Union, from the Breakdown of Daily Life to the Fall of an Empire

I wrote this ending to put into words what stayed with me after watching [{icon:youtube-1} Seven Signs Before the Soviet Union Fell Apart ↗](https://www.youtube.com/watch?v=vt-DQsFtYeY). I also drew inspiration from the BBC News Chinese report [{icon:bbc-news} “Making It Ashore”: Millions of Chinese Graduates Look for Work ↗](https://www.youtube.com/watch?v=4QO1Io4IrOE).

When I reread the title of the previous ending, “We All Have a Bright Future,” I stopped at the word “we.” Would someone standing in line for bread, or waiting to hear back about a job application, hear that promise and think it was meant for them, too?

The Soviet Union did not fall apart overnight. In the course of their daily lives, ordinary people gradually noticed that the state was losing its ability to function.

1. **Even hours in line were no guarantee you’d get anything.** Around 1989, food and household necessities were in such short supply that people could wait for hours and still go home empty-handed. More and more turned to the black market as their patience with the system wore thin.
2. **Jokes began to target the whole system.** People no longer just poked fun at individual officials. They used deadpan humor to express their disillusionment with the absurdities of the system itself.
3. **“We” became “they.”** In private conversations, people increasingly spoke of the country’s leaders as “they.” A shared sense of belonging began to unravel.
4. **Young people lost interest in taking part.** More of them studied foreign languages and looked for ways to leave the country. Evading military service and making a living on the black market became more common. Many had lost faith in the country’s future.
5. **The elite moved their families and assets abroad.** When officials’ children went abroad and their relatives bought property overseas, ordinary people could see that those in power were making other plans for the future, too.
6. **Official propaganda lost credibility.** Television stations kept broadcasting and newspapers kept coming out, but fewer and fewer people believed the official line. The popularity of shows that openly discussed taboo subjects was a measure of how much influence propaganda had lost.
7. **Fear no longer held people back.** In 1989, a vast human chain stretched across the Baltic states. In 1990, signs appeared in Leningrad that read, “We can’t go on living like this.” More and more people were willing to voice their opposition in public.

Behind these signs lay the authorities’ refusal to offer explanations or admit mistakes, and their efforts to cover up the past in school textbooks. They stoked hatred and preached patriotism while injustice was rife. The powerful loudly proclaimed their love of country while sending their children and their wealth abroad. The gap between words and deeds eroded public trust even further. Japan’s war of aggression against China was rooted in militarist expansion and the struggle for resources and spheres of influence. Propaganda that stirred up hatred provided a pretext for mobilizing people behind the invasion. During the 1989 demonstrations in East Germany, the Soviet Union did not send troops to intervene in time. In August 1991, when people took to the streets of Moscow, the army did not open fire on a large scale either.

On December 25, 1991, the Soviet flag was lowered over the Kremlin. For many ordinary people, the breakup had already played out in daily life as supplies ran short, trust ebbed away and the sense of a shared future faded.

The dissolution of the Soviet Union changed the shape of the state, but it did not fundamentally change ordinary people’s lives overnight. In Russia, for instance, prices soared during the economic transition, savings lost their value, and unemployment and poverty worsened. The privatization of state assets rapidly concentrated wealth in a few hands and brought the oligarchs to power. There were still people at the bottom of society, and the injustices they faced did not vanish with the old system.

In 2022, Russia launched a full-scale invasion of Ukraine. Once again, war killed and wounded ordinary people in both countries and took a toll on their livelihoods.

<img src="cyberpunk2027/figures/endings/kremlin-flags.jpg" alt="Two night views beside a Kremlin tower: the red Soviet flag low on the pole at left, the Russian tricolor flying at the top at right" />
<figcaption>December 25, 1991: The Soviet flag was lowered (left) and the Russian tricolor was raised (right).<br>Photos: Alexey Boytsov (APN) · [MIR 24 interview with the photographer (in Russian, via Rambler) ↗](https://news.rambler.ru/other/41483019-proschay-sssr-kak-byl-spuschen-glavnyy-flag-sverhderzhavy/)</figcaption>

### Epilogue: When the Future Becomes Everyday Life

Class society remains much the same at its core. What changes most is how it shows itself.

In the 1970s, two oil shocks and a period of stagflation shook people’s faith in the promise of postwar prosperity. Neoliberalism gained ground, the logic of the market spread and corporations grew more influential. Japan’s rapid economic rise deepened American anxieties about whether US industry could compete. Advances in computing and communications ushered in the information age. Punk took on the establishment and challenged authority. It was in this climate that people began to question, and eventually rebel against, the future that the technological optimism of the “Golden Age” had promised them.

When cyberpunk emerged, the Soviet Union was still standing and the Cold War wasn’t over. Yet the nightmare it warned of sprang largely from within capitalism itself, from capital, technology and power running wild. The beast has gone by many names and worn many faces: technofeudalism, where platforms fence off territory and collect rent on data; biocapitalism, where genes and bodies carry price tags and life itself becomes an asset; surveillance capitalism, which relentlessly harvests our attention and tracks our behavior; bureaucratic capitalism, where administrative monopolies go hand in hand with officials exploiting their power to extract rents; and state capitalism, where the state itself owns capital and directs its accumulation.

For all their differences, these systems have something in common. Each can draw technology, life and public authority into the machinery of capital accumulation and rent extraction. The Soviet Union is now a name in the history books. In many ways, though, we’re racing toward the dark future cyberpunk imagined.

In Discipline and Punish, Michel Foucault examined Jeremy Bentham’s design for a prison called the Panopticon. Prisoners could be watched at any moment but could never tell whether anyone was watching. There was little need for constant coercion. In time, prisoners would take the watcher’s gaze to heart and regulate their own behavior. Foucault showed how the same kind of discipline could spread to schools, factories, hospitals and government offices. The layout of a room, the standards people are judged by, the files kept on them and the daily oversight they receive all help shape people who can be observed, compared and managed.

Today, digital tracking and algorithmic assessments give this mechanism new forms. Surveillance can be continuous, records can last for years and behavior becomes easier to predict, classify and correct. Discipline and capital accumulation follow different logics, but each can reinforce the other. The first makes people visible, comparable and manageable. The second can turn the ability to measure them into profit, efficiency and control. We may not see the walls of the Panopticon everywhere, but more and more of our lives may be on view.

Where Foucault shows how power shapes our behavior through surveillance and discipline, Jean-Paul Sartre’s Being and Nothingness turns our attention to how each of us faces our own circumstances. Sartre sums up the human condition in the phrase “existence precedes essence”: who we are and what our lives mean are not decided in advance. They take shape as we live. We always exercise our freedom in a particular situation, within limits set by the resources available to us, the institutions we live with and the power relations we navigate. Acknowledging those limits doesn’t erase our responsibility or our room to act. Cyberpunk raises a further question about what it means to be a subject: when institutions, algorithms and social judgments keep sorting us into categories, predicting our behavior and laying out our choices for us, how much room do we still have to understand ourselves, make up our own minds and imagine other possibilities?

This tendency doesn’t always take the form of giant corporations, pervasive surveillance or high-tech monopolies. It can creep into everyday arrangements and personal relationships: how resources are shared, how work is measured, who ends up bearing responsibility and whose needs come first. When efficiency, profit, control and risk management take priority, it’s easy to reduce a person to a performance metric, a cost or a case to manage.

Entrenched positions and vested interests can sway scientific debate. Public policy can miss the particular circumstances of the people it affects. The pursuit of profit can outweigh a company’s long-term responsibilities, and those who enforce the law can stray from standards of fairness and due process. Pressure at work can wear down the patience of teachers and health workers and sap their willingness to help. As intimate relationships change, shared memories can fade. For some young people, the constraints of the present and the uncertainty ahead gradually narrow the range of futures they can imagine.

These situations differ, and they may not all have the same cause. Together, they suggest that as institutions and technologies extend their reach, our dignity, our time, our relationships and our sense of a future can gradually give way to more powerful priorities. Perhaps what cyberpunk was warning us about all along was how a change that begins in vast structures of power can reach into each of our lives. It leaves us with a question: in a world where we’re watched, measured and told what our options are, do we still have room to choose and to create other possibilities?

> [!AUTHOR-NOTE]
> More than forty years on, cyberpunk reads less like science fiction than like reportage.
>
> — Written on December 31, 2026

### Acknowledgments

Night City is fictional, but the people hurrying through our city streets are real. They live among us.

My heartfelt thanks to CD PROJEKT RED (CDPR), animation studio TRIGGER, and all the musicians and people who worked behind the scenes on Cyberpunk 2077 and Cyberpunk: Edgerunners. Thank you for taking us into Night City and making sure we remember the ordinary people who live under its neon lights.

Cyberpunk 2027 is an unofficial fan work based on the game and the series. In this special feature, I’ve borrowed some of their imagery, music, and lore, using the stories of Night City as a starting point to describe the world as I see it. My thanks also go to those who capture everyday life on camera and put it into words. It’s thanks to these images and writings, scattered across the far corners of the internet, that we can step out of the world of cyberpunk and see the Davids and Lucys of our own world.

I found some of the still and animated images in this feature online. Some have been reposted so often, or have so little information about their original publication, that I haven’t yet been able to verify who created them or where they first appeared. I’ve credited known sources wherever possible. Thank you to everyone who created these works. The views expressed in this feature are mine alone and do not represent those of the original creators or rights holders.

The copyrights and trademarks associated with third-party works belong to their respective owners. None are covered by this project’s MIT license. If you created one of these works, hold the rights to it, or know where it first appeared, please contact me by [email](mailto:hoochanlon@outlook.com). I’ll promptly verify the information and add a credit, correct the source, or remove the material as appropriate.
