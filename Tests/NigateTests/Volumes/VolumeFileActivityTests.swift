import CoreServices
import XCTest
@testable import Nigate

final class VolumeFileActivityTests: XCTestCase {
    private let root = "/Volumes/SanDisk 32G"

    func testEmptyTextFileCreateIsWrite() {
        XCTAssertEqual(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/notes.txt",
                flags: createdFile
            ),
            .generalActivity
        )
    }

    func testOneLineTextFileDeleteIsDeleting() {
        XCTAssertEqual(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/notes.txt",
                flags: removedFile
            ),
            .deleting
        )
    }

    func testFinderTrashRenameIsDeleting() {
        XCTAssertEqual(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/.Trashes/501/notes.txt",
                flags: renamedFile
            ),
            .deleting
        )
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/.Trashes",
                flags: createdFile
            )
        )
    }

    func testSystemAndDotUnderscoreNoiseIsIgnored() {
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/.DS_Store",
                flags: modifiedFile
            )
        )
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/._notes.txt",
                flags: createdFile
            )
        )
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/.Spotlight-V100/store.db",
                flags: modifiedFile
            )
        )
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/notes.txt",
                flags: FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged)
            )
        )
        XCTAssertTrue(
            VolumeFileActivity.isRemount(FSEventStreamEventFlags(kFSEventStreamEventFlagUnmount))
        )
        XCTAssertTrue(
            VolumeFileActivity.isRemount(
                FSEventStreamEventFlags(
                    kFSEventStreamEventFlagUnmount | kFSEventStreamEventFlagItemRemoved
                )
            )
        )
        XCTAssertFalse(VolumeFileActivity.isRemount(removedFile))
        XCTAssertNil(
            VolumeFileActivity.kind(
                volumeRoot: "/Volumes/Other",
                path: "\(root)/notes.txt",
                flags: createdFile
            )
        )
        XCTAssertEqual(VolumeFileActivity.diff(previous: [], next: ["blank.txt"]), .generalActivity)
        XCTAssertEqual(VolumeFileActivity.diff(previous: ["notes.txt"], next: []), .deleting)
        XCTAssertNil(VolumeFileActivity.diff(previous: nil, next: ["blank.txt"]))
        XCTAssertNil(VolumeFileActivity.diff(previous: ["notes.txt"], next: ["notes.txt", ".DS_Store"]))
    }

    func testCopyOverwriteIsWriteNotDelete() {
        XCTAssertEqual(
            VolumeFileActivity.kind(volumeRoot: root, path: "\(root)/photo.jpg", flags: removedFile | createdFile),
            .generalActivity
        )
        XCTAssertEqual(
            VolumeFileActivity.kind(
                volumeRoot: root,
                path: "\(root)/.photo.jpg.sb-123",
                flags: removedFile
            ),
            .generalActivity
        )
        XCTAssertEqual(
            VolumeFileActivity.diff(previous: ["photo.jpg", ".photo.jpg.sb-123"], next: ["photo.jpg"]),
            .generalActivity
        )
        XCTAssertEqual(
            VolumeFileActivity.diff(previous: ["old.txt"], next: ["photo.jpg"]),
            .generalActivity
        )
        var sameFolder = VolumeFileActivity.Batch()
        sameFolder.note(.deleting, in: root)
        sameFolder.note(.generalActivity, in: root)
        XCTAssertEqual(sameFolder.kind, .generalActivity)
        var mixed = VolumeFileActivity.Batch()
        mixed.note(.generalActivity, in: root)
        mixed.note(.deleting, in: "\(root)/.Trashes/501")
        XCTAssertEqual(mixed.kind, .deleting)
        var pulse = VolumeFileActivity.Pulse()
        pulse.note(.deleting)
        pulse.note(.generalActivity)
        XCTAssertEqual(pulse.take(), .generalActivity)
        pulse.note(.deleting)
        XCTAssertEqual(pulse.take(), .deleting)
        XCTAssertFalse(
            VolumeFileActivity.needsListing(volumeRoot: root, path: "\(root)/._photo.jpg", flags: createdFile)
        )
    }

    private var createdFile: FSEventStreamEventFlags {
        FSEventStreamEventFlags(kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemIsFile)
    }

    private var removedFile: FSEventStreamEventFlags {
        FSEventStreamEventFlags(kFSEventStreamEventFlagItemRemoved | kFSEventStreamEventFlagItemIsFile)
    }

    private var renamedFile: FSEventStreamEventFlags {
        FSEventStreamEventFlags(kFSEventStreamEventFlagItemRenamed | kFSEventStreamEventFlagItemIsFile)
    }

    private var modifiedFile: FSEventStreamEventFlags {
        FSEventStreamEventFlags(kFSEventStreamEventFlagItemModified | kFSEventStreamEventFlagItemIsFile)
    }

    func testMonitorSeesEmptyCreateAndSmallDelete() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nigate-file-activity-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let wrote = expectation(description: "empty create")
        let deleted = expectation(description: "small delete")
        wrote.assertForOverFulfill = false
        deleted.assertForOverFulfill = false
        let monitor = VolumeFileMonitor { path, kind in
            XCTAssertEqual(path, dir.path)
            if kind == .generalActivity { wrote.fulfill() }
            if kind == .deleting { deleted.fulfill() }
        }
        monitor.watch([dir.path])
        defer { monitor.watch([]) }
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))

        let file = dir.appendingPathComponent("blank.txt")
        XCTAssertTrue(FileManager.default.createFile(atPath: file.path, contents: Data(), attributes: nil))
        wait(for: [wrote], timeout: 2)

        try Data("one line\n".utf8).write(to: file)
        try FileManager.default.removeItem(at: file)
        wait(for: [deleted], timeout: 2)
    }

    func testUnmountingWatchRootIsNotDeleting() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nigate-file-unmount-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("notes.txt")
        XCTAssertTrue(FileManager.default.createFile(atPath: file.path, contents: Data(), attributes: nil))

        let deleted = expectation(description: "root gone is not delete")
        deleted.isInverted = true
        let monitor = VolumeFileMonitor { path, kind in
            XCTAssertEqual(path, dir.path)
            if kind == .deleting { deleted.fulfill() }
        }
        monitor.watch([dir.path])
        defer { monitor.watch([]) }
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        try FileManager.default.removeItem(at: dir)
        wait(for: [deleted], timeout: 0.8)
    }
}
