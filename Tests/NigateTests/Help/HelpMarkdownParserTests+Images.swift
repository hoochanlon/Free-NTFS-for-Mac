import AppKit
import Quartz
import SwiftUI
import XCTest
@testable import Nigate

extension HelpMarkdownParserTests {
    @MainActor
    func testInlineMediaBorderStaysOnePixelOnMatchingBackgrounds() throws {
        for scale: CGFloat in [1, 2] {
            for scheme in [ColorScheme.light, .dark] {
                let surface: Color = scheme == .light ? .white : .black
                let view = surface.frame(width: 48, height: 32)
                    .modifier(HelpInlineMediaStyle())
                    .background(surface)
                    .environment(\.displayScale, scale)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = scale
                let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
                XCTAssertEqual(bitmap.pixelsWide, 48 * Int(scale))
                XCTAssertEqual(bitmap.pixelsHigh, 32 * Int(scale))

                // 在直边中点采样：最外一列应可见，第二列应保留原图颜色。
                let y = bitmap.pixelsHigh / 2
                let edge = try XCTUnwrap(bitmap.colorAt(x: 0, y: y)?.usingColorSpace(.sRGB))
                let inside = try XCTUnwrap(bitmap.colorAt(x: 1, y: y)?.usingColorSpace(.sRGB))
                XCTAssertGreaterThan(abs(edge.redComponent - inside.redComponent), 0.05)
                XCTAssertEqual(inside.redComponent, scheme == .light ? 1 : 0, accuracy: 0.01)
            }
        }
    }

    func testGuideImagePreviewsHideFilenamesAndKeepSelectionAndOrder() throws {
        for filenames in [["19.jpg", "20.jpg", "21.jpg", "22.jpg"], ["rider-and-girl.jpg", "rider-closeup.gif", "riverside.jpg"]] {
            let urls = filenames.map { URL(fileURLWithPath: "/images/\($0)") }
            for index in urls.indices {
                let source = try XCTUnwrap(HelpImagePreviewSource(urls[index], in: urls))
                XCTAssertEqual(source.initialIndex, index)
                XCTAssertEqual(source.numberOfPreviewItems(in: nil), urls.count)
                for (position, url) in urls.enumerated() {
                    let item = try XCTUnwrap(source.previewPanel(nil, previewItemAt: position))
                    XCTAssertEqual(item.previewItemURL, url)
                    let title: String = try XCTUnwrap(item.previewItemTitle ?? nil)
                    XCTAssertFalse(title.isEmpty, "Quick Look may fall back to the filename")
                    XCTAssertTrue(title.allSatisfy(\.isWhitespace))
                }
                XCTAssertNil(source.previewPanel(nil, previewItemAt: urls.count))
            }
            XCTAssertNil(HelpImagePreviewSource(urls[0], in: Array(urls.dropFirst())))
        }
    }

    @MainActor
    func testGuideImagePreviewReopensAtSameSizeForPortraitAndLandscape() throws {
        _ = NSApplication.shared
        let owner = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
                             styleMask: .borderless, backing: .buffered, defer: false)
        let preview = HelpImagePreview.Presenter()
        preview.host = owner.contentView
        defer { preview.dismiss() }
        let visible = (owner.screen ?? NSScreen.main)?.visibleFrame ?? owner.frame
        let expected = NSSize(width: min(594, visible.width), height: min(566, visible.height))
        let sizes = [NSSize(width: 360, height: 800), NSSize(width: 2400, height: 1080)]
        let images = sizes.enumerated().map { index, size in
            HelpPreviewImage(id: index, url: URL(fileURLWithPath: "/images/\(index).jpg"), image: NSImage(size: size))
        }
        for image in images {
            preview.present(image, in: images)
            let panel = try XCTUnwrap(owner.childWindows?.first as? HelpImagePreview)
            XCTAssertEqual(panel.frame.size, expected)
            let canvas = try XCTUnwrap(panel.contentView as? NSScrollView)
            let picture = try XCTUnwrap(canvas.documentView as? NSImageView)
            XCTAssertEqual(picture.imageScaling, .scaleProportionallyUpOrDown)
            panel.setContentSize(NSSize(width: 480, height: 320))
            XCTAssertNotEqual(panel.frame.size, expected)
            panel.close()
        }
    }

    @MainActor
    func testGuideImagePreviewSwipesPageOnceAndRespectZoom() throws {
        _ = NSApplication.shared
        let owner = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
                             styleMask: .borderless, backing: .buffered, defer: false)
        let images = (0..<3).map { index in
            HelpPreviewImage(id: index, url: URL(fileURLWithPath: "/images/\(index).jpg"),
                             image: NSImage(size: NSSize(width: 600, height: 360)))
        }
        let preview = HelpImagePreview.Presenter()
        preview.host = owner.contentView
        preview.present(images[0], in: images)
        defer { preview.dismiss() }
        let canvas = try XCTUnwrap(owner.childWindows?.first?.contentView as? NSScrollView)
        let picture = try XCTUnwrap(canvas.documentView as? NSImageView)

        func scroll(_ phase: CGScrollPhase?, x: Int32 = 0, y: Int32 = 0) throws {
            let event = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                              wheel1: y, wheel2: x, wheel3: 0))
            if let phase {
                event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase.rawValue))
            } else {
                event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 1)
            }
            canvas.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: event)))
        }

        try scroll(.began, x: -80)
        try scroll(.ended)
        XCTAssertTrue(picture.image === images[0].image)
        try scroll(.began, x: 20)
        XCTAssertTrue(picture.image === images[0].image)
        try scroll(.changed, x: 28, y: 3)
        XCTAssertTrue(picture.image === images[1].image)
        try scroll(.changed, x: 100)
        try scroll(.ended)
        try scroll(nil, x: 100) // 松手后的惯性
        XCTAssertTrue(picture.image === images[1].image)

        try scroll(.began, x: 10, y: 65)
        try scroll(.changed, x: 100)
        try scroll(.ended)
        try scroll(.began, x: 25)
        try scroll(.cancelled)
        try scroll(.changed, x: 30)
        XCTAssertTrue(picture.image === images[1].image)

        // 放大时，触控板滑动不能触发翻页或重置缩放。
        canvas.layoutSubtreeIfNeeded()
        canvas.setMagnification(2, centeredAt: NSPoint(x: picture.bounds.midX, y: picture.bounds.midY))
        try scroll(.began, x: 20)
        try scroll(.changed, x: 60)
        try scroll(.ended)
        XCTAssertTrue(picture.image === images[1].image)
        XCTAssertEqual(canvas.magnification, 2)

        // 让 AppKit 异步处理无阶段的像素滚动，验证事件仍会传给原生滚动视图。
        let originX = canvas.documentVisibleRect.minX
        let moved = expectation(forNotification: NSView.boundsDidChangeNotification, object: canvas.contentView)
        let pan = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                        wheel1: 0, wheel2: 30, wheel3: 0))
        canvas.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: pan)))
        wait(for: [moved], timeout: 1)
        XCTAssertNotEqual(canvas.documentVisibleRect.minX, originX)

        canvas.magnification = 1
        for _ in 0..<2 {
            try scroll(.began, x: 80)
            try scroll(.ended)
            XCTAssertTrue(picture.image === images[2].image)
        }
        try scroll(.began, x: -80)
        try scroll(.ended)
        XCTAssertTrue(picture.image === images[1].image)
    }

    func testGuidePreviewSkipsMissingImagesWithoutRenumberingSlides() throws {
        let missing = HelpSlide(name: "images/missing.jpg", alt: "")
        let first = HelpSlide(name: "images/19.jpg", alt: "")
        let last = HelpSlide(name: "images/20.jpg", alt: "", previewNote: "批注")
        let images = HelpImageLayout.previewImages([missing, first, missing, last])
        XCTAssertEqual(images.map(\.id), [1, 3])
        XCTAssertEqual(images.map(\.url), try [first, last].map { try XCTUnwrap(HelpImageLayout.url(for: $0.name)) })
        XCTAssertEqual(images.map(\.previewNote), [nil, "批注"])
        XCTAssertTrue(images.allSatisfy { $0.image.isValid && $0.ratio > 0 })
    }

    func testParsesStandaloneMarkdownImagesAndIndexesAltText() {
        let markdown = """
        # Guide

        ![Damaged app](images/1.jpg)

        Continue with text.
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .image(name, alt) = blocks[1].content else {
            return XCTFail("Expected an image block")
        }
        XCTAssertEqual(name, "images/1.jpg")
        XCTAssertEqual(alt, "Damaged app")
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "damaged", in: blocks), [1])
    }

    func testParsesHTMLImagesAndLowercaseCallouts() {
        let markdown = """
        # Guide

        <img width="auto" height="350" alt="Image" src="./9.gif" />

        > [!important]
        > Source notes
        """

        let blocks = HelpMarkdownParser.parse(markdown)

        XCTAssertEqual(blocks.count, 3)
        guard case let .image(name, alt) = blocks[1].content else {
            return XCTFail("Expected an HTML image block")
        }
        XCTAssertEqual(name, "9.gif")
        XCTAssertEqual(alt, "Image")

        guard case let .callout(kind, text) = blocks[2].content else {
            return XCTFail("Expected a lowercase important callout")
        }
        XCTAssertEqual(kind, .important)
        XCTAssertEqual(text, "Source notes")
    }

    func testSymbolTokensAreRenderedOutOfSearchQueries() {
        let blocks = HelpMarkdownParser.parse("""
        - **Navigation**: {sf:puzzlepiece.extension} Dependencies · {sf:circle.fill:green} Green
        """)
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "Dependencies", in: blocks), [0])
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "sf:", in: blocks).isEmpty)
        XCTAssertTrue(HelpMarkdownIndex.matchingBlockIDs(query: "puzzlepiece", in: blocks).isEmpty)
        let visible = HelpInlineText.searchableString("{sf:eye} Restore")
        XCTAssertEqual(visible as String, "\u{FFFC} Restore")
    }

    func testInlineSymbolsSitOnTheTextCapHeight() {
        let font = NSFont.systemFont(ofSize: 14)
        let text = NSMutableAttributedString(string: "{sf:externaldrive} 文字")
        HelpInlineText.embedSymbols(in: text, font: font, color: .labelColor)
        var found = false
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            found = true
            XCTAssertLessThanOrEqual(attachment.bounds.height, font.pointSize + 0.5)
            XCTAssertEqual(
                attachment.bounds.origin.y,
                (font.capHeight - attachment.bounds.height) / 2,
                accuracy: 0.01
            )
        }
        XCTAssertTrue(found)
    }

    func testBackgroundIconMatchesSearchTextAndRendersInline() throws {
        let source = "{sf:heart.fill} 支持 · {icon:cyber-eye} 赛博义眼 · {sf:info.circle} 关于"
        let expected = "\u{FFFC} 支持 · \u{FFFC} 赛博义眼 · \u{FFFC} 关于"
        XCTAssertEqual(HelpInlineText.searchableString(source) as String, expected)
        let text = NSMutableAttributedString(attributedString: HelpInlineText.parse(source))
        let font = NSFont.systemFont(ofSize: 14)
        HelpInlineText.embedSymbols(in: text, font: font, color: .labelColor)
        XCTAssertEqual(text.string, expected)
        let index = (expected as NSString).range(of: "\u{FFFC} 赛博义眼").location
        let attachment = try XCTUnwrap(text.attribute(.attachment, at: index, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.bounds.width, font.pointSize, accuracy: 0.5)
        XCTAssertEqual(attachment.bounds.height, font.pointSize, accuracy: 0.5)
        let data = try XCTUnwrap(attachment.image?.tiffRepresentation)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
        let hasVisiblePixels = (0..<bitmap.pixelsWide).contains { x in
            (bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.alphaComponent ?? 0) > 0.5
        }
        XCTAssertTrue(hasVisiblePixels)
    }

    func testOnlyExplicitConsecutiveImagesFormACarousel() throws {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- carousel -->
        ![RAM](images/19.jpg)
        ![NVMe SSD](images/20.jpg)

        ![WD](images/21.jpg)
        ![More](images/1.jpg)
        <!-- carousel -->
        ![Single](images/2.jpg)
        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), Array(0..<6))
        guard blocks.count == 6,
              case let .carousel(slides) = blocks[1].content,
              case .image(_, "WD") = blocks[2].content,
              case .image(_, "More") = blocks[3].content,
              case .image(_, "Single") = blocks[4].content,
              case .heading(2, "End") = blocks[5].content else {
            return XCTFail("Only the marked pair should be grouped")
        }
        XCTAssertEqual(slides.map { $0.alt }, ["RAM", "NVMe SSD"])
        let match = try XCTUnwrap(HelpSearchIndex(blocks: blocks).search("NVMe").matches.first)
        XCTAssertEqual(match.blockID, 1)
        XCTAssertEqual(match.part, .item(1))
        XCTAssertEqual(match.range, NSRange(location: 0, length: 4))
    }

    func testCrossfadeSharesOneCaptionAndKeepsPathsOutOfSearch() throws {
        let blocks = HelpMarkdownParser.parse("""
        <img src="images/glass.jpg" data-crossfade="./images/Night City/back.jpg" alt="Tribute" />
        <figcaption>Afterlife<br>Sandevistan</figcaption>
        <img src="images/other.jpg" alt="Other" />
        <img src="images/empty.jpg" data-crossfade=" " />
        <img src="images/same.jpg" data-crossfade="./images/same.jpg" />
        """)
        guard blocks.count == 4, case .image("images/glass.jpg", "Tribute") = blocks[0].content else {
            return XCTFail("The crossfade should stay in one image block")
        }
        XCTAssertEqual(blocks.map(\.crossfadeImages), [["images/Night City/back.jpg"], [], [], []])
        XCTAssertEqual(blocks[0].imageCaption, "Afterlife\nSandevistan")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("back.jpg").matches.isEmpty)
        let match = try XCTUnwrap(index.search("Sandevistan").matches.first)
        XCTAssertEqual(match.blockID, 0)
        XCTAssertEqual(match.part, .item(0))
    }

    func testCrossfadePreservesFrameOrderAndSkipsEmptyOrRepeatedPaths() throws {
        let blocks = HelpMarkdownParser.parse("""
        <img src="images/moon.jpg" data-crossfade="./images/Night City/kiss.jpg | | ./images/moon.jpg | images/sun.jpg | images/Night City/kiss.jpg" alt="Lucy and David" />
        <figcaption>First visit<br>Return</figcaption>
        """)
        XCTAssertEqual(blocks.count, 1)
        let image = try XCTUnwrap(blocks.first)
        XCTAssertEqual(image.crossfadeImages, ["images/Night City/kiss.jpg", "images/sun.jpg"])
        XCTAssertEqual(image.imageCaption, "First visit\nReturn")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("sun.jpg").matches.isEmpty)
        XCTAssertEqual(index.search("Return").matches.map(\.part), [.item(0)])
    }

    func testFlashbackCarouselKeepsSpacedPathsAndSearchTargets() throws {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- flashback-carousel -->
        ![Emblem](cyberpunk2027/figures/samurai/emblem.jpg)
        <img src="images/fixtures/Night City.jpg" alt="Night City" />

        <!-- flashback-carousel -->
        ![Single](images/1.jpg)
        """)
        guard blocks.count == 3,
              case let .flashbackCarousel(slides) = blocks[1].content,
              case .image("images/1.jpg", "Single") = blocks[2].content else {
            return XCTFail("Only the marked pair should use the flashback effect")
        }
        XCTAssertEqual(slides.map(\.name), ["cyberpunk2027/figures/samurai/emblem.jpg", "images/fixtures/Night City.jpg"])
        let match = try XCTUnwrap(HelpSearchIndex(blocks: blocks).search("City").matches.first)
        XCTAssertEqual(match.blockID, 1)
        XCTAssertEqual(match.part, .item(1))
        XCTAssertEqual(match.range, NSRange(location: 6, length: 4))
    }

    func testOnlyExplicitConsecutiveImagesFormAnImageRow() {
        let blocks = HelpMarkdownParser.parse("""
        Intro
        <!-- image-row -->
        ![📁 黄衣特写](cyberpunk2027/figures/street-reality/rider-closeup.gif)
        ![黄衣骑手](cyberpunk2027/figures/street-reality/sports-car.jpg)

        ![Tower](images/gzt-1.jpg)
        ![Alley](cyberpunk2027/figures/david/life-03.jpg)
        <!-- image-row -->
        ![Single](images/1.jpg)
        <!-- image-row -->

        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), Array(0..<6))
        guard blocks.count == 6,
              case .paragraph("Intro") = blocks[0].content,
              case let .imageRow(slides) = blocks[1].content,
              case .image("images/gzt-1.jpg", "Tower") = blocks[2].content,
              case .image("cyberpunk2027/figures/david/life-03.jpg", "Alley") = blocks[3].content,
              case .image("images/1.jpg", "Single") = blocks[4].content,
              case .heading(2, "End") = blocks[5].content else {
            return XCTFail("Only the marked pair should form a row")
        }
        XCTAssertEqual(slides.map { $0.name }, ["cyberpunk2027/figures/street-reality/rider-closeup.gif", "cyberpunk2027/figures/street-reality/sports-car.jpg"])
        XCTAssertEqual(slides.map { $0.alt }, ["📁 黄衣特写", "黄衣骑手"])

        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("黄衣").matches, [
            HelpSearchMatch(blockID: 1, part: .item(0), range: NSRange(location: 3, length: 2)),
            HelpSearchMatch(blockID: 1, part: .item(1), range: NSRange(location: 0, length: 2))
        ])
        XCTAssertEqual(index.search("Single").matches.first?.part, .body)
        XCTAssertTrue(index.search("image-row").matches.isEmpty)
        XCTAssertTrue(index.search("rider-closeup.gif").matches.isEmpty)
    }

    func testExplicitImageGridGroupsThreeImagesAndIndexesTheirAltText() {
        let blocks = HelpMarkdownParser.parse("""
        <!-- image-grid -->
        ![Tower](images/gzt-1.jpg)
        ![Alley](cyberpunk2027/figures/david/life-03.jpg)
        ![Street reality](cyberpunk2027/figures/street-reality/comparison.jpg)
        """)
        guard blocks.count == 1, case let .imageGrid(slides) = blocks[0].content else {
            return XCTFail("The explicit image-grid marker should group all three images")
        }
        XCTAssertEqual(slides.map { $0.name }, [
            "images/gzt-1.jpg", "cyberpunk2027/figures/david/life-03.jpg", "cyberpunk2027/figures/street-reality/comparison.jpg"
        ])
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("Street reality").matches, [
            HelpSearchMatch(blockID: 0, part: .item(2), range: NSRange(location: 0, length: 14))
        ])
        XCTAssertTrue(index.search("image-grid").matches.isEmpty)
    }

    func testGridCrossfadeKeepsOneCellAndDoesNotIndexExtraFrames() throws {
        let blocks = HelpMarkdownParser.parse("""
        <!-- image-grid -->
        ![First](images/first.jpg)
        <img src="images/base.jpg" alt="Center" data-crossfade="./images/base.jpg | images/Night City.jpg | | ./images/Night City.jpg" data-preview-note="Note" />
        ![Last](images/last.jpg)
        <figcaption>Credits</figcaption>
        """)
        let block = try XCTUnwrap(blocks.first)
        guard case let .imageGrid(slides) = block.content else { return XCTFail("Expected a grid") }
        XCTAssertEqual(slides.map(\.crossfadeImages), [[], ["images/Night City.jpg"], []])
        XCTAssertTrue(block.crossfadeImages.isEmpty)
        XCTAssertEqual(slides.first { $0.alt == "Center" }?.previewNote, "Note")
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertTrue(index.search("Night City").matches.isEmpty)
        XCTAssertEqual(index.search("Center").matches.map(\.part), [.item(1)])
        XCTAssertEqual(index.search("Credits").matches.map(\.part), [.item(3)])
    }

    func testExplicitImageRowKeepsThreeSlidesAsAnImageRow() {
        let blocks = HelpMarkdownParser.parse("""
        <!-- image-row -->
        ![Tower](images/gzt-1.jpg)
        ![Alley](cyberpunk2027/figures/david/life-03.jpg)
        ![Street](cyberpunk2027/figures/street-reality/comparison.jpg)
        """)
        guard blocks.count == 1, case let .imageRow(slides) = blocks[0].content else {
            return XCTFail("An ordinary image-row marker should remain an image row")
        }
        XCTAssertEqual(slides.count, 3)
    }

    func testSingleImageCaptionsStayOnMarkdownAndHTMLImageBlocks() {
        let blocks = HelpMarkdownParser.parse("""
        ![Radio](images/a.jpg)
        <figcaption>Still, 2020</figcaption>
        > [!CHAT-GLITCH] Signal
        <img src="./images/b c.jpg" alt="Film" />
        <figcaption>2026 · [Source](https://example.org/)</figcaption>
        ## End
        """)
        XCTAssertEqual(blocks.map(\.id), [0, 1, 2, 3])
        guard blocks.count == 4, case .image("images/a.jpg", "Radio") = blocks[0].content,
              case let .chat(messages) = blocks[1].content, messages.map(\.role) == [.glitch],
              case .image("images/b c.jpg", "Film") = blocks[2].content,
              case .heading(2, "End") = blocks[3].content else {
            return XCTFail("Captions must preserve image alt text and block order")
        }
        XCTAssertEqual(blocks.map(\.imageCaption), [
            "Still, 2020", nil, "2026 · [Source](https://example.org/)", nil
        ])
    }

    func testOnlyAdjacentCompleteSingleLineCaptionsAreConsumed() {
        let caption = "<figcaption>Text</figcaption>"
        for suffix in ["\n\(caption)", "\(caption) extra", "<figcaption>Text\ncontinued</figcaption>",
                       "<figcaption> </figcaption>", "\(caption)\(caption)"] {
            let blocks = HelpMarkdownParser.parse("![Alt](a.jpg)\n\(suffix)")
            guard blocks.count == 2, case .image = blocks[0].content,
                  case let .paragraph(text) = blocks[1].content else {
                return XCTFail("Expected ordinary paragraph after image: \(suffix)")
            }
            XCTAssertNil(blocks[0].imageCaption)
            XCTAssertEqual(text, suffix.split(separator: "\n").joined(separator: " "))
        }
        let group = HelpMarkdownParser.parse("<!-- image-row -->\n![A](a.jpg)\n![B](b.jpg)\n\(caption)")
        guard group.count == 1, case .imageRow = group[0].content else {
            return XCTFail("The adjacent caption should stay on the image row")
        }
        XCTAssertEqual(group[0].imageCaption, "Text")
        let index = HelpSearchIndex(blocks: group)
        XCTAssertEqual(index.search("Text").matches.map(\.part), [.item(2)])
        XCTAssertTrue(index.search("figcaption").matches.isEmpty)
    }

    func testImageCaptionSearchUsesVisibleUTF16RangesSeparateFromLiteralAlt() {
        let blocks = HelpMarkdownParser.parse("""
        ![**图源**](images/a.jpg)
        <figcaption>📷 [图源](https://example.org/hidden) 2026</figcaption>
        """)
        let index = HelpSearchIndex(blocks: blocks)
        let results = index.search("图源")
        XCTAssertEqual(results.matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 2, length: 2)),
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 3, length: 2))
        ])
        XCTAssertEqual(index.search("2026").matches, [
            HelpSearchMatch(blockID: 0, part: .item(0), range: NSRange(location: 6, length: 4))
        ])
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
        XCTAssertTrue(index.search("figcaption").matches.isEmpty)
        XCTAssertEqual(HelpMarkdownIndex.matchingBlockIDs(query: "图源", in: blocks), [0])
    }

    func testFigureFootnoteGroupsAreSharedAndSearchableAtEachCaption() {
        let blocks = HelpMarkdownParser.parse("""
        ![](a.jpg)
        <figcaption>来源 [^shared]</figcaption>
        Before
        [^shared]: 📷 作品<br>说明
            第一组

            {icon:bilibili} [作者](https://example.org/profile)

        After
        ![](b.jpg)
        <figcaption>署名[^shared]</figcaption>
        """)
        guard blocks.count == 4, case .paragraph("Before") = blocks[1].content,
              case .paragraph("After") = blocks[2].content else {
            return XCTFail("Footnotes should not consume surrounding paragraphs or create blocks")
        }
        XCTAssertEqual(blocks.map(\.imageCaption), ["来源", nil, nil, "署名"])
        XCTAssertEqual(blocks[0].footnoteGroups, ["📷 作品\n说明\n第一组", "{icon:bilibili} [作者](https://example.org/profile)"])
        XCTAssertEqual(blocks[0].footnoteGroups, blocks[3].footnoteGroups)
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("作者").matches, [0, 3].map {
            HelpSearchMatch(blockID: $0, part: .footnote(1), range: NSRange(location: 2, length: 2))
        })
        XCTAssertEqual(index.search("作品").matches.first?.range, NSRange(location: 3, length: 2))
        XCTAssertEqual(index.search("来源").matches.first?.part, .footnoteTitle)
        XCTAssertTrue(index.search("shared").matches.isEmpty)
        XCTAssertTrue(index.search("example.org").matches.isEmpty)
    }

    func testInlineCaptionFootnoteKeepsSuffixAndCreditSearchRanges() throws {
        let blocks = HelpMarkdownParser.parse("""
        ![](a.jpg)
        <figcaption>🎬 **普通人**[^town]，明天还有活干吗？<br>图：Gemini</figcaption>

        [^town]: 横店

            [影片](https://example.org)

        ![](b.jpg)
        <figcaption>未定义[^unknown]，保留原文</figcaption>
        """)
        XCTAssertEqual(blocks.count, 2)
        let block = try XCTUnwrap(blocks.first)
        let caption = try XCTUnwrap(block.imageCaption)
        let visible = "🎬 普通人\u{00A0}\u{FFFC}，明天还有活干吗？\n图：Gemini" as NSString
        XCTAssertEqual(HelpInlineText.searchableString(caption), visible)
        XCTAssertEqual(block.footnoteGroups, ["横店", "[影片](https://example.org)"])
        XCTAssertEqual(blocks.last?.imageCaption, "未定义[^unknown]，保留原文")
        let index = HelpSearchIndex(blocks: blocks)
        for query in ["普通人", "明天", "Gemini"] {
            XCTAssertEqual(index.search(query).matches, [
                HelpSearchMatch(blockID: block.id, part: .footnoteTitle, range: visible.range(of: query))
            ])
        }
        XCTAssertEqual(index.search("影片").matches.map(\.part), [.footnote(1)])
        XCTAssertTrue(index.search("footnote").matches.isEmpty)
    }

    func testUnresolvedFootnotesAndCodeExamplesDoNotTurnCaptionsIntoButtons() {
        let blocks = HelpMarkdownParser.parse("""
        ```markdown
        [^example]: Not a definition
        ```
        ![](a.jpg)
        <figcaption>Caption[^example]</figcaption>
        ![](b.jpg)
        <figcaption>[Source](https://example.org)</figcaption>
        """)
        XCTAssertEqual(blocks.map(\.imageCaption), [nil, "Caption[^example]", "[Source](https://example.org)"])
        XCTAssertTrue(blocks.allSatisfy { $0.footnoteGroups.isEmpty })
        XCTAssertEqual(HelpSearchIndex(blocks: blocks).search("Source").matches.map(\.part), [.item(0)])
    }

    func testStandaloneHTMLImagePreservesSpacesAndOnlyIndexesAltText() {
        let blocks = HelpMarkdownParser.parse("""
        <img src="images/fixtures/Silverhand portrait.jpg" alt="强尼·银手" />
        """)
        guard blocks.count == 1, case .image("images/fixtures/Silverhand portrait.jpg", "强尼·银手") = blocks[0].content else {
            return XCTFail("Expected a standalone image with its full path")
        }
        let index = HelpSearchIndex(blocks: blocks)
        XCTAssertEqual(index.search("银手").matches, [
            HelpSearchMatch(blockID: 0, part: .body, range: NSRange(location: 3, length: 2))
        ])
        XCTAssertTrue(index.search("Silverhand").matches.isEmpty)
    }
}
