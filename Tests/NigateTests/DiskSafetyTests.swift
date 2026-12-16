import XCTest
@testable import Nigate

final class DiskSafetyTests: XCTestCase {
    func testPartitionAndWholeDiskBoundaries() {
        XCTAssertTrue(DiskSafety.isPartition("/dev/disk4s2"))
        XCTAssertFalse(DiskSafety.isPartition("/dev/disk4"))
        XCTAssertTrue(DiskSafety.isWholeDisk("/dev/disk4"))
        XCTAssertFalse(DiskSafety.isWholeDisk("/dev/disk4s2"))
        XCTAssertTrue(DiskSafety.isMountableNode("/dev/disk4s2"))
        XCTAssertTrue(DiskSafety.isMountableNode("/dev/disk8"))
        XCTAssertFalse(DiskSafety.isMountableNode("/dev/rdisk8"))
        XCTAssertFalse(DiskSafety.isMountableNode("/dev/disk8s1s1"))
        XCTAssertEqual(DiskSafety.parentDiskPath("/dev/disk4s2"), "/dev/disk4")
        XCTAssertEqual(DiskSafety.parentDiskPath("/dev/disk8"), "/dev/disk8")
    }

    func testDeviceNodePresentRejectsMissingAndInvalidPaths() {
        XCTAssertFalse(DiskSafety.deviceNodePresent("/dev/disk99999s1"))
        XCTAssertFalse(DiskSafety.deviceNodePresent("/dev/rdisk0"))
        XCTAssertFalse(DiskSafety.deviceNodePresent("/tmp/not-a-disk"))
    }

    func testPhysicalRemovalMatchesWholeDiskAndSinglePartition() {
        XCTAssertTrue(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4s2", disappearedBSDName: "disk4s2"))
        XCTAssertTrue(DiskSafety.isRemovedByDisappearance(deviceDisk: "/dev/disk4s2", disappearedBSDName: "disk4s2"))
        XCTAssertTrue(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4s1", disappearedBSDName: "disk4"))
        XCTAssertTrue(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4s2", disappearedBSDName: "disk4"))
        XCTAssertTrue(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4", disappearedBSDName: "disk4"))
        // 同盘另一分区消失，不误伤
        XCTAssertFalse(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4s1", disappearedBSDName: "disk4s2"))
        XCTAssertFalse(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk5s1", disappearedBSDName: "disk4"))
        XCTAssertFalse(DiskSafety.isRemovedByDisappearance(deviceDisk: "disk4s2", disappearedBSDName: ""))
    }

    func testMountMarkerPathAndClear() {
        let path = DiskSafety.mountMarkerPath(disk: "disk9s1")
        XCTAssertEqual(path, "/tmp/ntfs_mounted_disk9s1")
        XCTAssertEqual(DiskSafety.mountMarkerPath(disk: "/dev/disk9s1"), path)
        try? FileManager.default.removeItem(atPath: path)
        _ = FileManager.default.createFile(atPath: path, contents: Data())
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
        DiskSafety.clearMountMarker(disk: "disk9s1")
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testWholeDiskVolumeIdentifierFromDiskutilList() {
        XCTAssertEqual(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "0:               Windows_NTFS 移动临时存储            *32.0 GB    disk8"
            ),
            "disk8"
        )
        XCTAssertEqual(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "0:      NTFS                     Untitled             16.0 GB    disk12"
            ),
            "disk12"
        )
        XCTAssertNil(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "0:     FDisk_partition_scheme                        *32.0 GB    disk8"
            )
        )
        XCTAssertNil(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "0:      GUID_partition_scheme                        *500.1 GB   disk0"
            )
        )
        XCTAssertNil(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "1:               Windows_NTFS SanDisk 32G            32.0 GB    disk4s2"
            )
        )
        XCTAssertNil(
            DiskSafety.wholeDiskVolumeIdentifier(
                inListRow: "2:                 Apple_APFS Container disk3         500 GB     disk0s2"
            )
        )
    }

    func testNTFSListProbeRowUsesTypeNotVolumeName() {
        XCTAssertTrue(DiskSafety.isNTFSListProbeRow(
            "1:               Windows_NTFS 新加卷                  68.5 GB    disk4s1"
        ))
        XCTAssertTrue(DiskSafety.isNTFSListProbeRow(
            "2:       Microsoft Basic Data Backup                  63.8 GB    disk5s2"
        ))
        XCTAssertTrue(DiskSafety.isNTFSListProbeRow(
            "1:                        NTFS Untitled               16.0 GB    disk12s1"
        ))
        XCTAssertTrue(DiskSafety.isNTFSListProbeRow(
            "2: xNTFS Backup                 disk6s2"
        ))
        XCTAssertTrue(DiskSafety.isNTFSListProbeRow(
            "1:                       0x07                         32.0 GB    disk9s1"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "1:                APFS Volume My NTFS Backup          1.0 GB     disk3s7"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "2:                 Apple_APFS Container disk3         245.1 GB   disk0s2"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "1:                        EFI EFI                     209.7 MB   disk5s1"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "3:                       0xEF                         33.6 MB    disk4s3"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "3:                      ExFAT Other                   1.0 GB     disk5s3"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "0:      GUID_partition_scheme                        *251.0 GB   disk0"
        ))
        XCTAssertFalse(DiskSafety.isNTFSListProbeRow(
            "#:                       TYPE NAME                    SIZE       IDENTIFIER"
        ))
    }

    func testAuxiliaryPartitionContentIgnoresEFIAndReserved() {
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("EFI"))
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("0xEF"))
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("Microsoft Reserved"))
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("Apple_APFS_Recovery"))
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("Linux Swap"))
        XCTAssertTrue(DiskSafety.isAuxiliaryPartitionContent("0x82"))
        XCTAssertFalse(DiskSafety.isAuxiliaryPartitionContent("0x83"))
        XCTAssertFalse(DiskSafety.isAuxiliaryPartitionContent("Windows_NTFS"))
        XCTAssertFalse(DiskSafety.isAuxiliaryPartitionContent("ExFAT"))
        XCTAssertFalse(DiskSafety.isAuxiliaryPartitionContent("Microsoft Basic Data"))
    }

    func testPartitionContentIsNotNTFSIdentity() {
        XCTAssertNil(DiskSafety.volumeFilesystem(fromPartitionContent: "Windows_NTFS"))
        XCTAssertNil(DiskSafety.volumeFilesystem(fromPartitionContent: "Microsoft Basic Data"))
        XCTAssertNil(DiskSafety.volumeFilesystem(fromPartitionContent: "0x07"))
        XCTAssertEqual(DiskSafety.volumeFilesystem(fromPartitionContent: "0x83"), "Linux")
        XCTAssertEqual(
            DiskSafety.volumeFilesystem(fromPartitionContent: "0FC63DAF-8483-4772-8E79-3D69D8477DE4"),
            "Linux"
        )
        XCTAssertEqual(DiskSafety.volumeFilesystem(fromToken: "linux"), "Linux")
        XCTAssertNil(DiskSafety.volumeFilesystem(fromToken: "Unknown"))
        XCTAssertEqual(DiskSafety.volumeFilesystem(fromPartitionContent: "ExFAT"), "ExFAT")
        XCTAssertEqual(DiskSafety.volumeFilesystem(fromToken: "exfat"), "ExFAT")
        XCTAssertEqual(DiskSafety.volumeFilesystem(fromToken: "xntfs"), "NTFS")
        XCTAssertEqual(
            DiskSafety.volumeFilesystem(fromInfo: "File System Personality:  ExFAT\nPartition Type:  Windows_NTFS\n"),
            "ExFAT"
        )
    }

    func testListProbeIdentifiersSkipNonNTFSTypes() {
        let listing = """
        /dev/disk0 (internal, physical):
           #:                       TYPE NAME                    SIZE       IDENTIFIER
           0:      GUID_partition_scheme                        *251.0 GB   disk0
           1:             Apple_APFS_ISC Container disk1         524.3 MB   disk0s1
           2:                 Apple_APFS Container disk3         245.1 GB   disk0s2
           3:        Apple_APFS_Recovery Container disk2         5.4 GB     disk0s3

        /dev/disk3 (synthesized):
           #:                       TYPE NAME                    SIZE       IDENTIFIER
           0:      APFS Container Scheme -                      +245.1 GB   disk3
           1:                APFS Volume Macintosh HD - Data     184.2 GB   disk3s1
           2:                APFS Volume Macintosh HD            13.7 GB    disk3s3
           3:              APFS Snapshot com.apple.os.update-... 13.7 GB    disk3s3s1
           4:                APFS Volume My NTFS Backup          1.0 GB     disk3s7

        /dev/disk4 (external, physical):
           #:                       TYPE NAME                    SIZE       IDENTIFIER
           0:     FDisk_partition_scheme                        *123.1 GB   disk4
           1:               Windows_NTFS 新加卷                  68.5 GB    disk4s1
           2:               Windows_NTFS 新加卷                  54.5 GB    disk4s2
           3:                       0xEF                         33.6 MB    disk4s3

        /dev/disk5 (external, physical):
           #:                       TYPE NAME                    SIZE       IDENTIFIER
           0:      GUID_partition_scheme                        *64.0 GB    disk5
           1:                        EFI EFI                     209.7 MB   disk5s1
           2:       Microsoft Basic Data Backup                  63.8 GB    disk5s2
           3:                      ExFAT Other                   1.0 GB     disk5s3

        /dev/disk8 (external, physical):
           #:                       TYPE NAME                    SIZE       IDENTIFIER
           0:               Windows_NTFS 移动临时存储            *32.0 GB    disk8
        """
        XCTAssertEqual(
            DiskSafety.listProbeIdentifiers(from: listing),
            ["disk4s1", "disk4s2", "disk5s2", "disk8"]
        )
    }

    func testNTFSFilesystemRecognizesFilesystemIdentityWithoutPartitionTypeFalsePositives() {
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("File System Personality: xntfs"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("File System Personality: Unknown (xntfs)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("Format: Unknown (xntfs)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("格式: 未知 (xntfs)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("File System Personality: NTFS"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("Type (Bundle): ntfs-3g"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("Format: NTFS-3g (macFUSE)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("/dev/disk4s2 on /Volumes/Backup (xntfs, local, read-only)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("/dev/disk8 on /Volumes/移动临时存储 (ntfs, local, read-only)"))
        XCTAssertTrue(DiskSafety.isNTFSFilesystem("/dev/disk8 on /Volumes/移动临时存储 (xntfs, local, read-only)"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("Partition Type: Windows_NTFS"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("Volume Name: Unknown (xntfs)"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("卷名: 未知 (xntfs)"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("File System Personality: Unknown (exFAT)"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("Volume Name: My NTFS Backup"))
        XCTAssertFalse(DiskSafety.isNTFSFilesystem("File System Personality: exFAT"))
    }

    func testEmptyVolumeNameDoesNotConsumeMountedStatus() {
        for status in ["No", "Yes"] {
            let info = "   Volume Name:   \t\n   Mounted:       \(status)\n"
            XCTAssertNil(DiskSafety.field(info, "Volume Name"))
            XCTAssertEqual(DiskSafety.field(info, "Mounted"), status)
        }
        XCTAssertNil(DiskSafety.field("Volume Name:\r\nMounted: Yes", "Volume Name"))
    }

    func testVolumeNamePreservesLiteralLabels() {
        for label in ["No", "Yes", "Mounted No", "备份: 2026"] {
            let info = "   Volume Name:\t\(label)  \n   Mounted: No"
            XCTAssertEqual(DiskSafety.field(info, "Volume Name"), label)
        }
    }

    func testNTFSVolumeInfoRequiresFilesystemIdentity() {
        let ventoy = """
        Device Identifier:        disk5s1
        Volume Name:              Ventoy
        File System Personality:  ExFAT
        Type (Bundle):            exfat
        Partition Type:           Windows_NTFS
        """
        XCTAssertFalse(DiskSafety.isNTFSVolumeInfo(ventoy))

        let plainNTFS = """
        Device Identifier:        disk4s1
        File System Personality:  NTFS
        Partition Type:           Microsoft Basic Data
        """
        XCTAssertTrue(DiskSafety.isNTFSVolumeInfo(plainNTFS))

        let xntfs = """
        Device Identifier:        disk4s1
        File System Personality:  Unknown (xntfs)
        Partition Type:           Microsoft Basic Data
        """
        let ntfs3g = """
        Device Identifier:        disk4s2
        Format:                   NTFS-3g (macFUSE)
        Partition Type:           Microsoft Basic Data
        """
        XCTAssertTrue(DiskSafety.isNTFSVolumeInfo(ntfs3g))
        XCTAssertTrue(DiskSafety.isNTFSVolumeInfo(xntfs))
    }

    func testEjectOnlyAcceptsRetainedCandidateWhileStillUnmountedWithMatchingUUID() {
        let device = NTFSDevice(
            disk: "disk5s2", devicePath: "/dev/disk5s2", volume: "", volumeName: "toshiba 32",
            volumeUuid: "volume-uuid", partitionUuid: "partition-uuid", isReadOnly: true,
            options: "", isMounted: false, isUnmounted: true, canFormat: false, capacity: nil
        )
        let info = """
        Device Identifier:        disk5s2
        Mounted:                  No
        File System Personality:  MS-DOS (FAT)
        """
        let retained = info + "\nDisk / Partition UUID: partition-uuid"
        XCTAssertFalse(DiskSafety.isSameKnownVolume(device, devicePath: device.devicePath, info: retained))
        XCTAssertTrue(DiskSafety.canEjectUnmountedCandidate(device, info: retained))
        XCTAssertTrue(DiskSafety.canEjectUnmountedCandidate(device, info: info + "\nVolume UUID: volume-uuid"))
        XCTAssertFalse(DiskSafety.canEjectUnmountedCandidate(device, info: info))
        XCTAssertFalse(DiskSafety.canEjectUnmountedCandidate(device, info: retained + "\nVolume UUID: other"))
        XCTAssertFalse(DiskSafety.canEjectUnmountedCandidate(
            device, info: retained.replacingOccurrences(of: "No", with: "Yes")
        ))
        XCTAssertFalse(DiskSafety.canEjectUnmountedCandidate(
            device, info: retained.replacingOccurrences(of: "disk5s2", with: "disk6s2")
        ))
    }

    func testBatchEjectValidatesAllPartitionsButRunsOncePerDisk() throws {
        func volume(_ disk: String) -> NTFSDevice {
            NTFSDevice(
                disk: disk, devicePath: "/dev/\(disk)", volume: "/Volumes/\(disk)", volumeName: disk,
                volumeUuid: disk, partitionUuid: nil, isReadOnly: true, options: "",
                isMounted: true, isUnmounted: false, canFormat: false, capacity: nil
            )
        }
        let first = volume("disk5s1"), sibling = volume("disk5s2"), other = volume("disk6s1")
        let volumes = [first, other, sibling]
        let batch = try XCTUnwrap(DeviceBatch(.eject, devices: volumes))
        XCTAssertEqual(batch.targets, volumes)
        XCTAssertEqual(batch.validatedTargets(in: volumes), [first, other])
        var changed = sibling
        changed.volumeUuid = "replacement"
        XCTAssertNil(batch.validatedTargets(in: [first, other, changed]))
        let unmount = try XCTUnwrap(DeviceBatch(.unmount, devices: volumes))
        XCTAssertEqual(unmount.validatedTargets(in: volumes), volumes)
    }

    func testKnownNTFSVolumeRequiresMatchingDeviceAndUUID() {
        let known = NTFSDevice(
            disk: "disk4s2",
            devicePath: "/dev/disk4s2",
            volume: "",
            volumeName: "Backup",
            volumeUuid: "volume-uuid",
            partitionUuid: "partition-uuid",
            isReadOnly: true,
            options: "",
            isMounted: false,
            isUnmounted: true,
            canFormat: false,
            capacity: nil
        )
        let sameVolume = """
        Device Identifier:        disk4s2
        Volume UUID:              volume-uuid
        File System Personality:  Unknown
        """
        let changedVolume = sameVolume.replacingOccurrences(of: "volume-uuid", with: "different-uuid")
        let missingUUID = """
        Device Identifier:        disk4s2
        File System Personality:  Unknown
        """
        let partitionUUIDOnly = """
        Device Identifier:        disk4s2
        Disk / Partition UUID:    partition-uuid
        File System Personality:  Unknown
        """
        let changedPartitionUUID = partitionUUIDOnly.replacingOccurrences(of: "partition-uuid", with: "different-partition-uuid")
        let mountedUUIDs = """
        Device Identifier:        disk4s2
        Volume UUID:              volume-uuid
        Disk / Partition UUID:    partition-uuid
        File System Personality:  Unknown
        """
        let knownFAT = """
        Device Identifier:        disk4s2
        Volume UUID:              volume-uuid
        File System Personality:  MS-DOS (FAT)
        """
        let changedFATVolume = knownFAT.replacingOccurrences(of: "volume-uuid", with: "different-uuid")

        XCTAssertTrue(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: sameVolume))
        XCTAssertTrue(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: partitionUUIDOnly))
        XCTAssertTrue(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: mountedUUIDs))
        XCTAssertTrue(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: missingUUID))
        XCTAssertFalse(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: knownFAT))
        XCTAssertTrue(DiskSafety.canRetainUnmountedNTFSCandidate(known, devicePath: "/dev/disk4s2", info: knownFAT))
        XCTAssertFalse(DiskSafety.canRetainUnmountedNTFSCandidate(known, devicePath: "/dev/disk4s2", info: changedFATVolume))
        var mountedKnown = known
        mountedKnown.isUnmounted = false
        XCTAssertFalse(DiskSafety.canRetainUnmountedNTFSCandidate(mountedKnown, devicePath: "/dev/disk4s2", info: knownFAT))
        var noUUIDKnown = known
        noUUIDKnown.volumeUuid = nil
        noUUIDKnown.partitionUuid = nil
        XCTAssertFalse(DiskSafety.canRetainUnmountedNTFSCandidate(noUUIDKnown, devicePath: "/dev/disk4s2", info: knownFAT))
        XCTAssertTrue(DiskSafety.requiresUnmountedNTFSProbe(known, devicePath: "/dev/disk4s2", info: knownFAT))
        XCTAssertFalse(DiskSafety.requiresUnmountedNTFSProbe(known, devicePath: "/dev/disk4s2", info: changedFATVolume))
        XCTAssertFalse(DiskSafety.requiresUnmountedNTFSProbe(mountedKnown, devicePath: "/dev/disk4s2", info: knownFAT))
        XCTAssertFalse(DiskSafety.requiresUnmountedNTFSProbe(known, devicePath: "/dev/disk4s2", info: sameVolume.replacingOccurrences(of: "Unknown", with: "NTFS")))
        XCTAssertFalse(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: changedPartitionUUID))
        XCTAssertFalse(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: changedFATVolume))
        XCTAssertFalse(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s1", info: sameVolume))
        XCTAssertFalse(DiskSafety.isSameKnownVolume(known, devicePath: "/dev/disk4s2", info: changedVolume))

        var withoutVolumeUUID = known
        withoutVolumeUUID.volumeUuid = nil
        XCTAssertFalse(DiskSafety.isSameKnownVolume(withoutVolumeUUID, devicePath: "/dev/disk4s2", info: knownFAT))
    }

    func testResolvedVolumeUUIDRetainsKnownIdentityWhenScanTemporarilyOmitsIt() {
        XCTAssertEqual(DeviceScanner.resolvedVolumeUUID(scanned: nil, known: "volume-uuid"), "volume-uuid")
        XCTAssertEqual(DeviceScanner.resolvedVolumeUUID(scanned: "", known: "volume-uuid"), "volume-uuid")
        XCTAssertEqual(DeviceScanner.resolvedVolumeUUID(scanned: "new-volume-uuid", known: "volume-uuid"), "new-volume-uuid")
        XCTAssertNil(DeviceScanner.resolvedVolumeUUID(scanned: nil, known: nil))
    }

    func testConfirmedFuseMountAcceptsIdentityOrTrustedMarker() {
        let mountOutput = """
        /dev/disk40s1 on /Volumes/Samsung USB (macfuse, local, nodev, synchronous, noatime)
        /dev/disk41s2 on /Volumes/SanDisk 32G (macfuse, local, nodev, synchronous, noatime)
        /dev/disk42s1 on /Volumes/Other (macfuse, local)
        /dev/disk43s1 on /Volumes/Legacy (macfuse, local, allow_other)
        /dev/disk44s1 on /Volumes/PreviouslyMounted (macfuse, local, allow_other)
        /dev/disk45s1 on /Volumes/NTFS3G (macfuse, local, allow_other)
        """
        let ventoy = """
        Device Identifier:        disk40s1
        File System Personality:  ExFAT
        Type (Bundle):            exfat
        Partition Type:           Windows_NTFS
        """
        let basicData = """
        Device Identifier:        disk41s2
        File System Personality:  MS-DOS
        Type (Bundle):            msdos
        Partition Type:           Microsoft Basic Data
        """
        let nonNTFS = """
        Device Identifier:        disk42s1
        File System Personality:  APFS
        Partition Type:           Apple_APFS
        """
        let ntfs = """
        Device Identifier:        disk43s1
        File System Personality:  Unknown (xntfs)
        Partition Type:           Microsoft Basic Data
        """
        let previouslyMounted = """
        Device Identifier:        disk44s1
        File System Personality:  ExFAT
        Type (Bundle):            exfat
        Partition Type:           Windows_NTFS
        """
        let ntfs3g = """
        Device Identifier:        disk45s1
        Format:                   NTFS-3g (macFUSE)
        Partition Type:           Microsoft Basic Data
        """

        XCTAssertTrue(DiskSafety.isKnownNonNTFSVolumeInfo(ventoy))
        XCTAssertTrue(DiskSafety.isKnownNonNTFSVolumeInfo(basicData))
        XCTAssertTrue(DiskSafety.isKnownNonNTFSVolumeInfo(nonNTFS))

        XCTAssertFalse(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: ventoy,
            devicePath: "/dev/disk40s1",
            mountPoint: "/Volumes/Samsung USB"
        ))
        XCTAssertFalse(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: basicData,
            devicePath: "/dev/disk41s2",
            mountPoint: "/Volumes/SanDisk 32G"
        ))
        XCTAssertFalse(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: nonNTFS,
            devicePath: "/dev/disk42s1",
            mountPoint: "/Volumes/Other"
        ))
        XCTAssertTrue(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: ntfs,
            devicePath: "/dev/disk43s1",
            mountPoint: "/Volumes/Legacy"
        ))
        XCTAssertTrue(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: ntfs3g,
            devicePath: "/dev/disk45s1",
            mountPoint: "/Volumes/NTFS3G"
        ))

        let markerPath = "/tmp/ntfs_mounted_disk44s1"
        try? FileManager.default.removeItem(atPath: markerPath)
        _ = FileManager.default.createFile(atPath: markerPath, contents: Data())
        defer { try? FileManager.default.removeItem(atPath: markerPath) }
        XCTAssertTrue(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: previouslyMounted,
            devicePath: "/dev/disk44s1",
            mountPoint: "/Volumes/PreviouslyMounted"
        ))

        XCTAssertFalse(DiskSafety.isConfirmedNTFSFuseMount(
            mountOutput,
            deviceInfo: ntfs,
            devicePath: "/dev/disk43s1",
            mountPoint: "/Volumes/Wrong"
        ))
    }

    func testMountTableParsesReadOnlyFromKernelOptionsOnly() {
        let rw = MountTable.parseLine(
            "/dev/disk4s1 on /Volumes/Samsung USB (macfuse, local, nodev, synchronous, noatime, allow_other)"
        )
        let ro = MountTable.parseLine(
            "/dev/disk5s2 on /Volumes/Backup (xntfs, local, nodev, nosuid, read-only, noowners)"
        )
        let spaced = MountTable.parseLine(
            "/dev/disk7s1 on /Volumes/My Volume (Name) (macfuse, local, allow_other)"
        )

        XCTAssertEqual(rw?.devicePath, "/dev/disk4s1")
        XCTAssertEqual(rw?.mountPoint, "/Volumes/Samsung USB")
        XCTAssertEqual(rw?.driver, "macfuse")
        XCTAssertFalse(rw?.isReadOnly ?? true)
        XCTAssertTrue(rw?.isFUSE ?? false)

        XCTAssertEqual(ro?.driver, "xntfs")
        XCTAssertTrue(ro?.isReadOnly ?? false)
        XCTAssertFalse(ro?.isFUSE ?? true)

        // 卷名含括号时，选项组仍取行尾
        XCTAssertEqual(spaced?.mountPoint, "/Volumes/My Volume (Name)")
        XCTAssertEqual(spaced?.driver, "macfuse")
        XCTAssertFalse(spaced?.isReadOnly ?? true)
    }

    func testMountTableReadOnlyOnlyRejectsSiblingReadWriteRow() {
        let mounts = MountTable.parse("""
        /dev/disk5s2 on /Volumes/新加卷 1 (xntfs, local, nodev, nosuid, read-only, noowners)
        /dev/disk5s2 on /Volumes/新加卷 1 (macfuse, local, nodev, synchronous, noatime, allow_other)
        /dev/disk5s1 on /Volumes/新加卷 (xntfs, local, nodev, nosuid, read-only, noowners)
        """)
        XCTAssertEqual(MountTable.rows(for: "/dev/disk5s2", in: mounts).count, 2)
        XCTAssertFalse(MountTable.isReadOnlyOnly(devicePath: "/dev/disk5s2", mounts: mounts))
        XCTAssertTrue(MountTable.hasReadWrite(devicePath: "/dev/disk5s2", mounts: mounts))
        XCTAssertTrue(MountTable.isReadOnlyOnly(devicePath: "/dev/disk5s1", mounts: mounts))
        XCTAssertFalse(MountTable.hasReadWrite(devicePath: "/dev/disk5s1", mounts: mounts))
        XCTAssertFalse(MountTable.isReadOnlyOnly(devicePath: "/dev/disk9s1", mounts: mounts))
    }

    func testMountedXNTFSRequiresExactDeviceAndMountPoint() {
        let mountOutput = "/dev/disk5s2 on /Volumes/Backup (xntfs, local, nodev, nosuid, read-only, noowners)"

        XCTAssertTrue(DiskSafety.isMountedXNTFSFilesystem(
            mountOutput,
            devicePath: "/dev/disk5s2",
            mountPoint: "/Volumes/Backup"
        ))
        XCTAssertFalse(DiskSafety.isMountedXNTFSFilesystem(
            mountOutput,
            devicePath: "/dev/disk5s1",
            mountPoint: "/Volumes/Backup"
        ))
        XCTAssertFalse(DiskSafety.isMountedXNTFSFilesystem(
            mountOutput,
            devicePath: "/dev/disk5s2",
            mountPoint: "/Volumes/Other"
        ))
        XCTAssertFalse(DiskSafety.isMountedXNTFSFilesystem(
            "/dev/disk5s2 on /Volumes/Backup (msdos, local)",
            devicePath: "/dev/disk5s2",
            mountPoint: "/Volumes/Backup"
        ))
        XCTAssertFalse(DiskSafety.isMountedXNTFSFilesystem(
            "/dev/disk5s2 on /Volumes/Backup (ntfs, local)",
            devicePath: "/dev/disk5s2",
            mountPoint: "/Volumes/Backup"
        ))
        XCTAssertFalse(DiskSafety.isMountedXNTFSFilesystem(
            mountOutput,
            devicePath: "/dev/disk5",
            mountPoint: "/Volumes/Backup"
        ))
        XCTAssertTrue(DiskSafety.isMountedXNTFSFilesystem(
            "/dev/disk8 on /Volumes/移动临时存储 (xntfs, local, nodev, nosuid, read-only, noowners)",
            devicePath: "/dev/disk8",
            mountPoint: "/Volumes/移动临时存储"
        ))
        XCTAssertTrue(DiskSafety.isConfirmedNTFSFuseMount(
            "/dev/disk8 on /Volumes/移动临时存储 (ntfs-3g, local, allow_other)",
            deviceInfo: """
            Device Identifier:        disk8
            File System Personality:  NTFS
            Whole:                    Yes
            """,
            devicePath: "/dev/disk8",
            mountPoint: "/Volumes/移动临时存储"
        ))
    }

    func testUUIDlessNTFSPartitionGetsStableFormatIdentity() {
        let info = """
        Device Identifier:         disk4s1
        Volume Name:               新加卷
        Partition Type:            Windows_NTFS
        Protocol:                  USB
        Partition Offset:          1,048,576 Bytes (2048 512-Byte-Device-Blocks)
        Disk Size:                 68.5 GB (68,499,275,776 Bytes)
        """
        let identity = DiskSafety.formatIdentity(from: info)

        XCTAssertEqual(identity?.deviceIdentifier, "disk4s1")
        XCTAssertEqual(identity?.partitionOffset, 1_048_576)
        XCTAssertEqual(identity?.diskSize, 68_499_275_776)
        XCTAssertEqual(identity?.partitionType, "Windows_NTFS")
        XCTAssertEqual(identity?.volumeName, "新加卷")
        XCTAssertEqual(identity?.protocolName, "USB")
        XCTAssertTrue(DiskSafety.matchesFormatIdentity(identity, info: info))
        XCTAssertFalse(DiskSafety.matchesFormatIdentity(identity, info: info.replacingOccurrences(
            of: "1,048,576 Bytes",
            with: "1,048,577 Bytes"
        )))
        XCTAssertFalse(DiskSafety.matchesFormatIdentity(identity, info: info.replacingOccurrences(
            of: "disk4s1",
            with: "disk4s2"
        )))
    }

    func testFormatIdentityRejectsIncompleteOrNonPartitionInfo() {
        XCTAssertNil(DiskSafety.formatIdentity(from: """
        Device Identifier:         disk4s1
        Volume Name:               新加卷
        Protocol:                  USB
        """))
        XCTAssertNil(DiskSafety.formatIdentity(from: """
        Device Identifier:         disk4
        Volume Name:               Not applicable (no file system)
        Partition Offset:          1,048,576 Bytes
        Disk Size:                 68,499,275,776 Bytes
        Partition Type:            Windows_NTFS
        Protocol:                  USB
        """))
    }

    func testFormattingRequiresExternalWholeDisk() {
        // 旧式：带 Internal=No
        let legacy = """
        Device Identifier:        disk4
        Device Location:         External
        Whole:                    Yes
        Internal:                 No
        Virtual:                  No
        Protocol:                 USB
        """

        // 新版 macOS 外接 USB 常见：无 Internal 字段，有 Removable Media
        let modernUSB = """
        Device Identifier:         disk4
        Device Node:               /dev/disk4
        Whole:                     Yes
        Part of Whole:             disk4
        Protocol:                  USB
        Device Location:           External
        Removable Media:           Removable
        Virtual:                   No
        """

        XCTAssertTrue(DiskSafety.isExternalFormattable(
            parentInfo: legacy,
            bootWholeDiskId: "disk1",
            parentDiskId: "disk4"
        ))
        XCTAssertTrue(DiskSafety.isExternalFormattable(
            parentInfo: modernUSB,
            bootWholeDiskId: "disk0",
            parentDiskId: "disk4"
        ))
        XCTAssertFalse(DiskSafety.isExternalFormattable(
            parentInfo: legacy,
            bootWholeDiskId: "disk4",
            parentDiskId: "disk4"
        ))
        XCTAssertFalse(DiskSafety.isExternalFormattable(
            parentInfo: legacy.replacingOccurrences(of: "Device Identifier:        disk4", with: "Device Identifier:        disk5"),
            bootWholeDiskId: "disk1",
            parentDiskId: "disk4"
        ))
    }

    func testFormattingRejectsInternalVirtualAndNonWholeDisk() {
        let internalDisk = """
        Device Identifier:        disk0
        Whole:                    Yes
        Internal:                 Yes
        Device Location:         Internal
        Virtual:                  No
        Protocol:                 SATA
        """
        let virtualDisk = """
        Device Identifier:        disk4
        Whole:                    Yes
        Internal:                 No
        Virtual:                  Yes
        Device Location:         External
        Protocol:                 Disk Image
        """
        let partition = """
        Device Identifier:        disk4s1
        Whole:                    No
        Internal:                 No
        Device Location:         External
        Virtual:                  No
        Protocol:                 USB
        """
        let incompleteInfo = """
        Device Identifier:        disk4
        Whole:                    Yes
        Protocol:                 USB
        """

        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: internalDisk, bootWholeDiskId: "disk1", parentDiskId: "disk0"))
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: virtualDisk, bootWholeDiskId: "disk1", parentDiskId: "disk4"))
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: partition, bootWholeDiskId: "disk1", parentDiskId: "disk4"))
        // 无 External / Removable 时不可格式化
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: incompleteInfo, bootWholeDiskId: "disk1", parentDiskId: "disk4"))
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: "", bootWholeDiskId: "disk1", parentDiskId: "disk4"))
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: incompleteInfo, bootWholeDiskId: "", parentDiskId: "disk4"))
        XCTAssertFalse(DiskSafety.isExternalFormattable(parentInfo: incompleteInfo, bootWholeDiskId: "disk1", parentDiskId: "not-a-disk"))
    }

    func testParentDiskIdStripsNestedAPFSSuffixes() {
        XCTAssertEqual(DiskSafety.parentDiskId("disk4s1"), "disk4")
        XCTAssertEqual(DiskSafety.parentDiskId("/dev/disk5s2"), "disk5")
        XCTAssertEqual(DiskSafety.parentDiskId("disk3s3s1"), "disk3")
        XCTAssertEqual(DiskSafety.parentDiskId("disk0"), "disk0")
    }

    func testBootWholeDiskIdPrefersPhysicalStore() {
        let bootSnapshot = """
        Device Identifier:         disk3s3s1
        Whole:                     No
        Part of Whole:             disk3
        APFS Physical Store:       disk0s2
        Device Location:           Internal
        """
        XCTAssertEqual(DiskSafety.bootWholeDiskId(fromBootInfo: bootSnapshot), "disk0")

        let plain = """
        Device Identifier:         disk2s1
        Part of Whole:             disk2
        """
        XCTAssertEqual(DiskSafety.bootWholeDiskId(fromBootInfo: plain), "disk2")
    }

    func testMissingOrNonExternalDeviceTagsCannotBeFormatted() {
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: nil))
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: "USB"))
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: "external, virtual"))
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: "external"))
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: "not external, physical"))
        XCTAssertFalse(DiskSafety.canFormat(fromListTags: "external, physical, synthesized"))
        XCTAssertTrue(DiskSafety.canFormat(fromListTags: "external, physical"))
    }

    func testDataPartitionMustBelongToConfirmedWholeDisk() {
        let listing = """
        /dev/disk4 (external, physical):
           1: EFI EFI                     disk4s1
           2: Microsoft Basic Data Backup disk4s2
        /dev/disk5 (disk image):
           1: Microsoft Basic Data Other  disk5s1
        """
        let xntfsListing = """
        /dev/disk6 (external, physical):
           1: EFI EFI                     disk6s1
           2: xNTFS Backup                 disk6s2
        """

        XCTAssertEqual(DiskSafety.dataPartition(fromListOutput: listing, parent: "/dev/disk4"), "/dev/disk4s2")
        XCTAssertEqual(DiskSafety.dataPartition(fromListOutput: xntfsListing, parent: "/dev/disk6"), "/dev/disk6s2")
        XCTAssertNil(DiskSafety.dataPartition(fromListOutput: listing, parent: "/dev/disk5"))
        XCTAssertNil(DiskSafety.dataPartition(fromListOutput: listing, parent: "/dev/disk6"))
        XCTAssertNil(DiskSafety.dataPartition(fromListOutput: listing, parent: "/dev/disk4s2"))
    }

    func testVolumeNameSanitizationIsBounded() {
        let name = DiskSafety.sanitizeVolumeName("  backup:/*?  ")
        XCTAssertEqual(name, "backup")
        XCTAssertLessThanOrEqual(name.count, 32)
    }

    func testPlaceholderVolumeNameMatchesDiskutilWholeDiskCopy() {
        XCTAssertTrue(DiskSafety.isPlaceholderVolumeName("Not applicable (no file system)"))
        XCTAssertTrue(DiskSafety.isPlaceholderVolumeName("Not applicable"))
        XCTAssertTrue(DiskSafety.isPlaceholderVolumeName("不适用（无文件系统）"))
        XCTAssertTrue(DiskSafety.isPlaceholderVolumeName("none"))
        XCTAssertTrue(DiskSafety.isPlaceholderVolumeName(""))
        XCTAssertFalse(DiskSafety.isPlaceholderVolumeName("新加卷"))
        XCTAssertFalse(DiskSafety.isPlaceholderVolumeName("Ventoy"))
    }
}
