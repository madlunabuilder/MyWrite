import AppKit

public final class MarkdownLayoutManager: NSLayoutManager, NSLayoutManagerDelegate {
    public var theme: EditorTheme = .default
    public var isSourceMode: Bool = false
    public var isFocusMode: Bool = false
    public var isIMEComposing: Bool = false
    public var markedParagraphRange: NSRange?
    public private(set) var activeSelection: NSRange = NSRange(location: 0, length: 0)
    private var previousActiveParagraphRange: NSRange?

    public override init() {
        super.init()
        self.allowsNonContiguousLayout = true
        self.delegate = self
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        self.allowsNonContiguousLayout = true
        self.delegate = self
    }

    public func updateSelection(_ newSelection: NSRange) {
        guard let storage = textStorage else {
            activeSelection = newSelection
            return
        }
        let docLen = storage.length
        let clampedNew = clampedRange(newSelection, maxLength: docLen)
        let oldSelection = clampedRange(activeSelection, maxLength: docLen)
        activeSelection = clampedNew

        guard docLen > 0 else {
            previousActiveParagraphRange = nil
            return
        }

        let nsText = storage.string as NSString
        let newParaRange = paragraphRangeForSelection(clampedNew, in: nsText)
        let oldParaRange = previousActiveParagraphRange.map { clampedRange($0, maxLength: docLen) }
            ?? paragraphRangeForSelection(oldSelection, in: nsText)

        if !isSourceMode {
            if oldParaRange.length > 0 {
                invalidateGlyphs(forCharacterRange: oldParaRange, changeInLength: 0, actualCharacterRange: nil)
                invalidateLayout(forCharacterRange: oldParaRange, actualCharacterRange: nil)
            }
            if newParaRange.length > 0 && newParaRange != oldParaRange {
                invalidateGlyphs(forCharacterRange: newParaRange, changeInLength: 0, actualCharacterRange: nil)
                invalidateLayout(forCharacterRange: newParaRange, actualCharacterRange: nil)
            }
        }

        if isFocusMode {
            updateFocusDimming(previousParagraph: oldParaRange, currentParagraph: newParaRange)
        }
        previousActiveParagraphRange = newParaRange
    }

    public func setSourceMode(_ enabled: Bool) {
        guard isSourceMode != enabled else { return }
        isSourceMode = enabled
        invalidateAllGlyphsAndLayout()
    }

    public func setFocusMode(_ enabled: Bool) {
        guard isFocusMode != enabled else { return }
        isFocusMode = enabled
        refreshAllFocusDimming()
    }

    public func refreshFocusDimmingAfterEdit(dirtyRange: NSRange) {
        guard isFocusMode, let storage = textStorage, storage.length > 0 else { return }
        let nsText = storage.string as NSString
        let clampedSel = clampedRange(activeSelection, maxLength: storage.length)
        let currentPara = paragraphRangeForSelection(clampedSel, in: nsText)
        let clampedDirty = clampedRange(dirtyRange, maxLength: storage.length)

        if clampedDirty.length > 0 {
            addTemporaryAttribute(.foregroundColor, value: theme.focusDimmedTextColor, forCharacterRange: clampedDirty)
            invalidateDisplay(forCharacterRange: clampedDirty)
        }
        if currentPara.length > 0 {
            removeTemporaryAttribute(.foregroundColor, forCharacterRange: currentPara)
            invalidateDisplay(forCharacterRange: currentPara)
        }
        previousActiveParagraphRange = currentPara
    }

    public func refreshAllFocusDimming() {
        guard let storage = textStorage else { return }
        let fullRange = NSRange(location: 0, length: storage.length)
        guard fullRange.length > 0 else { return }

        removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
        if isFocusMode {
            addTemporaryAttribute(.foregroundColor, value: theme.focusDimmedTextColor, forCharacterRange: fullRange)
            let nsText = storage.string as NSString
            let clampedSel = clampedRange(activeSelection, maxLength: storage.length)
            let currentPara = paragraphRangeForSelection(clampedSel, in: nsText)
            if currentPara.length > 0 {
                removeTemporaryAttribute(.foregroundColor, forCharacterRange: currentPara)
            }
            previousActiveParagraphRange = currentPara
        }
        invalidateDisplay(forCharacterRange: fullRange)
    }

    public func invalidateAllGlyphsAndLayout() {
        guard let storage = textStorage, storage.length > 0 else { return }
        let fullRange = NSRange(location: 0, length: storage.length)
        invalidateGlyphs(forCharacterRange: fullRange, changeInLength: 0, actualCharacterRange: nil)
        invalidateLayout(forCharacterRange: fullRange, actualCharacterRange: nil)
    }

    public func layoutManager(
        _ layoutManager: NSLayoutManager,
        shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
        properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
        characterIndexes charIndexes: UnsafePointer<Int>,
        font aFont: NSFont,
        forGlyphRange glyphRange: NSRange
    ) -> Int {
        guard !isSourceMode,
              glyphRange.length > 0,
              let storage = textStorage,
              storage.length > 0 else {
            return 0
        }

        let count = glyphRange.length
        let firstChar = charIndexes[0]
        let lastChar = charIndexes[count - 1]
        guard firstChar >= 0, lastChar < storage.length else { return 0 }

        var scanLoc = firstChar
        var hasAnySyntaxMarker = false
        while scanLoc <= lastChar {
            var effRange = NSRange(location: 0, length: 0)
            let val = storage.attribute(.markdownSyntaxMarker, at: scanLoc, effectiveRange: &effRange)
            if (val as? Bool) == true {
                hasAnySyntaxMarker = true
                break
            }
            let nextLoc = NSMaxRange(effRange)
            if nextLoc <= scanLoc { break }
            scanLoc = nextLoc
        }

        guard hasAnySyntaxMarker else { return 0 }

        var modifiedGlyphs = Array(UnsafeBufferPointer(start: glyphs, count: count))
        var modifiedProps = Array(UnsafeBufferPointer(start: props, count: count))
        var didModify = false

        for i in 0..<count {
            let charIdx = charIndexes[i]
            guard charIdx >= 0 && charIdx < storage.length else { continue }
            guard (storage.attribute(.markdownSyntaxMarker, at: charIdx, effectiveRange: nil) as? Bool) == true else {
                continue
            }

            if isIMEComposing, let marked = markedParagraphRange {
                if InvisibleGlyphCalculator.shouldReveal(scope: marked, selection: NSRange(location: charIdx, length: 1)) {
                    continue
                }
            }

            let scope = (storage.attribute(.markdownRevealScope, at: charIdx, effectiveRange: nil) as? NSValue)?.rangeValue
                ?? NSRange(location: charIdx, length: 1)

            if !InvisibleGlyphCalculator.shouldReveal(scope: scope, selection: activeSelection) {
                modifiedGlyphs[i] = 0
                modifiedProps[i] = .null
                didModify = true
            }
        }

        guard didModify else { return 0 }

        modifiedGlyphs.withUnsafeBufferPointer { glyphBuf in
            modifiedProps.withUnsafeBufferPointer { propBuf in
                guard let gPtr = glyphBuf.baseAddress, let pPtr = propBuf.baseAddress else { return }
                layoutManager.setGlyphs(
                    gPtr,
                    properties: pPtr,
                    characterIndexes: charIndexes,
                    font: aFont,
                    forGlyphRange: glyphRange
                )
            }
        }
        return count
    }

    public override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)

        guard !isSourceMode,
              glyphsToShow.length > 0,
              let storage = textStorage,
              storage.length > 0 else {
            return
        }

        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        guard charRange.length > 0, NSMaxRange(charRange) <= storage.length else { return }

        drawBlockDecorations(forGlyphRange: glyphsToShow, storage: storage, origin: origin)
        drawInlineCodeBackgrounds(forGlyphRange: glyphsToShow, storage: storage, origin: origin)
    }

    private func drawBlockDecorations(
        forGlyphRange glyphsToShow: NSRange,
        storage: NSTextStorage,
        origin: NSPoint
    ) {
        let nsText = storage.string as NSString

        enumerateLineFragments(forGlyphRange: glyphsToShow) { rect, usedRect, textContainer, lineGlyphRange, _ in
            let lineCharRange = self.characterRange(forGlyphRange: lineGlyphRange, actualGlyphRange: nil)
            guard lineCharRange.location < storage.length else { return }

            let rawKind = storage.attribute(.markdownBlockKind, at: lineCharRange.location, effectiveRange: nil) as? Int
            guard let kindVal = rawKind, let blockKind = MarkdownBlockKind(rawValue: kindVal) else { return }

            let fullLineRect = NSRect(
                x: origin.x + rect.minX,
                y: origin.y + rect.minY,
                width: textContainer.containerSize.width - textContainer.lineFragmentPadding * 2,
                height: rect.height
            )

            switch blockKind {
            case .blockquote:
                self.theme.blockquoteBarColor.setFill()
                let paraRange = nsText.paragraphRange(for: NSRange(location: lineCharRange.location, length: 0))
                let isLastLineOfPara = NSMaxRange(lineCharRange) >= NSMaxRange(paraRange)
                let pStyle = storage.attribute(.paragraphStyle, at: lineCharRange.location, effectiveRange: nil) as? NSParagraphStyle
                let trailingSpace = isLastLineOfPara ? (pStyle?.paragraphSpacing ?? 0) : 0
                let barHeight = max(4, rect.height - trailingSpace - 2)
                let barRect = NSRect(
                    x: origin.x + textContainer.lineFragmentPadding + 4,
                    y: origin.y + rect.minY + 1,
                    width: 3,
                    height: barHeight
                )
                NSBezierPath(roundedRect: barRect, xRadius: 1.5, yRadius: 1.5).fill()

            case .fencedCodeDelimiter, .fencedCodeBody:
                self.theme.codeBlockBackgroundColor.setFill()
                let bgRect = NSRect(
                    x: origin.x + textContainer.lineFragmentPadding,
                    y: origin.y + rect.minY,
                    width: max(0, fullLineRect.width),
                    height: rect.height
                )
                bgRect.fill()

            case .horizontalRule:
                let paraRange = nsText.paragraphRange(for: NSRange(location: lineCharRange.location, length: 0))
                let contentEnd = CodeFenceCache.trimLineEnd(in: nsText, range: paraRange)
                let scope = NSRange(location: paraRange.location, length: max(0, contentEnd - paraRange.location))
                if !InvisibleGlyphCalculator.shouldReveal(scope: scope, selection: self.activeSelection) {
                    self.theme.horizontalRuleColor.setFill()
                    let midY = origin.y + rect.midY
                    let ruleRect = NSRect(
                        x: origin.x + textContainer.lineFragmentPadding,
                        y: midY - 0.75,
                        width: max(0, fullLineRect.width),
                        height: 1.5
                    )
                    ruleRect.fill()
                }

            case .unorderedList:
                let paraRange = nsText.paragraphRange(for: NSRange(location: lineCharRange.location, length: 0))
                var markerEffRange = NSRange(location: paraRange.location, length: 0)
                var markerEnd = paraRange.location
                if (storage.attribute(.markdownSyntaxMarker, at: paraRange.location, effectiveRange: &markerEffRange) as? Bool) == true {
                    markerEnd = NSMaxRange(markerEffRange)
                }
                if lineCharRange.location <= markerEnd {
                    let contentEnd = CodeFenceCache.trimLineEnd(in: nsText, range: paraRange)
                    let scope = NSRange(location: paraRange.location, length: max(0, contentEnd - paraRange.location))
                    if !InvisibleGlyphCalculator.shouldReveal(scope: scope, selection: self.activeSelection) {
                        let indentLevel = (storage.attribute(.markdownListIndent, at: lineCharRange.location, effectiveRange: nil) as? Int) ?? 0
                        let bulletX = origin.x + textContainer.lineFragmentPadding + CGFloat(indentLevel) * 18 + 7
                        let visibleRange = self.trimNullGlyphs(in: lineGlyphRange)
                        let centerY: CGFloat
                        if visibleRange.length > 0 {
                            let glyphLoc = self.location(forGlyphAt: visibleRange.location)
                            let font = self.theme.bodyFont
                            let baselineY = origin.y + rect.minY + glyphLoc.y
                            centerY = baselineY - (font.ascender + font.descender) * 0.45
                        } else {
                            centerY = origin.y + usedRect.midY
                        }
                        let dotRect = NSRect(x: bulletX, y: centerY - 2.5, width: 5, height: 5)
                        self.theme.listMarkerColor.setFill()
                        NSBezierPath(ovalIn: dotRect).fill()
                    }
                }

            default:
                break
            }
        }
    }

    public func inlineCodePillRects(
        forCharRange charRange: NSRange,
        origin: NSPoint
    ) -> [NSRect] {
        guard let storage = textStorage,
              charRange.length > 0,
              NSMaxRange(charRange) <= storage.length else {
            return []
        }

        var rects: [NSRect] = []
        storage.enumerateAttribute(.markdownInlineCode, in: charRange, options: []) { value, range, _ in
            guard (value as? Bool) == true, range.length > 0 else { return }
            let rawGlyphRange = self.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            let codeGlyphRange = self.trimNullGlyphs(in: rawGlyphRange)
            guard codeGlyphRange.length > 0 else { return }

            let codeFont = (storage.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont)
                ?? self.theme.monospaceFont
            let ascent = ceil(codeFont.ascender)
            let descent = ceil(abs(codeFont.descender))

            self.enumerateLineFragments(forGlyphRange: codeGlyphRange) { lineRect, _, container, lineGlyphRange, _ in
                let subRange = self.trimNullGlyphs(in: NSIntersectionRange(codeGlyphRange, lineGlyphRange))
                guard subRange.length > 0 else { return }

                let bounds = self.boundingRect(forGlyphRange: subRange, in: container)
                guard bounds.width > 0 else { return }

                let glyphLoc = self.location(forGlyphAt: subRange.location)
                let baselineY = origin.y + lineRect.minY + glyphLoc.y
                let padX: CGFloat = 2.5
                let padTop: CGFloat = 2.0
                let padBottom: CGFloat = 2.0
                let topY = baselineY - ascent - padTop
                let height = ascent + descent + padTop + padBottom

                let pillRect = NSRect(
                    x: origin.x + bounds.minX - padX,
                    y: topY,
                    width: bounds.width + padX * 2,
                    height: height
                )
                rects.append(pillRect)
            }
        }
        return rects
    }

    private func drawInlineCodeBackgrounds(
        forGlyphRange glyphsToShow: NSRange,
        storage: NSTextStorage,
        origin: NSPoint
    ) {
        let charRange = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        guard charRange.length > 0, NSMaxRange(charRange) <= storage.length else { return }

        let pills = inlineCodePillRects(forCharRange: charRange, origin: origin)
        guard !pills.isEmpty else { return }

        theme.inlineCodeBackgroundColor.setFill()
        for pillRect in pills {
            NSBezierPath(roundedRect: pillRect, xRadius: 4, yRadius: 4).fill()
        }
    }

    private func trimNullGlyphs(in glyphRange: NSRange) -> NSRange {
        guard glyphRange.length > 0 else { return NSRange(location: glyphRange.location, length: 0) }
        var start = glyphRange.location
        var end = min(NSMaxRange(glyphRange), numberOfGlyphs)
        while start < end && propertyForGlyph(at: start) == .null {
            start += 1
        }
        while end > start && propertyForGlyph(at: end - 1) == .null {
            end -= 1
        }
        return NSRange(location: start, length: max(0, end - start))
    }

    private func updateFocusDimming(previousParagraph: NSRange, currentParagraph: NSRange) {
        guard previousParagraph != currentParagraph else { return }
        if previousParagraph.length > 0 {
            addTemporaryAttribute(.foregroundColor, value: theme.focusDimmedTextColor, forCharacterRange: previousParagraph)
            invalidateDisplay(forCharacterRange: previousParagraph)
        }
        if currentParagraph.length > 0 {
            removeTemporaryAttribute(.foregroundColor, forCharacterRange: currentParagraph)
            invalidateDisplay(forCharacterRange: currentParagraph)
        }
    }

    private func paragraphRangeForSelection(_ selection: NSRange, in text: NSString) -> NSRange {
        guard text.length > 0 else { return NSRange(location: 0, length: 0) }
        if selection.location >= text.length {
            return text.paragraphRange(for: NSRange(location: text.length - 1, length: 0))
        }
        return text.paragraphRange(for: selection)
    }

    private func clampedRange(_ range: NSRange, maxLength: Int) -> NSRange {
        let loc = max(0, min(range.location, maxLength))
        let len = max(0, min(range.length, maxLength - loc))
        return NSRange(location: loc, length: len)
    }
}
