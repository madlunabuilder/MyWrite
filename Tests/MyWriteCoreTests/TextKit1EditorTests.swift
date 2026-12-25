import AppKit
import Foundation
import Testing
@testable import MyWriteCore

@Suite("TextKit1Editor")
struct TextKit1EditorTests {
    @Test @MainActor func explicitTextKit1StackActive() {
        let (storage, layoutManager, container, textView) = MarkdownTextView.makeEditor()
        #expect(textView.layoutManager === layoutManager)
        #expect(textView.textStorage === storage)
        #expect(textView.textContainer === container)
        #expect(storage.layoutManagers.contains { $0 === layoutManager })
    }

    @Test @MainActor func markdownStoragePreservesRawMarkdown100Percent() {
        let (storage, _, _, textView) = MarkdownTextView.makeEditor()
        let raw = "# 第一章\n\n这是**加粗**和*斜体*，还有[链接](https://example.com)。\n> 引用\n---\n```swift\nlet x = 1\n```\n"
        textView.loadMarkdown(raw)
        #expect(storage.string == raw)
        #expect(textView.string == raw)
        #expect(storage.parser.outline.count == 1)
        #expect(storage.parser.outline[0].title == "第一章")
    }

    @Test @MainActor func imeComposingSkipsParsingUntilCommitted() {
        let (storage, layoutManager, _, textView) = MarkdownTextView.makeEditor()
        textView.loadMarkdown("正文段落")
        textView.setSelectedRange(NSRange(location: 4, length: 0))

        textView.setMarkedText("zhongwen", selectedRange: NSRange(location: 8, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(textView.hasMarkedText())
        #expect(layoutManager.isIMEComposing)

        textView.insertText("**中文**", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(!textView.hasMarkedText())
        #expect(!layoutManager.isIMEComposing)
        #expect(storage.string == "正文段落**中文**")

        let markerAttr = storage.attribute(.markdownSyntaxMarker, at: 4, effectiveRange: nil) as? Bool
        #expect(markerAttr == true)
    }

    @Test @MainActor func formatActionsToggleCorrectly() {
        let text = "普通文本" as NSString
        let h2 = MarkdownFormatActions.toggleHeading(level: 2, in: text, selection: NSRange(location: 2, length: 0))
        #expect(h2.replacement == "## 普通文本")

        let unH2 = MarkdownFormatActions.toggleHeading(level: 2, in: h2.replacement as NSString, selection: h2.newSelection)
        #expect(unH2.replacement == "普通文本")

        let bold = MarkdownFormatActions.toggleInlineWrap(delimiter: "**", in: text, selection: NSRange(location: 0, length: 2))
        #expect(bold.replacement == "**普通**")

        let quote = MarkdownFormatActions.toggleBlockquote(in: text, selection: NSRange(location: 0, length: 0))
        #expect(quote.replacement == "> 普通文本")

        let link = MarkdownFormatActions.insertLink(in: text, selection: NSRange(location: 0, length: 2))
        #expect(link.replacement == "[普通](https://)")
    }

    @Test @MainActor func sourceModeTogglesCleanly() {
        let (storage, layoutManager, _, textView) = MarkdownTextView.makeEditor()
        textView.loadMarkdown("# 标题\n**粗体**")
        #expect(!textView.isSourceMode)
        #expect((storage.attribute(.markdownSyntaxMarker, at: 0, effectiveRange: nil) as? Bool) == true)

        textView.toggleSourceMode()
        #expect(textView.isSourceMode)
        #expect(layoutManager.isSourceMode)
        #expect(storage.attribute(.markdownSyntaxMarker, at: 0, effectiveRange: nil) == nil)

        textView.toggleSourceMode()
        #expect(!textView.isSourceMode)
        #expect((storage.attribute(.markdownSyntaxMarker, at: 0, effectiveRange: nil) as? Bool) == true)
    }

    @Test @MainActor func layoutManagerHidesAndRevealsSyntaxGlyphs() {
        let (_, layoutManager, _, textView) = MarkdownTextView.makeEditor()
        textView.loadMarkdown("# 标题\n正文段落")

        textView.setSelectedRange(NSRange(location: 6, length: 0))
        layoutManager.ensureGlyphs(forCharacterRange: NSRange(location: 0, length: 9))
        let hiddenGlyphIndex = layoutManager.glyphIndexForCharacter(at: 0)
        #expect(layoutManager.propertyForGlyph(at: hiddenGlyphIndex) == .null)

        textView.setSelectedRange(NSRange(location: 3, length: 0))
        layoutManager.ensureGlyphs(forCharacterRange: NSRange(location: 0, length: 9))
        let revealedGlyphIndex = layoutManager.glyphIndexForCharacter(at: 0)
        #expect(layoutManager.propertyForGlyph(at: revealedGlyphIndex) != .null)
    }

    @Test @MainActor func inlineCodePillsHaveTightHeightAndRespectListIndentOnWrap() {
        let (storage, layoutManager, container, textView) = MarkdownTextView.makeEditor()
        container.containerSize = NSSize(width: 440, height: CGFloat.greatestFiniteMagnitude)
        let sample = """
        # 《道门加特林》工作区协作与同步

        本工作区用于长篇小说《道门加特林》的本地协作。

        ## 一、每次新会话启动必做

        1. **先读交接入口**：查看 `道门加特林 / 正史定稿库 / 00_跨端同步对接文档`。
        2. **按需查阅正史库**：查阅 `01~06` 文档。
        - 云盘根路径：`gdrive:小说/道门加特林` ↔ 本地路径：`/Users/rook/AntigravityWorkspace/道门加特林`
        - 工作区根目录的 `GEMINI.md` 仅本地使用，不同步到云盘。
        """
        textView.loadMarkdown(sample)
        let geminiLoc = (storage.string as NSString).range(of: "工作区根目录").location + 2
        textView.setSelectedRange(NSRange(location: geminiLoc, length: 0))
        layoutManager.ensureLayout(for: container)

        let pills = layoutManager.inlineCodePillRects(
            forCharRange: NSRange(location: 0, length: storage.length),
            origin: .zero
        )
        #expect(pills.count >= 6)
        for pill in pills {
            #expect(pill.height > 16 && pill.height < 26)
            #expect(pill.minX >= 18)
        }
    }

    @Test @MainActor func focusModeDimsOtherParagraphsAndNonContiguousLayoutEnabled() {
        let (storage, layoutManager, container, textView) = MarkdownTextView.makeEditor()
        #expect(layoutManager.allowsNonContiguousLayout)
        #expect(!container.widthTracksTextView)

        textView.loadMarkdown("第一段文字。\n\n第二段文字。\n\n第三段文字。")
        textView.setSelectedRange(NSRange(location: 2, length: 0))
        textView.toggleFocusMode()
        #expect(textView.isFocusMode)
        #expect(layoutManager.isFocusMode)

        let para1Color = layoutManager.temporaryAttribute(.foregroundColor, atCharacterIndex: 2, effectiveRange: nil)
        let para2Loc = (storage.string as NSString).range(of: "第二段").location
        let para2Color = layoutManager.temporaryAttribute(.foregroundColor, atCharacterIndex: para2Loc, effectiveRange: nil)
        #expect(para1Color == nil)
        #expect(para2Color != nil)

        textView.setSelectedRange(NSRange(location: para2Loc + 1, length: 0))
        let para1AfterMove = layoutManager.temporaryAttribute(.foregroundColor, atCharacterIndex: 2, effectiveRange: nil)
        let para2AfterMove = layoutManager.temporaryAttribute(.foregroundColor, atCharacterIndex: para2Loc, effectiveRange: nil)
        #expect(para1AfterMove != nil)
        #expect(para2AfterMove == nil)

        let stats = WordCountStats(cjkCharacters: 1234, totalWithPunctuation: 1456, latinWords: 0, paragraphs: 3)
        #expect(StatusBarView.formattedWordCount(stats) == "1234(1456)")
    }
}
