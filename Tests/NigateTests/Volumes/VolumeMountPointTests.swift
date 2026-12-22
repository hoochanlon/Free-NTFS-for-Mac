import XCTest
@testable import Nigate

final class VolumeMountPointTests: XCTestCase {
    func testKeepsPreferredWhenFree() {
        let path = VolumeMountPoint.allocate(
            name: "新加卷",
            disk: "disk8s2",
            preferred: "/Volumes/新加卷",
            occupied: []
        )
        XCTAssertEqual(path, "/Volumes/新加卷")
    }

    func testYieldsFinderStyleSuffixWhenPreferredTaken() {
        let occupied: Set<String> = ["/Volumes/新加卷"]
        let path = VolumeMountPoint.allocate(
            name: "新加卷",
            disk: "disk8s2",
            preferred: "/Volumes/新加卷",
            occupied: occupied
        )
        XCTAssertEqual(path, "/Volumes/新加卷 1")
    }

    func testSkipsTakenSuffixes() {
        let occupied: Set<String> = ["/Volumes/新加卷", "/Volumes/新加卷 1"]
        let path = VolumeMountPoint.allocate(
            name: "新加卷",
            disk: "disk8s2",
            preferred: nil,
            occupied: occupied
        )
        XCTAssertEqual(path, "/Volumes/新加卷 2")
    }

    func testIgnoresOwnMountWhenCollectingOccupied() {
        let mounts = [
            MountedVolume(
                devicePath: "/dev/disk8s1",
                mountPoint: "/Volumes/新加卷",
                driver: "ntfs-3g",
                options: ["ntfs-3g"]
            ),
            MountedVolume(
                devicePath: "/dev/disk8s2",
                mountPoint: "/Volumes/新加卷 1",
                driver: "ntfs-3g",
                options: ["ntfs-3g"]
            )
        ]
        let occupied = VolumeMountPoint.occupied(from: mounts, excludingDevicePath: "/dev/disk8s2")
        XCTAssertEqual(occupied, ["/Volumes/新加卷"])
    }

    private func device(name: String, volume: String = "") -> NTFSDevice {
        NTFSDevice(
            disk: "disk8s2",
            devicePath: "/dev/disk8s2",
            volume: volume,
            volumeName: name,
            volumeUuid: "vol-b",
            isReadOnly: true,
            options: "read-only",
            isMounted: false,
            isUnmounted: true,
            canFormat: true,
            capacity: nil
        )
    }

    func testEmptyNameDefaultsToUntitledInsteadOfDiskIdentifier() {
        for name in ["", " \t\n"] {
            let path = VolumeMountPoint.allocate(for: device(name: name), mounts: [], pathExists: { _ in false })
            XCTAssertEqual(path, "/Volumes/Untitled")
        }
    }

    func testEmptyNameSkipsMountedNameAndExistingDirectory() {
        let other = MountedVolume(
            devicePath: "/dev/disk8s1", mountPoint: "/Volumes/Untitled",
            driver: "ntfs-3g", options: ["ntfs-3g"]
        )
        let path = VolumeMountPoint.allocate(for: device(name: ""), mounts: [other]) {
            $0 == "/Volumes/Untitled 1"
        }
        XCTAssertEqual(path, "/Volumes/Untitled 2")
    }

    func testNumberedUntitledKeepsFreeNameAndContinuesOnCollision() {
        let volume = device(name: "Untitled 1")
        let free = VolumeMountPoint.allocate(for: volume, mounts: [], pathExists: { _ in false })
        XCTAssertEqual(free, "/Volumes/Untitled 1")
        let taken = VolumeMountPoint.allocate(for: volume, mounts: []) {
            $0 == "/Volumes/Untitled 1" || $0 == "/Volumes/Untitled 2"
        }
        XCTAssertEqual(taken, "/Volumes/Untitled 3")
    }

    func testPreferredDirectoryRequiresOwnMountToBeReused() {
        let preferred = "/Volumes/Archive"
        let volume = device(name: "Untitled 1", volume: preferred)
        let own = MountedVolume(
            devicePath: volume.devicePath, mountPoint: preferred,
            driver: "ntfs-3g", options: ["ntfs-3g"]
        )
        let exists: (String) -> Bool = { $0 == preferred }
        XCTAssertEqual(VolumeMountPoint.allocate(for: volume, mounts: [own], pathExists: exists), preferred)
        XCTAssertEqual(VolumeMountPoint.allocate(for: volume, mounts: [], pathExists: exists), "/Volumes/Untitled 1")
    }

    func testExplicitNumberedLabelIsNotRenumberedAsUntitled() {
        let path = VolumeMountPoint.allocate(for: device(name: "Archive 1", volume: "/tmp/unsafe"), mounts: []) {
            $0 == "/Volumes/Archive 1"
        }
        XCTAssertEqual(path, "/Volumes/Archive 1 1")
    }

    func testExhaustedCandidatesNeverReuseExistingDirectory() {
        let path = VolumeMountPoint.allocate(for: device(name: ""), mounts: [], pathExists: { _ in true })
        XCTAssertFalse(DiskSafety.isSafeMountPoint(path))
    }

    func testAllocateForDeviceYieldsSiblingPath() {
        let device = device(name: "新加卷", volume: "/Volumes/新加卷")
        let mounts = [
            MountedVolume(
                devicePath: "/dev/disk8s1",
                mountPoint: "/Volumes/新加卷",
                driver: "ntfs-3g",
                options: ["ntfs-3g"]
            )
        ]
        XCTAssertEqual(VolumeMountPoint.allocate(for: device, mounts: mounts), "/Volumes/新加卷 1")
    }

    func testSuffixVolumeNameDoesNotDoubleIndex() {
        let path = VolumeMountPoint.allocate(
            name: "新加卷 1",
            disk: "disk5s2",
            preferred: "/Volumes/新加卷 1",
            occupied: ["/Volumes/新加卷"]
        )
        XCTAssertEqual(path, "/Volumes/新加卷 1")
    }

    func testFuseVolumeNameFollowsMountPoint() {
        XCTAssertEqual(VolumeMountPoint.fuseVolumeName(fromMountPoint: "/Volumes/新加卷"), "新加卷")
        XCTAssertEqual(VolumeMountPoint.fuseVolumeName(fromMountPoint: "/Volumes/新加卷 1"), "新加卷 1")
        XCTAssertEqual(VolumeMountPoint.fuseVolumeName(fromMountPoint: "/Volumes/a,b=c"), "a b c")
    }
}
