import Foundation
import Observation

/// 只保存内容标识和相对位置，不保存正文、搜索词或媒体状态。
struct HelpReadingBookmark: Codable, Equatable {
    struct Block: Codable, Hashable {
        let chapter: String
        let section: String
        let fingerprint: Data
        let occurrence: Int
    }

    let block: Block
    let anchorY: CGFloat
    let selection: String
    let manual: Set<String>
    let automatic: Set<String>
}

/// 目录、跳转和阅读记录共用标题锚点。只在加载文档时建立索引，滚动时不扫描正文。
struct HelpReadingIndex {
    let anchors: HelpHeadingAnchors
    private(set) var headingIDs: [Int: Int] = [:]
    private var locations: [Int: HelpReadingBookmark.Block] = [:]

    init(blocks: [HelpBlock] = []) {
        anchors = HelpHeadingAnchors(blocks: blocks)
        var chapter: String?
        var heading: Int?
        var occurrences: [Data: Int] = [:]
        for block in blocks {
            if let link = anchors[block.id] {
                if case .heading(2, _) = block.content { chapter = link }
                heading = block.id
                occurrences.removeAll(keepingCapacity: true)
            }
            guard let heading, let section = anchors[heading] else { continue }
            headingIDs[block.id] = heading
            let digest = block.readingFingerprint
            locations[block.id] = .init(chapter: chapter ?? section, section: section,
                                        fingerprint: digest, occurrence: occurrences[digest, default: 0])
            occurrences[digest, default: 0] += 1
        }
    }

    func bookmark(at position: HelpReadingPosition?, navigation: HelpOutlineNavigation) -> HelpReadingBookmark? {
        guard let position = navigation.pendingJump?.position ?? position,
              let block = locations[position.blockID], let selected = navigation.activeHeadingID,
              let selection = anchors[selected] else { return nil }
        return HelpReadingBookmark(
            block: block, anchorY: position.anchorY, selection: selection,
            manual: Set(navigation.manual.compactMap { anchors[$0] }),
            automatic: Set(navigation.automatic.compactMap { anchors[$0] })
        )
    }

    func restore(_ bookmark: HelpReadingBookmark?, reference: String?, outline: [HelpOutlineNode]) -> HelpOutlineNavigation {
        var navigation = HelpOutlineNavigation(outline: outline)
        if let reference, let target = anchors.resolve(reference) {
            navigation.jump(to: target.blockID)
            return navigation
        }
        guard let bookmark else { return navigation }
        guard let section = anchors.resolve(bookmark.block.section),
              locations[section.blockID]?.chapter == bookmark.block.chapter else {
            // 小节已删除，或同名标题现在指向另一章时，只恢复到原章节。
            if let chapter = anchors.resolve(bookmark.block.chapter) { navigation.jump(to: chapter.blockID) }
            return navigation
        }
        // 同一小节的目标段落已删除或改写时，回到小节开头，不套用旧的段落编号。
        let match = locations.first { $0.value == bookmark.block }?.key
        let position = HelpReadingPosition(blockID: match ?? section.blockID,
                                           anchorY: match == nil ? 0 : min(1, max(0, bookmark.anchorY)))
        let selection = match == nil ? section.blockID : anchors.resolve(bookmark.selection)?.blockID ?? section.blockID
        navigation.restore(position, selection: selection,
                           manual: Set(bookmark.manual.compactMap { anchors.resolve($0)?.blockID }),
                           automatic: Set(bookmark.automatic.compactMap { anchors.resolve($0)?.blockID }))
        return navigation
    }
}

/// 生命周期跟随应用，不跟随手册视图。关闭记忆后只在内存中保留当前语言的临时位置。
@MainActor @Observable
final class HelpReadingHistory {
    private static let enabledKey = "help.rememberReadingPosition"
    private static let positionsKey = "help.readingPositions"
    private let defaults: UserDefaults?
    private(set) var isEnabled: Bool
    @ObservationIgnored private var records: [String: HelpReadingBookmark] = [:]
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        isEnabled = defaults?.object(forKey: Self.enabledKey) as? Bool ?? true
        if isEnabled, let data = defaults?.data(forKey: Self.positionsKey),
           let saved = try? JSONDecoder().decode([String: HelpReadingBookmark].self, from: data) {
            records = saved
        }
    }

    func bookmark(for language: AppLanguage) -> HelpReadingBookmark? {
        records[language.rawValue]
    }

    func setEnabled(_ enabled: Bool, for language: AppLanguage) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        defaults?.set(enabled, forKey: Self.enabledKey)
        if enabled {
            save()
        } else {
            pendingSave?.cancel()
            pendingSave = nil
            records = records.filter { $0.key == language.rawValue }
            defaults?.removeObject(forKey: Self.positionsKey)
        }
    }

    func languageChanged() {
        if !isEnabled { records.removeAll() }
    }

    func update(_ bookmark: HelpReadingBookmark, for language: AppLanguage) {
        guard records[language.rawValue] != bookmark else { return }
        records[language.rawValue] = bookmark
        guard isEnabled, defaults != nil else { return }
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            self?.flush()
        }
    }

    func flush() {
        guard let pendingSave else { return }
        pendingSave.cancel()
        self.pendingSave = nil
        if isEnabled { save() }
    }

    private func save() {
        guard let defaults, !records.isEmpty, let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: Self.positionsKey)
    }
}
