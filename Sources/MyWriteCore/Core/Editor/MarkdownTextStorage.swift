import AppKit

public extension NSAttributedString.Key {
    static let markdownSyntaxMarker = NSAttributedString.Key("com.mywrite.markdownSyntaxMarker")
    static let markdownRevealScope = NSAttributedString.Key("com.mywrite.markdownRevealScope")
    static let markdownBlockKind = NSAttributedString.Key("com.mywrite.markdownBlockKind")
    static let markdownListIndent = NSAttributedString.Key("com.mywrite.markdownListIndent")
    static let markdownInlineCode = NSAttributedString.Key("com.mywrite.markdownInlineCode")
    static let markdownLinkURL = NSAttributedString.Key("com.mywrite.markdownLinkURL")
}

public final class MarkdownTextStorage: NSTextStorage {
    private let backingStore = NSMutableAttributedString()
    public let parser = IncrementalMarkdownParser()
    public var theme: EditorTheme = .default

    public var isSourceMode: Bool = false
    public var hasMarkedTextProvider: (() -> Bool)?
    public var onOutlineDidChange: (([OutlineItem]) -> Void)?
    public var onIncrementalStyleApplied: ((NSRange) -> Void)?

    private var suppressIncrementalParsing = false
    private var hasPendingIMEEdit = false
    private var pendingIMEMinLocation = Int.max
    private var pendingIMEMaxLocation = 0
    private var pendingIMEChangeInLength = 0
    private var loadGeneration: UInt64 = 0

    public override init() {
        super.init()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    public required init?(pasteboardPropertyList propertyList: Any, ofType type: NSPasteboard.PasteboardType) {
        super.init(pasteboardPropertyList: propertyList, ofType: type)
    }

    public override var string: String {
        backingStore.string
    }

    public override func attributes(at location: Int, effectiveRange range: NSRangePointer?) -> [NSAttributedString.Key: Any] {
        backingStore.attributes(at: location, effectiveRange: range)
    }

    public override func replaceCharacters(in range: NSRange, with str: String) {
        beginEditing()
        backingStore.replaceCharacters(in: range, with: str)
        let delta = (str as NSString).length - range.length
        edited(.editedCharacters, range: range, changeInLength: delta)
        endEditing()
    }

    public override func setAttributes(_ attrs: [NSAttributedString.Key: Any]?, range: NSRange) {
        beginEditing()
        backingStore.setAttributes(attrs, range: range)
        edited(.editedAttributes, range: range, changeInLength: 0)
        endEditing()
    }

    public override func processEditing() {
        if !suppressIncrementalParsing && editedMask.contains(.editedCharacters) {
            let isComposing = hasMarkedTextProvider?() ?? false
            if isComposing {
                recordPendingIMEEdit(editedRange: editedRange, changeInLength: changeInLength)
            } else {
                let effectiveRange = editedRange
                let effectiveDelta = changeInLength
                performIncrementalUpdate(editedRange: effectiveRange, changeInLength: effectiveDelta)
            }
        }
        super.processEditing()
    }

    public func flushPendingIMEEdit() {
        guard hasPendingIMEEdit else { return }
        let length = backingStore.length
        guard length > 0 else {
            clearPendingIMEState()
            return
        }
        let start = max(0, min(pendingIMEMinLocation, length - 1))
        let end = max(start, min(pendingIMEMaxLocation, length))
        let range = NSRange(location: start, length: end - start)
        let delta = pendingIMEChangeInLength
        clearPendingIMEState()

        beginEditing()
        suppressIncrementalParsing = true
        performIncrementalUpdate(editedRange: range, changeInLength: delta)
        endEditing()
        suppressIncrementalParsing = false
    }

    public func loadDocumentText(_ text: String, initialViewportCharLimit: Int = 12_000) {
        loadGeneration &+= 1
        let currentGen = loadGeneration
        clearPendingIMEState()

        let fullNSString = text as NSString
        let newLength = fullNSString.length

        beginEditing()
        suppressIncrementalParsing = true

        let oldLength = backingStore.length
        backingStore.replaceCharacters(in: NSRange(location: 0, length: oldLength), with: text)
        edited(.editedCharacters, range: NSRange(location: 0, length: oldLength), changeInLength: newLength - oldLength)

        let fullRange = NSRange(location: 0, length: newLength)
        if newLength > 0 {
            let baseAttrs = isSourceMode ? theme.defaultSourceAttributes() : theme.defaultBodyAttributes()
            backingStore.setAttributes(baseAttrs, range: fullRange)
            edited(.editedAttributes, range: fullRange, changeInLength: 0)
        }

        if isSourceMode {
            parser.fenceCache.reset(text: fullNSString)
            let paragraphs = parser.parseFullDocument(fullNSString)
            _ = paragraphs
            endEditing()
            suppressIncrementalParsing = false
            onOutlineDidChange?(parser.outline)
            return
        }

        if newLength <= initialViewportCharLimit {
            let paragraphs = parser.parseFullDocument(fullNSString)
            applyStyles(for: paragraphs, covering: fullRange)
            endEditing()
            suppressIncrementalParsing = false
            onOutlineDidChange?(parser.outline)
        } else {
            parser.fenceCache.reset(text: fullNSString)
            let initialEnd = min(newLength, initialViewportCharLimit)
            let initialSlice = fullNSString.paragraphRange(for: NSRange(location: 0, length: initialEnd))
            let initialParagraphs = parser.parseRange(fullNSString, range: initialSlice)
            applyStyles(for: initialParagraphs, covering: initialSlice)
            endEditing()
            suppressIncrementalParsing = false

            scheduleBackgroundStyling(from: NSMaxRange(initialSlice), generation: currentGen)
        }
    }

    public func reparseFullDocument() {
        loadGeneration &+= 1
        clearPendingIMEState()
        let fullRange = NSRange(location: 0, length: backingStore.length)
        let nsText = backingStore.string as NSString

        beginEditing()
        suppressIncrementalParsing = true
        if fullRange.length > 0 {
            let baseAttrs = isSourceMode ? theme.defaultSourceAttributes() : theme.defaultBodyAttributes()
            backingStore.setAttributes(baseAttrs, range: fullRange)
            edited(.editedAttributes, range: fullRange, changeInLength: 0)
        }
        let paragraphs = parser.parseFullDocument(nsText)
        if !isSourceMode && fullRange.length > 0 {
            applyStyles(for: paragraphs, covering: fullRange)
        }
        endEditing()
        suppressIncrementalParsing = false

        onOutlineDidChange?(parser.outline)
        onIncrementalStyleApplied?(fullRange)
    }

    private func scheduleBackgroundStyling(from startOffset: Int, generation: UInt64) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.loadGeneration == generation, !self.isSourceMode else { return }
            let totalLen = self.backingStore.length
            if startOffset >= totalLen {
                _ = self.parser.parseFullDocument(self.backingStore.string as NSString)
                self.onOutlineDidChange?(self.parser.outline)
                return
            }

            let chunkSize = 16_000
            let chunkEnd = min(totalLen, startOffset + chunkSize)
            let nsText = self.backingStore.string as NSString
            let chunkRange = nsText.paragraphRange(
                for: NSRange(location: startOffset, length: chunkEnd - startOffset)
            )

            self.beginEditing()
            self.suppressIncrementalParsing = true
            let paragraphs = self.parser.parseRange(nsText, range: chunkRange)
            self.applyStyles(for: paragraphs, covering: chunkRange)
            self.endEditing()
            self.suppressIncrementalParsing = false

            let nextOffset = NSMaxRange(chunkRange)
            if nextOffset > startOffset {
                self.scheduleBackgroundStyling(from: nextOffset, generation: generation)
            }
        }
    }

    private func recordPendingIMEEdit(editedRange: NSRange, changeInLength: Int) {
        hasPendingIMEEdit = true
        pendingIMEMinLocation = min(pendingIMEMinLocation, editedRange.location)
        pendingIMEMaxLocation = max(pendingIMEMaxLocation, NSMaxRange(editedRange))
        pendingIMEChangeInLength += changeInLength
    }

    private func clearPendingIMEState() {
        hasPendingIMEEdit = false
        pendingIMEMinLocation = Int.max
        pendingIMEMaxLocation = 0
        pendingIMEChangeInLength = 0
    }

    private func performIncrementalUpdate(editedRange: NSRange, changeInLength: Int) {
        let nsText = backingStore.string as NSString
        let result = parser.processEdit(
            in: nsText,
            editedRange: editedRange,
            changeInLength: changeInLength
        )

        if result.dirtyRange.length > 0 {
            if isSourceMode {
                backingStore.setAttributes(theme.defaultSourceAttributes(), range: result.dirtyRange)
                edited(.editedAttributes, range: result.dirtyRange, changeInLength: 0)
            } else {
                applyStyles(for: result.paragraphs, covering: result.dirtyRange)
            }
        }

        if result.outlineChanged {
            let latestOutline = parser.outline
            DispatchQueue.main.async { [weak self] in
                self?.onOutlineDidChange?(latestOutline)
            }
        }
        onIncrementalStyleApplied?(result.dirtyRange)
    }

    private func applyStyles(for paragraphs: [ParsedParagraph], covering dirtyRange: NSRange) {
        guard dirtyRange.length > 0, NSMaxRange(dirtyRange) <= backingStore.length else { return }

        backingStore.setAttributes(theme.defaultBodyAttributes(), range: dirtyRange)

        for paragraph in paragraphs {
            let pRange = paragraph.range
            guard pRange.length > 0, NSMaxRange(pRange) <= backingStore.length else { continue }

            if paragraph.blockKind == .paragraph && paragraph.contentRange.length == 0 {
                backingStore.addAttributes(
                    [
                        .font: theme.emptyLineFont,
                        .paragraphStyle: theme.emptyLineParagraphStyle(),
                        .markdownBlockKind: MarkdownBlockKind.paragraph.rawValue,
                        .markdownListIndent: 0
                    ],
                    range: pRange
                )
                continue
            }

            let pStyle = theme.paragraphStyle(
                for: paragraph.blockKind,
                listIndentLevel: paragraph.listIndentLevel
            )
            backingStore.addAttributes(
                [
                    .paragraphStyle: pStyle,
                    .markdownBlockKind: paragraph.blockKind.rawValue,
                    .markdownListIndent: paragraph.listIndentLevel
                ],
                range: pRange
            )

            switch paragraph.blockKind {
            case .heading1, .heading2, .heading3, .heading4, .heading5, .heading6:
                if let level = paragraph.headingLevel {
                    backingStore.addAttributes(
                        [
                            .font: theme.headingFont(level: level),
                            .foregroundColor: theme.headingColor
                        ],
                        range: pRange
                    )
                }
            case .blockquote:
                backingStore.addAttribute(.foregroundColor, value: theme.blockquoteTextColor, range: pRange)
            case .fencedCodeDelimiter:
                backingStore.addAttributes(
                    [
                        .font: theme.monospaceFont,
                        .foregroundColor: theme.syntaxMarkerColor
                    ],
                    range: pRange
                )
            case .fencedCodeBody:
                backingStore.addAttributes(
                    [
                        .font: theme.monospaceFont,
                        .foregroundColor: theme.codeBlockTextColor
                    ],
                    range: pRange
                )
            case .horizontalRule:
                backingStore.addAttribute(.foregroundColor, value: theme.syntaxMarkerColor, range: pRange)
            default:
                break
            }

            let baseFont: NSFont
            if let level = paragraph.headingLevel {
                baseFont = theme.headingFont(level: level)
            } else {
                baseFont = theme.bodyFont
            }

            for token in paragraph.tokens {
                guard token.range.length > 0, NSMaxRange(token.range) <= backingStore.length else { continue }
                applyTokenAttributes(token, baseFont: baseFont)
            }
        }

        edited(.editedAttributes, range: dirtyRange, changeInLength: 0)
    }

    private func applyTokenAttributes(_ token: MarkdownToken, baseFont: NSFont) {
        if token.isSyntaxMarker {
            backingStore.addAttributes(
                [
                    .markdownSyntaxMarker: true,
                    .markdownRevealScope: NSValue(range: token.revealScope),
                    .foregroundColor: theme.syntaxMarkerColor
                ],
                range: token.range
            )
        }

        switch token.kind {
        case .headingContent:
            break
        case .bold:
            let font = fontWithTraits(.boldFontMask, from: baseFont)
            backingStore.addAttribute(.font, value: font, range: token.range)
        case .italic:
            let font = fontWithTraits(.italicFontMask, from: baseFont)
            backingStore.addAttribute(.font, value: font, range: token.range)
        case .boldItalic:
            let bold = fontWithTraits(.boldFontMask, from: baseFont)
            let boldItalic = fontWithTraits(.italicFontMask, from: bold)
            backingStore.addAttribute(.font, value: boldItalic, range: token.range)
        case .strikethrough:
            backingStore.addAttributes(
                [
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                    .foregroundColor: theme.mutedTextColor
                ],
                range: token.range
            )
        case .inlineCode:
            backingStore.addAttributes(
                [
                    .font: theme.monospaceFont,
                    .foregroundColor: theme.inlineCodeTextColor,
                    .markdownInlineCode: true
                ],
                range: token.range
            )
        case .blockquoteContent:
            backingStore.addAttribute(.foregroundColor, value: theme.blockquoteTextColor, range: token.range)
        case .orderedListNumber:
            backingStore.addAttribute(.foregroundColor, value: theme.listMarkerColor, range: token.range)
        case .horizontalRule:
            break
        case .fencedCodeDelimiter:
            backingStore.addAttributes(
                [
                    .font: theme.monospaceFont,
                    .foregroundColor: theme.syntaxMarkerColor
                ],
                range: token.range
            )
        case .fencedCodeBody:
            backingStore.addAttributes(
                [
                    .font: theme.monospaceFont,
                    .foregroundColor: theme.codeBlockTextColor
                ],
                range: token.range
            )
        case .linkText(let url):
            backingStore.addAttributes(
                [
                    .foregroundColor: theme.linkColor,
                    .underlineStyle: NSUnderlineStyle.single.rawValue,
                    .markdownLinkURL: url
                ],
                range: token.range
            )
        case .syntaxMarker:
            break
        }
    }

    private func fontWithTraits(_ trait: NSFontTraitMask, from base: NSFont) -> NSFont {
        if trait == .boldFontMask && base.pointSize == theme.bodyFontSize {
            return theme.boldFont
        }
        if trait == .italicFontMask && base.pointSize == theme.bodyFontSize {
            return theme.italicFont
        }
        return NSFontManager.shared.convert(base, toHaveTrait: trait)
    }
}
