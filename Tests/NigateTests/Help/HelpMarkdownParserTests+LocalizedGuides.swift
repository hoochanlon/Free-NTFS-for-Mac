import AppKit
import SwiftUI
import XCTest
@testable import Nigate

// 只有整个可选目录不在包内才跳过；缺主手册、某个译本或媒体都应报错。
func helpSpecialPackExists() throws -> Bool {
    let base = try XCTUnwrap(L10n.resource("Help/help.md"))
    let directory = base.deletingLastPathComponent().appendingPathComponent("cyberpunk2027")
    var isDirectory: ObjCBool = false
    let exists = FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory)
    if exists { XCTAssertTrue(isDirectory.boolValue, "应为目录：\(directory.path)") }
    return exists
}

func requireHelpSpecialPack() throws {
    try XCTSkipUnless(try helpSpecialPackExists(), "未安装可选内容包 Help/cyberpunk2027")
}

extension HelpMarkdownParserTests {
    @MainActor
    func testLocalizedGuidesExposeSearchableContentsHeadings() {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in [AppLanguage.zhCN, .zhTW, .en, .ja, .de] {
            L10n.apply(language)
            let blocks = HelpMarkdownParser.parse(L10n.helpMarkdown())
            let headings = HelpMarkdownIndex.headings(in: blocks)

            XCTAssertFalse(headings.isEmpty, language.rawValue)
            guard let firstHeading = headings.first else { continue }
            XCTAssertTrue(
                HelpMarkdownIndex.matchingBlockIDs(query: firstHeading.title, in: blocks)
                    .contains(firstHeading.blockID),
                language.rawValue
            )

            let outline = HelpMarkdownIndex.outline(in: blocks)
            XCTAssertFalse(outline.isEmpty, language.rawValue)
            XCTAssertNotNil(
                outline.first { node in
                    node.children.count >= 3 && node.children.contains { !$0.children.isEmpty }
                },
                language.rawValue
            )
        }
    }

    static func figure(_ path: String) -> String {
        "cyberpunk2027/figures/\(path)"
    }

    private static let skinPreview = "images/cyber-eye.jpg"
    static let bladeRunnerRain = figure("cinema/blade-runner-rain.jpg")
    static let kremlinFlags = figure("endings/kremlin-flags.jpg")
    private static let modernTimesStill = figure("cinema/modern-times.jpg")
    private static let bladeRunnerK = figure("cinema/blade-runner-k.jpg")
    private static let samuraiFrames = ["emblem", "cigarette", "stage", "embrace", "hands"].map { figure("samurai/\($0).jpg") }
    private static let outsideImages = ["rider-and-girl.jpg", "rider-closeup.gif", "riverside.jpg"].map { figure("street-reality/\($0)") }
    private static let storyImageGrid = ["sports-car", "snow", "notice", "comparison"].map { figure("street-reality/\($0).jpg") }
    // 连续画面的编号只标识组内素材；这里检查的是特定轮播和九宫格的叙事顺序。
    private static let cyberpsychosisSlides = ["01", "02", "03", "04", "05", "06"].map { figure("cyberpsychosis/scene-\($0).jpg") }
    private static let davidLifeGrid = ["01", "02", "03", "04", "05", "06", "07", "08", "09"].map { figure("david/life-\($0).jpg") }
    private static let davidTributeImage = figure("lucy-and-david/cocktail.jpg")
    private static let davidSandevistanImage = figure("lucy-and-david/sandevistan.jpg")
    private static let moonBraindanceImage = figure("lucy-and-david/moon-braindance.jpg")
    private static let moonlitKissImage = figure("lucy-and-david/moonlit-kiss.jpg")
    private static let lucyOnMoonImage = figure("lucy-and-david/lucy-on-moon.jpg")
    private static let endingOneSlides = ["arasaka-tower", "night-city", "city-fire"].map { figure("endings/\($0).jpg") }

    @MainActor
    func testRealLifeImageRowOpensEachThumbnailInPreview() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let row = try XCTUnwrap(blocks.first { block in
            guard case let .imageRow(slides) = block.content else { return false }
            return slides.map(\.name) == Self.outsideImages
        })
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let host = NSHostingView(rootView: ScrollView {
            HelpMarkdownView(blocks: [row], results: HelpSearchResults(), activeMatch: nil)
        })
        host.sizingOptions = []
        window.contentView = host
        window.orderBack(nil)
        host.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        // 中间的 GIF 由 AppKit 绘制，用它在窗口里的实际位置定位同一排的三张图。
        func animatedImage(in view: NSView) -> NSImageView? {
            if let image = view as? NSImageView, image.animates { return image }
            for child in view.subviews {
                if let image = animatedImage(in: child) { return image }
            }
            return nil
        }
        let gif = try XCTUnwrap(animatedImage(in: host))
        let frame = gif.convert(gif.bounds, to: nil)
        for (index, name) in Self.outsideImages.enumerated() {
            let url = try XCTUnwrap(HelpImageLayout.url(for: name))
            let expected = try XCTUnwrap(NSImage(contentsOf: url))
            let point = NSPoint(x: frame.midX + CGFloat(index - 1) * frame.width, y: frame.midY)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            let panel = try XCTUnwrap(window.childWindows?.first as? HelpImagePreview, name)
            defer { panel.close() }
            let canvas = try XCTUnwrap(panel.contentView as? NSScrollView)
            let picture = try XCTUnwrap(canvas.documentView as? NSImageView)
            XCTAssertEqual(picture.image?.size, expected.size, name)
            if url.pathExtension == "gif" { XCTAssertTrue(picture.animates) }
        }
    }

    func testImageGridRowsKeepReadingOrderAndAtMostThreeImagesPerRow() {
        XCTAssertEqual(HelpImageLayout.gridRows(for: 3), [0..<2, 2..<3])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 4), [0..<3, 3..<4])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 5), [0..<3, 3..<5])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 6), [0..<3, 3..<6])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 7), [0..<3, 3..<5, 5..<7])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 9), [0..<3, 3..<6, 6..<9])
        XCTAssertEqual(HelpImageLayout.gridRows(for: 10), [0..<3, 3..<6, 6..<8, 8..<10])
    }

    private static func isDavidLifeGrid(_ block: HelpBlock) -> Bool {
        guard case let .imageGrid(slides) = block.content else { return false }
        return slides.map(\.name) == davidLifeGrid
    }

    @MainActor
    func testRiderNoteStaysAtBottomOfPreviewAndFollowsSelection() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let grid = try XCTUnwrap(blocks.first(where: Self.isDavidLifeGrid))
        guard case let .imageGrid(slides) = grid.content else { return XCTFail("Expected David’s grid") }
        let images = HelpImageLayout.previewImages(Array(slides.suffix(2)))
        let rider = try XCTUnwrap(images.last)
        let text = try XCTUnwrap(rider.previewNote)
        let owner = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
                             styleMask: .borderless, backing: .buffered, defer: false)
        let preview = HelpImagePreview.Presenter()
        preview.host = owner.contentView
        preview.present(rider, in: images)
        defer { preview.dismiss() }
        let panel = try XCTUnwrap(owner.childWindows?.first)
        let canvas = try XCTUnwrap(panel.contentView as? NSScrollView)
        let picture = try XCTUnwrap(canvas.documentView as? NSImageView)
        let label = try XCTUnwrap(canvas.subviews.flatMap(\.subviews).compactMap { $0 as? NSTextField }
            .first { $0.stringValue == text })
        let note = try XCTUnwrap(label.superview)
        // 竖向窗口上下留白时，批注仍要贴着图片底部而不是窗口底部。
        for size in [NSSize(width: 840, height: 474), NSSize(width: 420, height: 600)] {
            panel.setContentSize(size)
            canvas.layoutSubtreeIfNeeded()
            XCTAssertFalse(note.isHidden)
            XCTAssertTrue(picture.image === rider.image)
            XCTAssertEqual(note.frame.midX, canvas.bounds.midX, accuracy: 1)
            let bottom = canvas.bounds.midY + min(canvas.bounds.height, canvas.bounds.width / rider.ratio) / 2
            let edge = canvas.isFlipped ? note.frame.maxY : canvas.bounds.height - note.frame.minY
            XCTAssertTrue((1...18).contains(bottom - edge), "\(note.frame), image bottom: \(bottom)")
            XCTAssertGreaterThan(label.bounds.height, try XCTUnwrap(label.font).pointSize * 2)
            XCTAssertNil(note.hitTest(NSPoint(x: note.frame.midX, y: note.frame.midY)))
        }

        let fontSize = label.font?.pointSize
        canvas.setMagnification(2, centeredAt: NSPoint(x: picture.bounds.midX, y: picture.bounds.midY))
        canvas.layoutSubtreeIfNeeded()
        XCTAssertEqual(label.font?.pointSize, fontSize)
        XCTAssertFalse(note.isHidden)
        XCTAssertTrue(canvas.bounds.contains(note.frame))
        let beforePan = note.frame
        canvas.contentView.scroll(to: NSPoint(x: 0, y: canvas.contentView.bounds.minY + 30))
        canvas.reflectScrolledClipView(canvas.contentView)
        XCTAssertFalse(note.isHidden)
        XCTAssertTrue(canvas.bounds.contains(note.frame))
        XCTAssertNotEqual(beforePan.minY, note.frame.minY)

        func press(_ character: String, keyCode: UInt16) throws {
            let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .function,
                timestamp: 0, windowNumber: panel.windowNumber, context: nil, characters: character,
                charactersIgnoringModifiers: character, isARepeat: false, keyCode: keyCode))
            panel.keyDown(with: event)
            canvas.layoutSubtreeIfNeeded()
        }
        try press("\u{F702}", keyCode: 123)
        XCTAssertTrue(picture.image === images.first?.image)
        XCTAssertTrue(note.isHidden)
        try press("\u{F703}", keyCode: 124)
        XCTAssertTrue(picture.image === rider.image)
        XCTAssertFalse(note.isHidden)
        XCTAssertEqual(label.stringValue, text)
    }

    func testLocalizedGuidesKeepStoryAndDavidGridsSeparate() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let grids = blocks.filter { block in
                if case .imageGrid = block.content { return true }
                return false
            }
            guard grids.count == 2, case let .imageGrid(story) = grids[0].content,
                  case let .imageGrid(david) = grids[1].content else {
                return XCTFail("Expected the real-life grid and David’s grid: \(language.rawValue)")
            }
            XCTAssertEqual(story.map(\.name), Self.storyImageGrid, language.rawValue)
            XCTAssertEqual(david.map(\.name), Self.davidLifeGrid, language.rawValue)
            XCTAssertEqual(david.map(\.crossfadeImages), [
                [], [], [],
                [Self.figure("david/life-11.jpg")],
                [Self.figure("david/life-10.jpg"), Self.figure("david/life-13.jpg")],
                [Self.figure("david/life-12.jpg")],
                [], [], []
            ], language.rawValue)
            XCTAssertTrue(story.allSatisfy { $0.crossfadeImages.isEmpty }, language.rawValue)
            XCTAssertTrue(story.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            XCTAssertTrue(david.allSatisfy { $0.alt.isEmpty }, language.rawValue)
            XCTAssertTrue((story + david.dropLast()).allSatisfy { $0.previewNote == nil }, language.rawValue)
            let note = try XCTUnwrap(david.last?.previewNote, language.rawValue)
            XCTAssertFalse(note.isEmpty, language.rawValue)
            XCTAssertTrue(HelpSearchIndex(blocks: grids).search(note).matches.isEmpty, language.rawValue)
            if language == .system || language == .zhCN {
                XCTAssertEqual(note, "他们能做出这样的宣传广告就已经说明问题已经很严重了，他们完全没有考虑人民的艰难与痛苦，\n可问题是在他们眼中已经就没有人民了...")
            } else if language == .zhTW {
                XCTAssertTrue(note.contains("痛苦，\n可問題是"))
            }
            for slide in story + david {
                XCTAssertNotNil(L10n.resource("Help/\(slide.name)"), "\(language.rawValue): \(slide.name)")
            }
            let caption = try XCTUnwrap(grids[0].imageCaption, language.rawValue)
            let lines = caption.split(separator: "\n")
            XCTAssertEqual(lines.count, 4, language.rawValue)
            XCTAssertTrue(lines.last?.contains("2077") == true, language.rawValue)
            if language == .system || language == .zhCN {
                let index = HelpSearchIndex(blocks: [grids[0]])
                for query in ["人民对美好生活的向往", "疲惫的外卖员", "工会温暖口号", "配送员禁入告示", "原图带马赛克", "赛博朋克2077"] {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(4)], query)
                }
            }
        }
    }

    func testLocalizedDavidGridCreditsKeepAttributionsCommentLinksAndSearchRanges() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let poet = "@不世出的作词家"
        let imageSource = "@小克莱哟"
        let title = "赛博朋克：大卫，你太依赖“使俺胃舒坦”了"
        let video = "https://www.bilibili.com/video/BV1A3yNzjEVt"
        let davidImageVideo = "https://www.bilibili.com/video/BV1AEk6zrEiP"
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let grid = try XCTUnwrap(blocks.first(where: Self.isDavidLifeGrid), language.rawValue)
            let caption = try XCTUnwrap(grid.imageCaption, language.rawValue)
            XCTAssertFalse(caption.isEmpty || caption.contains("\n") || caption.contains("[") || caption.contains("@"), language.rawValue)
            XCTAssertEqual(grid.footnoteGroups.count, 4, language.rawValue)
            let index = HelpSearchIndex(blocks: [grid])
            XCTAssertEqual(index.search(caption).matches.map(\.part), [.footnoteTitle], language.rawValue)
            XCTAssertTrue(index.search("david-grid").matches.isEmpty, language.rawValue)
            XCTAssertTrue(index.search("@不寻轨迹的风").matches.isEmpty, language.rawValue)

            let animeTitle: String = switch language {
            case .system, .zhCN: "《赛博朋克：边缘行者》"
            case .zhTW: "《電馭叛客：邊緣行者》"
            case .ja: "『サイバーパンク エッジランナーズ』"
            case .ko: "〈사이버펑크: 엣지러너〉"
            case .en, .fr, .esMX: "*Cyberpunk: Edgerunners*"
            case .ptBR: "*Cyberpunk: Mercenários*"
            case .de: "„Cyberpunk: Edgerunners“"
            case .ru: "«Киберпанк: Бегущие по краю»"
            case .uk: "«Кіберпанк: Ті, що біжать по краю»"
            }
            let credit = try XCTUnwrap(grid.footnoteGroups.first, language.rawValue)
            XCTAssertTrue(credit.contains(animeTitle), language.rawValue)
            let visibleCredit = HelpInlineText.parse(credit).string
            XCTAssertEqual(index.search(visibleCredit).matches.map(\.part), [.footnote(0)], language.rawValue)

            // 动画出处用当地译名，视频链接保留作者的中文标题（简繁版分别排印）。
            let viewing = HelpInlineText.parse(try XCTUnwrap(grid.furtherReading, language.rawValue))
            let videoTitle = language == .zhTW
                ? "它不是遊戲的附庸，而是自己的答案。萬字解說《電馭叛客：邊緣行者》第一季"
                : "它不是游戏的附庸，而是自己的答案。万字解说《赛博朋克：边缘行者》第一季"
            // 排版按实际宽度换行，资源里始终保留完整的一行。
            XCTAssertFalse(viewing.string.contains("\n"), language.rawValue)
            XCTAssertTrue(viewing.string.hasPrefix("{sf:film} "), language.rawValue)
            XCTAssertTrue(viewing.string.hasSuffix("{icon:bilibili} \(videoTitle) ↗"), language.rawValue)
            let rendered = NSMutableAttributedString(attributedString: viewing)
            HelpInlineText.embedSymbols(in: rendered, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
            let titleRange = try XCTUnwrap(rendered.string.range(of: videoTitle), language.rawValue)
            let range = NSRange(titleRange, in: rendered.string)
            let link = rendered.attribute(.link, at: range.location, effectiveRange: nil) as? URL
            XCTAssertEqual(link?.absoluteString, "https://www.bilibili.com/video/BV1Pgk4zzE6x", language.rawValue)
            let hit = HelpSearchMatch(blockID: grid.id, part: .item(Self.davidLifeGrid.count + 1), range: range)
            XCTAssertEqual(index.search(videoTitle).matches, [hit], language.rawValue)

            if language == .system || language == .zhCN {
                XCTAssertEqual(index.search("图中诗作").matches.map(\.part), [.footnote(1)])
                XCTAssertEqual(index.search("部分配图").matches.map(\.part), [.footnote(2), .footnote(3)])
                XCTAssertEqual(index.search("评论区的网友分享").matches.map(\.part), [.footnote(3)])
            }

            // nil 表示不含链接的动画来源或评论区说明。
            let expected: [[(String, String)?]] = [
                [nil],
                [(poet, "https://space.bilibili.com/398389415")],
                [(imageSource, "https://space.bilibili.com/360245186")],
                [
                    nil,
                    (title, video),
                    ("夜之城没有活着的传奇单王", davidImageVideo),
                    ("赛博朋克2077疯狂努力跑外卖摇奶茶一定可以爬上荒坂塔顶层", "https://www.bilibili.com/video/BV1ttUvzDEYN"),
                    ("外卖黑钻可以优先送", "https://www.bilibili.com/video/BV1r34Z6NEuW")
                ]
            ]
            for (group, links) in expected.enumerated() {
                let source = try XCTUnwrap(grid.footnoteGroups.dropFirst(group).first, language.rawValue)
                let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
                HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .body), color: .labelColor)
                let part = HelpTextPart.footnote(group)
                let lines = source.components(separatedBy: "\n")
                XCTAssertEqual(lines.count, links.count, language.rawValue)
                for (line, link) in zip(lines, links) {
                    guard let (label, destination) = link else {
                        XCTAssertFalse(line.isEmpty || line.contains("@") || line.contains("]("), language.rawValue)
                        continue
                    }
                    if group == 3 {
                        XCTAssertEqual(line, "[{icon:bilibili} \(label) ↗](\(destination))", language.rawValue)
                    } else {
                        XCTAssertTrue(line.contains(label), "\(language.rawValue): \(label)")
                    }
                    let range = (text.string as NSString).range(of: label)
                    guard range.location != NSNotFound else { continue }
                    let url = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL
                    XCTAssertEqual(url?.absoluteString, destination, language.rawValue)
                    XCTAssertTrue(index.search(destination).matches.isEmpty, language.rawValue)
                    let result = index.search(label)
                    let match = HelpSearchMatch(blockID: grid.id, part: part, range: range)
                    XCTAssertEqual(result.matches, [match], language.rawValue)
                    XCTAssertEqual(result.highlights(blockID: grid.id, part: part, current: match).current, range, language.rawValue)
                    XCTAssertEqual(part.scrollPart, .footnoteTitle)
                    if label != poet {
                        let string = text.string as NSString
                        let lineRange = string.lineRange(for: range)
                        let icon = string.range(of: "\u{FFFC}", options: [], range: lineRange)
                        guard icon.location != NSNotFound else {
                            XCTFail("Missing link icon for \(label): \(language.rawValue)")
                            continue
                        }
                        let iconURL = text.attribute(.link, at: icon.location, effectiveRange: nil) as? URL
                        XCTAssertEqual(iconURL?.absoluteString, destination, language.rawValue)
                    }
                }
            }
        }
    }

    @MainActor
    private func figureFootnoteSize(_ groups: [String]) -> CGSize {
        let host = NSHostingController(rootView: HelpFootnoteContent(
            groups: groups, highlights: groups.map { _ in HelpTextHighlights() }, activeGroup: nil
        ))
        return host.sizeThatFits(in: CGSize(width: 800, height: 600))
    }

    @MainActor
    func testFigureFootnoteSizesShortAndScrollableContent() {
        _ = NSApplication.shared
        let short = figureFootnoteSize(["图文来源"])
        let long = figureFootnoteSize([String(repeating: "图文来源", count: 100)])
        XCTAssertGreaterThan(short.height, 20)
        XCTAssertLessThan(short.height, 60)
        XCTAssertEqual(long.height, 260, accuracy: 1)
        XCTAssertEqual(long.width, 408, accuracy: 1)
    }

    @MainActor
    func testFigureFootnoteFitsCreditsWithoutReservingScrollHeight() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let groups = try XCTUnwrap(blocks.first(where: Self.isDavidLifeGrid)).footnoteGroups
        let short = figureFootnoteSize(["图文来源"])
        let credits = figureFootnoteSize(groups)
        XCTAssertLessThan(short.width, credits.width)
        XCTAssertGreaterThan(credits.height, short.height)
        XCTAssertLessThan(credits.height, 260, "含四条视频链接的致谢应完整显示，无需滚动")
    }

    @MainActor
    func testFigureFootnoteCentersLinesStartingWithLinkedIcons() throws {
        _ = NSApplication.shared
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.zhCN, includeSpecial: true))
        let groups = try XCTUnwrap(blocks.first(where: Self.isDavidLifeGrid)).footnoteGroups
        let host = NSHostingController(rootView: HelpFootnoteContent(
            groups: groups, highlights: groups.map { _ in HelpTextHighlights() }, activeGroup: nil
        ))
        let size = host.sizeThatFits(in: CGSize(width: 800, height: 600))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = host.view
        host.view.layoutSubtreeIfNeeded()

        func texts(in view: NSView) -> [NSTextView] {
            if let text = view as? NSTextView { return [text] }
            return view.subviews.flatMap { texts(in: $0) }
        }
        let views = texts(in: host.view)
        XCTAssertEqual(views.count, groups.count)
        for text in views {
            let container = try XCTUnwrap(text.textContainer)
            let layout = try XCTUnwrap(text.layoutManager)
            layout.ensureLayout(for: container)
            let origin = text.convert(text.textContainerOrigin, to: host.view).x
            let center = host.view.bounds.midX
            let glyphs = layout.glyphRange(for: container)
            XCTAssertGreaterThan(glyphs.length, 0)
            XCTAssertEqual(NSMaxRange(glyphs), layout.numberOfGlyphs, text.string)
            let used = layout.usedRect(for: container).offsetBy(dx: text.textContainerOrigin.x, dy: text.textContainerOrigin.y)
            XCTAssertTrue(host.view.bounds.contains(text.convert(used, to: host.view)), text.string)
            layout.enumerateLineFragments(forGlyphRange: glyphs) { _, used, _, _, _ in
                XCTAssertEqual(origin + used.midX, center, accuracy: 1, text.string)
            }
        }
    }

    func loadGuide(_ language: AppLanguage, includeSpecial: Bool) throws -> String {
        if includeSpecial { try requireHelpSpecialPack() }
        L10n.apply(language)
        // .system 专门覆盖无语言后缀的回退手册，不跟随测试机的语言。
        let locale = language == .system ? nil : language.rawValue
        let suffix = locale.map { ".\($0)" } ?? ""
        let base = "Help/help\(suffix).md"
        let baseURL = try XCTUnwrap(L10n.resource(base), base)
        var expected = try String(contentsOf: baseURL, encoding: .utf8)
        if includeSpecial {
            let special = "Help/cyberpunk2027/special\(suffix).md"
            let specialURL = try XCTUnwrap(L10n.resource(special), special)
            let text = try String(contentsOf: specialURL, encoding: .utf8)
            XCTAssertTrue(text.hasPrefix("## "), special)
            expected += "\n" + text
        }
        let markdown = L10n.helpMarkdown(locale: locale, includeSpecial: includeSpecial)
        XCTAssertTrue(markdown == expected, "手册内容与对应语言的资源不一致：\(language.rawValue)")
        return markdown
    }

    private func checkBlackwallSection(_ body: ArraySlice<HelpBlock>, language: AppLanguage) throws {
        XCTAssertEqual(body.count, 2, language.rawValue)
        guard let intro = body.first, case let .paragraph(sentence) = intro.content,
              let card = body.last, case let .blackwall(paragraphs) = card.content else {
            return XCTFail("Expected a literary introduction followed by the Blackwall card: \(language.rawValue)")
        }
        XCTAssertFalse(sentence.isEmpty || sentence.contains("[^"), language.rawValue)
        XCTAssertEqual(intro.footnoteGroups.count, 6, language.rawValue)
        let books = HelpSearchIndex(blocks: [intro])
        XCTAssertEqual(books.search(sentence).matches.map(\.part), [.body], language.rawValue)
        for (number, credit) in intro.footnoteGroups.enumerated() {
            XCTAssertEqual(books.search(credit).matches.map(\.part), [.footnote(number)], language.rawValue)
        }
        XCTAssertTrue(card.footnoteGroups.isEmpty, language.rawValue)
        XCTAssertEqual(paragraphs.count, 6, language.rawValue)
        let source = try XCTUnwrap(card.imageCaption, language.rawValue)
        let captionLines = source.components(separatedBy: "\n")
        XCTAssertEqual(captionLines.count, 2, language.rawValue)
        XCTAssertTrue(captionLines.first?.contains("{icon:zhihu}") == true, language.rawValue)
        XCTAssertTrue(captionLines.first?.contains("@xiao-meng-yao-8") == true, language.rawValue)
        if language == .system || language == .zhCN {
            XCTAssertEqual(sentence, "在1984的美丽新世界里，我们守着一座动物庄园；而作为神经漫游者，不禁追问：仿生人会梦见电子羊吗？")
            XCTAssertEqual(intro.footnoteGroups, [
                "《1984》 乔治・奥威尔",
                "《动物庄园》 乔治・奥威尔",
                "《美丽新世界》 奥尔德斯・赫胥黎",
                "《我们》 叶夫根尼・扎米亚京",
                "《神经漫游者》 威廉・吉布森",
                "《仿生人会梦见电子羊吗？》 菲利普・K・迪克"
            ])
            XCTAssertEqual(captionLines.last, "原帖已被黑墙抹除，以上为残存内容的部分还原。", language.rawValue)
        }
        let index = HelpSearchIndex(blocks: [card])
        for (number, paragraph) in paragraphs.enumerated() {
            let visible = HelpInlineText.searchableString(paragraph) as String
            XCTAssertEqual(index.search(visible).matches.map(\.part), [.item(number)], language.rawValue)
        }
        let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
        HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .callout), color: .secondaryLabelColor)
        let icon = try XCTUnwrap(text.string.range(of: "\u{FFFC}"), language.rawValue)
        let iconIndex = NSRange(icon, in: text.string).location
        let attachment = try XCTUnwrap(text.attribute(.attachment, at: iconIndex, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertFalse(try XCTUnwrap(attachment.image).isTemplate, language.rawValue)
        let question = text.attribute(.link, at: iconIndex, effectiveRange: nil) as? URL
        XCTAssertEqual(question?.absoluteString, "https://www.zhihu.com/question/1987904024989685624", language.rawValue)

        let author = "@xiao-meng-yao-8"
        let range = NSRange(try XCTUnwrap(text.string.range(of: author), language.rawValue), in: text.string)
        let profile = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL
        XCTAssertEqual(profile?.absoluteString, "https://www.zhihu.com/people/xiao-meng-yao-8", language.rawValue)
        XCTAssertEqual(index.search(author).matches, [
            HelpSearchMatch(blockID: card.id, part: .item(paragraphs.count), range: range)
        ], language.rawValue)
    }

    func testPackagedStandardGuideKeepsOnlyRegularChaptersAndTheirMedia() throws {
        let macOS = try TestPaths.macOS
        let source = macOS.appendingPathComponent("Sources/Nigate/Resources/Help")
        let fm = FileManager.default
        // 前七章直接随包分发，不再从最后一个二级标题裁切正文。
        let target = try XCTUnwrap(L10n.resource("Help/help.md")).deletingLastPathComponent()
        var expected = Set<String>()
        let guides = try fm.contentsOfDirectory(atPath: source.path).filter { $0.hasSuffix(".md") }
        XCTAssertEqual(guides.count, AppLanguage.allCases.count)
        for name in guides {
            expected.insert(name)
            let original = try String(contentsOf: source.appendingPathComponent(name), encoding: .utf8)
            let text = try String(contentsOf: target.appendingPathComponent(name), encoding: .utf8)
            XCTAssertEqual(text, original, name)
            let blocks = HelpMarkdownParser.parse(text)
            XCTAssertEqual(HelpMarkdownIndex.outline(in: blocks).count, 7, name)
            XCTAssertTrue(text.contains(Self.skinPreview), name)
            let media = blocks.compactMap(GuideImageGroup.init).flatMap(\.names)
            XCTAssertTrue(media.allSatisfy { $0.hasPrefix("images/") }, name)
            XCTAssertFalse(text.contains("cyberpunk2027/"), name)
            expected.formUnion(media)
        }
        let files = try guideFiles(in: target).filter { !$0.hasPrefix("cyberpunk2027/") }
        XCTAssertEqual(files, expected)
    }

    // 临时构建目录可能同时有 /var 和 /private/var 两种路径，直接枚举相对路径。
    private func guideFiles(in directory: URL) throws -> Set<String> {
        let paths = try FileManager.default.subpathsOfDirectory(atPath: directory.path)
        return Set(try paths.filter { path in
            guard !path.split(separator: "/").contains(where: { $0.hasPrefix(".") }) else { return false }
            return try directory.appendingPathComponent(path).resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
        })
    }

    func testLocalizedGuidesKeepRegularChaptersAndInterfaceInstructions() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        XCTAssertEqual(AppLanguage.allCases.count, 12)
        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language, includeSpecial: false)
            let blocks = HelpMarkdownParser.parse(markdown)
            let outline = HelpMarkdownIndex.outline(in: blocks)
            XCTAssertEqual(outline.count, 7, language.rawValue)
            guard outline.count == 7 else { continue }
            XCTAssertEqual(outline[0].children.count, 2, language.rawValue)
            XCTAssertGreaterThanOrEqual(outline[2].children.count, 5, language.rawValue)
            let interface = outline[3].children.map(\.heading)
            XCTAssertEqual(interface.count, 4, language.rawValue)
            guard interface.count == 4 else { continue }
            if language == .system || language == .zhCN {
                XCTAssertEqual(interface.prefix(2).map(\.title), ["赛博义眼", "图标说明"], language.rawValue)
            }
            let skin = blocks[(interface[0].blockID + 1)..<interface[1].blockID]
            guard skin.count == 2, case let .paragraph(instructions)? = skin.first?.content,
                  instructions.contains("{icon:cyber-eye}"),
                  case let .image(skinImage, "")? = skin.last?.content, skinImage == Self.skinPreview else {
                XCTFail("Expected Cyber Eye instructions and screenshot before the icon guide: \(language.rawValue)")
                continue
            }
            let backgroundCredit = try XCTUnwrap(skin.last?.imageCaption, language.rawValue)
            XCTAssertTrue(backgroundCredit.contains("{icon:bilibili}"), language.rawValue)
            let creditText = HelpInlineText.parse(backgroundCredit)
            let source = try XCTUnwrap(creditText.string.range(of: "@保安队长叶大宝"), language.rawValue)
            let sourceIndex = NSRange(source, in: creditText.string).location
            let sourceURL = creditText.attribute(.link, at: sourceIndex, effectiveRange: nil) as? URL
            XCTAssertEqual(sourceURL?.absoluteString, "https://www.bilibili.com/video/BV1pSkmzYE1e", language.rawValue)
            XCTAssertGreaterThanOrEqual(outline[4].children.count, 4, language.rawValue)
            XCTAssertEqual(outline[5].children.count, 2, language.rawValue)
            XCTAssertFalse(outline[6].children.isEmpty, language.rawValue)
            XCTAssertTrue(markdown.contains("disk5s1"), language.rawValue)
            XCTAssertTrue(markdown.contains("ExFAT"), language.rawValue)
        }
    }

    func testLocalizedGuidesHaveSevenChaptersAndCyberpunkSpecial() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language, includeSpecial: true)
            let icons = Set(markdown.matches(of: #/\{icon:[^}\n]+\}/#).map { String($0.output) })
            for icon in icons {
                XCTAssertEqual(HelpInlineText.searchableString(icon) as String, "\u{FFFC}", "\(language.rawValue): \(icon)")
            }
            let blocks = HelpMarkdownParser.parse(markdown)
            let outline = HelpMarkdownIndex.outline(in: blocks)
            XCTAssertEqual(outline.count, 8, language.rawValue)
            guard outline.count == 8 else { continue }
            XCTAssertEqual(outline[7].heading.level, 2, language.rawValue)
            let titleSuffix = switch language {
            case .system, .zhCN: "特别篇：赛博朋克 2027"
            case .zhTW: "特別篇：電馭叛客 2027"
            case .ja: "特別編：サイバーパンク 2027"
            default: "Cyberpunk 2027"
            }
            XCTAssertTrue(outline[7].heading.title.hasSuffix(titleSuffix), language.rawValue)
            let special = outline[7].children
            let sections = special.map(\.heading)
            let expectedSectionCount = 12
            XCTAssertEqual(sections.map(\.level), Array(repeating: 3, count: expectedSectionCount), language.rawValue)
            guard sections.count == expectedSectionCount else { continue }
            let prologue = special[0].children.map(\.heading)
            let lifepaths = special[1].children.map(\.heading)
            XCTAssertEqual(prologue.map(\.level), Array(repeating: 4, count: 8), language.rawValue)
            XCTAssertEqual(lifepaths.map(\.level), [4, 4, 4, 4], language.rawValue)
            guard prologue.count == 8, lifepaths.count == 4 else { continue }
            XCTAssertTrue(sections[1].title.contains("2027"), language.rawValue)
            XCTAssertNotNil(sections[1].outlineTitle, language.rawValue)
            for (number, section) in zip(1...5, sections.dropLast(2).suffix(5)) {
                XCTAssertTrue(section.title.contains(String(number)), language.rawValue)
            }
            func body(after heading: HelpHeading, before next: HelpHeading) -> ArraySlice<HelpBlock> {
                blocks[(heading.blockID + 1)..<next.blockID]
            }
            func sectionBody(_ index: Int) -> ArraySlice<HelpBlock> {
                body(after: sections[index], before: sections[index + 1])
            }
            let nextHeadings = Array(lifepaths.dropFirst()) + [sections[2]]
            let stories = zip(lifepaths, nextHeadings).map { body(after: $0, before: $1) }
            XCTAssertEqual(stories.map(\.count), [7, 4, 4, 3], language.rawValue)
            for paragraph in stories.joined() {
                guard case let .paragraph(text) = paragraph.content, !text.isEmpty else {
                    return XCTFail("Expected lifepath story text: \(language.rawValue)")
                }
            }
            let notes = try XCTUnwrap(stories.last?.last?.footnoteGroups, language.rawValue)
            XCTAssertEqual(notes.count, 2, language.rawValue)
            let attribution = try XCTUnwrap(notes.first, language.rawValue)
            XCTAssertTrue(attribution.contains("{icon:zhihu}"), language.rawValue)
            XCTAssertTrue(attribution.contains("https://www.zhihu.com/question/2112122072931492325/answer/2113694909878245020"), language.rawValue)
            var modernTimes = sectionBody(3).makeIterator()
            guard case .paragraph? = modernTimes.next()?.content,
                  case .paragraph? = modernTimes.next()?.content,
                  case let .image(still, stillAlt)? = modernTimes.next()?.content,
                  still == Self.modernTimesStill, !stillAlt.isEmpty,
                  case let .paragraph(introText)? = modernTimes.next()?.content, !introText.isEmpty,
                  case let .image(bladeRunner, _)? = modernTimes.next()?.content,
                  bladeRunner == Self.bladeRunnerK else {
                XCTFail("Expected two paragraphs and the Modern Times still before the Blade Runner introduction and image: \(language.rawValue)")
                continue
            }
            guard let question = modernTimes.next(), case let .paragraph(text) = question.content,
                  !text.isEmpty, modernTimes.next() == nil else {
                XCTFail("Expected one paragraph between the Blade Runner caption and the next heading: \(language.rawValue)")
                continue
            }
            XCTAssertNotNil(blocks[question.id - 1].imageCaption, language.rawValue)
            let epilogue = sectionBody(sections.count - 2)
            XCTAssertEqual(epilogue.count, 11, language.rawValue)
            XCTAssertTrue(epilogue.dropLast().allSatisfy { block in
                guard case let .paragraph(text) = block.content else { return false }
                return !text.isEmpty
            }, language.rawValue)
            guard case let .authorNote(closingText, dateline)? = epilogue.last?.content else {
                XCTFail("Expected an author’s note before the credits: \(language.rawValue)")
                continue
            }
            XCTAssertFalse(closingText.isEmpty, language.rawValue)
            XCTAssertTrue(dateline.contains("2026") && dateline.contains("31"), language.rawValue)
            XCTAssertEqual(blocks.filter(\.revealOnHover).map(\.id), [question.id], language.rawValue)
            let markers = markdown.split(separator: "\n").filter { $0 == "<!-- reveal-on-hover -->" }
            XCTAssertEqual(markers.count, 1, language.rawValue)
            XCTAssertEqual(markdown.components(separatedBy: "> [!AUTHOR-NOTE]").count, 2, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(closingText, "四十多年过去，对今天的人来说，赛博朋克早已不像科幻，更像纪实文学。", language.rawValue)
                XCTAssertEqual(dateline, "—— 记于2026年12月31日", language.rawValue)
                XCTAssertEqual(prologue.map(\.title), [
                    "夜之城电台（ニガテ）", "武侍乐队（般若鬼面，边缘之怒）", "黑墙里的数据残骸", "现实中的大卫与露西",
                    "便利店里的夜之城传奇", "这里是狗镇", "社会三大成人礼", "高尚者的墓志铭"
                ], language.rawValue)
                XCTAssertEqual(lifepaths.map(\.title), ["边缘行者", "公司牛马", "性偶", "赛博精神病患者"], language.rawValue)
                XCTAssertEqual(sections.map(\.title), [
                    "序章：欢迎来到逐梦之城", "出身：在 2027 选择你的独特身份",
                    "功绩社会的赛博精神病", "摩登时代与赛博朋克",
                    "边缘行者大卫·马丁内斯", "结局1：以我残躯化烈火", "结局2：雨中泪水独白",
                    "结局3：宿命，第一人称的既定事实", "结局4：我们都有光明的未来",
                    "结局5：苏联从日常失序到帝国解体", "尾声：当未来成为日常", "致谢"
                ], language.rawValue)
                XCTAssertTrue(introText.hasPrefix("K 刚失去虚拟伴侣 Joi。"), language.rawValue)
                XCTAssertTrue(introText.contains("落在我脸上的雪是真的"), language.rawValue)
                XCTAssertTrue(introText.hasSuffix("我是真的我自己。"), language.rawValue)
            }
            for section in prologue.prefix(2) {
                let shortTitle = section.title.prefix { !"（(:".contains($0) }.trimmingCharacters(in: .whitespaces)
                XCTAssertEqual(section.outlineTitle, shortTitle, language.rawValue)
                XCTAssertNotEqual(section.title, shortTitle, language.rawValue)
            }
            let radio = body(after: prologue[0], before: prologue[1])
            let samurai = body(after: prologue[1], before: prologue[2])
            try checkBlackwallSection(body(after: prologue[2], before: prologue[3]), language: language)
            let realLife = body(after: prologue[3], before: prologue[4])
            let legends = body(after: prologue[4], before: prologue[5])
            XCTAssertEqual(legends.count, 8, language.rawValue)
            XCTAssertTrue(legends.allSatisfy { block in
                guard case let .paragraph(text) = block.content else { return false }
                return !text.isEmpty
            }, language.rawValue)
            let legendsCredit = try XCTUnwrap(legends.last?.footnoteGroups.first, language.rawValue)
            XCTAssertTrue(legendsCredit.contains("{icon:bilibili}"), language.rawValue)
            XCTAssertTrue(legendsCredit.contains("](https://www.bilibili.com/video/BV1cqkzzzECp)"), language.rawValue)
            let rites = body(after: prologue[6], before: prologue[7])
            let epitaph = body(after: prologue[7], before: sections[1])
            guard case let .blackwall(intro)? = rites.first?.content,
                  let closing = epitaph.last, case let .paragraph(closingLine) = closing.content,
                  let furtherReading = closing.furtherReading else {
                return XCTFail("Expected a Blackwall introduction and a further reading caption on the closing paragraph: \(language.rawValue)")
            }
            XCTAssertFalse(closingLine.contains("{icon:zhihu}"), language.rawValue)
            XCTAssertEqual(intro.count, 3, language.rawValue)
            let ritesQuestion = "https://www.zhihu.com/question/1976105118073127398"
            let ritesCredit = try XCTUnwrap(rites.first?.imageCaption, language.rawValue)
            let ritesNote = try XCTUnwrap(rites.last?.footnoteGroups.first, language.rawValue)
            XCTAssertTrue(ritesCredit.contains("](\(ritesQuestion)/answer/2119388786123658371)"), language.rawValue)
            XCTAssertTrue(ritesNote.contains("](\(ritesQuestion))"), language.rawValue)
            XCTAssertTrue(furtherReading.contains("](https://www.zhihu.com/question/2121252376862651986)"), language.rawValue)
            let furtherViewing = try XCTUnwrap(closing.furtherViewing, language.rawValue)
            XCTAssertTrue(furtherViewing.contains("](https://www.bilibili.com/video/BV1BS21zbEVA/)"), language.rawValue)
            XCTAssertFalse(furtherViewing.contains("{sf:film}"), language.rawValue)
            let listSizes = epitaph.compactMap { block -> Int? in
                guard case let .list(items) = block.content else { return nil }
                return items.count
            }
            XCTAssertEqual(listSizes, [4], language.rawValue)
            let outside = realLife.prefix(4)
            let story = realLife.dropFirst(4)
            let davidHeadings = special[4].children.map(\.heading)
            XCTAssertEqual(davidHeadings.map(\.level), [4, 4], language.rawValue)
            guard davidHeadings.count == 2 else { continue }
            if language == .system || language == .zhCN {
                XCTAssertEqual(davidHeadings.map(\.title), ["大卫的一生", "致敬夜之城最年轻的传奇"], language.rawValue)
            }
            let david = body(after: davidHeadings[0], before: davidHeadings[1])
            let tribute = body(after: davidHeadings[1], before: sections[5])
            let tributeImage = try XCTUnwrap(tribute.first { block in
                guard case let .image(name, _) = block.content else { return false }
                return name == Self.davidTributeImage
            }, language.rawValue)
            XCTAssertEqual(tributeImage.crossfadeImages, [Self.davidSandevistanImage], language.rawValue)
            let credit = try XCTUnwrap(tributeImage.imageCaption, language.rawValue)
            XCTAssertTrue(credit.contains("Manus"), language.rawValue)
            XCTAssertFalse(credit.contains("\n"), language.rawValue)
            XCTAssertFalse(credit.contains("BV1LB4y1E7iD"), language.rawValue)
            XCTAssertFalse(credit.contains("BGM:"), language.rawValue)

            guard let panel = tribute.last, case let .stayAtYourHouse(epilogue) = panel.content,
                  let couple = tribute.dropLast().last, case let .image(path, alt) = couple.content else {
                XCTFail("Expected Lucy and David’s crossfade followed by their lyric panel: \(language.rawValue)")
                continue
            }
            let isChineseGuide = language == .system || language == .zhCN || language == .zhTW
            XCTAssertEqual(epilogue.isEmpty, isChineseGuide, language.rawValue)
            let panelCredit = HelpInlineText.parse(try XCTUnwrap(panel.imageCaption, language.rawValue))
            XCTAssertEqual(panelCredit.string.components(separatedBy: "\n"), [
                "{sf:music.note} \(HelpStayAtYourHouse.title) · Cyberpunk: Edgerunners",
                "{icon:spotify} Spotify ↗　{icon:bilibili} Bilibili ↗"
            ], language.rawValue)
            for (label, destination) in [
                ("{icon:spotify} Spotify ↗", HelpStayAtYourHouse.spotifyURL.absoluteString),
                ("{icon:bilibili} Bilibili ↗", "https://www.bilibili.com/video/BV1LB4y1E7iD/")
            ] {
                let range = try XCTUnwrap(panelCredit.string.range(of: label), language.rawValue)
                let offset = NSRange(range, in: panelCredit.string).location
                let url = panelCredit.attribute(.link, at: offset, effectiveRange: nil) as? URL
                XCTAssertEqual(url?.absoluteString, destination, language.rawValue)
            }
            let panelIndex = HelpSearchIndex(blocks: [panel])
            XCTAssertEqual(panelIndex.search(HelpStayAtYourHouse.title).matches.map(\.part), [.item(0)], language.rawValue)
            XCTAssertEqual(panelIndex.search(HelpStayAtYourHouse.artist).matches.map(\.part), [.body], language.rawValue)
            XCTAssertTrue(panelIndex.search("<!-- stay-at-your-house").matches.isEmpty, language.rawValue)
            XCTAssertEqual(path, Self.moonBraindanceImage, language.rawValue)
            XCTAssertEqual(couple.crossfadeImages, [Self.moonlitKissImage, Self.lucyOnMoonImage], language.rawValue)
            XCTAssertFalse(alt.isEmpty, language.rawValue)
            let lucyCredit = HelpInlineText.parse(try XCTUnwrap(couple.imageCaption, language.rawValue))
            let lucyLines = lucyCredit.string.split(separator: "\n")
            XCTAssertEqual(lucyLines.count, 4, language.rawValue)
            let episodeCredit = try XCTUnwrap(lucyLines.dropFirst(2).first, language.rawValue)
            XCTAssertEqual(episodeCredit.split(whereSeparator: { !$0.isNumber }), ["2", "10"], language.rawValue)
            let lucyViewing = try XCTUnwrap(lucyLines.last, language.rawValue)
            XCTAssertTrue(lucyViewing.hasPrefix("{sf:film} "), language.rawValue)
            XCTAssertTrue(lucyViewing.contains("{icon:bilibili} 重看《赛博朋克：边缘行者》｜瓶子君152 ↗"), language.rawValue)
            let author = try XCTUnwrap(lucyCredit.string.range(of: "瓶子君152"), language.rawValue)
            XCTAssertNil(lucyCredit.attribute(.link, at: 0, effectiveRange: nil), language.rawValue)
            let authorIndex = NSRange(author, in: lucyCredit.string).location
            let lucyLink = lucyCredit.attribute(.link, at: authorIndex, effectiveRange: nil) as? URL
            XCTAssertEqual(lucyLink?.absoluteString, "https://www.bilibili.com/video/BV1xpX5BEEE7", language.rawValue)

            let cyberpsychosis = sectionBody(2)
            let broadcasts = blocks.compactMap { block -> Int? in
                guard case let .callout(.radio, text) = block.content else { return nil }
                XCTAssertTrue(text.contains("\n\n"), language.rawValue)
                return block.id
            }
            XCTAssertEqual(broadcasts, [radio.startIndex], language.rawValue)
            XCTAssertFalse(radio.isEmpty, language.rawValue)
            guard let carousel = samurai.first, case let .flashbackCarousel(frames) = carousel.content else {
                XCTFail("Expected a SAMURAI flashback carousel after the radio section: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(frames.map(\.name), Self.samuraiFrames, language.rawValue)
            XCTAssertTrue(frames.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            let carouselIndex = HelpSearchIndex(blocks: [carousel])
            for source in ["2077", "Night City Stories"] {
                XCTAssertEqual(carouselIndex.search(source).matches.map(\.part), [.item(frames.count)], language.rawValue)
            }
            XCTAssertEqual(samurai.dropFirst().count, 4, language.rawValue)
            XCTAssertTrue(samurai.dropFirst().allSatisfy { block in
                guard case let .paragraph(text) = block.content else { return false }
                return text.hasPrefix("**") && text.dropFirst(2).contains("** ")
            }, language.rawValue)
            guard let keywordBlock = cyberpsychosis.first,
                  case let .paragraph(keywords) = keywordBlock.content, !keywords.isEmpty,
                  let trailers = cyberpsychosis.dropFirst().first,
                  case let .flashbackCarousel(stills) = trailers.content,
                  let exchange = cyberpsychosis.dropFirst(2).first,
                  case let .chat(bubbles) = exchange.content,
                  case let .chat(broadcast)? = cyberpsychosis.dropLast().last?.content,
                  broadcast.map(\.role) == [.glitch],
                  let titleBlock = cyberpsychosis.last,
                  case let .paragraph(shatterTitle) = titleBlock.content, !shatterTitle.isEmpty else {
                XCTFail("Expected keywords, the Edgerunners carousel, glitch bubbles and a glitch broadcast immediately before the final shattering title: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(stills.map(\.name), Self.cyberpsychosisSlides, language.rawValue)
            XCTAssertTrue(stills.allSatisfy { $0.alt.isEmpty }, language.rawValue)
            let trailerCaption = try XCTUnwrap(trailers.imageCaption, language.rawValue)
            let trailerLines = HelpInlineText.parse(trailerCaption).string.split(separator: "\n")
            XCTAssertEqual(trailerLines.count, 2, language.rawValue)
            XCTAssertTrue(trailerLines.last?.contains("2") == true, language.rawValue)
            if language == .system || language == .zhCN {
                XCTAssertEqual(trailerCaption, "精神崩溃边缘，赛博精神病爆发，无处发泄的纵欲超梦，皆在等待处决。\n画面截自《赛博朋克：边缘行者》和《赛博朋克：边缘行者 2》", language.rawValue)
            }
            let trailerIndex = HelpSearchIndex(blocks: [trailers])
            for line in trailerLines {
                XCTAssertEqual(trailerIndex.search(String(line)).matches.map(\.part), [.item(stills.count)], language.rawValue)
            }
            XCTAssertEqual(blocks.filter { $0.paragraphEffect == .glitchKeywords }.map(\.id),
                           [keywordBlock.id], language.rawValue)
            XCTAssertEqual(blocks.filter { $0.paragraphEffect == .shatter }.map(\.id), [titleBlock.id], language.rawValue)
            XCTAssertNotNil(titleBlock.shatterIntro, language.rawValue)
            if language == .zhCN || language == .system || language == .zhTW {
                let cue = titleBlock.shatterIntro.map { (shatterTitle as NSString).substring(with: $0.words[2]) }
                XCTAssertEqual(cue, language == .zhTW ? "破滅的" : "破灭的", language.rawValue)
            }
            let titleIndex = HelpSearchIndex(blocks: [titleBlock])
            XCTAssertTrue(titleIndex.search("<!-- shatter").matches.isEmpty, language.rawValue)
            XCTAssertEqual(titleIndex.search(shatterTitle).matches.map(\.part), [.body], language.rawValue)
            let shatterCaption = try XCTUnwrap(titleBlock.imageCaption, language.rawValue)
            let shatterLines = shatterCaption.components(separatedBy: "\n")
            XCTAssertEqual(shatterLines.count, 2, language.rawValue)
            XCTAssertEqual(titleIndex.search(shatterLines[0]).matches.map(\.part), [.item(0)], language.rawValue)
            let trailer = language == .zhTW
                ? "《電馭叛客 2077》2.5 版更新｜發布預告片"
                : "《赛博朋克 2077》版本更新 2.5｜发布预告片"
            XCTAssertEqual(titleIndex.search(trailer).matches.map(\.part), [.item(0)], language.rawValue)
            let shatterCredit = HelpInlineText.parse(try XCTUnwrap(shatterLines.last, language.rawValue))
            XCTAssertTrue(shatterCredit.string.hasPrefix("{sf:film} "), language.rawValue)
            XCTAssertNil(shatterCredit.attribute(.link, at: 0, effectiveRange: nil), language.rawValue)
            let logo = try XCTUnwrap(shatterCredit.string.range(of: "{icon:bilibili}"), language.rawValue)
            let logoIndex = NSRange(logo, in: shatterCredit.string).location
            let shatterURL = shatterCredit.attribute(.link, at: logoIndex, effectiveRange: nil) as? URL
            XCTAssertEqual(shatterURL?.absoluteString, "https://www.bilibili.com/video/BV19Rn26CEYa", language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(shatterTitle, "巨献梦想破灭的泡影之城", language.rawValue)
                XCTAssertEqual(keywords, "窒息，压抑，绝望，崩溃，癫狂，纵欲，瞩目，赛博精神病，无差别，杀杀杀！", language.rawValue)
            }
            XCTAssertEqual(bubbles.map(\.role), [.glitchLeft, .glitchRight], language.rawValue)
            XCTAssertEqual(bubbles.map(\.id), [0, 1], language.rawValue)
            guard let left = bubbles.first, let right = bubbles.last else { continue }
            let leftLines = left.text.components(separatedBy: "\n")
            let rightLines = right.text.components(separatedBy: "\n")
            XCTAssertEqual(leftLines.count, 5, language.rawValue)
            let middle = Array(leftLines.dropFirst().dropLast())
            XCTAssertTrue(middle.allSatisfy { $0.contains(where: \.isLetter) }, language.rawValue)
            XCTAssertEqual(leftLines, ["@#$%^&*+(!"] + middle + ["!?@#￥%&×"], language.rawValue)
            XCTAssertEqual(rightLines.count, 10, language.rawValue)
            XCTAssertEqual(rightLines.first, "!?@#￥%&×", language.rawValue)
            XCTAssertEqual(rightLines.last, ".......", language.rawValue)
            XCTAssertTrue(rightLines.dropFirst().dropLast().allSatisfy { $0.contains(where: \.isLetter) }, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(middle, ["别再沉默，也是在救我。", "求别再救我，请别定义我。", "那不算什么，你会明白的。"])
                XCTAssertEqual(rightLines, [
                    "!?@#￥%&×", "我没坏！我还能继续工作！", "KPI！加班！再来！再来！",
                    "给我再来一罐咖啡因，一口尼古丁！", "哈哈哈……这次我在顶端了吗？",
                    "别动……你脸上他妈的有个红框！", "全是！全是！全是！", "……妈？你怎么也在这里？",
                    "我妈是……我是谁？....啊啊啊", "......."
                ], language.rawValue)
            }
            let bubbleIndex = HelpSearchIndex(blocks: [exchange])
            XCTAssertNil(exchange.imageCaption, language.rawValue)
            guard let card = cyberpsychosis.dropFirst(3).first, case .rustyDream = card.content else {
                XCTFail("Missing lyric card after glitch chat: \(language.rawValue)")
                continue
            }
            let songCredit = HelpInlineText.parse(try XCTUnwrap(card.imageCaption, language.rawValue))
            for (token, destination) in [
                ("{icon:spotify}", "https://open.spotify.com/track/5YydpmBjuoy7I83WhopF9i"),
                ("{icon:bilibili}", "https://www.bilibili.com/video/BV1G88y6xEQV/")
            ] {
                let range = try XCTUnwrap(songCredit.string.range(of: token), language.rawValue)
                let offset = NSRange(range, in: songCredit.string).location
                let url = songCredit.attribute(.link, at: offset, effectiveRange: nil) as? URL
                XCTAssertEqual(url?.absoluteString, destination, language.rawValue)
            }
            let cardIndex = HelpSearchIndex(blocks: [card])
            XCTAssertEqual(cardIndex.search("A Rusty Dream").matches.map(\.part), [.item(0)], language.rawValue)
            XCTAssertTrue(cardIndex.search("<!-- rusty-dream").matches.isEmpty, language.rawValue)
            guard let memoir = cyberpsychosis.dropFirst(4).first,
                  case let .memoir(paragraphs) = memoir.content, paragraphs.count == 5 else {
                XCTFail("Expected a five-paragraph memoir after the lyric card: \(language.rawValue)")
                continue
            }
            let memoirIndex = HelpSearchIndex(blocks: [memoir])
            XCTAssertTrue(memoirIndex.search("[!MEMOIR]").matches.isEmpty, language.rawValue)
            for (index, source) in paragraphs.enumerated() {
                let visible = HelpInlineText.parse(source).string
                XCTAssertEqual(memoirIndex.search(visible).matches.map(\.part), [.item(index)], language.rawValue)
            }
            let reflection = HelpInlineText.parse(paragraphs[3])
            let quote = try XCTUnwrap(paragraphs[3].split(separator: "*").dropFirst().first, language.rawValue)
            let match = try XCTUnwrap(memoirIndex.search(String(quote)).matches.first, language.rawValue)
            XCTAssertEqual(match.part, .item(3), language.rawValue)
            var emphasized = NSRange()
            let intent = reflection.attribute(.inlinePresentationIntent, at: match.range.location, effectiveRange: &emphasized)
            XCTAssertEqual(intent as? UInt, InlinePresentationIntent.emphasized.rawValue, language.rawValue)
            XCTAssertEqual(emphasized, match.range, language.rawValue)
            XCTAssertTrue(paragraphs.first?.contains("A Rusty Dream") == true, language.rawValue)
            XCTAssertTrue(paragraphs.last?.hasPrefix("**") == true, language.rawValue)
            if language == .zhCN || language == .system {
                XCTAssertEqual(HelpInlineText.parse(paragraphs.joined()).string, "灵感来自《A Rusty Dream》，来自大卫冲上荒坂塔顶的身影，也来自笔者的高中岁月——那几年，我被分数线划进“差生”一栏；后来，又被学历歧视丈量、分配。那时我以为，拼命向上冲就是自由。很久以后，我才听懂那句“请别定义我”，也才知道：向上冲的本能属于自己，那座塔却未必。")
                XCTAssertEqual(HelpSearchIndex(blocks: [exchange, memoir]).search("请别定义我").matches.map(\.part), [.item(0), .item(3)])
            }
            for (bubble, lines) in [(left, leftLines), (right, rightLines)] {
                let playback = (0..<(lines.count * 2)).map { bubble.glitchLine(at: $0, highlights: .init()).text }
                XCTAssertEqual(playback, lines + lines, language.rawValue)
                for line in lines {
                    let results = bubbleIndex.search(line)
                    let expected: [HelpTextPart] = line == "!?@#￥%&×" ? [.item(0), .item(1)] : [.item(bubble.id)]
                    XCTAssertEqual(results.matches.map(\.part), expected, language.rawValue)
                    let current = results.matches.first { $0.part == .item(bubble.id) }
                    let highlights = results.highlights(blockID: exchange.id, part: .item(bubble.id), current: current)
                    let displayed = bubble.glitchLine(at: 0, highlights: highlights)
                    XCTAssertEqual(displayed.text, line, language.rawValue)
                    let range = NSRange(location: 0, length: line.utf16.count)
                    XCTAssertEqual(displayed.highlights, HelpTextHighlights(ranges: [range], current: range), language.rawValue)
                }
            }
            let finale = sectionBody(5)
            guard finale.count == 4, case .paragraph = finale[finale.startIndex].content,
                  case .poem = finale[finale.startIndex + 1].content,
                  case .paragraph = finale[finale.startIndex + 2].content else {
                XCTFail("Expected the weavers’ poem between the two paragraphs of ending 1: \(language.rawValue)")
                continue
            }
            for (paragraphs, count) in [
                (outside.dropLast(), 3), (david.dropLast(), 3),
                (cyberpsychosis.dropFirst(5).dropLast(2), 3)
            ] {
                XCTAssertEqual(paragraphs.count, count, language.rawValue)
                XCTAssertTrue(paragraphs.allSatisfy { block in
                    guard case let .paragraph(text) = block.content else { return false }
                    return !text.isEmpty
                }, language.rawValue)
            }
            guard let row = outside.last, case let .imageRow(slides) = row.content,
                  case let .imageGrid(davidSlides)? = david.last?.content else {
                XCTFail("Expected the real-life image row and David’s image grid: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(slides.map(\.name), Self.outsideImages, language.rawValue)
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            let caption = try XCTUnwrap(row.imageCaption, language.rawValue)
            XCTAssertEqual(caption.split(separator: "\n").count, 3, language.rawValue)
            XCTAssertEqual(davidSlides.map(\.name), Self.davidLifeGrid, language.rawValue)
            XCTAssertTrue(davidSlides.allSatisfy { $0.alt.isEmpty }, language.rawValue)
            if language == .system || language == .zhCN {
                let index = HelpSearchIndex(blocks: [row])
                for query in ["总超时先生与爱卡餐小姐", "外卖单王cosplay大卫·马丁内斯", "众包外卖员与打工奶茶妹", "夜上海的东方明珠"] {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(3)], query)
                }
                guard case let .paragraph(legend)? = david.dropLast().last?.content else {
                    XCTFail("Expected the Afterlife paragraph immediately before David’s grid")
                    continue
                }
                XCTAssertEqual(legend, "在夜之城没有活着的传奇。所有传奇的终点，名字会化作来生酒单上一杯特调，供路过的人点单、啜饮。")
                XCTAssertEqual(david.last?.imageCaption, "图文来源", language.rawValue)
                XCTAssertEqual(david.last?.footnoteGroups.first, "动画截图均出自《赛博朋克：边缘行者》", language.rawValue)
            }
            guard let ending = finale.last, case let .flashbackCarousel(endingSlides) = ending.content else {
                XCTFail("Expected a flashback carousel at the end of ending 1: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(endingSlides.map(\.name), Self.endingOneSlides, language.rawValue)
            XCTAssertTrue(endingSlides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            let endingCredit = try XCTUnwrap(ending.imageCaption, language.rawValue)
            XCTAssertTrue(endingCredit.contains("2020") && endingCredit.contains("2.5"), language.rawValue)
            if language == .zhCN || language == .system {
                let index = HelpSearchIndex(blocks: [ending])
                for (position, query) in ["强尼·银手", "破灭", "泡影"].enumerated() {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(position)], language.rawValue)
                }
            }
            guard case let .chat(messages)? = story.first?.content,
                  case let .imageGrid(storyImages)? = story.dropFirst().first?.content else {
                XCTFail("Expected a chat and a four-image grid: \(language.rawValue)")
                continue
            }
            XCTAssertEqual(story.count, 2, language.rawValue)
            XCTAssertEqual(storyImages.map(\.name), Self.storyImageGrid, language.rawValue)
            XCTAssertEqual(messages.map(\.role), [.left, .right, .system], language.rawValue)
            XCTAssertTrue(messages.allSatisfy { !$0.text.isEmpty && !$0.text.contains("[!CHAT-") }, language.rawValue)
        }
    }

    @MainActor
    func testLocalizedGuidesRenderWikipediaFootnoteLinks() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases where language != .system && language != .zhCN && language != .zhTW {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let block = try XCTUnwrap(blocks.first { block in
                block.footnoteGroups.contains { $0.contains(".wikipedia.org/wiki/") }
            }, language.rawValue)
            let index = HelpSearchIndex(blocks: [block])
            var iconCount = 0
            for (group, source) in block.footnoteGroups.enumerated() where source.contains(".wikipedia.org/wiki/") {
                let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
                HelpInlineText.embedSymbols(in: text, font: .preferredFont(forTextStyle: .callout), color: .labelColor)
                XCTAssertEqual(text.string, HelpInlineText.searchableString(source) as String, language.rawValue)
                text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, _ in
                    guard let url = value as? URL, url.host?.hasSuffix(".wikipedia.org") == true else { return }
                    guard let icon = text.attribute(.attachment, at: range.location, effectiveRange: nil) as? NSTextAttachment,
                          let image = icon.image else {
                        return XCTFail("Missing linked Wikipedia icon: \(language.rawValue) \(url)")
                    }
                    iconCount += 1
                    XCTAssertFalse(image.isTemplate, language.rawValue)
                    XCTAssertGreaterThan(image.size.height, 0, language.rawValue)
                    XCTAssertEqual(image.size.width, image.size.height, accuracy: 0.01, language.rawValue)
                    let string = text.string as NSString
                    let label = string.substring(with: range).dropFirst().trimmingCharacters(in: .whitespaces)
                    let labelRange = string.range(of: label, options: [], range: range)
                    let hit = HelpSearchMatch(blockID: block.id, part: .footnote(group), range: labelRange)
                    XCTAssertEqual(index.search(label).matches, [hit], language.rawValue)
                }
            }
            XCTAssertEqual(iconCount, 4, language.rawValue)
        }
    }

    @MainActor
    func testLocalizedGuidesDocumentMixedPartitionsAndIconTokens() {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        for language in AppLanguage.allCases where language != .system {
            L10n.apply(language)
            let markdown = L10n.helpMarkdown()
            XCTAssertTrue(markdown.contains("{icon:cyber-eye}"), language.rawValue)
            XCTAssertTrue(markdown.contains("disk5s1"), language.rawValue)
            XCTAssertTrue(markdown.contains("ExFAT"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:puzzlepiece.extension}"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:circle.fill:green}"), language.rawValue)
            XCTAssertTrue(markdown.contains("{sf:circle.fill:red}"), language.rawValue)
            let parsed = HelpMarkdownParser.parse(markdown)
            XCTAssertFalse(
                HelpMarkdownIndex.matchingBlockIDs(query: "disk5s1", in: parsed).isEmpty,
                language.rawValue
            )
        }
    }

    func testLocalizedGuidesKeepImageCaptionYearsAndSources() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        let expected = [
            (Self.modernTimesStill, ["1936"], ["1936"]),
            (Self.bladeRunnerK, ["2049", "2017"], ["2017"]),
            (Self.bladeRunnerRain, ["2049", "2017"], ["2017"]),
            (Self.kremlinFlags, ["1991", "news.rambler.ru/other/41483019-"], ["1991"])
        ]
        for language in AppLanguage.allCases {
            let blocks = HelpMarkdownParser.parse(try loadGuide(language, includeSpecial: true))
            let images = blocks.filter { block in
                guard block.imageCaption != nil, case let .image(name, _) = block.content else { return false }
                return expected.contains { $0.0 == name }
            }
            XCTAssertEqual(images.count, expected.count, language.rawValue)
            for (block, (name, fragments, queries)) in zip(images, expected) {
                guard case let .image(path, alt) = block.content else {
                    return XCTFail("Expected caption on a single image: \(language.rawValue)")
                }
                XCTAssertEqual(path, name, language.rawValue)
                XCTAssertFalse(alt.isEmpty, "\(language.rawValue): \(path)")
                let caption = try XCTUnwrap(block.imageCaption, language.rawValue)
                for fragment in fragments {
                    XCTAssertTrue(caption.contains(fragment), "\(language.rawValue): \(name) missing \(fragment)")
                }
                let index = HelpSearchIndex(blocks: [block])
                for query in queries {
                    XCTAssertEqual(index.search(query).matches.map(\.part), [.item(0)], language.rawValue)
                }
            }
        }
    }

    private struct GuideImageGroup: Equatable {
        enum Kind { case image, carousel, flashback, row, grid }
        let kind: Kind
        let names: [String]

        init?(_ block: HelpBlock) {
            switch block.content {
            case let .image(name, _):
                kind = .image
                names = [name] + block.crossfadeImages
            case let .carousel(slides):
                kind = .carousel
                names = slides.map(\.name)
            case let .flashbackCarousel(slides):
                kind = .flashback
                names = slides.map(\.name)
            case let .imageRow(slides):
                kind = .row
                names = slides.map(\.name)
            case let .imageGrid(slides):
                kind = .grid
                names = slides.flatMap { [$0.name] + $0.crossfadeImages }
            default: return nil
            }
        }
    }

    func testLocalizedGuidesShareTheSameHelpImages() throws {
        try checkGuideImages(includeSpecial: false)
    }

    func testLocalizedGuidesShareTheSameSpecialImages() throws {
        try checkGuideImages(includeSpecial: true)
    }

    private func checkGuideImages(includeSpecial: Bool) throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }

        // 以相同内容范围的回退手册为基准，逐个比较各译本的分组和阅读顺序。
        let fallback = try loadGuide(.system, includeSpecial: includeSpecial)
        let baseline = HelpMarkdownParser.parse(fallback).compactMap(GuideImageGroup.init)
        let expected = baseline.flatMap(\.names)
        let standardImages = (1...22).map { $0 == 9 ? "images/9.gif" : "images/\($0).jpg" } + [Self.skinPreview]
        if includeSpecial {
            XCTAssertEqual(Array(expected.prefix(standardImages.count)), standardImages)
            XCTAssertEqual(expected.filter { $0 == Self.skinPreview }.count, 1)
        } else {
            XCTAssertEqual(expected, standardImages)
        }
        let diskSlides = (19...22).map { "images/\($0).jpg" }
        let carouselStart = "<!-- flashback-carousel -->\n<img src=\"\(HelpImageLayout.samuraiEmblem)\" alt=\""

        for language in AppLanguage.allCases {
            let markdown = try loadGuide(language, includeSpecial: includeSpecial)
            XCTAssertEqual(markdown.contains(carouselStart), includeSpecial, language.rawValue)
            let blocks = HelpMarkdownParser.parse(markdown)
            let actual = blocks.compactMap(GuideImageGroup.init)
            XCTAssertEqual(actual.count, baseline.count, language.rawValue)
            for (index, pair) in zip(actual, baseline).enumerated() {
                XCTAssertEqual(pair.0, pair.1, "\(language.rawValue): 图片组 \(index + 1)")
            }
            let chapters = HelpMarkdownIndex.outline(in: blocks)
            let diskChapter = try XCTUnwrap(chapters.dropFirst(2).first)
            let next = try XCTUnwrap(chapters.dropFirst(3).first)
            let diskBlocks = blocks[diskChapter.heading.blockID..<next.heading.blockID]
            let groups = diskBlocks.compactMap { block -> [HelpSlide]? in
                if case let .carousel(slides) = block.content { return slides }
                return nil
            }
            XCTAssertEqual(groups.count, 1, language.rawValue)
            let slides = try XCTUnwrap(groups.first, language.rawValue)
            XCTAssertEqual(slides.map(\.name), diskSlides, language.rawValue)
            XCTAssertTrue(slides.allSatisfy { !$0.alt.isEmpty }, language.rawValue)
            for key in ["help.previousImage", "help.nextImage", "help.zoomImage", "help.openInPreview"] {
                XCTAssertNotEqual(L10n.t(key), key, language.rawValue)
            }
        }

        let extras = includeSpecial ? [HelpImageLayout.towerPhoto] : []
        for name in Set(expected).union(extras).sorted() {
            let url = try XCTUnwrap(HelpImageLayout.url(for: name), name)
            XCTAssertTrue(url.path.hasSuffix("/Help/\(name)"), name)
            XCTAssertNotNil(NSImage(contentsOf: url), name)
        }
    }

    func testSpecialFiguresHaveReferences() throws {
        let previousLanguage = L10n.language
        defer { L10n.apply(previousLanguage) }
        let blocks = HelpMarkdownParser.parse(try loadGuide(.system, includeSpecial: true))
        let figures = blocks.compactMap(GuideImageGroup.init).flatMap(\.names)
        var referenced = Set(figures.filter { $0.hasPrefix(Self.figure("")) })
        for block in blocks {
            if case .rustyDream = block.content { referenced.insert(HelpLyrics.portrait) }
            if case .stayAtYourHouse = block.content { referenced.formUnion(HelpStayAtYourHouse.scenes.map(\.path)) }
        }
        // 塔楼照片保留专用排版，当前正文没有直接引用它。
        referenced.insert(HelpImageLayout.towerPhoto)

        let help = try XCTUnwrap(L10n.resource("Help/help.md")).deletingLastPathComponent()
        let directory = help.appendingPathComponent(Self.figure(""), isDirectory: true)
        let packaged = Set(try guideFiles(in: directory).map(Self.figure))
        XCTAssertEqual(packaged.subtracting(referenced).sorted(), [], "特别篇未引用的资源")
        XCTAssertEqual(referenced.subtracting(packaged).sorted(), [], "特别篇缺失的资源")
    }
}
