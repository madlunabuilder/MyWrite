import Foundation

public struct InvisibleGlyphCalculator {
    public static func shouldReveal(scope: NSRange, selection: NSRange) -> Bool {
        let scopeEnd = NSMaxRange(scope)
        if selection.length == 0 {
            return selection.location >= scope.location && selection.location <= scopeEnd
        }
        let selEnd = NSMaxRange(selection)
        if selection.location >= scope.location && selection.location <= scopeEnd {
            return true
        }
        if selEnd >= scope.location && selEnd <= scopeEnd {
            return true
        }
        return selection.location <= scope.location && selEnd >= scopeEnd
    }

    public static func hiddenRanges(
        tokens: [MarkdownToken],
        selectedRange: NSRange,
        isSourceMode: Bool,
        hasMarkedText: Bool = false,
        markedParagraphRange: NSRange? = nil
    ) -> [NSRange] {
        guard !isSourceMode else { return [] }

        var result: [NSRange] = []
        result.reserveCapacity(tokens.count / 2)

        for token in tokens where token.isSyntaxMarker && token.range.length > 0 {
            if hasMarkedText, let marked = markedParagraphRange {
                if shouldReveal(scope: marked, selection: token.range) {
                    continue
                }
            }
            if !shouldReveal(scope: token.revealScope, selection: selectedRange) {
                result.append(token.range)
            }
        }
        return result
    }
}
