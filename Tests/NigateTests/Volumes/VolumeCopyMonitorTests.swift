import Foundation
import XCTest
@testable import Nigate

final class VolumeCopyMonitorTests: XCTestCase {
    @MainActor
    func testPublishedCopySurvivesIOGapsAndRespectsPauseAndCompletion() throws {
        var publish: VolumeCopyMonitor.Publish?
        var changes = 0
        let monitor = VolumeCopyMonitor(subscribe: { _, handler in
            publish = handler
            return {}
        }, changed: { changes += 1 })
        monitor.watch(["/Volumes/SanDisk 32G"])
        let send = try XCTUnwrap(publish)
        let progress = Progress(totalUnitCount: 100)
        progress.kind = .file
        progress.fileOperationKind = .copying
        progress.isPausable = true
        progress.completedUnitCount = 41
        let end = try XCTUnwrap(send(progress))
        for _ in 0..<6 { monitor.refresh() }
        XCTAssertTrue(monitor.isCopying)
        XCTAssertEqual(changes, 1)
        progress.pause()
        monitor.refresh()
        XCTAssertFalse(monitor.isCopying)
        progress.resume()
        monitor.refresh()
        XCTAssertTrue(monitor.isCopying)
        progress.completedUnitCount = 100
        monitor.refresh()
        XCTAssertFalse(monitor.isCopying)
        end()
        XCTAssertEqual(changes, 4)
        monitor.watch([])
    }

    @MainActor
    func testConcurrentCopiesAndMountLifecycle() throws {
        var handlers: [VolumeCopyMonitor.Publish] = []
        var stops = 0
        let monitor = VolumeCopyMonitor(subscribe: { url, handler in
            XCTAssertEqual(url.path, "/Volumes/SanDisk 32G")
            handlers.append(handler)
            return { stops += 1 }
        }, changed: {})
        let paths: Set<String> = ["/Volumes/SanDisk 32G"]
        monitor.watch(paths)
        monitor.watch(paths)
        XCTAssertEqual(handlers.count, 1)
        let first = try XCTUnwrap(handlers.first)
        let other = Progress(totalUnitCount: 100)
        other.fileOperationKind = .downloading
        XCTAssertNil(first(other))
        XCTAssertFalse(monitor.isCopying)
        let copy = Progress(totalUnitCount: 100)
        copy.fileOperationKind = .copying
        let next = Progress(totalUnitCount: 200)
        next.fileOperationKind = .copying
        let end = try XCTUnwrap(first(copy))
        let endNext = try XCTUnwrap(first(next))
        end()
        XCTAssertTrue(monitor.isCopying)
        next.cancel()
        monitor.refresh()
        XCTAssertFalse(monitor.isCopying)
        _ = first(copy)
        XCTAssertTrue(monitor.isCopying)
        monitor.watch([])
        XCTAssertFalse(monitor.isCopying)
        XCTAssertEqual(stops, 1)
        monitor.watch(paths)
        _ = first(copy)
        XCTAssertFalse(monitor.isCopying)
        let republish = try XCTUnwrap(handlers.last)
        let endNew = try XCTUnwrap(republish(copy))
        endNext()
        XCTAssertTrue(monitor.isCopying)
        endNew()
        XCTAssertFalse(monitor.isCopying)
        monitor.watch([])
        XCTAssertEqual(stops, 2)
    }

    @MainActor
    func testCopyUpdatesWhenOneOfTwoVolumesFinishes() throws {
        var handlers: [String: VolumeCopyMonitor.Publish] = [:]
        var changes = 0
        let monitor = VolumeCopyMonitor(subscribe: { url, handler in
            handlers[url.path] = handler
            return {}
        }, changed: { changes += 1 })
        defer { monitor.watch([]) }
        let first = "/Volumes/SanDisk 32G"
        let second = "/Volumes/toshiba 32"
        monitor.watch([first, second])
        let copyA = Progress(totalUnitCount: 100)
        let copyB = Progress(totalUnitCount: 100)
        copyA.fileOperationKind = .copying
        copyB.fileOperationKind = .copying
        let finishA = try XCTUnwrap(handlers[first]?(copyA))
        let finishB = try XCTUnwrap(handlers[second]?(copyB))
        XCTAssertEqual(monitor.copyingPaths, [first, second])
        let before = changes
        finishA()
        XCTAssertEqual(monitor.copyingPaths, [second])
        XCTAssertEqual(changes, before + 1)
        finishB()
        XCTAssertTrue(monitor.copyingPaths.isEmpty)
        XCTAssertEqual(changes, before + 2)
    }
}
