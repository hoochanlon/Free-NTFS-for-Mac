import AppKit
import SwiftUI
import XCTest
@testable import Nigate

@MainActor @Observable private final class Probe {
    var navigation: HelpOutlineNavigation
    @ObservationIgnored var top: Int?
    @ObservationIgnored var start: TimeInterval = 0
    func log(_ s: String) {
        print("PROBE", Int((CACurrentMediaTime() - start) * 1000), s)
    }
    init(_ outline: [HelpOutlineNode]) { navigation = .init(outline: outline) }
}

private struct GuideProbe: View {
    let blocks: [HelpBlock]
    let headings: [Int: Int]
    let anchors: HelpHeadingAnchors
    let probe: Probe
    var body: some View {
        HStack(spacing: 0) {
            ScrollViewReader { toc in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(probe.navigation.outline) { node in
                            HelpOutlineRow(node: node, navigation: probe.navigation)
                        }
                    }
                }
                .onChange(of: probe.navigation.activeHeadingID) { _, id in
                    if let id { toc.scrollTo(id) }
                }
            }.frame(width: 236)
            ScrollViewReader { proxy in
                ScrollView {
                    HelpMarkdownView(blocks: blocks, headingIDs: headings, navigation: probe.navigation,
                                     results: .init(), activeMatch: nil, anchors: anchors)
                        .frame(width: 776)
                }
                .onPreferenceChange(HelpReadingPositionKey.self) { position in
                    MainActor.assumeIsolated {
                        if let id = position?.blockID, id != probe.top {
                            probe.top = id
                            probe.log("top \(id)")
                        }
                    }
                }
                .onPreferenceChange(HelpVisibleBlockKey.self) { candidate in
                    MainActor.assumeIsolated {
                        if let candidate, probe.navigation.pendingJump == nil {
                            probe.navigation.follow(candidate.headingID, preview: candidate.preview)
                        }
                    }
                }
                .onChange(of: probe.navigation.pendingJump) { _, request in
                    guard let request else { return }
                    probe.log("before scroll")
                    var txn = Transaction(animation: nil)
                    txn.disablesAnimations = true
                    withTransaction(txn) { proxy.scrollTo(HelpScrollTarget.block(request.position.blockID), anchor: .top) }
                    probe.log("after scroll")
                    DispatchQueue.main.async {
                        probe.log("finish")
                        probe.navigation.finishJump(request)
                    }
                }
            }
        }
    }
}

final class HelpTimingProbeTests: XCTestCase {
    @MainActor func testContinuousReading() async throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let model = AppModel(settings: AppSettings(language: .zhCN), hasGuide: true, readingDefaults: nil) { _ in }
        model.setTab(.help)
        let window = NSWindow(contentRect: NSRect(x: -3000, y: 0, width: 1012, height: 715),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: HelpPane().environmentObject(model))
        host.sizingOptions = []
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        func document(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView, scroll.bounds.width > 500 { return scroll }
            for child in view.subviews {
                if let found = document(in: child) { return found }
            }
            return nil
        }
        let scroll = try XCTUnwrap(document(in: host))
        let clip = scroll.contentView
        let initial = clip.documentRect.height
        var height = initial, progress: CGFloat = 0, largestChange: CGFloat = 0, backwards: CGFloat = 0
        var times: [Double] = []
        for _ in 0..<1000 {
            if clip.bounds.maxY >= clip.documentRect.maxY - 1 { break }
            let start = CACurrentMediaTime()
            clip.scroll(to: CGPoint(x: 0, y: min(clip.bounds.minY + 128, clip.documentRect.maxY - clip.bounds.height)))
            scroll.reflectScrolledClipView(clip)
            host.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(2))
            host.layoutSubtreeIfNeeded()
            times.append((CACurrentMediaTime() - start) * 1000)
            let next = clip.documentRect.height
            let fraction = clip.bounds.minY / max(1, next - clip.bounds.height)
            largestChange = max(largestChange, abs(next - height))
            backwards = max(backwards, progress - fraction)
            height = next
            progress = fraction
        }
        XCTAssertFalse(times.isEmpty)
        guard !times.isEmpty else { return }
        times.sort()
        // 耗时受机器负载影响，只记录分位数。硬性约束是滚动范围不突变，滚动条不倒退。
        print("PROBE steps \(times.count), height \(initial) -> \(height), max change \(largestChange),",
              "backwards \(backwards), p50/p95/max (ms)", times[times.count / 2], times[times.count * 95 / 100], times[times.count - 1])
        XCTAssertLessThan(largestChange, clip.bounds.height, "一次加载不应让文档高度变化超过一屏")
        XCTAssertLessThanOrEqual(backwards * clip.bounds.height, 1, "连续向下阅读时滚动条不应明显回退")
        XCTAssertEqual(progress, 1, accuracy: 0.001)
    }

    @MainActor func testCold() async throws {
        _ = NSApplication.shared
        let old = L10n.language
        defer { L10n.apply(old) }
        L10n.apply(.zhCN)
        let includeSpecial = try helpSpecialPackExists()
        let start = CACurrentMediaTime()
        let markdown = L10n.helpMarkdown(locale: AppLanguage.zhCN.rawValue, includeSpecial: includeSpecial)
        let blocks = Array(HelpMarkdownParser.parse(markdown).dropFirst())
        let probe = Probe(HelpMarkdownIndex.outline(in: blocks))
        probe.start = start
        var heading = -1, headings = [Int: Int]()
        for block in blocks {
            if case .heading = block.content { heading = block.id }
            if heading >= 0 { headings[block.id] = heading }
        }
        let anchors = HelpHeadingAnchors(blocks: blocks)
        probe.log("loaded \(blocks.count) blocks")
        XCTAssertEqual(probe.navigation.outline.count, includeSpecial ? 8 : 7)
        let last = try XCTUnwrap(probe.navigation.outline.last)
        XCTAssertEqual(last.heading.title.contains("特别篇"), includeSpecial)
        let target = last.id
        let first = try XCTUnwrap(probe.navigation.outline.first).id
        let radio = HelpRadioPlayer()
        let root = GuideProbe(blocks: blocks, headings: headings, anchors: anchors, probe: probe).environment(radio)
        let w = NSWindow(contentRect: NSRect(x: -3000, y: 0, width: 1012, height: 715), styleMask: .borderless, backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        defer { radio.stop(); w.close() }
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        w.contentView = host
        w.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        w.displayIfNeeded()
        probe.log("initial layout")
        try await Task.sleep(for: .milliseconds(150))
        for id in [target, first, target] {
            probe.start = CACurrentMediaTime()
            probe.log("jump \(id)")
            probe.navigation.jump(to: id)
            var last = probe.start
            for _ in 0..<30 {
                try await Task.sleep(for: .milliseconds(5))
                host.layoutSubtreeIfNeeded()
                w.displayIfNeeded()
                let now = CACurrentMediaTime()
                if now - last > 0.012 { probe.log("gap \(Int((now - last) * 1000)) ms") }
                last = now
            }
            XCTAssertEqual(probe.top, id)
            XCTAssertEqual(probe.navigation.activeHeadingID, id)
        }
    }
}
