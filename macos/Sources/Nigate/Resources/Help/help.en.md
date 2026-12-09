# Nigate Guide

## About and safety

Nigate is a native macOS app built with Swift and SwiftUI, requiring macOS 14 or later. It discovers NTFS partitions through macOS disk services and uses MacFUSE with `ntfs-3g` for read-write mounting.

Mounting, repairing, and formatting can affect disk data. Back up important files first; do not disconnect a drive or force-quit the app during transfers. `ntfsfix` handles only a limited set of NTFS issues and is not a replacement for Windows `chkdsk`.

The app does not disable Gatekeeper or change global security settings. When installing MacFUSE or a system extension, follow the prompts shown by macOS and verify that the installation source is trusted.

## First use and dependencies

1. Open **Dependencies** and select **Check Dependencies** to review macOS, Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g`, and optional `fswatch`.
2. Read-write mounting requires macOS 14 or later, MacFUSE, and `ntfs-3g`. The dependency list describes the purpose and requirement status of each other component.
3. **Install All Dependencies** installs any missing Xcode Command Line Tools, Homebrew, MacFUSE, `ntfs-3g`, and optional `fswatch`, skipping what is already present. macOS may show an installer window and ask for a password. Approve the MacFUSE system extension only as prompted by macOS.
4. After installation or approval, check dependencies again. NTFS read-write mounting and related actions are unavailable until MacFUSE and `ntfs-3g` are ready. If macOS says the app is damaged, or you need to enable file system extensions or approve a kernel extension, see the next sections.

## Essential Mac Knowledge

### Remove quarantine for one app vs disable Gatekeeper globally

#### “The file is damaged, move it to the Trash”

Because [Apple gates software that has been transferred](https://developer.apple.com/developer-id/), a downloaded app may show “this software is damaged and should be moved to the Trash”. Choose Cancel.

![](images/1.png)

In **App → Terminal**, run this command to remove the quarantine:

```bash
xattr -cr /Applications/nigate.app
```

![](images/2.png)

Follow the screenshot.

![](images/3.png)

#### Allow apps from anywhere

Disable Gatekeeper globally by running:

```bash
sudo spctl --master-disable
```

When you see `Globally disabling the assessment system needs to be confirmed in System Settings.`, follow the screenshot.

![](images/4.png)

#### Summary

`xattr -cr`: scoped allow, precise and safer — it only unblocks this app. (⭐⭐⭐⭐⭐ preferred)

`spctl --master-disable`: global off, high risk — it opens the Mac’s security gate completely. (⭐⭐⭐ not recommended, but usable for IT professionals)

### Allow third-party kernel extensions

When the System Extension Blocked dialog appears, open **Privacy & Security** in System Settings and allow the system extension from “Benjamin Fleischer”.

![](images/bc-3.png)

In the Security area of Privacy & Security, click to enable the system extension.

![](images/bc-1.png)

You are then asked to shut down and enter Recovery. Click **Shut Down**, then continue with the Disable SIP steps below.

![](images/bc-2.png)

### Disable SIP

SIP stands for System Integrity Protection. It limits even the root account’s control of the system (also called Rootless). SIP is enabled by default. As shown below, it is clearly on.

![](images/6.png)

After shutting down, press and hold the power button until **Loading startup options** appears.

![](images/7.gif)

Keep holding the power button.

![](images/8.png)

You can release the power button now.

![](images/9.png)

Select an account, click **Next**, then enter the Mac password.

![](images/10.png)

Click **Options** and continue.

![](images/11.png)

From the menu bar, choose **Utilities → Startup Security Utility**.

![](images/12.png)

Alternatively, open Terminal and run `csrutil disable`, then restart (method 2).

Continue with method 1: click **Security Policy**.

![](images/13.png)

Set the policy to **Reduced Security**, enable **Allow user management of kernel extensions from identified developers**, then confirm.

![](images/14.png)

In Terminal, run `csrutil status` to see whether SIP is disable or enable.

![](images/15.png)

### Enable file system extensions

In **General** settings, open **Login Items & Extensions → Extensions → By Category → File System Extensions**. Then click the information icon for that item, or run the command below to jump there, and enable ntfs-3g (if present), macFUSE, and related options.

```shell
open "x-apple.systempreferences:com.apple.ExtensionsPreferences?extensionPointIdentifier=com.apple.fskit.fsmodule"
```

![](images/5.png)

## Devices and operations

After connecting an NTFS drive, Nigate scans it and lists recognized volumes on **NTFS Devices**. Each card shows the volume name, device identifier, mount point, and available/total capacity. Select **Refresh** to scan again. The batch controls can mount, restore read-only mode, unmount, or eject eligible devices.

### Icon guide

- **Navigation**: the puzzle piece opens Dependencies, the drive opens NTFS Devices, the question mark opens Help, and the gear opens Settings.
- **Title bar**: the coffee cup cycles sleep-prevention modes; long-press the shield for 3 seconds to toggle status protection; the power symbol quits, the heart opens Support the Author, the information symbol opens About, and the sun/moon switches appearance.
- **Status dot**: The title bar and the menu-bar icon use the same colors. Green means every mounted device is read-write; orange means every mounted device is read-only; gray means nothing is mounted, including when no NTFS device is recognized or only unmounted volumes remain. When more than one state is present, the dot is split into equal slices from left to right in a fixed order: green (read-write), orange (read-only), then gray (unmounted). The split is not sized by device count. If a core dependency is missing, the title-bar dot is red.
- **Device actions**: the circular arrow refreshes; the pencil mounts read-write; the eye restores read-only; the eject symbol unmounts; the drive with an X ejects the device; the wrench and screwdriver repair; the text cursor renames; the internal drive formats; and the curved arrow resets. A device-card drive icon and status label are green for read-write, orange for read-only, and gray for unmounted. Action icons are accompanied by text labels.

- **Read-only**: Files can be read but not changed. Windows Fast Startup or hibernation can leave a filesystem in an unsafe state; fully shut Windows down before reconnecting the drive to your Mac.
- **Read-write mount**: Select **Read-Write** and authorize the administrator operation. Nigate unmounts the existing volume before mounting it through `ntfs-3g`. Close apps that are using the volume first.
- **Restore read-only**: Removes the read-write mount and asks macOS to mount the volume read-only. A manual choice temporarily prevents auto-mount from changing it back.
- **Unmount**: Removes the filesystem mount while leaving the device connected. Refresh the device list to mount it again.
- **Eject**: Asks macOS to eject the device. Wait for the system operation to succeed before disconnecting it. Close apps that are using the drive first.
- **Reset**: Intended for device-busy issues. Nigate unmounts the partition, runs `ntfsfix`, then attempts to mount it read-only. Administrator authorization is required, and repairs carry data risk.
- **Repair**: Runs `ntfsfix` for limited filesystem repairs, then attempts to restore the previous mount mode. If it fails, note the error and avoid repeated repair attempts on important data.
- **Rename**: Enter a new volume label. Nigate unmounts the device, updates the NTFS label and partition name, then restores the previous read-only or read-write mode. The name must contain 1–32 characters and cannot include `\\ / : * ? " < > |`. Do not transfer files during this operation.

### Unmount vs. eject

| Action | Filesystem mount | Device connection | Use again |
| --- | --- | --- | --- |
| Unmount | Removed | Remains connected | Refresh, then mount again |
| Eject | Removed with the device | System asked to disconnect it | Reconnect the device |

Unmounting is not the same as safely disconnecting a drive. Use **Eject** and wait for confirmation before unplugging.

## Formatting

Formatting erases every partition and all data on the entire disk. It cannot be undone. Nigate recreates the whole disk with a GPT partition map and an NTFS filesystem; it does not merely clear the selected volume. Back up first and verify the target drive and its capacity.

For safety, formatting is allowed only when macOS confirms that the target is an external physical whole disk, not the startup disk, and not internal, virtual, an image, or synthesized. Device, partition, and protocol information must be present and consistent. Missing, unknown, or conflicting information blocks formatting. Do not disconnect the drive, shut down, or force-quit the app while formatting.

## Automatic read-write mounting

Nigate processes NTFS volumes that are **already mounted and currently read-only** when it scans, remounting them read-write. The window does not need to be open. Unmounted, already read-write, or unrecognized devices are not candidates. Automatic mounting may request administrator authorization.

After you manually restore read-only mode or use **Reset**, the device is marked as manually read-only for the current connection, so it will not immediately change back. A later manual read-write mount clears that choice.

## Sleep prevention and status protection

Click the title-bar coffee-cup icon to cycle through **Allow Sleep → Never Sleep → Smart Prevent Sleep → Allow Sleep**. Smart Prevent Sleep is the default. Status protection locks this control.

- **Allow Sleep**: Nigate does not prevent system sleep.
- **Never Sleep**: Continuously prevents idle sleep, including when the drive is idle. Use it for long-running work.
- **Smart Prevent Sleep**: Monitors mounted disks only. Sleep is prevented while disk activity is detected and allowed again about 20 seconds after activity stops. With no mounted disks, sleep is not continuously prevented.

Sleep prevention stops when the app quits. Long-press the title-bar shield for 3 seconds to enable or remove status protection. This helps prevent accidental changes; it does not protect disks from failure or data loss.

## Settings

The **Settings** page controls whether the administrator password is remembered until you quit, launch at login, the startup page, interface language, appearance, and button hover hints. Hover hints are off by default. The password stays in memory for this session only and is not stored in Keychain. You can turn this off or forget the password at any time.

Closing the window keeps Nigate in the menu bar instead of quitting. Use the menu-bar icon to reopen the window or manage NTFS devices. Language and appearance choices are saved automatically. Sleep prevention can also be controlled from the title bar.

## Troubleshooting

### Why is my volume read-only?

macOS mounts NTFS read-only by default. Make sure MacFUSE and `ntfs-3g` are ready on the Dependencies page, then select **Read-Write**. If Windows Fast Startup or hibernation was used, reconnect the drive to Windows and fully shut it down first.

### Mount fails or times out

Recheck dependencies, close other apps using the drive, and verify administrator authorization. An unclean Windows shutdown can also leave the filesystem inconsistent. After a timeout, refresh the device list before trying again; do not repeatedly retry during file transfers.

### `Resource busy` error

Close Finder windows and apps using the volume, then select **Reset** on the device card. Nigate unmounts the partition, runs `ntfsfix`, and attempts a read-only remount. Administrator authorization is required. Back up important data first. If it still fails, record the error and seek support rather than running destructive terminal commands against an uncertain disk identifier.

### `umount: Operation not permitted` even with the correct password

This is not a wrong password. Read-write mounting first unmounts the existing volume. On newer macOS releases, `sudo umount` is often denied by Disk Arbitration; Nigate then uses `diskutil unmount`. If it still fails:

1. Close Finder windows and apps using the disk.
2. Allow Nigate to access **Removable Volumes** under **System Settings → Privacy & Security**.
3. If needed, also grant **Full Disk Access**, then fully quit and reopen Nigate.
4. Enter your Mac login password, not your iCloud password or a separate lock-screen PIN.

### Repair did not restore read-write access

`ntfsfix` has limited capabilities and may repair only some metadata. Check the drive in Windows with administrator privileges using `chkdsk`. If important data is inaccessible, stop writing to the drive and prioritize data recovery.

### MacFUSE is outdated or its extension is blocked after a macOS update

Expand MacFUSE on the Dependencies page and follow the upgrade steps there. Approve the verified extension under **System Settings → Privacy & Security**. Labels vary by macOS release. Do not leave Gatekeeper disabled; if a documented step requires a temporary security change, follow its warning and restore the setting immediately afterward. If an Apple silicon Mac still cannot load the kernel extension, see **Disable SIP** above.

### Where is my device after unmounting?

Unmounting only removes the filesystem mount; the device remains connected. Refresh the device list to mount it again. Use **Eject** before disconnecting it.

For more help, see the [troubleshooting center](https://github.com/hoochanlon/Free-NTFS-for-Mac/issues/9). When reporting an issue, include the macOS version, device details, operation, and full error message; never include passwords or personal file contents.
