import Foundation

public struct MarkdownEditOperation: Equatable, Sendable {
    public let replaceRange: NSRange
    public let replacement: String
    public let newSelection: NSRange

    public init(replaceRange: NSRange, replacement: String, newSelection: NSRange) {
        self.replaceRange = replaceRange
        self.replacement = replacement
        self.newSelection = newSelection
    }
}

public enum MarkdownFormatActions {
    public static func toggleHeading(level: Int, in text: NSString, selection: NSRange) -> MarkdownEditOperation {
        let clampedLoc = min(selection.location, text.length)
        let lineRange: NSRange
        if text.length == 0 {
            lineRange = NSRange(location: 0, length: 0)
        } else if clampedLoc == text.length {
            lineRange = text.lineRange(for: NSRange(location: text.length - 1, length: 0))
        } else {
            lineRange = text.lineRange(for: NSRange(location: clampedLoc, length: 0))
        }

        let lineContentEnd = CodeFenceCache.trimLineEnd(in: text, range: lineRange)
        let lineContentRange = NSRange(location: lineRange.location, length: max(0, lineContentEnd - lineRange.location))
        let lineStr = text.substring(with: lineContentRange)

        var existingHashes = 0
        var prefixChars = 0
        let scalars = Array(lineStr.unicodeScalars)
        var i = 0
        while i < scalars.count && scalars[i] == "#" && existingHashes < 6 {
            existingHashes += 1
            i += 1
        }
        if existingHashes > 0 && i < scalars.count && (scalars[i] == " " || scalars[i] == "\t") {
            i += 1
            prefixChars = i
        } else {
            existingHashes = 0
            prefixChars = 0
        }

        let existingPrefixLen = (String(String.UnicodeScalarView(scalars.prefix(prefixChars))) as NSString).length
        let bodyText = (lineStr as NSString).substring(from: existingPrefixLen)

        let newPrefix: String
        if level <= 0 || level == existingHashes {
            newPrefix = ""
        } else {
            newPrefix = String(repeating: "#", count: min(6, level)) + " "
        }

        let replacement = newPrefix + bodyText
        let delta = (newPrefix as NSString).length - existingPrefixLen
        let newCaret = max(lineContentRange.location, selection.location + delta)
        return MarkdownEditOperation(
            replaceRange: lineContentRange,
            replacement: replacement,
            newSelection: NSRange(location: newCaret, length: selection.length)
        )
    }

    public static func toggleBlockquote(in text: NSString, selection: NSRange) -> MarkdownEditOperation {
        let clampedLoc = min(selection.location, text.length)
        let lineRange: NSRange
        if text.length == 0 {
            lineRange = NSRange(location: 0, length: 0)
        } else if clampedLoc == text.length {
            lineRange = text.lineRange(for: NSRange(location: text.length - 1, length: 0))
        } else {
            lineRange = text.lineRange(for: NSRange(location: clampedLoc, length: 0))
        }

        let lineContentEnd = CodeFenceCache.trimLineEnd(in: text, range: lineRange)
        let lineContentRange = NSRange(location: lineRange.location, length: max(0, lineContentEnd - lineRange.location))
        let lineStr = text.substring(with: lineContentRange)

        if lineStr.hasPrefix("> ") {
            let body = (lineStr as NSString).substring(from: 2)
            let newCaret = max(lineContentRange.location, selection.location - 2)
            return MarkdownEditOperation(
                replaceRange: lineContentRange,
                replacement: body,
                newSelection: NSRange(location: newCaret, length: selection.length)
            )
        } else if lineStr.hasPrefix(">") {
            let body = (lineStr as NSString).substring(from: 1)
            let newCaret = max(lineContentRange.location, selection.location - 1)
            return MarkdownEditOperation(
                replaceRange: lineContentRange,
                replacement: body,
                newSelection: NSRange(location: newCaret, length: selection.length)
            )
        } else {
            let replacement = "> " + lineStr
            return MarkdownEditOperation(
                replaceRange: lineContentRange,
                replacement: replacement,
                newSelection: NSRange(location: selection.location + 2, length: selection.length)
            )
        }
    }

    public static func toggleInlineWrap(
        delimiter: String,
        in text: NSString,
        selection: NSRange
    ) -> MarkdownEditOperation {
        let delimLen = (delimiter as NSString).length
        let clampedLoc = min(selection.location, text.length)
        let clampedLen = min(selection.length, max(0, text.length - clampedLoc))
        let sel = NSRange(location: clampedLoc, length: clampedLen)
        let selectedStr = text.substring(with: sel)

        if sel.length >= delimLen * 2 &&
            selectedStr.hasPrefix(delimiter) &&
            selectedStr.hasSuffix(delimiter) {
            let inner = (selectedStr as NSString).substring(
                with: NSRange(location: delimLen, length: sel.length - delimLen * 2)
            )
            return MarkdownEditOperation(
                replaceRange: sel,
                replacement: inner,
                newSelection: NSRange(location: sel.location, length: (inner as NSString).length)
            )
        }

        if sel.location >= delimLen && NSMaxRange(sel) + delimLen <= text.length {
            let before = text.substring(with: NSRange(location: sel.location - delimLen, length: delimLen))
            let after = text.substring(with: NSRange(location: NSMaxRange(sel), length: delimLen))
            if before == delimiter && after == delimiter {
                let outer = NSRange(location: sel.location - delimLen, length: sel.length + delimLen * 2)
                return MarkdownEditOperation(
                    replaceRange: outer,
                    replacement: selectedStr,
                    newSelection: NSRange(location: sel.location - delimLen, length: sel.length)
                )
            }
        }

        let wrapped = delimiter + selectedStr + delimiter
        let newSel: NSRange
        if sel.length == 0 {
            newSel = NSRange(location: sel.location + delimLen, length: 0)
        } else {
            newSel = NSRange(location: sel.location + delimLen, length: sel.length)
        }
        return MarkdownEditOperation(
            replaceRange: sel,
            replacement: wrapped,
            newSelection: newSel
        )
    }

    public static func insertLink(in text: NSString, selection: NSRange) -> MarkdownEditOperation {
        let clampedLoc = min(selection.location, text.length)
        let clampedLen = min(selection.length, max(0, text.length - clampedLoc))
        let sel = NSRange(location: clampedLoc, length: clampedLen)
        let selectedStr = text.substring(with: sel)

        if sel.length > 0 {
            let replacement = "[\(selectedStr)](https://)"
            let urlLoc = sel.location + 1 + sel.length + 2
            return MarkdownEditOperation(
                replaceRange: sel,
                replacement: replacement,
                newSelection: NSRange(location: urlLoc, length: 8)
            )
        } else {
            let replacement = "[](https://)"
            return MarkdownEditOperation(
                replaceRange: sel,
                replacement: replacement,
                newSelection: NSRange(location: sel.location + 1, length: 0)
            )
        }
    }
}
