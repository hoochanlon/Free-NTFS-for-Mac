import SwiftUI
import XCTest
@testable import Nigate

final class TrayDeviceRowTests: XCTestCase {
    func testUnmountedRowWithoutCapacityKeepsNameAndStatus() {
        let device = sample(mounted: false, capacity: nil)
        XCTAssertNil(TrayDeviceRow.capacityLine(device))
        XCTAssertEqual(TrayDeviceRow.accessibilityLabel(device, status: "已卸载"), "新加卷, 已卸载")
    }

    func testMountedRowWithoutCapacityKeepsNameAndStatus() {
        let device = sample(mounted: true, capacity: nil)
        XCTAssertNil(TrayDeviceRow.capacityLine(device))
        XCTAssertEqual(TrayDeviceRow.accessibilityLabel(device, status: "可读写"), "新加卷, 可读写")
    }

    func testCapacityLineMatchesMainInterface() {
        let previous = L10n.language
        L10n.apply(.zhCN)
        defer { L10n.apply(previous) }

        let capacity = cap(total: 32_011_000_000, used: 8_581_000_000, available: 23_430_000_000)
        let mounted = sample(mounted: true, capacity: capacity)
        let unmounted = sample(mounted: false, capacity: capacity)

        XCTAssertEqual(TrayDeviceRow.capacityLine(mounted), CapacityText.summary(capacity))
        XCTAssertEqual(TrayDeviceRow.capacityLine(unmounted), CapacityText.summary(capacity))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.available")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.total")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(L10n.t("devices.usageRate")))
        XCTAssertTrue(CapacityText.summary(capacity).contains(capacity.usedPercentLabel))
    }
}

private func sample(mounted: Bool, capacity: Capacity?) -> NTFSDevice {
    NTFSDevice(
        disk: "disk4s1",
        devicePath: "/dev/disk4s1",
        volume: mounted ? "/Volumes/新加卷" : "",
        volumeName: "新加卷",
        volumeUuid: nil,
        isReadOnly: !mounted,
        options: "",
        isMounted: mounted,
        isUnmounted: !mounted,
        canFormat: false,
        capacity: capacity
    )
}

private func cap(
    total: Int64 = 32_011_000_000,
    used: Int64 = 8_581_000_000,
    available: Int64 = 23_430_000_000
) -> Capacity {
    Capacity(total: total, used: used, available: available)
}
