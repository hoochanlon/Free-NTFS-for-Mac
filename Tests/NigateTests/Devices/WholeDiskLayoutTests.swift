import XCTest
@testable import Nigate

private func writeLE32(_ data: inout Data, _ offset: Int, _ value: UInt32) {
    var le = value.littleEndian
    withUnsafeBytes(of: &le) { data.replaceSubrange(offset..<offset + 4, with: $0) }
}

final class WholeDiskLayoutTests: XCTestCase {
    func testAuxiliaryPartitionsDoNotMakeADiskMixed() {
        let ntfs = volume(disk: "disk5s2", name: "SanDisk")
        let layout = WholeDiskLayout.build(
            disk: "disk5",
            entries: [
                DiskListPartition(disk: "disk5s3", content: "EFI", volumeName: "EFI", mountPoint: ""),
                DiskListPartition(disk: "disk5s3", content: "0xEF", volumeName: "", mountPoint: ""),
                DiskListPartition(disk: "disk5s2", content: "Windows_NTFS", volumeName: "SanDisk", mountPoint: "/Volumes/SanDisk"),
                DiskListPartition(disk: "disk5s4", content: "Microsoft Reserved", volumeName: "", mountPoint: "")
            ],
            ntfs: [ntfs],
            neighbors: []
        )
        XCTAssertEqual(layout.partitions.map(\.disk), ["disk5s2"])
        XCTAssertFalse(layout.isMixed)
        XCTAssertNil(layout.mixedHint)
    }

    func testWindowsNTFSListTypeIsNotTreatedAsFilesystemIdentity() {
        let ntfs = volume(disk: "disk5s2", name: "SanDisk")
        let layout = WholeDiskLayout.build(
            disk: "disk5",
            entries: [
                DiskListPartition(disk: "disk5s1", content: "Windows_NTFS", volumeName: "Ventoy", mountPoint: "/Volumes/Ventoy"),
                DiskListPartition(disk: "disk5s2", content: "Windows_NTFS", volumeName: "SanDisk", mountPoint: "/Volumes/SanDisk"),
                DiskListPartition(disk: "disk5s3", content: "0xEF", volumeName: "", mountPoint: "")
            ],
            ntfs: [ntfs],
            neighbors: []
        )
        XCTAssertTrue(layout.isMixed)
        XCTAssertEqual(layout.nonNTFS.map(\.disk), ["disk5s1"])
        XCTAssertEqual(layout.nonNTFS.first?.filesystem, "unknown")
        XCTAssertEqual(layout.nonNTFS.first?.name, "Ventoy")
    }

    func testNeighborInfoOverridesAmbiguousPartitionContent() {
        let ntfs = volume(disk: "disk5s2", name: "SanDisk")
        let ventoy = DiskDataPartition(
            disk: "disk5s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true
        )
        let layout = WholeDiskLayout.build(
            disk: "disk5",
            entries: [
                DiskListPartition(disk: "disk5s1", content: "Windows_NTFS", volumeName: "Ventoy", mountPoint: "/Volumes/Ventoy"),
                DiskListPartition(disk: "disk5s2", content: "Windows_NTFS", volumeName: "SanDisk", mountPoint: "/Volumes/SanDisk")
            ],
            ntfs: [ntfs],
            neighbors: [ventoy]
        )
        XCTAssertEqual(layout.partitions.map(\.filesystem), ["ExFAT", "NTFS"])
        XCTAssertEqual(layout.mixedHint.map { _ in layout.neighborFilesystemLabels }, ["ExFAT"])
    }

    func testExplicitExFATPlistRowIsEnoughWithoutProbing() {
        let ntfs = volume(disk: "disk5s2", name: "SanDisk")
        let layout = WholeDiskLayout.build(
            disk: "disk5",
            entries: [
                DiskListPartition(disk: "disk5s1", content: "ExFAT", volumeName: "Ventoy", mountPoint: ""),
                DiskListPartition(disk: "disk5s2", content: "Microsoft Basic Data", volumeName: "SanDisk", mountPoint: "")
            ],
            ntfs: [ntfs],
            neighbors: []
        )
        XCTAssertEqual(layout.nonNTFS.map { "\($0.name):\($0.filesystem)" }, ["Ventoy:ExFAT"])
    }

    func testFromInfoSkipsPlaceholderWholeDisksAndEFI() {
        XCTAssertNil(DiskDataPartition.fromInfo("""
            Device Identifier:        disk5
            Volume Name:              Not applicable (no file system)
            Partition Type:           FDisk_partition_scheme
            """, disk: "disk5"))
        XCTAssertNil(DiskDataPartition.fromInfo("""
            Device Identifier:        disk5s3
            Volume Name:              EFI
            Partition Type:           EFI
            File System Personality:  MS-DOS FAT32
            """, disk: "disk5s3"))
        let ventoy = DiskDataPartition.fromInfo("""
            Device Identifier:        disk5s1
            Volume Name:              Ventoy
            Partition Type:           Microsoft Basic Data
            File System Personality:  ExFAT
            Mount Point:              /Volumes/Ventoy
            """, disk: "disk5s1")
        XCTAssertEqual(ventoy?.filesystem, "ExFAT")
        XCTAssertEqual(ventoy?.name, "Ventoy")
        XCTAssertEqual(ventoy?.isMounted, true)
        XCTAssertEqual(ventoy?.isNTFS, false)
    }

    func testLinuxSignaturesIdentifySpecificFormats() {
        XCTAssertEqual(LinuxFilesystemSignature.identify(extHeader(compat: 0)), "ext2")
        XCTAssertEqual(LinuxFilesystemSignature.identify(extHeader(compat: 0x04)), "ext3")
        XCTAssertEqual(LinuxFilesystemSignature.identify(extHeader(incompat: 0x40)), "ext4")
        XCTAssertEqual(LinuxFilesystemSignature.identify(xfsHeader()), "XFS")
        XCTAssertEqual(LinuxFilesystemSignature.identify(f2fsHeader()), "F2FS")
        XCTAssertEqual(LinuxFilesystemSignature.identify(btrfsHeader()), "btrfs")
        XCTAssertNil(LinuxFilesystemSignature.identify(Data(count: 512)))
        XCTAssertNil(LinuxFilesystemSignature.identify(blankHeader()))
        XCTAssertNil(LinuxFilesystemSignature.identify(blankHeader { data in
            data.replaceSubrange(0..<4, with: Data("XFSB".utf8))
            writeLE32(&data, 4, UInt32(4096).byteSwapped)
            data[0x438] = 0x53
            data[0x439] = 0xEF
        }))
        XCTAssertNil(LinuxFilesystemSignature.identify(blankHeader { data in
            data.replaceSubrange(3..<11, with: Data("NTFS    ".utf8))
            data[0x438] = 0x53
            data[0x439] = 0xEF
            writeLE32(&data, 0x400, 1_024)
            writeLE32(&data, 0x418, 2)
            writeLE32(&data, 0x420, 8_192)
        }))
    }

    func testRefiningKeepsLinuxUntilAHeaderCanBeRead() {
        let linux = DiskDataPartition(
            disk: "disk6s3", name: "Data", filesystem: "Linux", isNTFS: false, isMounted: false
        )
        XCTAssertEqual(linux.refiningFilesystem(readHeader: { _ in nil }).filesystem, "Linux")
        XCTAssertEqual(linux.refiningFilesystem(readHeader: { _ in blankHeader() }).filesystem, "unknown")
        XCTAssertEqual(linux.refiningFilesystem(readHeader: { _ in extHeader(incompat: 0x40) }).filesystem, "ext4")
        let exfat = DiskDataPartition(
            disk: "disk6s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true
        )
        XCTAssertEqual(exfat.refiningFilesystem(readHeader: { _ in blankHeader() }).filesystem, "ExFAT")
    }

    func testUnknownFilesystemBadgeUsesLocalizedLabel() {
        let previous = L10n.language
        L10n.apply(.en)
        defer { L10n.apply(previous) }
        let unknown = DiskDataPartition(
            disk: "disk6s3", name: "Data", filesystem: "unknown", isNTFS: false, isMounted: false
        )
        XCTAssertEqual(unknown.filesystemLabel, "Unknown")
        XCTAssertEqual(unknown.confirmationRow(), "• Data (disk6s3 · Unknown)")
        let layout = WholeDiskLayout.build(
            disk: "disk6",
            entries: [
                DiskListPartition(disk: "disk6s2", content: "Windows_NTFS", volumeName: "SanDisk", mountPoint: ""),
                DiskListPartition(disk: "disk6s3", content: "0x83", volumeName: "Data", mountPoint: "")
            ],
            ntfs: [volume(disk: "disk6s2", name: "SanDisk")],
            neighbors: []
        )
        XCTAssertEqual(layout.nonNTFS.map(\.filesystem), ["Linux"])
        let refined = layout.refining(readHeader: { _ in blankHeader() })
        XCTAssertEqual(refined.neighborFilesystemLabels, ["Unknown"])
        var ntfs = volume(disk: "disk6s2", name: "SanDisk")
        ntfs.diskLayout = refined
        guard case .disk(let group) = DeviceFleetStatus.cards(in: [ntfs], collapsed: []).first else {
            return XCTFail("mixed disk should keep a whole-disk card")
        }
        XCTAssertEqual(group.filesystemLabels, ["NTFS", "Unknown"])
    }

    func testScannerRefinesLinuxPartitionFromHeader() async throws {
        let previous = L10n.language
        L10n.apply(.en)
        defer { L10n.apply(previous) }
        let ntfs = volume(disk: "disk6s2", name: "SanDisk")
        let unread = await DeviceScanner.withWholeDiskSizes(
            [ntfs],
            neighbors: [
                DiskDataPartition(disk: "disk6s3", name: "Data", filesystem: "Linux", isNTFS: false, isMounted: false)
            ],
            readHeader: { _ in nil }
        ) { _ in self.disk6List() }
        XCTAssertEqual(try XCTUnwrap(unread.first?.diskLayout).nonNTFS.map(\.filesystem), ["Linux"])

        let sized = await DeviceScanner.withWholeDiskSizes(
            [ntfs],
            neighbors: [
                DiskDataPartition(disk: "disk6s3", name: "Data", filesystem: "Linux", isNTFS: false, isMounted: false)
            ],
            readHeader: { disk in disk == "disk6s3" ? self.extHeader(incompat: 0x40) : nil }
        ) { _ in self.disk6List() }
        let layout = try XCTUnwrap(sized.first?.diskLayout)
        XCTAssertEqual(layout.partitions.map(\.filesystem), ["NTFS", "ext4"])
        XCTAssertEqual(layout.neighborFilesystemLabels, ["ext4"])
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: sized), ["disk6"])
    }

    func testFromMountKeepsNonNTFSDriversOnly() {
        XCTAssertNil(DiskDataPartition.fromMount(MountedVolume(
            devicePath: "/dev/disk5s2",
            mountPoint: "/Volumes/SanDisk",
            driver: "xntfs",
            options: []
        )))
        let ventoy = DiskDataPartition.fromMount(MountedVolume(
            devicePath: "/dev/disk5s1",
            mountPoint: "/Volumes/Ventoy",
            driver: "exfat",
            options: []
        ))
        XCTAssertEqual(ventoy?.filesystem, "ExFAT")
        XCTAssertEqual(ventoy?.disk, "disk5s1")
    }

    func testScannerAttachesMixedLayoutFromPlistAndNeighbors() async throws {
        var ntfs = volume(disk: "disk5s2", name: "SanDisk")
        ntfs.capacity = Capacity(total: 57_250_000_000, used: 90_000_000, available: 57_160_000_000)
        let sized = await DeviceScanner.withWholeDiskSizes(
            [ntfs],
            neighbors: [
                DiskDataPartition(
                    disk: "disk5s1", name: "Ventoy", filesystem: "ExFAT", isNTFS: false, isMounted: true
                )
            ]
        ) { _ in self.disk5List() }
        let layout = try XCTUnwrap(sized.first?.diskLayout)
        XCTAssertEqual(layout.partitions.map(\.disk), ["disk5s1", "disk5s2"])
        XCTAssertEqual(layout.partitions.map(\.filesystem), ["ExFAT", "NTFS"])
        XCTAssertTrue(layout.isMixed)
        XCTAssertEqual(DeviceFleetStatus.sharedParentDisks(in: sized), ["disk5"])
        XCTAssertNil(layout.partitions.first { $0.disk == "disk5s3" })
    }

    func testUnnamedVolumesUseNaturalOrderAcrossDisksWithoutChangingPaths() async {
        let devices = ["disk10s1", "disk6s10", "disk6s2"].map { unmountedVolume(disk: $0) }
        let result = await DeviceScanner.withWholeDiskSizes(devices) { _ in "" }
        XCTAssertEqual(result.map(\.volumeName), ["Untitled 2", "Untitled 1", "Untitled"])
        XCTAssertTrue(result.allSatisfy { $0.volume.isEmpty && $0.formatIdentity == nil })
        let reversed = await DeviceScanner.withWholeDiskSizes(Array(devices.reversed())) { _ in "" }
        XCTAssertEqual(reversed.map(\.volumeName), ["Untitled", "Untitled 1", "Untitled 2"])
    }

    func testUnnamedVolumesReserveLabelsAndExistingMountPathsBeforeNumbering() async {
        var mounted = volume(disk: "disk6s3", name: "Backup")
        mounted.volume = "/Volumes/Untitled 1"
        let result = await DeviceScanner.withWholeDiskSizes([
            unmountedVolume(disk: "disk6s2"), mounted,
            unmountedVolume(disk: "disk7s1", name: "untitled"),
            unmountedVolume(disk: "disk7s2", name: "Yes"),
            unmountedVolume(disk: "disk7s3", name: "No")
        ], neighbors: [
            DiskDataPartition(disk: "disk6s1", name: "Untitled 2", filesystem: "ExFAT", isNTFS: false, isMounted: true)
        ]) { _ in "" }
        XCTAssertEqual(result.map(\.volumeName), ["Untitled 3", "Backup", "untitled", "Yes", "No"])
        XCTAssertEqual(result[1].volume, "/Volumes/Untitled 1")
        XCTAssertEqual(result[0].diskLayout?.partitions.first { $0.disk == "disk6s2" }?.name, "Untitled 3")
    }

    func testStructuredNamesDistinguishMissingAndExplicitlyEmptyLabels() async {
        let result = await DeviceScanner.withWholeDiskSizes([
            unmountedVolume(disk: "disk6s1", name: "previous"),
            unmountedVolume(disk: "disk6s2"),
            unmountedVolume(disk: "disk6s3", name: "disk6s3")
        ]) { _ in
            """
            <plist version="1.0"><dict><key>AllDisksAndPartitions</key><array><dict>
            <key>DeviceIdentifier</key><string>disk6</string><key>Partitions</key><array>
            <dict><key>DeviceIdentifier</key><string>disk6s1</string><key>VolumeName</key><string/></dict>
            <dict><key>DeviceIdentifier</key><string>disk6s2</string><key>VolumeName</key><string>Untitled</string></dict>
            <dict><key>DeviceIdentifier</key><string>disk6s3</string></dict>
            </array></dict></array></dict></plist>
            """
        }
        XCTAssertEqual(result.map(\.volumeName), ["Untitled 1", "Untitled", "disk6s3"])
    }

    private func unmountedVolume(disk: String, name: String = "") -> NTFSDevice {
        var device = volume(disk: disk, name: name)
        device.volume = ""
        device.isMounted = false
        device.isUnmounted = true
        return device
    }

    private func volume(disk: String, name: String) -> NTFSDevice {
        NTFSDevice(
            disk: disk,
            devicePath: "/dev/\(disk)",
            volume: "/Volumes/\(name)",
            volumeName: name,
            volumeUuid: nil,
            isReadOnly: false,
            options: "",
            isMounted: true,
            isUnmounted: false,
            canFormat: true,
            capacity: nil
        )
    }

    private func disk6List() -> String {
        """
        <plist version="1.0"><dict>
        <key>AllDisksAndPartitions</key><array><dict>
        <key>DeviceIdentifier</key><string>disk6</string>
        <key>Size</key><integer>123000000000</integer>
        <key>Partitions</key><array>
            <dict><key>DeviceIdentifier</key><string>disk6s2</string>
                  <key>Content</key><string>Windows_NTFS</string>
                  <key>VolumeName</key><string>SanDisk</string>
                  <key>Size</key><integer>57300000000</integer></dict>
            <dict><key>DeviceIdentifier</key><string>disk6s3</string>
                  <key>Content</key><string>0x83</string>
                  <key>VolumeName</key><string>Data</string>
                  <key>Size</key><integer>8000000000</integer></dict>
        </array></dict></array>
        </dict></plist>
        """
    }

    private func blankHeader(_ mutate: ((inout Data) -> Void)? = nil) -> Data {
        var data = Data(count: LinuxFilesystemSignature.headerSize)
        mutate?(&data)
        return data
    }

    private func extHeader(compat: UInt32 = 0, incompat: UInt32 = 0) -> Data {
        blankHeader { data in
            data[0x438] = 0x53
            data[0x439] = 0xEF
            writeLE32(&data, 0x400, 1_024)
            writeLE32(&data, 0x418, 2)
            writeLE32(&data, 0x420, 8_192)
            writeLE32(&data, 0x45C, compat)
            writeLE32(&data, 0x460, incompat)
        }
    }

    private func xfsHeader() -> Data {
        blankHeader { data in
            data.replaceSubrange(0..<4, with: Data("XFSB".utf8))
            writeLE32(&data, 4, UInt32(4096).byteSwapped)
        }
    }

    private func f2fsHeader() -> Data {
        blankHeader {
            writeLE32(&$0, 0x400, 0xF2F52010)
            writeLE32(&$0, 0x410, 12)
        }
    }

    private func btrfsHeader() -> Data {
        blankHeader { data in
            writeLE32(&data, 0x10030, 0x10000)
            writeLE32(&data, 0x10034, 0)
            data.replaceSubrange(0x10040..<0x10048, with: Data("_BHRfS_M".utf8))
        }
    }

    private func disk5List() -> String {
        """
        <plist version="1.0"><dict>
        <key>AllDisksAndPartitions</key><array><dict>
        <key>DeviceIdentifier</key><string>disk5</string>
        <key>Size</key><integer>123000000000</integer>
        <key>Partitions</key><array>
            <dict><key>DeviceIdentifier</key><string>disk5s1</string>
                  <key>Content</key><string>Windows_NTFS</string>
                  <key>VolumeName</key><string>Ventoy</string>
                  <key>MountPoint</key><string>/Volumes/Ventoy</string>
                  <key>Size</key><integer>65700000000</integer></dict>
            <dict><key>DeviceIdentifier</key><string>disk5s2</string>
                  <key>Content</key><string>Windows_NTFS</string>
                  <key>VolumeName</key><string>SanDisk</string>
                  <key>Size</key><integer>57300000000</integer></dict>
            <dict><key>DeviceIdentifier</key><string>disk5s3</string>
                  <key>Content</key><string>EFI</string>
                  <key>Size</key><integer>33600000</integer></dict>
        </array></dict></array>
        </dict></plist>
        """
    }
}
