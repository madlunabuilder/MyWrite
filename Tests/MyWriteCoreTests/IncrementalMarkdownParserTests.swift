import Foundation
import Testing
@testable import MyWriteCore

@Suite("IncrementalMarkdownParser")
struct IncrementalMarkdownParserTests {
    @Test func headingsAndOutline() {
        let parser = IncrementalMarkdownParser()
        let text = "# 第一章 初见\n正文段落。\n## 第一节 启程\n###### 六级标题" as NSString
        let paragraphs = parser.parseFullDocument(text)

        #expect(paragraphs.count == 4)
        #expect(paragraphs[0].blockKind == .heading1)
        #expect(paragraphs[0].headingTitle == "第一章 初见")
        #expect(paragraphs[1].blockKind == .paragraph)
        #expect(paragraphs[2].blockKind == .heading2)
        #expect(paragraphs[3].blockKind == .heading6)

        #expect(parser.outline.count == 3)
        #expect(parser.outline[0].level == 1)
        #expect(parser.outline[0].title == "第一章 初见")
        #expect(parser.outline[1].level == 2)
        #expect(parser.outline[1].title == "第一节 启程")
        #expect(parser.outline[2].level == 6)
        #expect(parser.outline[2].title == "六级标题")
    }

    @Test func inlineSyntaxTokens() {
        let parser = IncrementalMarkdownParser()
        let line = "普通 **加粗** *斜体* ~~删除~~ `代码` [链接](https://example.com) 结尾" as NSString
        let paragraphs = parser.parseFullDocument(line)

        #expect(paragraphs.count == 1)
        let tokens = paragraphs[0].tokens
        #expect(tokens.contains { $0.kind == .bold && line.substring(with: $0.range) == "加粗" })
        #expect(tokens.contains { $0.kind == .italic && line.substring(with: $0.range) == "斜体" })
        #expect(tokens.contains { $0.kind == .strikethrough && line.substring(with: $0.range) == "删除" })
        #expect(tokens.contains { $0.kind == .inlineCode && line.substring(with: $0.range) == "代码" })
        #expect(tokens.contains {
            if case .linkText(let url) = $0.kind {
                return url == "https://example.com" && line.substring(with: $0.range) == "链接"
            }
            return false
        })
    }

    @Test func blockStructures() {
        let parser = IncrementalMarkdownParser()
        let text = "> 引用内容\n- 无序项\n1. 有序项\n---\n" as NSString
        let paragraphs = parser.parseFullDocument(text)

        #expect(paragraphs.count == 4)
        #expect(paragraphs[0].blockKind == .blockquote)
        #expect(paragraphs[1].blockKind == .unorderedList)
        #expect(paragraphs[2].blockKind == .orderedList)
        #expect(paragraphs[3].blockKind == .horizontalRule)
    }

    @Test func incrementalEditOnlyReparsesAffectedParagraph() {
        let parser = IncrementalMarkdownParser()
        let initial = "# 标题\n第一段文字。\n第二段文字。\n第三段文字。"
        let mutable = NSMutableString(string: initial)
        _ = parser.parseFullDocument(mutable)

        let insertLoc = (mutable as NSString).range(of: "第二段").location + 3
        let inserted = "**重点**"
        mutable.insert(inserted, at: insertLoc)

        let result = parser.processEdit(
            in: mutable,
            editedRange: NSRange(location: insertLoc, length: (inserted as NSString).length),
            changeInLength: (inserted as NSString).length
        )

        #expect(result.paragraphs.count == 1)
        #expect(mutable.substring(with: result.dirtyRange) == "第二段**重点**文字。\n")
        #expect(!result.outlineChanged)
        #expect(result.paragraphs[0].tokens.contains { $0.kind == .bold })
    }

    @Test func splittingHeadingParagraphUpdatesBothParagraphsAndOutline() {
        let parser = IncrementalMarkdownParser()
        let mutable = NSMutableString(string: "# 第一章开头\n后续正文")
        _ = parser.parseFullDocument(mutable)

        let splitLoc = 5
        mutable.insert("\n", at: splitLoc)

        let result = parser.processEdit(
            in: mutable,
            editedRange: NSRange(location: splitLoc, length: 1),
            changeInLength: 1
        )

        #expect(result.paragraphs.count == 2)
        #expect(result.paragraphs[0].blockKind == .heading1)
        #expect(result.paragraphs[0].headingTitle == "第一章")
        #expect(result.paragraphs[1].blockKind == .paragraph)
        #expect(result.outlineChanged)
        #expect(parser.outline.count == 1)
        #expect(parser.outline[0].title == "第一章")
    }

    @Test func fencedCodeBlockIncrementalToggle() {
        let parser = IncrementalMarkdownParser()
        let mutable = NSMutableString(string: "普通段落\n# 非代码标题\n另一段\n```\n")
        let initial = parser.parseFullDocument(mutable)
        #expect(initial[1].blockKind == .heading1)
        #expect(parser.outline.count == 1)

        let insert = "```swift\n"
        mutable.insert(insert, at: 0)
        let result = parser.processEdit(
            in: mutable,
            editedRange: NSRange(location: 0, length: (insert as NSString).length),
            changeInLength: (insert as NSString).length
        )

        #expect(result.paragraphs.contains { $0.blockKind == .fencedCodeDelimiter })
        #expect(result.paragraphs.contains {
            $0.blockKind == .fencedCodeBody && mutable.substring(with: $0.contentRange) == "# 非代码标题"
        })
        #expect(result.outlineChanged)
        #expect(parser.outline.isEmpty)
    }

    @Test func benchmark50000CJKCharactersSingleParagraphEdit() {
        var chunks: [String] = []
        chunks.reserveCapacity(700)
        let paragraphUnit = "春风吹过江南岸，烟雨朦胧处隐约可见青瓦白墙与石拱小桥，行人撑伞缓步穿巷，笔墨间自有山河岁月与万千气象，故事便从这一刻悄然展开，云卷云舒皆成文章，清茶一盏待归人，长夜明灯照前程。\n"
        for i in 0..<680 {
            if i % 50 == 0 {
                chunks.append("# 第\(i / 50 + 1)章 卷首\n")
            }
            chunks.append(paragraphUnit)
        }
        let fullText = chunks.joined()
        let stats = WordCountEngine.count(markdown: fullText)
        #expect(stats.cjkCharacters >= 50_000)

        let parser = IncrementalMarkdownParser()
        let mutable = NSMutableString(string: fullText)
        _ = parser.parseFullDocument(mutable)

        let midOffset = mutable.length / 2
        let midParagraph = mutable.paragraphRange(for: NSRange(location: midOffset, length: 0))
        let editLoc = midParagraph.location + 10

        var elapsedMilliseconds: [Double] = []
        elapsedMilliseconds.reserveCapacity(100)

        for i in 0..<100 {
            let insertion = i % 2 == 0 ? "墨" : "**风**"
            let insertLen = (insertion as NSString).length
            let t0 = CFAbsoluteTimeGetCurrent()
            mutable.insert(insertion, at: editLoc)
            let res = parser.processEdit(
                in: mutable,
                editedRange: NSRange(location: editLoc, length: insertLen),
                changeInLength: insertLen
            )
            let dt = (CFAbsoluteTimeGetCurrent() - t0) * 1000.0
            elapsedMilliseconds.append(dt)
            #expect(res.paragraphs.count == 1)
        }

        let avgMs = elapsedMilliseconds.reduce(0, +) / Double(elapsedMilliseconds.count)
        let maxMs = elapsedMilliseconds.max() ?? 0
        print(String(format: "[Benchmark 50k CJK (%d CJK chars)] avg single-paragraph edit: %.4f ms, max: %.4f ms", stats.cjkCharacters, avgMs, maxMs))
        #expect(avgMs < 5.0)
    }
}
