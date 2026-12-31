import CoreServices
import Darwin
import Foundation

/// 订阅已挂载卷。FUSE 经常不给逐文件 FSEvents，所以用目录条目增减区分读写和删除。
final class VolumeFileMonitor: @unchecked Sendable {
    private struct Watch {
        let original: String
        let resolved: String
        var listings: [String: Set<String>]
        var stream: FSEventStreamRef?
        var source: DispatchSourceFileSystemObject?
    }

    private let lock = NSLock()
    private var watches: [String: Watch] = [:]
    private var pulses: [String: VolumeFileActivity.Pulse] = [:]
    private var flushes: [String: DispatchWorkItem] = [:]
    private let changed: @Sendable (String, DiskActivityKind) -> Void
    private let queue = DispatchQueue(label: "io.hoochanlon.github.volume-file-monitor")

    init(changed: @escaping @Sendable (String, DiskActivityKind) -> Void) {
        self.changed = changed
    }

    func watch(_ paths: Set<String>) {
        lock.lock()
        defer { lock.unlock() }
        for original in watches.keys where !paths.contains(original) {
            stopLocked(original)
        }
        for original in paths where watches[original] == nil {
            startLocked(original)
        }
    }

    deinit {
        lock.lock()
        for original in Array(watches.keys) {
            stopLocked(original)
        }
        lock.unlock()
    }

    private func startLocked(_ original: String) {
        let resolved = URL(fileURLWithPath: original).resolvingSymlinksInPath().path
        var watch = Watch(
            original: original,
            resolved: resolved,
            listings: [resolved: Self.entries(at: resolved) ?? []],
            stream: nil,
            source: nil
        )
        watch.stream = makeStream(resolved)
        watch.source = makeSource(original: original, resolved: resolved)
        watches[original] = watch
    }

    private func stopLocked(_ original: String) {
        guard let watch = watches.removeValue(forKey: original) else { return }
        flushes[original]?.cancel()
        flushes[original] = nil
        pulses[original] = nil
        if let stream = watch.stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
        watch.source?.cancel()
    }

    private func report(_ original: String, _ kind: DiskActivityKind) {
        guard kind != .idle else { return }
        lock.lock()
        var pulse = pulses[original] ?? VolumeFileActivity.Pulse()
        pulse.note(kind)
        pulses[original] = pulse
        flushes[original]?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.flush(original)
        }
        flushes[original] = work
        lock.unlock()
        queue.asyncAfter(deadline: .now() + VolumeFileActivity.Pulse.settle, execute: work)
    }

    private func flush(_ original: String) {
        lock.lock()
        var pulse = pulses.removeValue(forKey: original) ?? VolumeFileActivity.Pulse()
        flushes[original] = nil
        let kind = pulse.take()
        lock.unlock()
        if kind != .idle { changed(original, kind) }
    }

    private func makeSource(original: String, resolved: String) -> DispatchSourceFileSystemObject? {
        let fd = resolved.withCString { Darwin.open($0, O_EVTONLY | O_DIRECTORY | O_CLOEXEC) }
        guard fd >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .link, .rename, .delete, .revoke],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            if let kind = self?.consume(original: original, path: resolved) {
                self?.report(original, kind)
            }
        }
        source.setCancelHandler {
            Darwin.close(fd)
        }
        source.resume()
        return source
    }

    private func makeStream(_ resolved: String) -> FSEventStreamRef? {
        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = UInt32(
            kFSEventStreamCreateFlagFileEvents |
            kFSEventStreamCreateFlagUseCFTypes |
            kFSEventStreamCreateFlagIgnoreSelf |
            kFSEventStreamCreateFlagNoDefer
        )
        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            { _, info, count, eventPaths, eventFlags, _ in
                VolumeFileMonitor.handle(info, count, eventPaths, eventFlags)
            },
            &context,
            [resolved] as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.05,
            flags
        ) else { return nil }
        FSEventStreamSetDispatchQueue(stream, queue)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return nil
        }
        return stream
    }

    private func consume(original: String, path: String) -> DiskActivityKind? {
        lock.lock()
        guard let current = watches[original] else {
            lock.unlock()
            return nil
        }
        let roots = [current.resolved, current.original]
        lock.unlock()

        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        let atRoot = roots.contains(path)
        // 挂载点没了时不要改去读 /Volumes，也不要把读失败当成文件被删光。
        if atRoot, !exists || !isDirectory.boolValue { return nil }
        let directory = exists && isDirectory.boolValue
            ? path : URL(fileURLWithPath: path).deletingLastPathComponent().path
        guard roots.contains(directory) || roots.contains(where: { root in
            directory.hasPrefix(root.hasSuffix("/") ? root : root + "/")
        }) else { return nil }
        guard let next = Self.entries(at: directory) else { return nil }

        lock.lock()
        guard var watch = watches[original] else {
            lock.unlock()
            return nil
        }
        let previous = watch.listings[directory]
        watch.listings[directory] = next
        watches[original] = watch
        lock.unlock()
        return VolumeFileActivity.diff(previous: previous, next: next)
    }

    private static func handle(
        _ info: UnsafeMutableRawPointer?,
        _ count: Int,
        _ eventPaths: UnsafeMutableRawPointer,
        _ eventFlags: UnsafePointer<FSEventStreamEventFlags>?
    ) {
        guard let info, let eventFlags, count > 0 else { return }
        let monitor = Unmanaged<VolumeFileMonitor>.fromOpaque(info).takeUnretainedValue()
        let paths = unsafeBitCast(eventPaths, to: NSArray.self)
        var batches: [String: VolumeFileActivity.Batch] = [:]
        monitor.lock.lock()
        let watches = Array(monitor.watches.values)
        monitor.lock.unlock()
        for index in 0..<count {
            guard let path = paths[index] as? String else { continue }
            guard let watch = match(path, in: watches) else { continue }
            let flags = FSEventStreamEventFlags(eventFlags[index])
            if VolumeFileActivity.isRemount(flags) { continue }
            let directory = URL(fileURLWithPath: path).deletingLastPathComponent().path
            var batch = batches[watch.original, default: .init()]
            if let kind = VolumeFileActivity.kind(
                volumeRoot: watch.resolved, path: path, flags: flags
            ) {
                batch.note(kind, in: directory)
            } else if VolumeFileActivity.needsListing(
                volumeRoot: watch.resolved, path: path, flags: flags
            ), let kind = monitor.consume(original: watch.original, path: path) {
                batch.note(kind, in: directory)
            }
            batches[watch.original] = batch
        }
        for (root, batch) in batches where batch.kind != .idle {
            monitor.report(root, batch.kind)
        }
    }

    private static func match(_ path: String, in watches: [Watch]) -> Watch? {
        watches
            .filter { watch in
                path == watch.resolved || path == watch.original
                    || path.hasPrefix(watch.resolved.hasSuffix("/") ? watch.resolved : watch.resolved + "/")
                    || path.hasPrefix(watch.original.hasSuffix("/") ? watch.original : watch.original + "/")
            }
            .max(by: { $0.resolved.count < $1.resolved.count })
    }

    private static func entries(at directory: String) -> Set<String>? {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory) else { return nil }
        return Set(names.filter(VolumeFileActivity.isUserEntry))
    }
}
