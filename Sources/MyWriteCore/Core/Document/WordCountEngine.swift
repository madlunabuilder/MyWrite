import Foundation

public struct WordCountStats: Equatable, Sendable {
    public let cjkCharacters: Int
    public let totalWithPunctuation: Int
    public let latinWords: Int
    public let paragraphs: Int

    public init(
        cjkCharacters: Int,
        totalWithPunctuation: Int,
        latinWords: Int,
        paragraphs: Int
    ) {
        self.cjkCharacters = cjkCharacters
        self.totalWithPunctuation = totalWithPunctuation
        self.latinWords = latinWords
        self.paragraphs = paragraphs
    }

    public static let zero = WordCountStats(
        cjkCharacters: 0,
        totalWithPunctuation: 0,
        latinWords: 0,
        paragraphs: 0
    )
}

public enum WordCountEngine {
    public static func count(markdown: String) -> WordCountStats {
        guard !markdown.isEmpty else { return .zero }

        let nsText = markdown as NSString
        let parser = IncrementalMarkdownParser()
        let parsedParagraphs = parser.parseFullDocument(nsText)

        var cjk = 0
        var totalWithPunct = 0
        var latinWords = 0
        var nonEmptyParagraphs = 0

        for paragraph in parsedParagraphs {
            if paragraph.blockKind == .horizontalRule || paragraph.blockKind == .fencedCodeDelimiter {
                continue
            }
            let contentRange = paragraph.contentRange
            if contentRange.length == 0 { continue }

            var hiddenRanges: [NSRange] = []
            for token in paragraph.tokens where token.isSyntaxMarker {
                hiddenRanges.append(token.range)
            }
            if hiddenRanges.count > 1 {
                hiddenRanges.sort { $0.location < $1.location }
            }

            let visibleText = extractVisibleSubstring(from: nsText, contentRange: contentRange, excluding: hiddenRanges)
            var paragraphHasVisibleContent = false
            var inLatinWord = false

            for scalar in visibleText.unicodeScalars {
                let v = scalar.value
                if isWhitespaceOrControl(v) {
                    inLatinWord = false
                    continue
                }
                paragraphHasVisibleContent = true
                totalWithPunct += 1

                if isCJKUnifiedIdeograph(v) {
                    cjk += 1
                    inLatinWord = false
                } else if isLatinOrDigit(v) {
                    if !inLatinWord {
                        latinWords += 1
                        inLatinWord = true
                    }
                } else {
                    inLatinWord = false
                }
            }

            if paragraphHasVisibleContent {
                nonEmptyParagraphs += 1
            }
        }

        return WordCountStats(
            cjkCharacters: cjk,
            totalWithPunctuation: totalWithPunct,
            latinWords: latinWords,
            paragraphs: nonEmptyParagraphs
        )
    }

    private static func extractVisibleSubstring(
        from text: NSString,
        contentRange: NSRange,
        excluding sortedExclusions: [NSRange]
    ) -> String {
        guard !sortedExclusions.isEmpty else {
            return text.substring(with: contentRange)
        }

        var pieces = ""
        var cursor = contentRange.location
        let contentEnd = NSMaxRange(contentRange)

        for excl in sortedExclusions {
            let exclStart = max(contentRange.location, excl.location)
            let exclEnd = min(contentEnd, NSMaxRange(excl))
            if exclStart > cursor {
                pieces.append(text.substring(with: NSRange(location: cursor, length: exclStart - cursor)))
            }
            if exclEnd > cursor {
                cursor = exclEnd
            }
        }

        if cursor < contentEnd {
            pieces.append(text.substring(with: NSRange(location: cursor, length: contentEnd - cursor)))
        }
        return pieces
    }

    @inline(__always)
    public static func isCJKUnifiedIdeograph(_ value: UInt32) -> Bool {
        (value >= 0x4E00 && value <= 0x9FFF) ||
        (value >= 0x3400 && value <= 0x4DBF) ||
        (value >= 0xF900 && value <= 0xFAFF) ||
        (value >= 0x20000 && value <= 0x2A6DF) ||
        (value >= 0x2A700 && value <= 0x2B73F) ||
        (value >= 0x2B740 && value <= 0x2B81F) ||
        (value >= 0x2B820 && value <= 0x2CEAF) ||
        (value >= 0x2CEB0 && value <= 0x2EBEF)
    }

    @inline(__always)
    private static func isWhitespaceOrControl(_ value: UInt32) -> Bool {
        value <= 0x20 || value == 0x7F || value == 0x00A0 || value == 0x3000
    }

    @inline(__always)
    private static func isLatinOrDigit(_ value: UInt32) -> Bool {
        (value >= 0x30 && value <= 0x39) ||
        (value >= 0x41 && value <= 0x5A) ||
        (value >= 0x61 && value <= 0x7A)
    }
}
