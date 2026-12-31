import Foundation

/// macOS 只会通知订阅目录本身和直接子项的已发布进度。未发布的拷贝仍用磁盘采样判断。
@MainActor
final class VolumeCopyMonitor {
    typealias End = @Sendable () -> Void
    typealias Publish = @Sendable (Progress) -> End?
    typealias Subscribe = (URL, @escaping Publish) -> () -> Void

    @MainActor
    private final class Volume {
        var cancel: (() -> Void)?
        var copies: [UUID: Progress] = [:]
    }

    private var volumes: [String: Volume] = [:]
    private let subscribe: Subscribe
    private let changed: () -> Void
    private(set) var copyingPaths: Set<String> = []
    var isCopying: Bool { !copyingPaths.isEmpty }

    init(subscribe: @escaping Subscribe = { url, publish in
        let token = Progress.addSubscriber(forFileURL: url, withPublishingHandler: publish)
        return { Progress.removeSubscriber(token) }
    }, changed: @escaping () -> Void) {
        self.subscribe = subscribe
        self.changed = changed
    }

    func watch(_ paths: Set<String>) {
        for path in volumes.keys where !paths.contains(path) {
            volumes.removeValue(forKey: path)?.cancel?()
        }
        for path in paths where volumes[path] == nil {
            let volume = Volume()
            volumes[path] = volume
            let url = URL(fileURLWithPath: path, isDirectory: true)
            // Foundation 保证发布和撤销回调在主线程；弱引用隔离同一路径的旧挂载。
            volume.cancel = subscribe(url) { [weak self, weak volume] progress in
                guard progress.fileOperationKind == .copying else { return nil }
                let id = UUID()
                MainActor.assumeIsolated {
                    volume?.copies[id] = progress
                    self?.refresh()
                }
                return { [weak self, weak volume] in
                    MainActor.assumeIsolated {
                        volume?.copies.removeValue(forKey: id)
                        self?.refresh()
                    }
                }
            }
        }
        refresh()
    }

    /// 暂停、恢复和完成不一定会撤销发布。复用容量计时器检查，不轮询文件系统。
    func refresh() {
        let active = Set(volumes.compactMap { path, volume in
            volume.copies.values.contains { !$0.isPaused && !$0.isCancelled && !$0.isFinished } ? path : nil
        })
        guard active != copyingPaths else { return }
        copyingPaths = active
        changed()
    }
}
