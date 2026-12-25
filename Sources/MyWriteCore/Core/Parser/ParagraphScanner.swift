import Foundation

public struct ParagraphScanner {
    public init() {}

    public func scanParagraph(
        in text: NSString,
        range: NSRange,
        isCodeFenceDelimiter: Bool,
        isInsideCodeBlock: Bool
    ) -> ParsedParagraph {
        let contentEnd = CodeFenceCache.trimLineEnd(in: text, range: range)
        let contentRange = NSRange(location: range.location, length: max(0, contentEnd - range.location))

        if isCodeFenceDelimiter {
            var tokens: [MarkdownToken] = []
            if contentRange.length > 0 {
                tokens.append(
                    MarkdownToken(
                        range: contentRange,
                        kind: .fencedCodeDelimiter,
                        isSyntaxMarker: true,
                        revealScope: contentRange
                    )
                )
            }
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .fencedCodeDelimiter,
                tokens: tokens
            )
        }

        if isInsideCodeBlock {
            var tokens: [MarkdownToken] = []
            if contentRange.length > 0 {
                tokens.append(
                    MarkdownToken(
                        range: contentRange,
                        kind: .fencedCodeBody,
                        isSyntaxMarker: false,
                        revealScope: contentRange
                    )
                )
            }
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .fencedCodeBody,
                tokens: tokens
            )
        }

        if contentRange.length == 0 {
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .paragraph,
                tokens: []
            )
        }

        if isHorizontalRule(in: text, contentRange: contentRange) {
            let token = MarkdownToken(
                range: contentRange,
                kind: .horizontalRule,
                isSyntaxMarker: true,
                revealScope: contentRange
            )
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .horizontalRule,
                tokens: [token]
            )
        }

        if let heading = parseHeading(in: text, contentRange: contentRange) {
            var tokens: [MarkdownToken] = [
                MarkdownToken(
                    range: heading.markerRange,
                    kind: .syntaxMarker,
                    isSyntaxMarker: true,
                    revealScope: contentRange
                )
            ]
            if heading.bodyRange.length > 0 {
                tokens.append(
                    MarkdownToken(
                        range: heading.bodyRange,
                        kind: .headingContent(level: heading.level),
                        isSyntaxMarker: false,
                        revealScope: contentRange
                    )
                )
                tokens.append(contentsOf: scanInline(in: text, range: heading.bodyRange))
            }
            let rawTitle = text.substring(with: heading.bodyRange)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .heading(level: heading.level),
                tokens: tokens,
                headingLevel: heading.level,
                headingTitle: rawTitle
            )
        }

        if let quote = parseBlockquote(in: text, contentRange: contentRange) {
            var tokens: [MarkdownToken] = [
                MarkdownToken(
                    range: quote.markerRange,
                    kind: .syntaxMarker,
                    isSyntaxMarker: true,
                    revealScope: contentRange
                )
            ]
            if quote.bodyRange.length > 0 {
                tokens.append(
                    MarkdownToken(
                        range: quote.bodyRange,
                        kind: .blockquoteContent,
                        isSyntaxMarker: false,
                        revealScope: contentRange
                    )
                )
                tokens.append(contentsOf: scanInline(in: text, range: quote.bodyRange))
            }
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .blockquote,
                tokens: tokens
            )
        }

        if let ulist = parseUnorderedList(in: text, contentRange: contentRange) {
            var tokens: [MarkdownToken] = [
                MarkdownToken(
                    range: ulist.markerRange,
                    kind: .syntaxMarker,
                    isSyntaxMarker: true,
                    revealScope: contentRange
                )
            ]
            if ulist.bodyRange.length > 0 {
                tokens.append(contentsOf: scanInline(in: text, range: ulist.bodyRange))
            }
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .unorderedList,
                tokens: tokens,
                listIndentLevel: ulist.indentLevel
            )
        }

        if let olist = parseOrderedList(in: text, contentRange: contentRange) {
            var tokens: [MarkdownToken] = [
                MarkdownToken(
                    range: olist.markerRange,
                    kind: .orderedListNumber,
                    isSyntaxMarker: false,
                    revealScope: contentRange
                )
            ]
            if olist.bodyRange.length > 0 {
                tokens.append(contentsOf: scanInline(in: text, range: olist.bodyRange))
            }
            return ParsedParagraph(
                range: range,
                contentRange: contentRange,
                blockKind: .orderedList,
                tokens: tokens,
                listIndentLevel: olist.indentLevel
            )
        }

        let inlineTokens = scanInline(in: text, range: contentRange)
        return ParsedParagraph(
            range: range,
            contentRange: contentRange,
            blockKind: .paragraph,
            tokens: inlineTokens
        )
    }

    private func isHorizontalRule(in text: NSString, contentRange: NSRange) -> Bool {
        let start = contentRange.location
        let end = NSMaxRange(contentRange)
        var idx = start
        var leading = 0
        while idx < end && leading < 3 && text.character(at: idx) == 0x20 {
            idx += 1
            leading += 1
        }
        guard idx < end else { return false }
        let marker = text.character(at: idx)
        guard marker == 0x2D || marker == 0x2A || marker == 0x5F else { return false }

        var count = 0
        while idx < end {
            let c = text.character(at: idx)
            if c == marker {
                count += 1
            } else if c != 0x20 && c != 0x09 {
                return false
            }
            idx += 1
        }
        return count >= 3
    }

    private func parseHeading(
        in text: NSString,
        contentRange: NSRange
    ) -> (level: Int, markerRange: NSRange, bodyRange: NSRange)? {
        let start = contentRange.location
        let end = NSMaxRange(contentRange)
        var idx = start
        var leading = 0
        while idx < end && leading < 3 && text.character(at: idx) == 0x20 {
            idx += 1
            leading += 1
        }
        var level = 0
        while idx < end && level < 6 && text.character(at: idx) == 0x23 {
            idx += 1
            level += 1
        }
        guard level >= 1 else { return nil }
        if idx < end {
            let next = text.character(at: idx)
            guard next == 0x20 || next == 0x09 else { return nil }
            idx += 1
            while idx < end && (text.character(at: idx) == 0x20 || text.character(at: idx) == 0x09) {
                idx += 1
            }
        }
        let markerRange = NSRange(location: start, length: idx - start)
        let bodyRange = NSRange(location: idx, length: end - idx)
        return (level, markerRange, bodyRange)
    }

    private func parseBlockquote(
        in text: NSString,
        contentRange: NSRange
    ) -> (markerRange: NSRange, bodyRange: NSRange)? {
        let start = contentRange.location
        let end = NSMaxRange(contentRange)
        var idx = start
        var leading = 0
        while idx < end && leading < 3 && text.character(at: idx) == 0x20 {
            idx += 1
            leading += 1
        }
        guard idx < end && text.character(at: idx) == 0x3E else { return nil }
        idx += 1
        if idx < end && (text.character(at: idx) == 0x20 || text.character(at: idx) == 0x09) {
            idx += 1
        }
        let markerRange = NSRange(location: start, length: idx - start)
        let bodyRange = NSRange(location: idx, length: end - idx)
        return (markerRange, bodyRange)
    }

    private func parseUnorderedList(
        in text: NSString,
        contentRange: NSRange
    ) -> (markerRange: NSRange, bodyRange: NSRange, indentLevel: Int)? {
        let start = contentRange.location
        let end = NSMaxRange(contentRange)
        var idx = start
        var spaces = 0
        while idx < end {
            let c = text.character(at: idx)
            if c == 0x20 {
                spaces += 1
                idx += 1
            } else if c == 0x09 {
                spaces += 4
                idx += 1
            } else {
                break
            }
        }
        guard idx < end else { return nil }
        let bullet = text.character(at: idx)
        guard bullet == 0x2D || bullet == 0x2A || bullet == 0x2B else { return nil }
        idx += 1
        guard idx < end && (text.character(at: idx) == 0x20 || text.character(at: idx) == 0x09) else {
            return nil
        }
        idx += 1
        let markerRange = NSRange(location: start, length: idx - start)
        let bodyRange = NSRange(location: idx, length: end - idx)
        return (markerRange, bodyRange, spaces / 2)
    }

    private func parseOrderedList(
        in text: NSString,
        contentRange: NSRange
    ) -> (markerRange: NSRange, bodyRange: NSRange, indentLevel: Int)? {
        let start = contentRange.location
        let end = NSMaxRange(contentRange)
        var idx = start
        var spaces = 0
        while idx < end {
            let c = text.character(at: idx)
            if c == 0x20 {
                spaces += 1
                idx += 1
            } else if c == 0x09 {
                spaces += 4
                idx += 1
            } else {
                break
            }
        }
        let digitStart = idx
        var digits = 0
        while idx < end && digits < 9 {
            let c = text.character(at: idx)
            if c >= 0x30 && c <= 0x39 {
                digits += 1
                idx += 1
            } else {
                break
            }
        }
        guard digits > 0 && idx < end else { return nil }
        let punct = text.character(at: idx)
        guard punct == 0x2E || punct == 0x29 else { return nil }
        idx += 1
        guard idx < end && (text.character(at: idx) == 0x20 || text.character(at: idx) == 0x09) else {
            return nil
        }
        idx += 1
        let markerRange = NSRange(location: digitStart, length: idx - digitStart)
        let bodyRange = NSRange(location: idx, length: end - idx)
        return (markerRange, bodyRange, spaces / 2)
    }

    public func scanInline(in text: NSString, range: NSRange) -> [MarkdownToken] {
        guard range.length >= 2 else { return [] }
        let start = range.location
        let end = NSMaxRange(range)
        var tokens: [MarkdownToken] = []
        var idx = start

        while idx < end {
            let ch = text.character(at: idx)

            if ch == 0x5C && idx + 1 < end {
                idx += 2
                continue
            }

            if ch == 0x60 {
                if let match = matchInlineCode(in: text, from: idx, end: end) {
                    tokens.append(
                        MarkdownToken(
                            range: match.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: match.fullRange
                        )
                    )
                    if match.contentRange.length > 0 {
                        tokens.append(
                            MarkdownToken(
                                range: match.contentRange,
                                kind: .inlineCode,
                                isSyntaxMarker: false,
                                revealScope: match.fullRange
                            )
                        )
                    }
                    tokens.append(
                        MarkdownToken(
                            range: match.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: match.fullRange
                        )
                    )
                    idx = NSMaxRange(match.fullRange)
                    continue
                }
            }

            if ch == 0x5B || (ch == 0x21 && idx + 1 < end && text.character(at: idx + 1) == 0x5B) {
                if let link = matchLink(in: text, from: idx, end: end) {
                    tokens.append(
                        MarkdownToken(
                            range: link.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: link.fullRange
                        )
                    )
                    if link.labelRange.length > 0 {
                        tokens.append(
                            MarkdownToken(
                                range: link.labelRange,
                                kind: .linkText(url: link.url),
                                isSyntaxMarker: false,
                                revealScope: link.fullRange
                            )
                        )
                    }
                    tokens.append(
                        MarkdownToken(
                            range: link.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: link.fullRange
                        )
                    )
                    idx = NSMaxRange(link.fullRange)
                    continue
                }
            }

            if ch == 0x7E && idx + 1 < end && text.character(at: idx + 1) == 0x7E {
                if let span = matchDelimited(
                    in: text,
                    from: idx,
                    end: end,
                    delimiter: 0x7E,
                    delimCount: 2,
                    requireWordBoundary: false
                ) {
                    tokens.append(
                        MarkdownToken(
                            range: span.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(
                        MarkdownToken(
                            range: span.contentRange,
                            kind: .strikethrough,
                            isSyntaxMarker: false,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(contentsOf: scanInline(in: text, range: span.contentRange))
                    tokens.append(
                        MarkdownToken(
                            range: span.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    idx = NSMaxRange(span.fullRange)
                    continue
                }
            }

            if ch == 0x2A || ch == 0x5F {
                let requireBoundary = (ch == 0x5F)
                if idx + 2 < end &&
                    text.character(at: idx + 1) == ch &&
                    text.character(at: idx + 2) == ch,
                    let span = matchDelimited(
                        in: text,
                        from: idx,
                        end: end,
                        delimiter: ch,
                        delimCount: 3,
                        requireWordBoundary: requireBoundary
                    ) {
                    tokens.append(
                        MarkdownToken(
                            range: span.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(
                        MarkdownToken(
                            range: span.contentRange,
                            kind: .boldItalic,
                            isSyntaxMarker: false,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(contentsOf: scanInline(in: text, range: span.contentRange))
                    tokens.append(
                        MarkdownToken(
                            range: span.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    idx = NSMaxRange(span.fullRange)
                    continue
                }

                if idx + 1 < end && text.character(at: idx + 1) == ch,
                    let span = matchDelimited(
                        in: text,
                        from: idx,
                        end: end,
                        delimiter: ch,
                        delimCount: 2,
                        requireWordBoundary: requireBoundary
                    ) {
                    tokens.append(
                        MarkdownToken(
                            range: span.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(
                        MarkdownToken(
                            range: span.contentRange,
                            kind: .bold,
                            isSyntaxMarker: false,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(contentsOf: scanInline(in: text, range: span.contentRange))
                    tokens.append(
                        MarkdownToken(
                            range: span.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    idx = NSMaxRange(span.fullRange)
                    continue
                }

                if let span = matchDelimited(
                    in: text,
                    from: idx,
                    end: end,
                    delimiter: ch,
                    delimCount: 1,
                    requireWordBoundary: requireBoundary
                ) {
                    tokens.append(
                        MarkdownToken(
                            range: span.openRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(
                        MarkdownToken(
                            range: span.contentRange,
                            kind: .italic,
                            isSyntaxMarker: false,
                            revealScope: span.fullRange
                        )
                    )
                    tokens.append(contentsOf: scanInline(in: text, range: span.contentRange))
                    tokens.append(
                        MarkdownToken(
                            range: span.closeRange,
                            kind: .syntaxMarker,
                            isSyntaxMarker: true,
                            revealScope: span.fullRange
                        )
                    )
                    idx = NSMaxRange(span.fullRange)
                    continue
                }
            }

            idx += 1
        }

        return tokens
    }

    private func matchInlineCode(
        in text: NSString,
        from start: Int,
        end: Int
    ) -> (openRange: NSRange, contentRange: NSRange, closeRange: NSRange, fullRange: NSRange)? {
        var tickCount = 0
        var idx = start
        while idx < end && text.character(at: idx) == 0x60 {
            tickCount += 1
            idx += 1
        }
        let contentStart = idx
        while idx < end {
            if text.character(at: idx) == 0x60 {
                var closeCount = 0
                let closeStart = idx
                while idx < end && text.character(at: idx) == 0x60 {
                    closeCount += 1
                    idx += 1
                }
                if closeCount == tickCount {
                    let contentLength = closeStart - contentStart
                    guard contentLength > 0 else { return nil }
                    return (
                        openRange: NSRange(location: start, length: tickCount),
                        contentRange: NSRange(location: contentStart, length: contentLength),
                        closeRange: NSRange(location: closeStart, length: tickCount),
                        fullRange: NSRange(location: start, length: idx - start)
                    )
                }
            } else {
                idx += 1
            }
        }
        return nil
    }

    private func matchLink(
        in text: NSString,
        from start: Int,
        end: Int
    ) -> (openRange: NSRange, labelRange: NSRange, closeRange: NSRange, fullRange: NSRange, url: String)? {
        let isImage = text.character(at: start) == 0x21
        let bracketOpen = isImage ? start + 1 : start
        guard bracketOpen < end && text.character(at: bracketOpen) == 0x5B else { return nil }

        var idx = bracketOpen + 1
        var depth = 1
        while idx < end && depth > 0 {
            let c = text.character(at: idx)
            if c == 0x5C {
                idx += 2
                continue
            }
            if c == 0x5B { depth += 1 }
            else if c == 0x5D { depth -= 1 }
            if depth > 0 { idx += 1 }
        }
        guard depth == 0 && idx < end else { return nil }
        let bracketClose = idx
        let parenOpen = bracketClose + 1
        guard parenOpen < end && text.character(at: parenOpen) == 0x28 else { return nil }

        idx = parenOpen + 1
        var parenDepth = 1
        while idx < end && parenDepth > 0 {
            let c = text.character(at: idx)
            if c == 0x5C {
                idx += 2
                continue
            }
            if c == 0x28 { parenDepth += 1 }
            else if c == 0x29 { parenDepth -= 1 }
            if parenDepth > 0 { idx += 1 }
        }
        guard parenDepth == 0 && idx < end else { return nil }
        let parenClose = idx

        let labelRange = NSRange(location: bracketOpen + 1, length: bracketClose - (bracketOpen + 1))
        let urlRange = NSRange(location: parenOpen + 1, length: parenClose - (parenOpen + 1))
        let url = text.substring(with: urlRange).trimmingCharacters(in: .whitespaces)
        return (
            openRange: NSRange(location: start, length: (bracketOpen + 1) - start),
            labelRange: labelRange,
            closeRange: NSRange(location: bracketClose, length: (parenClose + 1) - bracketClose),
            fullRange: NSRange(location: start, length: (parenClose + 1) - start),
            url: url
        )
    }

    private func matchDelimited(
        in text: NSString,
        from start: Int,
        end: Int,
        delimiter: UInt16,
        delimCount: Int,
        requireWordBoundary: Bool
    ) -> (openRange: NSRange, contentRange: NSRange, closeRange: NSRange, fullRange: NSRange)? {
        if requireWordBoundary && start > 0 && isASCIIAlphaNum(text.character(at: start - 1)) {
            return nil
        }

        let contentStart = start + delimCount
        guard contentStart < end else { return nil }
        let firstInner = text.character(at: contentStart)
        if firstInner == 0x20 || firstInner == 0x09 || firstInner == delimiter {
            return nil
        }

        var idx = contentStart
        while idx + delimCount <= end {
            let c = text.character(at: idx)
            if c == 0x5C {
                idx += 2
                continue
            }
            if c == 0x60 {
                if let codeMatch = matchInlineCode(in: text, from: idx, end: end) {
                    idx = NSMaxRange(codeMatch.fullRange)
                    continue
                }
            }
            if c == delimiter {
                var run = 0
                while idx + run < end && text.character(at: idx + run) == delimiter {
                    run += 1
                }
                if run >= delimCount {
                    let prevChar = text.character(at: idx - 1)
                    let closeEnd = idx + delimCount
                    let validBoundary = !requireWordBoundary || closeEnd >= end || !isASCIIAlphaNum(text.character(at: closeEnd))
                    if prevChar != 0x20 && prevChar != 0x09 && validBoundary && idx > contentStart {
                        return (
                            openRange: NSRange(location: start, length: delimCount),
                            contentRange: NSRange(location: contentStart, length: idx - contentStart),
                            closeRange: NSRange(location: idx, length: delimCount),
                            fullRange: NSRange(location: start, length: closeEnd - start)
                        )
                    }
                }
                idx += run
                continue
            }
            idx += 1
        }
        return nil
    }

    private func isASCIIAlphaNum(_ c: UInt16) -> Bool {
        (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A)
    }
}
