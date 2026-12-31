import XCTest
@testable import Nigate

final class FSKitMountCommandTests: XCTestCase {
    @MainActor
    func testExplicitModuleWithRequestedAccessAndOneMountPointArgument() async throws {
        for readOnly in [false, true] {
            var calls = [[String]]()
            try await FSKitMountService.mountModule(
                devicePath: "/dev/disk99s2", mountPoint: "/Volumes/Test Volume", readOnly: readOnly
            ) { calls.append($0) }
            XCTAssertEqual(calls, [["/sbin/mount", "-F", "-t", "NigateNTFS", "-o",
                                    readOnly ? "rdonly" : "rw", "/dev/disk99s2", "/Volumes/Test Volume"]])
        }
    }

    @MainActor
    func testDeniedMountPreservesCommandErrorWithoutDiskutilRetry() async throws {
        var calls = [[String]]()
        do {
            try await FSKitMountService.mountModule(
                devicePath: "/dev/disk99s2", mountPoint: "/Volumes/Test", readOnly: false
            ) { args in
                calls.append(args)
                throw AppError.failed("mount: Operation not permitted")
            }
            XCTFail("A rejected FSKit request must not report success")
        } catch AppError.failed(let detail) {
            XCTAssertEqual(detail, "mount: Operation not permitted")
        }
        XCTAssertEqual(calls.map { $0.first }, ["/sbin/mount"])
    }
}
