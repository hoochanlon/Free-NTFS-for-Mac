import XCTest
@testable import Nigate

final class NTFSMountIssueTests: XCTestCase {
    func testDetectsNtfs3gUncleanStderr() {
        let stderr = """
        The disk contains an unclean file system (0, 0).
        The file system wasn't safely closed on Windows. Fixing.
        """
        XCTAssertTrue(NTFSMountIssue.isUnclean(stderr))
        XCTAssertTrue(NTFSMountIssue.isUnclean(AppError.failed(stderr)))
        XCTAssertTrue(NTFSMountIssue.isUnclean(AppError.uncleanVolume))
        XCTAssertFalse(NTFSMountIssue.isUnclean("failed to mount"))
        XCTAssertFalse(NTFSMountIssue.isUnclean(AppError.macfuseMissing))
    }

    func testMappedUncleanBecomesTypedError() {
        let error = NTFSMountIssue.mapped(AppError.failed("Volume is dirty. Scheduled for check."))
        XCTAssertTrue(NTFSMountIssue.isUnclean(error))
        XCTAssertTrue(error is AppError)
        if let app = error as? AppError, case .uncleanVolume = app {
            XCTAssertTrue(true)
        } else {
            XCTFail("expected uncleanVolume")
        }
        let clean = NTFSMountIssue.mapped(AppError.failed("device busy"))
        if let app = clean as? AppError, case .failed(let message) = app {
            XCTAssertEqual(message, "device busy")
        } else {
            XCTFail("expected failed")
        }
    }
}
