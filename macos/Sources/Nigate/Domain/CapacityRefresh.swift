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
}

/// 活动判断保留独立基线，避免逐次刷新容量时丢失低于门槛的变化。
struct CapacityActivitySampler {
    private var baselines: [String: Capacity] = [:]
    /// 卸过再挂的卷：下一次有效样本只建基线，不和旧挂载的占用比。
    private var rebuild = Set<String>()

    mutating func keepMounted(_ paths: Set<String>) {
        baselines = baselines.filter { paths.contains($0.key) }
    }

    mutating func forget(_ paths: Set<String>) {
        for path in paths {
            baselines.removeValue(forKey: path)
            rebuild.insert(path)
        }
    }

    mutating func keepDevices(_ paths: Set<String>) {
        rebuild.formIntersection(paths)
    }

    mutating func activities(_ devices: [NTFSDevice], samples: [String: Capacity]) -> [String: DiskActivityKind] {
        keepMounted(Set(devices.filter { $0.isMounted && !$0.isUnmounted }.map(\.devicePath)))
        var result: [String: DiskActivityKind] = [:]
        for device in devices where device.isMounted && !device.isUnmounted {
            guard let next = samples[device.devicePath] else { continue }
            if rebuild.remove(device.devicePath) != nil {
                baselines[device.devicePath] = next
                continue
            }
            let previous = baselines[device.devicePath] ?? device.capacity
            let kind = DiskActivity.kind(previous: previous, next: next)
            if previous == nil || kind != .idle { baselines[device.devicePath] = next }
            else if baselines[device.devicePath] == nil { baselines[device.devicePath] = previous }
            if kind != .idle { result[device.devicePath] = kind }
        }
        return result
    }
}
