import XCTest
@testable import Nigate

final class VolumeUnmountTests: XCTestCase {
    func testDiskutilRunsBeforeUmountAndWithoutPrivilegeFirst() {
        let attempts = VolumeUnmount.attempts(
            devicePath: "/dev/disk4s1",
            mountPoints: ["/Volumes/SanDisk 32G"]
        )
        XCTAssertEqual(attempts.count, 6)
        XCTAssertEqual(attempts[0], .init(channel: .diskutil, path: "/dev/disk4s1", privileged: false))
        XCTAssertEqual(attempts[1], .init(channel: .diskutil, path: "/Volumes/SanDisk 32G", privileged: false))
        XCTAssertEqual(attempts[2], .init(channel: .diskutil, path: "/dev/disk4s1", privileged: true))
        XCTAssertEqual(attempts[3], .init(channel: .diskutil, path: "/Volumes/SanDisk 32G", privileged: true))
        XCTAssertEqual(attempts[4], .init(channel: .umount, path: "/dev/disk4s1", privileged: true))
        XCTAssertEqual(attempts[5], .init(channel: .umount, path: "/Volumes/SanDisk 32G", privileged: true))
        XCTAssertEqual(attempts[0].argv, ["diskutil", "unmount", "force", "/dev/disk4s1"])
        XCTAssertEqual(attempts[4].argv, ["umount", "-f", "/dev/disk4s1"])
        XCTAssertEqual(attempts[0].executable, "/usr/sbin/diskutil")
        XCTAssertEqual(attempts[4].executable, "/sbin/umount")
    }

    func testUnsafeMountPointsAreDroppedAndDevicePathIsDeduped() {
        let attempts = VolumeUnmount.attempts(
            devicePath: "/dev/disk4s1",
            mountPoints: ["/tmp/evil", "/Volumes/SanDisk 32G", "/dev/disk4s1"]
        )
        XCTAssertEqual(
            VolumeUnmount.paths(devicePath: "/dev/disk4s1", mountPoints: ["/tmp/evil", "/Volumes/SanDisk 32G", "/dev/disk4s1"]),
            ["/dev/disk4s1", "/Volumes/SanDisk 32G"]
        )
        XCTAssertFalse(attempts.contains { $0.path == "/tmp/evil" })
        XCTAssertEqual(attempts.filter { $0.path == "/dev/disk4s1" }.count, 3)
    }

    func testClassifyIssueText() {
        XCTAssertEqual(
            VolumeUnmount.classify("umount: unmount(/Volumes/SanDisk 32G): Operation not permitted"),
            .notPermitted
        )
        XCTAssertEqual(
            VolumeUnmount.classify("Unmount of disk4s1 failed: 1 (Operation not permitted)"),
            .notPermitted
        )
        XCTAssertEqual(VolumeUnmount.classify("umount: EPERM"), .notPermitted)
        XCTAssertEqual(VolumeUnmount.classify("操作不允许"), .notPermitted)
        XCTAssertEqual(VolumeUnmount.classify("Resource busy"), .busy)
        XCTAssertEqual(VolumeUnmount.classify("Volume not currently mounted"), .alreadyUnmounted)
        XCTAssertEqual(VolumeUnmount.classify("already unmounted"), .alreadyUnmounted)
        XCTAssertEqual(VolumeUnmount.classify("failed to unmount"), .other)
    }

    func testFinishErrorPrefersNotPermittedOverRawUmountText() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }
        let error = VolumeUnmount.finishError(
            sawNotPermitted: true,
            lastError: AppError.failed("umount: unmount(/Volumes/方块盒子): Operation not permitted"),
            fallback: "卸载失败"
        )
        guard let app = error as? AppError, case .unmountNotPermitted = app else {
            return XCTFail("expected unmountNotPermitted")
        }
        XCTAssertEqual(app.errorDescription, L10n.t("messages.unmountNotPermitted"))
        XCTAssertTrue(L10n.t("messages.unmountNotPermitted").contains("这不是密码错误"))
        XCTAssertFalse(PasswordError.isIncorrect("umount: unmount(/Volumes/SanDisk 32G): Operation not permitted"))
        XCTAssertTrue(PasswordError.isIncorrect("sudo: 1 incorrect password attempt"))
        XCTAssertFalse(PasswordError.isIncorrect("Password:"))
    }

    func testFinishErrorKeepsLastErrorWhenNotEPERM() {
        let last = AppError.failed("Resource busy")
        let error = VolumeUnmount.finishError(
            sawNotPermitted: false,
            lastError: last,
            fallback: "卸载失败"
        )
        guard let app = error as? AppError, case .failed(let message) = app else {
            return XCTFail("expected failed")
        }
        XCTAssertEqual(message, "Resource busy")
    }
}
