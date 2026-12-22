import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import Nigate

final class SkinImageStoreTests: XCTestCase {
    private func temporaryRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        addTeardownBlock { try FileManager.default.removeItem(at: root) }
        return root
    }

    private func orientedJPEG(in root: URL, width: Int = 80, orientation: Int = 6) throws -> URL {
        let url = root.appending(component: width == 80 ? "original.jpg" : "image-\(width).jpg")
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.fill(CGRect(x: 0, y: 0, width: CGFloat(width), height: 40))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(
            url as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ))
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    // 生成有旋转矩阵的横向 H.264 短片；正确应用轨道变换后封面应为竖向。
    private func makeMovie(at url: URL, type: AVFileType = .mp4,
                           isolation: isolated (any Actor)? = #isolation) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: type)
        let width = 160, height = 96
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height
        ])
        input.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: CGFloat(height), ty: 0)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
        XCTAssertEqual(status, kCVReturnSuccess)
        let frame = try XCTUnwrap(buffer)
        guard CVPixelBufferLockBaseAddress(frame, []) == kCVReturnSuccess else {
            throw CocoaError(.fileWriteUnknown)
        }
        memset(CVPixelBufferGetBaseAddress(frame), 0xff, CVPixelBufferGetBytesPerRow(frame) * height)
        CVPixelBufferUnlockBaseAddress(frame, [])
        for index in 0..<2 {
            guard adaptor.append(frame, withPresentationTime: CMTime(value: Int64(index), timescale: 4)) else {
                throw writer.error ?? CocoaError(.fileWriteUnknown)
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: 1, timescale: 2))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    private func makeAudioOnlyFile(at url: URL) throws {
        let audio = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1
        ])
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 4410))
        buffer.frameLength = buffer.frameCapacity
        let samples = try XCTUnwrap(buffer.floatChannelData)
        samples[0].initialize(repeating: 0, count: Int(buffer.frameLength))
        try audio.write(from: buffer)
    }

    func testBackgroundSizeLimitsAreInclusive() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let image = try orientedJPEG(in: root)
        let video = root.appending(component: "movie.mp4")
        try await makeMovie(at: video)

        let cases: [(URL, UInt64, SkinImageStore.ImportError)] = [
            (image, 10_000_000, .imageTooLarge), (video, 200_000_000, .videoTooLarge)
        ]
        for (url, limit, expected) in cases {
            // 扩展为稀疏文件，不在内存中构造大块数据。
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.truncate(atOffset: limit + 1)
            do {
                _ = try await store.importBackground(from: url)
                XCTFail("应拒绝超过上限 1 字节的文件")
            } catch let error as SkinImageStore.ImportError {
                XCTAssertEqual(error, expected)
            }
            try handle.truncate(atOffset: limit)
            let id = try await store.importBackground(from: url)
            try await store.remove(id)
            XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
        }
    }

    func testImagesAndVideosShareCustomLimitAcrossReopens() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let image = try orientedJPEG(in: root)
        let video = root.appending(component: "movie.mp4")
        try await makeMovie(at: video)
        let videoID = try await store.importBackground(from: video)
        for width in 81...90 {
            _ = try await store.importImage(from: orientedJPEG(in: root, width: width))
        }

        let reopened = SkinImageStore(directory: directory)
        for url in [image, video] {
            do {
                _ = try await reopened.importBackground(from: url)
                XCTFail("不应允许第 12 个自定义背景")
            } catch let error as SkinImageStore.ImportError {
                XCTAssertEqual(error, .customLimitReached)
            }
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 11)
        try await reopened.remove(videoID)
        _ = try await reopened.importImage(from: image)
        let ids = try await reopened.customIDs()
        XCTAssertEqual(ids.count, 11)
    }

    func testConcurrentVideoImportsShareLastSlot() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let video = root.appending(component: "movie.mp4")
        try await makeMovie(at: video)
        for width in 81...90 {
            _ = try await store.importImage(from: orientedJPEG(in: root, width: width))
        }

        @Sendable func importVideo() async throws -> Bool {
            do {
                _ = try await store.importBackground(from: video)
                return true
            } catch SkinImageStore.ImportError.customLimitReached {
                return false
            }
        }

        async let first = importVideo()
        async let second = importVideo()
        let results = try await [first, second]
        XCTAssertEqual(results.filter { $0 }.count, 1)
        let ids = try await store.customIDs()
        XCTAssertEqual(ids.count, 11)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 11)
    }

    private func assertCannotImport(_ url: URL, into store: SkinImageStore) async {
        do {
            _ = try await store.importBackground(from: url)
            XCTFail("不应导入：\(url)")
        } catch {}
    }

    private func assertNoVideo(_ id: String, from store: SkinImageStore) async {
        let url = await store.videoURL(for: id)
        let cover = await store.image(for: id, maxPixelSize: 64)
        XCTAssertNil(url, id)
        XCTAssertNil(cover, id)
        await assertCannotRemove(id, from: store)
    }

    private func assertCannotRemove(_ id: String, from store: SkinImageStore) async {
        do {
            try await store.remove(id)
            XCTFail("不应删除：\(id)")
        } catch {}
    }

    @MainActor
    func testFreshProfilesIsolateSettingsUnlockAndCustomBackgrounds() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let root = try temporaryRoot()
        func profile(_ flags: String...) -> NigateProfile {
            NigateProfile(arguments: ["nigate"] + flags, applicationSupport: root, temporaryDirectory: root)
        }
        let regular = profile()
        XCTAssertEqual(regular.settingsURL.path, root.appending(path: "Nigate/settings.json").path)
        XCTAssertEqual(regular.backgroundsDirectory.path, root.appending(path: "Nigate/Backgrounds").path)
        let originals = SkinImageStore(directory: regular.backgroundsDirectory)
        let source = try orientedJPEG(in: root)
        let id = try await originals.importImage(from: source)
        var saved = AppSettings()
        saved.liteSkinsUnlocked = true
        saved.skinID = id
        saved.startupTab = .devices
        saved.themeIsLight = false
        saved.restoreStatusLock = true
        saved.manuallyReadOnlyDevices = ["disk901s1"]
        SettingsStore.save(saved, to: regular.settingsURL)

        let lite = profile("--lite", "--fresh")
        let model = AppModel(settings: SettingsStore.load(from: lite.settingsURL), hasGuide: false) {
            SettingsStore.save($0, to: lite.settingsURL)
        }
        XCTAssertEqual(model.settings, AppSettings())
        XCTAssertFalse(model.hasSkins)
        let imports = SkinImageStore(directory: lite.backgroundsDirectory)
        let initialIDs = try await imports.customIDs()
        XCTAssertTrue(initialIDs.isEmpty)
        model.setTab(.devices)
        model.beginDeviceScan()
        model.endDeviceScan(published: true)
        model.unlockLiteSkins()
        let imported = try await imports.importImage(from: source)
        model.settings.skinID = imported
        model.settings.confirmEject = false
        model.persist()
        XCTAssertTrue(model.hasSkins)
        XCTAssertEqual(SettingsStore.load(from: lite.settingsURL), model.settings)

        // 即使上一次没有正常退出，也不复用任何临时数据。
        for next in [profile("--fresh"), profile("--fresh", "--lite")] {
            XCTAssertNotEqual(next.settingsURL, lite.settingsURL)
            XCTAssertEqual(SettingsStore.load(from: next.settingsURL), AppSettings())
            let ids = try await SkinImageStore(directory: next.backgroundsDirectory).customIDs()
            XCTAssertTrue(ids.isEmpty)
            next.discardIfTemporary()
        }
        lite.discardIfTemporary()
        XCTAssertFalse(FileManager.default.fileExists(atPath: lite.settingsURL.deletingLastPathComponent().path))
        regular.discardIfTemporary()
        XCTAssertEqual(SettingsStore.load(from: profile("--lite").settingsURL), saved)
        let remaining = try await originals.customIDs()
        XCTAssertEqual(remaining, [id])
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }

    func testLiteSkinComboNeedsOneContinuousMove() {
        let arrows: [UInt16] = [125, 124, 125, 124, 0]
        let letters: [UInt16] = [1, 2, 1, 2, 38]
        func play(_ codes: [UInt16], interval: TimeInterval = 0.12) -> [LiteSkinCombo.Result] {
            var combo = LiteSkinCombo()
            return codes.enumerated().map { combo.press($0.element, at: Double($0.offset) * interval) }
        }
        for move in [arrows, letters] {
            XCTAssertEqual(play(move), [.matching, .matching, .matching, .matching, .unlocked])
            XCTAssertEqual(play(move, interval: 0.2).last, .unlocked)
            XCTAssertFalse(play(move, interval: 0.21).contains(.unlocked))
            var combo = LiteSkinCombo()
            for (key, time) in zip(move, [0.0, 0.1, 0.31, 0.41, 0.51]) {
                XCTAssertNotEqual(combo.press(key, at: time), .unlocked)
            }
            XCTAssertFalse(play(Array(move.prefix(3)) + [53] + move.suffix(2)).contains(.unlocked))
            XCTAssertEqual(play(Array(move.prefix(2)) + move).last, .unlocked)
        }
        XCTAssertFalse(play([125, 124, 125, 124, 38]).contains(.unlocked))
        XCTAssertFalse(play([1, 2, 1, 2, 0]).contains(.unlocked))
    }

    func testReplacedBuiltInSkinsMigrateByPosition() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        var settings = AppSettings()
        for (old, current) in [
            ("Edge Delivery", "macOS Minimal White"),
            ("Rebecca", "iPhone 11 Green"),
            ("Edge Runner", "iPhone 11 Green"),
            ("Night City", "Windows 11")
        ] {
            settings.skinID = old
            SettingsStore.save(settings, to: url)
            XCTAssertEqual(SettingsStore.load(from: url).skinID, current, old)
        }
    }

    @MainActor
    func testLiteSkinUnlockRequiresEmptyDevicesAndSurvivesRestart() throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"skinID":"Windows 11"}"#.utf8).write(to: url)
        let lite = AppModel(settings: SettingsStore.load(from: url), hasGuide: false) {
            SettingsStore.save($0, to: url)
        }
        XCTAssertFalse(lite.hasSkins)
        lite.setTab(.devices)
        lite.beginDeviceScan()
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.endDeviceScan(published: true)
        lite.setTab(.settings)
        lite.unlockLiteSkins()
        XCTAssertFalse(lite.hasSkins)
        lite.setTab(.devices)
        lite.aboutOpen = true
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.aboutOpen = false
        lite.progressHint = "Busy"
        XCTAssertFalse(lite.canUnlockLiteSkins)
        lite.progressHint = nil
        XCTAssertTrue(lite.canUnlockLiteSkins)
        lite.unlockLiteSkins()
        XCTAssertTrue(lite.hasSkins)
        XCTAssertFalse(lite.canUnlockLiteSkins)
        XCTAssertEqual(lite.tab, .devices)

        let reopened = AppModel(settings: SettingsStore.load(from: url), hasGuide: false) { _ in }
        XCTAssertEqual(reopened.activeSkinID, "Windows 11")
        reopened.setTab(.skins)
        XCTAssertEqual(reopened.tab, .skins)
    }

    func testBuiltInPreviewsAreAvailableSynchronously() throws {
        for id in SkinImageStore.builtIns {
            let poster = try XCTUnwrap(SkinImageStore.builtInPreviews[id], id)
            XCTAssertEqual(poster.width, 640, id)
            XCTAssertEqual(poster.height, 360, id)
            XCTAssertTrue(SkinImageStore.builtInPreviews[id] === poster, id)
        }
    }

    @MainActor
    func testLiteUsesStaticArtworkForTheSharedVideoSlot() async throws {
        let previous = L10n.language
        defer { L10n.apply(previous) }
        var settings = AppSettings()
        settings.skinID = "iPhone 11 Green"
        let lite = AppModel(settings: settings, hasGuide: false) { _ in }
        let ids = SkinImageStore.builtIns.map(lite.skinArtworkID(for:))
        XCTAssertEqual(ids, ["macOS Minimal White", "Anthem of the Heart", "Windows 11"])
        let id = try XCTUnwrap(lite.activeSkinID)
        XCTAssertEqual(id, ids[1])
        XCTAssertFalse(SkinImageStore.isVideo(id))
        let icon = try XCTUnwrap(Bundle.module.url(forResource: "skin", withExtension: "svg", subdirectory: "Icons"))
        XCTAssertNotNil(NSImage(contentsOf: icon))
        let poster = try XCTUnwrap(SkinImageStore.builtInPreviews[id])
        XCTAssertEqual(poster.width, 640)
        XCTAssertEqual(poster.height, 360)
        let store = SkinImageStore(directory: try temporaryRoot().appending(component: "Backgrounds"))
        let image = await store.image(for: id, maxPixelSize: 96)
        XCTAssertNotNil(image)
        let videoURL = await store.videoURL(for: id)
        XCTAssertNil(videoURL)

        let full = AppModel(settings: lite.settings, hasGuide: true) { _ in }
        XCTAssertEqual(full.activeSkinID, "iPhone 11 Green")
    }

    func testBundledBackgroundsAreReadableAndNotRemovable() async throws {
        let store = SkinImageStore(directory: try temporaryRoot().appending(component: "Backgrounds"))
        let icon = try XCTUnwrap(Bundle.module.url(forResource: "cyber-eye", withExtension: "svg", subdirectory: "Icons"))
        XCTAssertFalse(try Data(contentsOf: icon).isEmpty)
        XCTAssertEqual(SkinImageStore.builtIns, ["macOS Minimal White", "iPhone 11 Green", "Windows 11"])
        for id in SkinImageStore.builtIns {
            await assertCannotRemove(id, from: store)
            let isVideo = id == "iPhone 11 Green"
            XCTAssertEqual(SkinImageStore.isVideo(id), isVideo, id)
            let url = await store.videoURL(for: id)
            XCTAssertEqual(url?.lastPathComponent, isVideo ? "iPhone11 green colour wallpaper.mp4" : nil, id)
            let result = await store.image(for: id, maxPixelSize: 96, isPreview: true)
            let image = try XCTUnwrap(result, id)
            XCTAssertLessThanOrEqual(max(image.width, image.height), 96)
        }
    }

    func testPreCancelledSkinLoadsReturnNilAndRetriesSucceed() async throws {
        let root = try temporaryRoot()
        let store = SkinImageStore(directory: root.appending(component: "Backgrounds"))
        let source = try orientedJPEG(in: root)
        let customID = try await store.importImage(from: source)
        let builtInID = try XCTUnwrap(SkinImageStore.builtIns.first)

        for id in [customID, builtInID] {
            for isPreview in [false, true] {
                // 在任务内先取消再请求，不依赖调度顺序或解码耗时。
                let cancelled = await Task {
                    withUnsafeCurrentTask { $0?.cancel() }
                    return await store.image(for: id, maxPixelSize: 32, isPreview: isPreview)
                }.value
                XCTAssertNil(cancelled, "\(id), isPreview=\(isPreview)")

                let retry = await store.image(for: id, maxPixelSize: 32, isPreview: isPreview)
                let image = try XCTUnwrap(retry, "\(id), isPreview=\(isPreview)")
                XCTAssertLessThanOrEqual(max(image.width, image.height), 32)
            }
        }
    }

    func testRenamedDuplicateIsRejectedAcrossReopensUntilCopiesAreRemoved() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let source = try orientedJPEG(in: root)
        let original = try Data(contentsOf: source)
        let id = try await store.importImage(from: source)
        let manager = FileManager.default
        let renamed = root.appending(component: "renamed.jpeg")
        try manager.moveItem(at: source, to: renamed)

        let reopened = SkinImageStore(directory: directory)
        do {
            _ = try await reopened.importBackground(from: renamed)
            XCTFail("改名不能绕过查重")
        } catch SkinImageStore.ImportError.duplicateImage {}
        XCTAssertEqual(try manager.contentsOfDirectory(atPath: directory.path), ["\(id).nigateskin"])

        // 模拟旧版本保存的重复副本，查重不得清理其中任何一份。
        let legacy = UUID().uuidString
        try manager.copyItem(at: renamed, to: directory.appending(component: "\(legacy).nigateskin"))
        do {
            _ = try await reopened.importImage(from: renamed)
            XCTFail("直接导入图片也应查重")
        } catch SkinImageStore.ImportError.duplicateImage {}
        let ids = try await reopened.customIDs()
        XCTAssertEqual(Set(ids), [id, legacy])
        try await reopened.remove(id)
        try await reopened.remove(legacy)
        XCTAssertTrue(try manager.contentsOfDirectory(atPath: directory.path).isEmpty)
        _ = try await reopened.importImage(from: renamed)
        XCTAssertEqual(try Data(contentsOf: renamed), original)
    }

    func testSamePathAndSizeWithDifferentImageBytesIsAccepted() async throws {
        let root = try temporaryRoot()
        let store = SkinImageStore(directory: root.appending(component: "Backgrounds"))
        let source = try orientedJPEG(in: root)
        let original = try Data(contentsOf: source)
        let first = try await store.importImage(from: source)
        try FileManager.default.removeItem(at: source)
        let replacement = try orientedJPEG(in: root, orientation: 8)
        let changed = try Data(contentsOf: replacement)
        XCTAssertEqual(source, replacement)
        XCTAssertEqual(original.count, changed.count)
        XCTAssertNotEqual(original, changed)
        let second = try await store.importBackground(from: replacement)
        let ids = try await store.customIDs()
        XCTAssertEqual(ids, [first, second].sorted())
    }

    func testBatchRemovalSkipsFailuresAndProtectsOriginals() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let image = try orientedJPEG(in: root)
        let video = root.appending(component: "movie.mp4")
        try await makeMovie(at: video)
        let imageBytes = try Data(contentsOf: image), videoBytes = try Data(contentsOf: video)
        let imageID = try await store.importImage(from: image)
        let videoID = try await store.importBackground(from: video)
        let survivor = try await store.importImage(from: orientedJPEG(in: root, width: 81))
        let linkedID = UUID().uuidString
        let link = directory.appending(component: "\(linkedID).nigateskin")
        try FileManager.default.linkItem(at: image, to: link)

        let removed = await store.removeBackgrounds([
            imageID, videoID, linkedID, UUID().uuidString, "Rebecca", "../original.jpg", video.path
        ])
        XCTAssertEqual(removed, [imageID, videoID])
        let remaining = try await store.customIDs()
        XCTAssertEqual(remaining, [survivor])
        XCTAssertTrue(FileManager.default.fileExists(atPath: link.path))
        XCTAssertEqual(try Data(contentsOf: image), imageBytes)
        XCTAssertEqual(try Data(contentsOf: video), videoBytes)
        let retry = await store.removeBackgrounds(removed)
        XCTAssertTrue(retry.isEmpty)
    }

    func testImportSurvivesReopeningAndRemovalOnlyAffectsOneCopy() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let source = try orientedJPEG(in: root)
        let original = try Data(contentsOf: source)
        let store = SkinImageStore(directory: directory)
        let id = try await store.importImage(from: source)
        let second = try await store.importImage(from: orientedJPEG(in: root, width: 81))
        XCTAssertEqual(UUID(uuidString: id)?.uuidString, id)
        XCTAssertNotEqual(id, second)

        let reopened = SkinImageStore(directory: directory)
        let ids = try await reopened.customIDs()
        XCTAssertEqual(Set(ids), [id, second])
        let result = await reopened.image(for: id, maxPixelSize: 32)
        let image = try XCTUnwrap(result)
        XCTAssertGreaterThan(image.height, image.width, "应应用 EXIF 方向")
        XCTAssertLessThanOrEqual(image.height, 32)
        let invalidSize = await reopened.image(for: id, maxPixelSize: 0)
        XCTAssertNil(invalidSize)

        try await reopened.remove(id)
        let remaining = try await store.customIDs()
        XCTAssertEqual(remaining, [second])
        let removed = await store.image(for: id, maxPixelSize: 32)
        XCTAssertNil(removed)
        await assertCannotRemove(id, from: store)
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    func testInvalidContentAndPathsAreRejected() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let invalid = root.appending(component: "broken.png")
        try Data("not an image".utf8).write(to: invalid)
        do {
            _ = try await store.importImage(from: invalid)
            XCTFail("不应接受无法解码的图片")
        } catch {}
        let ids = try await store.customIDs()
        XCTAssertTrue(ids.isEmpty)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)

        let source = try orientedJPEG(in: root)
        let original = try Data(contentsOf: source)
        for id in ["", "..", "../original.jpg", source.path, source.absoluteString, "Edge Runner.jpg"] {
            await assertCannotRemove(id, from: store)
            let result = await store.image(for: id, maxPixelSize: 32)
            XCTAssertNil(result)
        }
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    func testLinksAndDirectoriesCannotStandInForCopies() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let source = try orientedJPEG(in: root)
        let store = SkinImageStore(directory: directory)
        let id = try await store.importImage(from: source)
        let manager = FileManager.default
        let files = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let copy = try XCTUnwrap(files.first)
        try manager.removeItem(at: copy)
        try manager.createSymbolicLink(at: copy, withDestinationURL: source)
        let ids = try await store.customIDs()
        XCTAssertTrue(ids.isEmpty)
        let linked = await store.image(for: id, maxPixelSize: 32)
        XCTAssertNil(linked)
        await assertCannotRemove(id, from: store)
        try manager.removeItem(at: copy)
        try manager.createDirectory(at: copy, withIntermediateDirectories: false)
        await assertCannotRemove(id, from: store)
        XCTAssertTrue(manager.fileExists(atPath: copy.path))
        XCTAssertTrue(manager.fileExists(atPath: source.path))
    }

    func testVideoAndImageBackgroundsSurviveReopeningAndRemoveIndependently() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let jpeg = try orientedJPEG(in: root)
        let imageID = try await store.importBackground(from: jpeg)
        XCTAssertEqual(UUID(uuidString: imageID)?.uuidString, imageID)
        XCTAssertFalse(SkinImageStore.isVideo(imageID))
        let imageVideoURL = await store.videoURL(for: imageID)
        XCTAssertNil(imageVideoURL)

        let source = root.appending(component: "horizontal.MP4")
        try await makeMovie(at: source)
        let id = try await store.importBackground(from: source)
        let second = try await store.importBackground(from: source)
        XCTAssertTrue(SkinImageStore.isVideo(id))
        XCTAssertTrue(id.hasSuffix(".mp4"))
        XCTAssertNotEqual(id, second)
        let reopened = SkinImageStore(directory: directory)
        let ids = try await reopened.customIDs()
        XCTAssertEqual(ids, [imageID, id, second].sorted())
        let result = await reopened.videoURL(for: id)
        let copy = try XCTUnwrap(result)
        XCTAssertEqual(copy.deletingLastPathComponent().standardizedFileURL.path, directory.standardizedFileURL.path)
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: source.path, andPath: copy.path))
        try await reopened.remove(id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
        await assertNoVideo(id, from: store)
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        try FileManager.default.removeItem(at: source)

        let remaining = try await store.customIDs()
        XCTAssertEqual(remaining, [imageID, second].sorted())
        let cover = await reopened.image(for: second, maxPixelSize: 64)
        let image = try XCTUnwrap(cover)
        XCTAssertGreaterThan(image.height, image.width, "应应用视频轨道变换")
        XCTAssertLessThanOrEqual(image.height, 64)
        let invalid = await reopened.image(for: second, maxPixelSize: 0)
        XCTAssertNil(invalid)
        let still = await reopened.image(for: imageID, maxPixelSize: 32)
        XCTAssertNotNil(still)
    }

    func testVideoContainersAndDamagedCopy() async throws {
        let root = try temporaryRoot()
        let store = SkinImageStore(directory: root.appending(component: "Backgrounds"))
        for type: AVFileType in [.mov, .m4v] {
            let ext = type == .mov ? "mov" : "m4v"
            let source = root.appending(component: "movie.\(ext)")
            try await makeMovie(at: source, type: type)
            let id = try await store.importBackground(from: source)
            XCTAssertTrue(SkinImageStore.isVideo(id))
            let result = await store.videoURL(for: id)
            let copy = try XCTUnwrap(result)
            XCTAssertEqual(copy.pathExtension, ext)
            let cover = await store.image(for: id, maxPixelSize: 64)
            XCTAssertNotNil(cover)
            try Data("broken".utf8).write(to: copy, options: .atomic)
            let damaged = await store.image(for: id, maxPixelSize: 64)
            XCTAssertNil(damaged)
            try await store.remove(id)
            XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        }
    }

    func testInvalidVideoImportsLeaveNoCopiesOrStagingFiles() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let manager = FileManager.default
        let invalid = root.appending(component: "broken.mp4")
        try Data("broken".utf8).write(to: invalid)
        let disguised = root.appending(component: "still.mov")
        try manager.copyItem(at: orientedJPEG(in: root), to: disguised)
        let audio = root.appending(component: "audio.m4a")
        try makeAudioOnlyFile(at: audio)
        let audioOnly = root.appending(component: "audio.m4v")
        try manager.copyItem(at: audio, to: audioOnly)
        let movie = root.appending(component: "valid.mp4")
        try await makeMovie(at: movie)
        let unsupported = root.appending(component: "movie.avi")
        try manager.copyItem(at: movie, to: unsupported)
        let link = root.appending(component: "link.mp4")
        try manager.createSymbolicLink(at: link, withDestinationURL: movie)
        let remote = try XCTUnwrap(URL(string: "https://example.invalid/movie.mp4"))
        for url in [invalid, disguised, audio, audioOnly, unsupported, link, remote] {
            await assertCannotImport(url, into: store)
        }
        let ids = try await store.customIDs()
        XCTAssertTrue(ids.isEmpty)
        XCTAssertTrue(try manager.contentsOfDirectory(atPath: directory.path).isEmpty)
        XCTAssertTrue(manager.fileExists(atPath: movie.path))
    }

    func testVideoIDsRejectTraversalAndUnmanagedFiles() async throws {
        let root = try temporaryRoot()
        let directory = root.appending(component: "Backgrounds")
        let store = SkinImageStore(directory: directory)
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        let uuid = "D1C1CCFE-697E-4A77-9BB8-AAC6874F3890"
        let id = "\(uuid).mp4"
        let original = directory.appending(component: id)
        try await makeMovie(at: original)
        XCTAssertTrue(SkinImageStore.isVideo(id))
        let ids = try await store.customIDs()
        XCTAssertTrue(ids.isEmpty)
        await assertNoVideo(id, from: store)
        for bad in [".mp4", "../\(id)", "./\(id)", "/\(id)", original.path, original.absoluteString,
                    "\(id)/..", "\(id).mov", "\(id)\0", "\(uuid).avi", "\(uuid).MP4", id.lowercased()] {
            XCTAssertFalse(SkinImageStore.isVideo(bad), bad)
            await assertNoVideo(bad, from: store)
        }
        let actualID = try await store.importBackground(from: original)
        try await store.remove(actualID)
        XCTAssertTrue(manager.fileExists(atPath: original.path))
    }

    func testVideoCopyAndItsDirectoriesCannotBeReplacedByLinks() async throws {
        let root = try temporaryRoot()
        let parent = root.appending(component: "Nigate")
        let directory = parent.appending(component: "Backgrounds")
        let source = root.appending(component: "source.mp4")
        try await makeMovie(at: source)
        let store = SkinImageStore(directory: directory)
        let id = try await store.importBackground(from: source)
        let result = await store.videoURL(for: id)
        let copy = try XCTUnwrap(result)
        let manager = FileManager.default
        for folder in [parent, directory] {
            let moved = root.appending(component: "moved")
            try manager.moveItem(at: folder, to: moved)
            try manager.createSymbolicLink(at: folder, withDestinationURL: moved)
            await assertNoVideo(id, from: store)
            await assertCannotImport(source, into: store)
            do {
                _ = try await store.customIDs()
                XCTFail("不应列举链接目录")
            } catch {}
            try manager.removeItem(at: folder)
            try manager.moveItem(at: moved, to: folder)
            XCTAssertTrue(manager.fileExists(atPath: copy.path))
        }
        try manager.removeItem(at: copy)
        try manager.createSymbolicLink(at: copy, withDestinationURL: source)
        await assertNoVideo(id, from: store)
        let linked = try await store.customIDs()
        XCTAssertTrue(linked.isEmpty)
        try manager.removeItem(at: copy)
        try manager.linkItem(at: source, to: copy)
        await assertNoVideo(id, from: store)
        let hardLinked = try await store.customIDs()
        XCTAssertTrue(hardLinked.isEmpty)
        try manager.removeItem(at: copy)
        try manager.createDirectory(at: copy, withIntermediateDirectories: false)
        await assertNoVideo(id, from: store)
        let directories = try await store.customIDs()
        XCTAssertTrue(directories.isEmpty)
        XCTAssertTrue(manager.fileExists(atPath: source.path))
        XCTAssertTrue(manager.fileExists(atPath: copy.path))
    }

    private struct SkinProbe: View {
        @Environment(\.activeSkin) private var artwork
        let report: @MainActor (String?) -> Void

        var body: some View {
            SkinBackground()
                .onChange(of: artwork?.id, initial: true) { _, id in report(id) }
        }
    }

    @MainActor
    func testRapidSkinChangesDisplayLastSelection() async throws {
        let root = try temporaryRoot()
        let store = SkinImageStore(directory: root.appending(component: "Backgrounds"))
        let jpeg = try orientedJPEG(in: root)
        let a = try await store.importImage(from: jpeg)
        let b = try await store.importImage(from: orientedJPEG(in: root, width: 81))
        let builtIn = try XCTUnwrap(SkinImageStore.builtIns.first)
        let model = AppModel(settings: AppSettings()) { _ in }
        _ = NSApplication.shared
        var displayed: String?
        let host = NSHostingView(rootView: SkinProbe { displayed = $0 }
            .modifier(SkinImageProvider(store: store))
            .environmentObject(model))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 240),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.alphaValue = 0
        window.orderFront(nil)
        defer { window.close() }

        // 检查传给 SkinBackground 的实际图片，而不是皮肤列表里的选中标记。
        func expectBackground(_ id: String?) async throws {
            for _ in 0..<150 {
                host.layoutSubtreeIfNeeded()
                if displayed == id { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertEqual(displayed, id)
            XCTAssertEqual(model.settings.skinID, id)
        }

        model.settings.skinID = a
        try await expectBackground(a)
        let firstRevision = model.skinRevision
        model.settings.skinID = b
        model.settings.skinID = a
        XCTAssertNotEqual(model.skinRevision, firstRevision)
        try await expectBackground(a)

        for _ in 0..<4 {
            for id in [b, builtIn, a] {
                model.settings.skinID = id
                host.layoutSubtreeIfNeeded()
                await Task.yield()
            }
        }
        model.settings.skinID = builtIn
        try await expectBackground(builtIn)
        model.settings.skinID = b
        model.retrySkinLoad()
        try await expectBackground(b)
        model.settings.skinID = builtIn
        host.layoutSubtreeIfNeeded()
        model.settings.skinID = nil
        try await expectBackground(nil)
    }

    @MainActor
    func testCustomSkinMouseReordering() async throws {
        let root = try temporaryRoot()
        let settingsURL = root.appending(component: "settings.json")
        let store = SkinImageStore(directory: root.appending(component: "Backgrounds"))
        let mp4 = root.appending(component: "first.mp4")
        let mov = root.appending(component: "second.mov")
        try await makeMovie(at: mp4)
        try await makeMovie(at: mov, type: .mov)
        let a = try await store.importBackground(from: mp4)
        let b = try await store.importBackground(from: mov)
        let c = try await store.importImage(from: orientedJPEG(in: root, width: 82))
        var settings = AppSettings()
        settings.customSkinOrder = [a, b, c]
        let model = AppModel(settings: settings) { SettingsStore.save($0, to: settingsURL) }

        _ = NSApplication.shared
        let host = NSHostingView(rootView: SkinsPane(store: store).environmentObject(model))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 700),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.alphaValue = 0
        window.orderFront(nil)
        defer { window.close() }
        // 等待异步载入和网格布局，用实际窗口坐标发事件，不假设字号和行高。
        func frame(of id: String, in view: NSView) -> NSRect? {
            if view.identifier?.rawValue == "skin-tile:\(id)", !view.visibleRect.isEmpty {
                return view.convert(view.bounds, to: nil)
            }
            for child in view.subviews {
                if let rect = frame(of: id, in: child) { return rect }
            }
            return nil
        }
        for _ in 0..<100 {
            host.layoutSubtreeIfNeeded()
            if frame(of: c, in: host) != nil { break }
            try await Task.sleep(for: .milliseconds(20))
        }

        func mouse(from start: NSPoint, through path: [NSPoint] = []) throws {
            func send(_ type: NSEvent.EventType, _ point: NSPoint) throws {
                let event = try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1
                ))
                window.sendEvent(event)
            }
            try send(.leftMouseDown, start)
            for point in path { try send(.leftMouseDragged, point) }
            try send(.leftMouseUp, path.last ?? start)
        }

        func center(_ id: String) throws -> NSPoint {
            let rect = try XCTUnwrap(frame(of: id, in: host))
            return NSPoint(x: rect.midX, y: rect.midY)
        }
        let first = try center(a), second = try center(b), third = try center(c)
        XCTAssertEqual(first.y, second.y, accuracy: 1)
        XCTAssertLessThan(third.y, first.y)

        // 透明测试窗口可能处于遮挡状态。检查卡片内播放器的创建和释放，不依赖播放进度。
        func hasPlayer(at point: NSPoint, in view: NSView) -> Bool {
            if view.convert(view.bounds, to: nil).contains(point),
               view.layer?.sublayers?.contains(where: { $0 is AVPlayerLayer }) == true { return true }
            return view.subviews.contains { hasPlayer(at: point, in: $0) }
        }
        func clickPreview(_ id: String, expecting active: String?) async throws {
            let rect = try XCTUnwrap(frame(of: id, in: host))
            try mouse(from: NSPoint(x: rect.minX + 22, y: rect.minY + 22))
            for _ in 0..<100 {
                host.layoutSubtreeIfNeeded()
                if hasPlayer(at: first, in: host) == (active == a),
                   hasPlayer(at: second, in: host) == (active == b) { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            XCTAssertEqual(hasPlayer(at: first, in: host), active == a)
            XCTAssertEqual(hasPlayer(at: second, in: host), active == b)
            XCTAssertNil(model.settings.skinID)
            XCTAssertEqual(model.settings.customSkinOrder, [a, b, c])
        }
        XCTAssertFalse(hasPlayer(at: first, in: host))
        XCTAssertFalse(hasPlayer(at: second, in: host))
        try await clickPreview(a, expecting: a)
        try await clickPreview(b, expecting: b)
        try await clickPreview(b, expecting: nil)

        try mouse(from: first)
        XCTAssertEqual(model.settings.skinID, a)
        try mouse(from: second)
        XCTAssertEqual(model.settings.skinID, b)

        // 拖回原位或放到添加按钮上，均不换图、不排序。
        try mouse(from: first, through: [second, first])
        try mouse(from: first, through: [NSPoint(x: third.x, y: first.y)])
        XCTAssertEqual(model.settings.customSkinOrder, [a, b, c])
        XCTAssertEqual(model.settings.skinID, b)

        try mouse(from: first, through: [NSPoint(x: first.x + 12, y: first.y), second])
        XCTAssertEqual(model.settings.customSkinOrder, [b, a, c])
        XCTAssertEqual(model.settings.skinID, b)
        XCTAssertEqual(SettingsStore.load(from: settingsURL).customSkinOrder, [b, a, c])

        // 选图后顶部按钮的样式会改变网格高度，检查原落点是否命中新壁纸。
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(try XCTUnwrap(frame(of: b, in: host)).contains(first))
        try mouse(from: third, through: [second, first])
        XCTAssertEqual(model.settings.customSkinOrder, [c, b, a])
        let saved = SettingsStore.load(from: settingsURL)
        XCTAssertEqual(saved.customSkinOrder, [c, b, a])
        XCTAssertEqual(saved.skinID, b)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertTrue(try XCTUnwrap(frame(of: c, in: host)).contains(first))
        try mouse(from: third)
        XCTAssertEqual(model.settings.skinID, a)

        // 右上角的删除按钮仍要收到单击，不能被拖动层截获。
        let rect = try XCTUnwrap(frame(of: c, in: host))
        try mouse(from: NSPoint(x: rect.maxX - 22, y: rect.maxY - 22))
        for _ in 0..<50 where window.attachedSheet == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNotNil(window.attachedSheet)
        XCTAssertEqual(model.settings.skinID, a)
        if let sheet = window.attachedSheet { window.endSheet(sheet) }
    }

    func testLegacySettingsPreserveCustomSkinFileOrder() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"skinID":"Night City"}"#.utf8).write(to: url)
        let settings = SettingsStore.load(from: url)
        let ids = ["z.mov", "b", "a.mp4"]
        XCTAssertNil(settings.customSkinOrder)
        XCTAssertEqual(settings.orderedCustomSkinIDs(ids), ids)
        XCTAssertEqual(settings.skinID, "Windows 11")
    }

    func testCustomSkinOrderRoundTripsWithImagesAndVideos() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        let image = UUID().uuidString
        let video = "\(UUID().uuidString).mp4"
        let otherVideo = "\(UUID().uuidString).mov"
        let order = [video, image, otherVideo]
        var settings = AppSettings()
        settings.skinID = image
        settings.customSkinOrder = order
        SettingsStore.save(settings, to: url)

        let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(contentsOf: url))
        XCTAssertEqual(decoded.customSkinOrder, order)
        let loaded = SettingsStore.load(from: url)
        XCTAssertEqual(loaded.customSkinOrder, order)
        XCTAssertEqual(loaded.orderedCustomSkinIDs([image, otherVideo, video]), order)
        XCTAssertEqual(loaded.skinID, image)
    }

    func testCustomSkinOrderSkipsStaleAndDuplicateIDsAndAppendsNewIDs() {
        var settings = AppSettings()
        settings.customSkinOrder = ["gone", "b.mov", "a", "b.mov"]
        let ids = ["z", "a", "c.mp4", "b.mov", "z", "a"]
        XCTAssertEqual(settings.orderedCustomSkinIDs(ids), ["b.mov", "a", "z", "c.mp4"])
        XCTAssertEqual(settings.orderedCustomSkinIDs([]), [])
        XCTAssertNil(settings.skinID)
    }

    func testSkinIDPersistsAndDefaultsToOriginalSkin() throws {
        let url = try temporaryRoot().appending(component: "settings.json")
        try Data(#"{"themeIsLight":false}"#.utf8).write(to: url)
        var settings = SettingsStore.load(from: url)
        XCTAssertNil(settings.skinID)
        XCTAssertFalse(settings.themeIsLight)
        let ids: [String?] = SkinImageStore.builtIns + [UUID().uuidString, nil]
        for id in ids {
            settings.skinID = id
            SettingsStore.save(settings, to: url)
            XCTAssertEqual(SettingsStore.load(from: url), settings)
        }
        try Data(#"{"skinID":42,"themeIsLight":false}"#.utf8).write(to: url)
        let malformed = SettingsStore.load(from: url)
        XCTAssertNil(malformed.skinID)
        XCTAssertFalse(malformed.themeIsLight)
    }
}
