import Foundation
import Testing
@testable import MyWriteCore

@Suite("WordCountEngine")
struct WordCountEngineTests {
    @Test func emptyString() {
        #expect(WordCountEngine.count(markdown: "") == .zero)
    }

    @Test func pureChineseAndPunctuation() {
        let stats = WordCountEngine.count(markdown: "你好，世界！")
        #expect(stats.cjkCharacters == 4)
        #expect(stats.totalWithPunctuation == 6)
        #expect(stats.paragraphs == 1)
    }

    @Test func markdownSyntaxExcludedFromCount() {
        let md = """
        # 第一章
        这是**加粗**和*斜体*，还有~~删除~~与`代码`。
        > 引用句子
        ---
        [示例](https://example.com)
        """
        let stats = WordCountEngine.count(markdown: md)
        #expect(stats.cjkCharacters == 23)
        #expect(stats.totalWithPunctuation == 25)
        #expect(stats.paragraphs == 4)
    }

    @Test func mixedChineseAndEnglish() {
        let stats = WordCountEngine.count(markdown: "MyWrite 是 macOS 原生编辑器。")
        #expect(stats.cjkCharacters == 6)
        #expect(stats.latinWords == 2)
        #expect(stats.totalWithPunctuation == 19)
    }
}
