import Foundation

public final class IncrementalMarkdownParser {
    public let fenceCache = CodeFenceCache()
    private let scanner = ParagraphScanner()
    public private(set) var outline: [OutlineItem] = []

    public init() {}

    public func parseFullDocument(_ text: NSString) -> [ParsedParagraph] {
        fenceCache.reset(text: text)
        outline.removeAll(keepingCapacity: true)
        let fullRange = NSRange(location: 0, length: text.length)
        let paragraphs = parseRange(text, range: fullRange)
        for p in paragraphs {
            if let level = p.headingLevel, let title = p.headingTitle {
                outline.append(OutlineItem(level: level, title: title, range: p.contentRange))
            }
        }
        return paragraphs
    }

    public func parseRange(_ text: NSString, range: NSRange) -> [ParsedParagraph] {
        guard text.length > 0, range.location < text.length else { return [] }
        let clampedEnd = min(NSMaxRange(range), text.length)
        let clampedRange = NSRange(location: range.location, length: max(0, clampedEnd - range.location))
        let expanded = text.paragraphRange(for: clampedRange)

        var result: [ParsedParagraph] = []
        var pos = expanded.location
        let limit = NSMaxRange(expanded)
        while pos < limit {
            let lineRange = text.lineRange(for: NSRange(location: pos, length: 0))
            let isDelim = fenceCache.isFenceDelimiter(lineRange: lineRange)
            let isBody = !isDelim && fenceCache.isInsideCodeBody(lineRange: lineRange)
            let parsed = scanner.scanParagraph(
                in: text,
                range: lineRange,
                isCodeFenceDelimiter: isDelim,
                isInsideCodeBlock: isBody
            )
            result.append(parsed)
            let nextPos = NSMaxRange(lineRange)
            if nextPos <= pos { break }
            pos = nextPos
        }
        return result
    }

    public func processEdit(
        in text: NSString,
        editedRange: NSRange,
        changeInLength: Int
    ) -> IncrementalParseResult {
        guard text.length > 0 else {
            fenceCache.reset(text: text)
            let changed = !outline.isEmpty
            outline.removeAll()
            return IncrementalParseResult(
                dirtyRange: NSRange(location: 0, length: 0),
                paragraphs: [],
                outlineChanged: changed
            )
        }

        let safeLoc = min(editedRange.location, text.length)
        let safeLen = min(editedRange.length, max(0, text.length - safeLoc))
        let safePostEdited = NSRange(location: safeLoc, length: safeLen)

        var postParagraphRange: NSRange
        if safeLoc == text.length && text.length > 0 {
            postParagraphRange = text.paragraphRange(for: NSRange(location: text.length - 1, length: 0))
        } else {
            postParagraphRange = text.paragraphRange(for: safePostEdited)
        }

        let postEnd = NSMaxRange(postParagraphRange)
        if safePostEdited.length > 0 && postEnd == NSMaxRange(safePostEdited) && postEnd < text.length {
            let nextParagraph = text.paragraphRange(for: NSRange(location: postEnd, length: 0))
            postParagraphRange = NSUnionRange(postParagraphRange, nextParagraph)
        }

        let preAffectedLength = max(0, postParagraphRange.length - changeInLength)
        let preAffectedRange = NSRange(location: postParagraphRange.location, length: preAffectedLength)

        let fenceDirtySpan = fenceCache.update(
            text: text,
            preEditAffectedRange: preAffectedRange,
            postEditAffectedRange: postParagraphRange,
            changeInLength: changeInLength
        )

        let finalDirtyRange: NSRange
        if let span = fenceDirtySpan {
            let unionStart = min(postParagraphRange.location, span.location)
            let unionEnd = min(text.length, max(NSMaxRange(postParagraphRange), NSMaxRange(span)))
            finalDirtyRange = text.paragraphRange(for: NSRange(location: unionStart, length: max(0, unionEnd - unionStart)))
        } else {
            finalDirtyRange = postParagraphRange
        }

        let paragraphs = parseRange(text, range: finalDirtyRange)
        let outlineChanged = updateOutlineIncrementally(
            preAffectedRange: NSRange(
                location: finalDirtyRange.location,
                length: max(0, finalDirtyRange.length - changeInLength)
            ),
            postAffectedRange: finalDirtyRange,
            changeInLength: changeInLength,
            reparsedParagraphs: paragraphs
        )

        return IncrementalParseResult(
            dirtyRange: finalDirtyRange,
            paragraphs: paragraphs,
            outlineChanged: outlineChanged
        )
    }

    private func updateOutlineIncrementally(
        preAffectedRange: NSRange,
        postAffectedRange: NSRange,
        changeInLength: Int,
        reparsedParagraphs: [ParsedParagraph]
    ) -> Bool {
        let oldOutline = outline
        let preStart = preAffectedRange.location
        let preEnd = NSMaxRange(preAffectedRange)

        var updated: [OutlineItem] = []
        updated.reserveCapacity(outline.count + 2)

        for item in outline {
            if NSMaxRange(item.range) <= preStart {
                updated.append(item)
            } else if item.range.location >= preEnd {
                updated.append(
                    OutlineItem(
                        level: item.level,
                        title: item.title,
                        range: NSRange(location: item.range.location + changeInLength, length: item.range.length)
                    )
                )
            }
        }

        for paragraph in reparsedParagraphs {
            if let level = paragraph.headingLevel, let title = paragraph.headingTitle {
                updated.append(OutlineItem(level: level, title: title, range: paragraph.contentRange))
            }
        }

        updated.sort { $0.range.location < $1.range.location }
        outline = updated
        return oldOutline != updated
    }
}
