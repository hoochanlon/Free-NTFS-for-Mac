import AVFoundation
import CoreGraphics
import Darwin
import Foundation
import ImageIO
import UniformTypeIdentifiers

actor SkinImageStore {
    static let shared = SkinImageStore()
    private struct BuiltIn {
        let id: String
        let file: String
        let replaces: [String]
    }

    private static let green = BuiltIn(id: "iPhone 11 Green", file: "iPhone11 green colour wallpaper.mp4", replaces: ["Rebecca", "Edge Runner"])
    private static let anthem = BuiltIn(id: "Anthem of the Heart", file: "Anthem of the Heart.jpg", replaces: [])
    private static let slots = [
        BuiltIn(id: "macOS Minimal White", file: "macos minimal white wallpaper.jpg", replaces: ["Edge Delivery"]),
        green,
        BuiltIn(id: "Windows 11", file: "windows11 wallpaper.webp", replaces: ["Night City"])
    ]
    static let builtIns = slots.map(\.id)
    private static let catalog = slots + [anthem]

    static func artworkID(for id: String, lite: Bool) -> String {
        lite && id == green.id ? anthem.id : id
    }

    // 首次显示皮肤页时只解码一次随包的 640 × 360 封面，不在主线程读取原图或抽取视频帧。
    static let builtInPreviews: [String: CGImage] = catalog.reduce(into: [:]) { previews, item in
        let id = item.id
        guard let url = Bundle.module.url(forResource: "\(id).preview", withExtension: "jpg", subdirectory: "Wallpapers") else { return }
        previews[id] = thumbnail(at: url, maxPixelSize: 640)
    }

    static func migratedSkinID(_ id: String) -> String {
        catalog.first { $0.replaces.contains(id) }?.id ?? id
    }

    static let maxCustomSkins = 11
    static let maxImageMB = 10
    static let maxVideoMB = 200

    enum ImportError: Error, Equatable {
        case imageTooLarge, videoTooLarge, customLimitReached, duplicateImage
    }

    // 图片仍为 UUID.nigateskin。视频保留容器后缀供 AVFoundation 使用，
    // 另加专用前缀，绝不把目录中普通的 UUID.mp4 当作自己的副本。
    private static let copyExtension = "nigateskin"
    private static let videoPrefix = "nigateskin-"
    private static let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]
    private let directory: URL

    init(directory: URL = NigateProfile.current.backgroundsDirectory) {
        self.directory = directory
    }

    private static func isImageID(_ id: String) -> Bool {
        UUID(uuidString: id)?.uuidString == id
    }

    nonisolated static func isVideo(_ id: String) -> Bool {
        if let builtIn = catalog.first(where: { $0.id == id }) {
            return videoExtensions.contains((builtIn.file as NSString).pathExtension)
        }
        return isCustomVideoID(id)
    }

    private static func isCustomVideoID(_ id: String) -> Bool {
        let parts = id.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        return parts.count == 2 && videoExtensions.contains(String(parts[1])) && isImageID(String(parts[0]))
    }

    func customIDs(createDirectory: Bool = true) throws -> [String] {
        try checkDirectory(create: createDirectory)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return files.compactMap { url -> String? in
            let name = url.lastPathComponent
            let id: String
            if name.hasPrefix(Self.videoPrefix) {
                id = String(name.dropFirst(Self.videoPrefix.count))
                guard Self.isCustomVideoID(id) else { return nil }
            } else {
                guard url.pathExtension == Self.copyExtension else { return nil }
                id = url.deletingPathExtension().lastPathComponent
                guard Self.isImageID(id) else { return nil }
            }
            return Self.isRegularFile(url) ? id : nil
        }.sorted()
    }

    func importImage(from url: URL) throws -> String {
        let staging = try stageCopy(from: url, fileExtension: "tmp")
        defer { discardStaging(staging) }
        guard Self.thumbnail(at: staging, maxPixelSize: 256) != nil else {
            throw CocoaError(.fileReadCorruptFile)
        }
        // 两个图片入口都在此处同步查重并发布，期间不让 actor 重入。
        let ids = try customIDs()
        guard let size = Self.regularFileSize(staging) else { throw CocoaError(.fileReadInvalidFileName) }
        for id in ids where Self.isImageID(id) {
            let copy = copyURL(for: id)
            if Self.regularFileSize(copy) == size,
               FileManager.default.contentsEqual(atPath: staging.path, andPath: copy.path) {
                throw ImportError.duplicateImage
            }
        }
        let id = UUID().uuidString
        try FileManager.default.moveItem(at: staging, to: copyURL(for: id))
        return id
    }

    func importBackground(from url: URL) async throws -> String {
        let ext = url.pathExtension.lowercased()
        guard Self.videoExtensions.contains(ext) else { return try importImage(from: url) }

        try Task.checkCancellation()
        let staging = try stageCopy(from: url, fileExtension: ext)
        defer { discardStaging(staging) }
        _ = try await Self.videoThumbnail(at: staging, maxPixelSize: 256)
        try Task.checkCancellation()
        // 异步验证期间 actor 可重入；发布前重新检查目录和副本。
        try checkDirectory()
        try checkCustomLimit()
        try Self.validateImportFile(staging, isVideo: true)
        let id = "\(UUID().uuidString).\(ext)"
        try FileManager.default.moveItem(at: staging, to: copyURL(for: id))
        return id
    }

    private func checkCustomLimit() throws {
        guard try customIDs().count < Self.maxCustomSkins else { throw ImportError.customLimitReached }
    }

    private static func validateImportFile(_ url: URL, isVideo: Bool, allowHardLinks: Bool = false) throws {
        guard let size = regularFileSize(url, allowHardLinks: allowHardLinks) else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        // 与访达一致，按十进制 MB 比较文件的逻辑大小。
        let limit = isVideo ? maxVideoMB : maxImageMB
        guard size <= limit * 1_000_000 else {
            throw isVideo ? ImportError.videoTooLarge : ImportError.imageTooLarge
        }
    }

    private func stageCopy(from url: URL, fileExtension: String) throws -> URL {
        guard url.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // 原件可能另有硬链接；实际保存的副本必须是独立文件。
        let isVideo = Self.videoExtensions.contains(fileExtension)
        try Self.validateImportFile(url, isVideo: isVideo, allowHardLinks: true)
        try checkCustomLimit()
        let staging = directory.appending(component: ".\(UUID().uuidString).\(fileExtension)")
        // 只在复制期间访问原件，验证应用目录中的实际字节，再同目录改名发布。
        do {
            try FileManager.default.copyItem(at: url, to: staging)
            try Self.validateImportFile(staging, isVideo: isVideo)
            return staging
        } catch {
            if (error as? CocoaError)?.code != .fileWriteFileExists { discardStaging(staging) }
            throw error
        }
    }

    private func discardStaging(_ url: URL) {
        guard (try? checkDirectory()) != nil else { return }
        _ = unlink(url.path)
    }

    func remove(_ id: String) throws {
        let url = try existingCopy(for: id)
        // 即使文件在检查后变成了目录，也绝不递归删除。
        guard unlink(url.path) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    func removeBackgrounds(_ ids: Set<String>) -> Set<String> {
        ids.filter { (try? remove($0)) != nil }
    }

    private func mediaURL(for id: String) -> URL? {
        if let builtIn = Self.catalog.first(where: { $0.id == id }) {
            return Bundle.module.url(forResource: builtIn.file, withExtension: nil, subdirectory: "Wallpapers")
        }
        return try? existingCopy(for: id)
    }

    func videoURL(for id: String) async -> URL? {
        guard Self.isVideo(id) else { return nil }
        return mediaURL(for: id)
    }

    // 两条串行解码通道，预览排队不占用背景解码器或文件管理 actor。
    private actor ImageDecoder {
        func decode(at url: URL, maxPixelSize: Int) -> CGImage? {
            guard !Task.isCancelled else { return nil }
            let image = SkinImageStore.thumbnail(at: url, maxPixelSize: maxPixelSize, cancellable: true)
            return Task.isCancelled ? nil : image
        }
    }

    private static let backgroundDecoder = ImageDecoder()
    private static let previewDecoder = ImageDecoder()

    func image(for id: String, maxPixelSize: Int, isPreview: Bool = false) async -> CGImage? {
        guard !Task.isCancelled, maxPixelSize > 0 else { return nil }
        let isBuiltIn = Self.catalog.contains { $0.id == id }
        guard let url = mediaURL(for: id), !Task.isCancelled else { return nil }

        let image: CGImage?
        if Self.isVideo(id) {
            image = try? await Self.videoThumbnail(at: url, maxPixelSize: maxPixelSize)
        } else {
            let decoder = isPreview ? Self.previewDecoder : Self.backgroundDecoder
            image = await decoder.decode(at: url, maxPixelSize: maxPixelSize)
        }
        guard let image, !Task.isCancelled else { return nil }
        // 等待解码期间 remove 可重入；返回前重新校验自定义副本。
        if !isBuiltIn, (try? existingCopy(for: id)) != url { return nil }
        return Task.isCancelled ? nil : image
    }

    private func checkDirectory(create: Bool = false) throws {
        guard directory.isFileURL else { throw CocoaError(.fileReadUnsupportedScheme) }
        let manager = FileManager.default
        // 分别检查 Nigate 与 Backgrounds，拒绝通过符号链接将操作转向其他目录。
        for folder in [directory.deletingLastPathComponent(), directory] {
            if create { try manager.createDirectory(at: folder, withIntermediateDirectories: true) }
            let attributes = try manager.attributesOfItem(atPath: folder.path)
            guard attributes[.type] as? FileAttributeType == .typeDirectory else {
                throw CocoaError(.fileReadInvalidFileName)
            }
        }
    }

    private func copyURL(for id: String) -> URL {
        let name = Self.isCustomVideoID(id) ? Self.videoPrefix + id : "\(id).\(Self.copyExtension)"
        return directory.appending(component: name)
    }

    private func existingCopy(for id: String) throws -> URL {
        guard Self.isImageID(id) || Self.isCustomVideoID(id) else { throw CocoaError(.fileReadInvalidFileName) }
        try checkDirectory()
        let url = copyURL(for: id)
        guard Self.isRegularFile(url) else { throw CocoaError(.fileReadNoSuchFile) }
        return url
    }

    private static func videoThumbnail(at url: URL, maxPixelSize: Int) async throws -> CGImage {
        try Task.checkCancellation()
        // 禁止引用外部媒体；AVFoundation 对象均留在此异步方法内。
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetReferenceRestrictionsKey: AVAssetReferenceRestrictions.forbidAll.rawValue
        ])
        let (duration, playable) = try await asset.load(.duration, .isPlayable)
        try Task.checkCancellation()
        guard playable, duration.seconds.isFinite, duration.seconds > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let tracks = try await asset.loadTracks(withMediaType: .video)
        try Task.checkCancellation()
        for track in tracks {
            let trackPlayable = try await track.load(.isPlayable)
            try Task.checkCancellation()
            guard trackPlayable else { continue }
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
            let image = try await generator.image(at: .zero).image
            try Task.checkCancellation()
            return image
        }
        throw CocoaError(.fileReadCorruptFile)
    }

    private static func isRegularFile(_ url: URL) -> Bool {
        regularFileSize(url) != nil
    }

    private static func regularFileSize(_ url: URL, allowHardLinks: Bool = false) -> Int? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              attributes[.type] as? FileAttributeType == .typeRegular else { return nil }
        // 硬链接也会报告为普通文件。受管理的副本不应与其他路径共享同一个文件。
        guard allowHardLinks || attributes[.referenceCount] as? Int == 1 else { return nil }
        return attributes[.size] as? Int
    }

    private static func thumbnail(at url: URL, maxPixelSize: Int, cancellable: Bool = false) -> CGImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options),
              let type = CGImageSourceGetType(source), UTType(type as String)?.conforms(to: .image) == true,
              CGImageSourceGetCount(source) > 0 else { return nil }
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        // 只允许显示请求在读取元数据后跳过解码，导入仍完整验证副本。
        if cancellable && Task.isCancelled { return nil }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else { return nil }
        return image
    }
}
