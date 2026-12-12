import Foundation

/// 已挂载卷的占用样本。没有变化就返回 nil，避免整表重绘。
enum CapacityRefresh {
    static func applying(_ devices: [NTFSDevice], samples: [String: Capacity]) -> [NTFSDevice]? {
        guard !samples.isEmpty else { return nil }
        var changed = false
        let next = devices.map { device -> NTFSDevice in
            guard device.isMounted, !device.isUnmounted,
                  let capacity = samples[device.devicePath],
                  capacity != device.capacity else { return device }
            changed = true
            var copy = device
            copy.capacity = capacity
            return copy
        }
        return changed ? next : nil
    }

    /// 用占用增减判断写入 / 删除。删除不依赖 iostat 吞吐。
    static func activities(_ devices: [NTFSDevice], samples: [String: Capacity]) -> [String: DiskActivityKind] {
        var result: [String: DiskActivityKind] = [:]
        for device in devices {
            guard device.isMounted, !device.isUnmounted,
                  let next = samples[device.devicePath] else { continue }
            let kind = DiskActivity.kind(previous: device.capacity, next: next)
            if kind != .idle { result[device.devicePath] = kind }
        }
        return result
    }
}
