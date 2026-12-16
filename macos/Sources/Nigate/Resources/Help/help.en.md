# Nigate Guide

## Chapter 1. Getting started

Start with what Nigate does and the risks involved, then check that dependencies are ready.

### About and safety

Nigate is a native macOS app built with Swift and SwiftUI, requiring macOS 14 or later. It discovers NTFS partitions through macOS disk services and uses MacFUSE with `ntfs-3g` for read-write mounting.

> [!IMPORTANT]
> Mounting, repairing, and formatting can affect disk data. Back up important files first; do not disconnect a drive or force-quit the app during transfers. `ntfsfix` handles only a limited set of NTFS issues and is not a replacement for Windows `chkdsk`.

The app does not disable Gatekeeper or change global security settings. When installing MacFUSE or a system extension, follow the prompts shown by macOS and verify that the installation source is trusted.

### First use and dependencies

1. Open **Dependencies** and select **Check Dependencies** to review macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g`, and optional `fswatch`.
2. Read-write mounting requires macOS 14 or later, MacFUSE, and `ntfs-3g`. The dependency list describes the purpose and requirement status of each other component.
3. **Install All Dependencies** installs any missing Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g`, and optional `fswatch`, skipping what is already present. macOS may show an installer window and ask for a password. Approve the MacFUSE system extension only as prompted by macOS.
4. After installation or approval, check dependencies again. NTFS read-write mounting and related actions are unavailable until MacFUSE and `ntfs-3g` are ready. If macOS says the app is damaged, or you need to enable file system extensions or approve a kernel extension, see the next sections.

## Chapter 2. Preparing your Mac

### Remove quarantine for one app vs disable Gatekeeper globally

#### “The file is damaged, move it to the Trash”

Because [Apple gates software that has been transferred](https://developer.apple.com/developer-id/), a downloaded app may show “this software is damaged and should be moved to the Trash”. Choose Cancel.

![](images/1.jpg)

In **App → Terminal**, run this command to remove the quarantine:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.jpg)

Follow the screenshot.

![](images/3.jpg)

#### Allow apps from anywhere

Disable Gatekeeper globally by running:

```bash
sudo spctl --master-disable
```

When you see `Globally disabling the assessment system needs to be confirmed in System Settings.`, follow the screenshot.

![](images/4.jpg)

#### Summary

`xattr -cr`: scoped allow, precise and safer — it only unblocks this app. (⭐⭐⭐⭐⭐ preferred)

`spctl --master-disable`: global off, high risk — it opens the Mac’s security gate completely. (⭐⭐⭐ not recommended, but usable for IT professionals)

### Allow third-party kernel extensions

When the System Extension Blocked dialog appears, open **Privacy & Security** in System Settings and allow the system extension from “Benjamin Fleischer”.

![](images/bc-3.jpg)

In the Security area of Privacy & Security, click to enable the system extension.

![](images/bc-1.jpg)

You are then asked to shut down and enter Recovery. Click **Shut Down**, then continue with the Disable SIP steps below.

![](images/bc-2.jpg)

### Disable SIP

SIP stands for System Integrity Protection. It limits even the root account’s control of the system (also called Rootless). SIP is enabled by default. As shown below, it is clearly on.

![](images/6.jpg)

After shutting down, press and hold the power button until **Loading startup options** appears.

![](images/7.gif)

Keep holding the power button.

![](images/8.jpg)

You can release the power button now.

![](images/9.jpg)

Select an account, click **Next**, then enter the Mac password.

![](images/10.jpg)

Click **Options** and continue.

![](images/11.jpg)

From the menu bar, choose **Utilities → Startup Security Utility**.

![](images/12.jpg)

Alternatively, open Terminal and run `csrutil disable`, then restart (method 2).

Continue with method 1: click **Security Policy**.

![](images/13.jpg)

Set the policy to **Reduced Security**, enable **Allow user management of kernel extensions from identified developers**, then confirm.

![](images/14.jpg)

In Terminal, run `csrutil status` to see whether SIP is disable or enable.

![](images/15.jpg)

### Enable file system extensions

In **General** settings, open **Login Items & Extensions → Extensions → By Category → File System Extensions**. Then click the information icon for that item, or run the command below to jump there, and enable ntfs-3g (if present), macFUSE, and related options.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.jpg)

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

## Chapter 4. Interface and status

The title bar, menu bar, and volume cards share the same icons and colors.

### Icon guide

**Navigation**

- {sf:puzzlepiece.extension} Dependencies
- {sf:externaldrive} NTFS Devices
- {sf:questionmark.circle} Help
- {sf:gearshape} Settings

**Title bar**

- {sf:cup.and.saucer.fill} Cycle sleep-prevention modes
- {sf:lock.shield} Toggle status protection (press and hold for 3 seconds)
- {sf:power} Quit
- {sf:heart.fill} Support
- {icon:cyber-eye} Cyber Eye
- {sf:info.circle} About
- {sf:sun.max.fill} Light appearance
- {sf:moon.fill} Dark appearance

**Status dot**: the small indicator next to the title.

- {sf:circle.fill:green} Green: all mounted volumes are read-write
- {sf:circle.fill:orange} Orange: all mounted volumes are read-only
- {sf:circle.fill:gray} Gray: nothing is mounted (no NTFS volumes recognized or all unmounted)
- {sf:circle.fill:red} Red: a core dependency is missing (title bar only; the menu-bar icon does not turn red for this)

Multiple states appear in equal-width segments from left to right: green, orange, then gray, regardless of volume count. Menu-bar coloring is described in the next section.

**Device actions**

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
- Cancel, dismiss the dialog, or close the window, and the ring stops.
- Confirm, and the ring stays until the whole-disk format finishes.

## Chapter 5. Using the volume list

After you connect a drive, Nigate displays one card per recognized NTFS volume on **NTFS Devices**. Each card shows the volume name, identifier, mount point, and available/total capacity. Select **Refresh** to scan again. Batch actions can mount eligible volumes, restore read-only mode, unmount volumes, or eject the devices that contain them.

### What each action does

- **Read-only**: Files can be read but not changed. Windows Fast Startup or hibernation can leave a filesystem in an unsafe state; fully shut Windows down before reconnecting the drive to your Mac.
- **Read-write mount**: Select **Read-Write** and authorize the administrator operation. Nigate unmounts the existing volume before mounting it through `ntfs-3g`. Close apps that are using the volume first.
- **Restore read-only**: Removes the read-write mount and asks macOS to mount the volume read-only. A manual choice temporarily prevents auto-mount from changing it back.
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

Nigate processes NTFS volumes that are **already mounted and currently read-only** when it scans, remounting them read-write. The window does not need to be open. Unmounted, already read-write, or unrecognized devices are not candidates. Automatic mounting may request administrator authorization.

**Restore read-only** changes the mount mode without repairing the volume. After you select it or a manual repair succeeds, the volume stays read-only for the current connection unless you select **Read-Write** manually.

## Chapter 6. App settings

Login launch, language, appearance, and sleep prevention are here.

### Settings

Under **General**, choose the interface language, set **Launch at Login**, and select the **Startup Tab**.

Under **Status and Hints**, you can turn **Dynamic Island Hints**, **Menu Bar Progress Ring**, and **Dynamic Menu Bar Status** on or off independently. The Dynamic Island shows progress and brief messages at the top of the main window. The ring is on by default. Turning it off hides only the menu bar ring.

Under **Operations & Safety**, turn on **Remember Password Until Quit** to reuse the administrator password for mounting and other actions. Nigate keeps it only in memory until you quit, never in Keychain. **Forget Password**, to the right of **Current Password**, is disabled when no password is cached. If you forget the password or turn off the switch, Nigate asks again the next time it needs authorization.

**Confirm Batch Actions** is also under **Operations & Safety**. It’s on by default and asks for confirmation only when multiple devices are involved. Several volumes on one device count as one device.

**Advanced** is collapsed by default. Click anywhere on the heading row to expand or collapse it. **Smart Sleep Prevention** controls only smart mode (teal). To select Never Sleep (coffee brown), click the coffee cup in the title bar.

**Mount Backend** defaults to `ntfs-3g` (Compatibility). FSKit requires macOS 15.4 or later with the Nigate FSKit extension installed and enabled. Even after you enable it in System Settings, you can’t select FSKit until the extension is ready.

Closing the window keeps Nigate in the menu bar instead of quitting. Use the menu-bar icon to reopen the window or manage NTFS devices. Language and appearance choices are saved automatically. Sleep prevention can also be controlled from the title bar.

**Custom Backgrounds**: Click {icon:cyber-eye} **Cyber Eye** in the top toolbar, then choose **Add Image or Video** in **Background Settings**. Each image can be up to 10 MB and each video up to 200 MB. You can have up to 11 custom backgrounds in total, excluding built-in backgrounds. The app won’t import an image twice if the file contents are identical, even if you rename it. At the limit, use **Delete Background** to remove an old custom background first.

To delete several backgrounds at once, click **Select Multiple** under **Custom Backgrounds**. Check the images or videos you want to delete, or click **Select All**. Click **Delete Selected** and confirm. Only the copies in the app are deleted. The original files stay intact.

### Sleep prevention and status protection

Click the title-bar coffee-cup icon to cycle through **Allow Sleep → Never Sleep → Smart Prevent Sleep → Allow Sleep**. Smart Prevent Sleep is the default. Status protection locks this control.

- **Allow Sleep**: Nigate does not prevent system sleep.
- **Never Sleep**: Continuously prevents idle sleep, including when the drive is idle. Use it for long-running work.
- **Smart Prevent Sleep**: Monitors mounted disks only. Sleep is prevented while disk activity is detected and allowed again about 20 seconds after activity stops. With no mounted disks, sleep is not continuously prevented.

Sleep prevention stops when the app quits. Long-press the title-bar shield for 3 seconds to enable or remove status protection. This helps prevent accidental changes; it does not protect disks from failure or data loss.

## Chapter 7. Troubleshooting

### Why is my volume read-only?

macOS mounts NTFS read-only by default. Make sure MacFUSE and `ntfs-3g` are ready on the Dependencies page, then select **Read-Write**. If Windows Fast Startup or hibernation was used, reconnect the drive to Windows and fully shut it down first.

### Mount fails or times out

Recheck dependencies, close other apps using the drive, and verify administrator authorization. An unclean Windows shutdown can also leave the filesystem inconsistent. After a timeout, refresh the device list before trying again; do not repeatedly retry during file transfers.

### `Resource busy` error

Close Finder windows and apps using the volume, then retry the original operation. If you suspect a filesystem problem, back up important data before selecting **Repair** on the device card and authorizing it as an administrator. If it still fails, record the error and seek support rather than running destructive terminal commands against an uncertain disk identifier.

### `umount: Operation not permitted` even with the correct password

This is not a wrong password. Read-write mounting first unmounts the existing volume. On newer macOS releases, `sudo umount` is often denied by Disk Arbitration; Nigate then uses `diskutil unmount`. If it still fails:

1. Close Finder windows and apps using the disk.
2. Allow Nigate to access **Removable Volumes** under **System Settings → Privacy & Security**.
3. If needed, also grant **Full Disk Access**, then fully quit and reopen Nigate.
4. Enter your Mac login password, not your iCloud password or a separate lock-screen PIN.

### Why is the volume read-only after repair?

This is expected after a successful manual repair. To write to the volume, select **Read-Write** manually. If that fails, note that `ntfsfix` has limited capabilities and may repair only some metadata. Check the drive in Windows with administrator privileges using `chkdsk`. If important data is inaccessible, stop writing to the drive and prioritize data recovery.

### MacFUSE is outdated or its extension is blocked after a macOS update

Expand MacFUSE on the Dependencies page and follow the upgrade steps there. Approve the verified extension under **System Settings → Privacy & Security**. Labels vary by macOS release. Do not leave Gatekeeper disabled; if a documented step requires a temporary security change, follow its warning and restore the setting immediately afterward. If an Apple silicon Mac still cannot load the kernel extension, see **Disable SIP** above.

### Where is my device after unmounting?

Unmounting only removes the filesystem mount; the device remains connected. Refresh the device list to mount it again. Use **Eject** before disconnecting it.

For more help, see the [troubleshooting center](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). When reporting an issue, include the macOS version, device details, operation, and full error message; never include passwords or personal file contents.

## Special Feature: Cyberpunk 2027

### Change Your Background with Cyber Eye

Click {icon:cyber-eye} **Cyber Eye** in the top toolbar to open **Background Settings**. To apply this skin, go to **Built-in Backgrounds** and select the night scene outlined in blue below. To use your own image or video as the background, click **Add Image or Video**.

![Cyber Eye skin preview](images/cyberpunk2027.jpg)

### As Soon as I Drop Off This Order

> [!CHAT-LEFT] David: Lucy, as soon as I drop off this order, I’ll get us a place at Country Garden.
> [!CHAT-RIGHT] Lucy: David, turn off auto-accept first.
> [!CHAT-SYSTEM] System: You have a new food delivery order. Please respond promptly.

![Street scene](images/street2027.jpg)

### Beyond Night City

In Night City, David has a Sandevistan. In the real world, all he has is an e-bike and a countdown timer breathing down his neck on every delivery.

In Night City, Lucy dreams of getting out of the city. In the real world, maybe all she hopes for is that her shift ends a little early today and her aching legs and feet hold out for the walk back to her rented room.

May David and Lucy make it to the moon together in this world.

### The Final Monologue

David Martinez never wanted to rule Night City. Not once. When he first gritted his teeth and had a Sandevistan jammed into his spine, all he wanted was to finish paying the tuition and rent his mom had worked herself to death trying to cover. Later, he took on one dangerous gig after another, risking his life just to save up enough to buy Lucy, the girl he loved, a ticket to the moon. He thought that if he ran fast enough, took enough punishment, and had the most expensive gear installed, he could claw his own way out of this city that ate people alive.

But it wasn’t until the very end, when Adam Smasher crushed him on the roof of Arasaka Tower, that he understood: on this track, the very rules of the race were written to make you go faster and faster, without end. For ordinary people, trying to win that game by pushing their bodies past their limits was a gamble that could only end one way. They’d lose everything.
