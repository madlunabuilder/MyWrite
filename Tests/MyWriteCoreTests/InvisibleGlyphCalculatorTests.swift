import Foundation
import Testing
@testable import MyWriteCore

@Suite("InvisibleGlyphCalculator")
struct InvisibleGlyphCalculatorTests {
    @Test func headingMarkerHidesWhenCaretOnOtherLine() {
        let parser = IncrementalMarkdownParser()
        let text = "# 标题\n正文内容" as NSString
        let paragraphs = parser.parseFullDocument(text)
        let tokens = paragraphs.flatMap(\.tokens)

        let caretOnLine2 = NSRange(location: 6, length: 0)
        let hidden = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: caretOnLine2,
            isSourceMode: false
        )
        #expect(hidden == [NSRange(location: 0, length: 2)])

        let caretOnLine1 = NSRange(location: 3, length: 0)
        let revealed = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: caretOnLine1,
            isSourceMode: false
        )
        #expect(revealed.isEmpty)
    }

    @Test func inlineMarkerRevealsOnlyWhenCaretEntersSpan() {
        let parser = IncrementalMarkdownParser()
        let text = "前缀 **加粗** 后缀" as NSString
        let paragraphs = parser.parseFullDocument(text)
        let tokens = paragraphs[0].tokens

        let caretOutside = NSRange(location: 0, length: 0)
        let hiddenOutside = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: caretOutside,
            isSourceMode: false
        )
        #expect(hiddenOutside.count == 2)
        #expect(text.substring(with: hiddenOutside[0]) == "**")
        #expect(text.substring(with: hiddenOutside[1]) == "**")

        let caretInside = NSRange(location: 6, length: 0)
        let hiddenInside = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: caretInside,
            isSourceMode: false
        )
        #expect(hiddenInside.isEmpty)

        let selectionOverlap = NSRange(location: 1, length: 4)
        let hiddenOverlap = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: selectionOverlap,
            isSourceMode: false
        )
        #expect(hiddenOverlap.isEmpty)
    }

    @Test func sourceModeNeverHidesSyntax() {
        let parser = IncrementalMarkdownParser()
        let text = "# 标题\n**加粗** [链接](https://a.com)" as NSString
        let tokens = parser.parseFullDocument(text).flatMap(\.tokens)

        let hidden = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: NSRange(location: 0, length: 0),
            isSourceMode: true
        )
        #expect(hidden.isEmpty)
    }

    @Test func imeProtectionSkipsHidingInComposingParagraph() {
        let parser = IncrementalMarkdownParser()
        let text = "# 标题\n**加粗** 文本" as NSString
        let paragraphs = parser.parseFullDocument(text)
        let tokens = paragraphs.flatMap(\.tokens)

        let markedParagraph = paragraphs[1].range
        let hidden = InvisibleGlyphCalculator.hiddenRanges(
            tokens: tokens,
            selectedRange: NSRange(location: 0, length: 0),
            isSourceMode: false,
            hasMarkedText: true,
            markedParagraphRange: markedParagraph
        )
        #expect(hidden.isEmpty)
    }
}
