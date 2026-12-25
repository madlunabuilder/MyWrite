import AppKit

public final class MarkdownTextView: NSTextView {
    public let markdownStorage: MarkdownTextStorage
    public let markdownLayoutManager: MarkdownLayoutManager

    public var isTypewriterMode: Bool = false {
        didSet {
            guard isTypewriterMode != oldValue else { return }
            updateContainerInsets()
            if isTypewriterMode {
                centerSelectionInViewport(animated: false)
            }
            onModeDidChange?()
        }
    }

    public var isFocusMode: Bool = false {
        didSet {
            guard isFocusMode != oldValue else { return }
            markdownLayoutManager.setFocusMode(isFocusMode)
            needsDisplay = true
            onModeDidChange?()
        }
    }

    public var isSourceMode: Bool {
        get { markdownStorage.isSourceMode }
        set {
            guard markdownStorage.isSourceMode != newValue else { return }
            markdownStorage.isSourceMode = newValue
            markdownLayoutManager.setSourceMode(newValue)
            markdownStorage.reparseFullDocument()
            markdownLayoutManager.refreshAllFocusDimming()
            sanitizeTypingAttributes()
            onModeDidChange?()
        }
    }

    public var onModeDidChange: (() -> Void)?
    public var onDocumentEdited: (() -> Void)?
    private var wasComposingIME = false

    public static func makeEditor() -> (
        storage: MarkdownTextStorage,
        layoutManager: MarkdownLayoutManager,
        textContainer: NSTextContainer,
        textView: MarkdownTextView
    ) {
        let storage = MarkdownTextStorage()
        let layoutManager = MarkdownLayoutManager()
        storage.addLayoutManager(layoutManager)

        let textContainer = NSTextContainer(size: NSSize(width: 780, height: CGFloat.greatestFiniteMagnitude))
        textContainer.widthTracksTextView = false
        textContainer.heightTracksTextView = false
        layoutManager.addTextContainer(textContainer)

        let textView = MarkdownTextView(
            frame: NSRect(x: 0, y: 0, width: 760, height: 600),
            textContainer: textContainer,
            storage: storage,
            layoutManager: layoutManager
        )
        return (storage, layoutManager, textContainer, textView)
    }

    public init(
        frame frameRect: NSRect,
        textContainer container: NSTextContainer,
        storage: MarkdownTextStorage,
        layoutManager: MarkdownLayoutManager
    ) {
        self.markdownStorage = storage
        self.markdownLayoutManager = layoutManager
        super.init(frame: frameRect, textContainer: container)
        configureEditor()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported; use MarkdownTextView.makeEditor()")
    }

    private func configureEditor() {
        isEditable = true
        isSelectable = true
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        isVerticallyResizable = true
        isHorizontallyResizable = false
        minSize = NSSize(width: 0, height: 0)
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        autoresizingMask = [.width]

        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        smartInsertDeleteEnabled = false

        backgroundColor = markdownStorage.theme.backgroundColor
        insertionPointColor = NSColor.controlAccentColor
        textContainerInset = NSSize(width: 48, height: 36)
        sanitizeTypingAttributes()

        markdownStorage.hasMarkedTextProvider = { [weak self] in
            self?.hasMarkedText() ?? false
        }
        markdownStorage.onIncrementalStyleApplied = { [weak self] dirtyRange in
            guard let self else { return }
            self.markdownLayoutManager.refreshFocusDimmingAfterEdit(dirtyRange: dirtyRange)
        }
    }

    public func loadMarkdown(_ text: String) {
        undoManager?.removeAllActions()
        markdownStorage.loadDocumentText(text)
        setSelectedRange(NSRange(location: 0, length: 0))
        markdownLayoutManager.updateSelection(NSRange(location: 0, length: 0))
        markdownLayoutManager.refreshAllFocusDimming()
        sanitizeTypingAttributes()
        scrollToBeginningOfDocument(nil)
    }

    public func jumpToRange(_ range: NSRange) {
        let docLen = markdownStorage.length
        let clampedLoc = max(0, min(range.location, docLen))
        let target = NSRange(location: clampedLoc, length: 0)
        setSelectedRange(target)
        scrollRangeToVisible(target)
        if isTypewriterMode {
            centerSelectionInViewport(animated: false)
        }
        window?.makeFirstResponder(self)
    }

    public func updateContainerInsets() {
        guard let scrollView = enclosingScrollView else { return }
        let clipView = scrollView.contentView
        let visibleWidth = max(120, floor(clipView.bounds.width))
        let visibleHeight = max(120, floor(clipView.bounds.height))
        let maxCol = markdownStorage.theme.maxColumnWidth
        let minSideInset: CGFloat = 28
        let targetContainerWidth = floor(min(maxCol, max(120, visibleWidth - minSideInset * 2)))
        let horizontalInset = max(minSideInset, floor((visibleWidth - targetContainerWidth) / 2))
        let verticalInset: CGFloat = isTypewriterMode ? max(48, floor(visibleHeight * 0.45)) : 32

        if let container = textContainer, abs(container.containerSize.width - targetContainerWidth) >= 1 {
            container.containerSize = NSSize(width: targetContainerWidth, height: CGFloat.greatestFiniteMagnitude)
        }
        if abs(textContainerInset.width - horizontalInset) >= 1 || abs(textContainerInset.height - verticalInset) >= 1 {
            textContainerInset = NSSize(width: horizontalInset, height: verticalInset)
            needsDisplay = true
        }
        if abs(frame.width - visibleWidth) >= 1 || frame.origin.x != 0 {
            let currentHeight = max(frame.height, visibleHeight)
            frame = NSRect(x: 0, y: 0, width: visibleWidth, height: currentHeight)
            needsDisplay = true
        }
        if clipView.bounds.origin.x != 0 {
            clipView.setBoundsOrigin(NSPoint(x: 0, y: clipView.bounds.origin.y))
            scrollView.reflectScrolledClipView(clipView)
        }
    }

    public override func setSelectedRanges(
        _ ranges: [NSValue],
        affinity: NSSelectionAffinity,
        stillSelecting stillSelectingFlag: Bool
    ) {
        super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelectingFlag)
        let currentSelection = selectedRange()
        markdownLayoutManager.updateSelection(currentSelection)
        sanitizeTypingAttributes()

        if isTypewriterMode && !stillSelectingFlag {
            centerSelectionInViewport(animated: false)
        }
    }

    public override func setMarkedText(
        _ string: Any,
        selectedRange: NSRange,
        replacementRange: NSRange
    ) {
        wasComposingIME = true
        markdownLayoutManager.isIMEComposing = true
        super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
        updateMarkedParagraphRange()
    }

    public override func unmarkText() {
        super.unmarkText()
        finishIMEIfNeeded()
    }

    public override func insertText(_ string: Any, replacementRange: NSRange) {
        super.insertText(string, replacementRange: replacementRange)
        finishIMEIfNeeded()
    }

    public override func didChangeText() {
        super.didChangeText()
        if !hasMarkedText() {
            markdownLayoutManager.updateSelection(selectedRange())
            if isTypewriterMode {
                centerSelectionInViewport(animated: false)
            }
            onDocumentEdited?()
        }
    }

    public override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            let point = convert(event.locationInWindow, from: nil)
            if let urlString = linkURL(at: point), let url = URL(string: urlString) {
                NSWorkspace.shared.open(url)
                return
            }
        }
        super.mouseDown(with: event)
    }

    public func toggleSourceMode() {
        isSourceMode.toggle()
    }

    public func toggleTypewriterMode() {
        isTypewriterMode.toggle()
    }

    public func toggleFocusMode() {
        isFocusMode.toggle()
    }

    public func applyHeading(level: Int) {
        let op = MarkdownFormatActions.toggleHeading(
            level: level,
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func toggleBold() {
        let op = MarkdownFormatActions.toggleInlineWrap(
            delimiter: "**",
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func toggleItalic() {
        let op = MarkdownFormatActions.toggleInlineWrap(
            delimiter: "*",
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func toggleStrikethrough() {
        let op = MarkdownFormatActions.toggleInlineWrap(
            delimiter: "~~",
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func toggleInlineCode() {
        let op = MarkdownFormatActions.toggleInlineWrap(
            delimiter: "`",
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func toggleBlockquote() {
        let op = MarkdownFormatActions.toggleBlockquote(
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func insertLink() {
        let op = MarkdownFormatActions.insertLink(
            in: string as NSString,
            selection: selectedRange()
        )
        applyFormatOperation(op)
    }

    public func applyFormatOperation(_ op: MarkdownEditOperation) {
        guard shouldChangeText(in: op.replaceRange, replacementString: op.replacement) else { return }
        markdownStorage.replaceCharacters(in: op.replaceRange, with: op.replacement)
        didChangeText()
        let clampedLoc = max(0, min(op.newSelection.location, markdownStorage.length))
        let clampedLen = max(0, min(op.newSelection.length, markdownStorage.length - clampedLoc))
        setSelectedRange(NSRange(location: clampedLoc, length: clampedLen))
    }

    public func centerSelectionInViewport(animated: Bool) {
        guard let scrollView = enclosingScrollView else { return }
        let clipView = scrollView.contentView
        let sel = selectedRange()
        let docLen = markdownStorage.length

        let caretRect: NSRect
        if docLen == 0 {
            caretRect = NSRect(x: 0, y: textContainerInset.height, width: 2, height: 24)
        } else {
            let safeLoc = min(sel.location, docLen)
            let glyphIndex = markdownLayoutManager.glyphIndexForCharacter(at: min(safeLoc, max(0, docLen - 1)))
            var lineRect = markdownLayoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: nil)
            if safeLoc == docLen && (string as NSString).hasSuffix("\n") {
                lineRect = markdownLayoutManager.extraLineFragmentRect
            }
            caretRect = NSRect(
                x: lineRect.origin.x + textContainerInset.width,
                y: lineRect.origin.y + textContainerInset.height,
                width: max(2, lineRect.width),
                height: max(16, lineRect.height)
            )
        }

        let targetY = max(0, caretRect.midY - clipView.bounds.height / 2)
        let maxScrollY = max(0, frame.height - clipView.bounds.height)
        let clampedY = min(targetY, maxScrollY)
        let targetOrigin = NSPoint(x: clipView.bounds.origin.x, y: clampedY)

        if animated {
            clipView.animator().setBoundsOrigin(targetOrigin)
        } else {
            clipView.setBoundsOrigin(targetOrigin)
            scrollView.reflectScrolledClipView(clipView)
        }
    }

    private func updateMarkedParagraphRange() {
        let marked = markedRange()
        guard marked.location != NSNotFound, markdownStorage.length > 0 else {
            markdownLayoutManager.markedParagraphRange = nil
            return
        }
        let nsText = markdownStorage.string as NSString
        let safeLoc = min(marked.location, max(0, nsText.length - 1))
        let safeLen = min(marked.length, max(0, nsText.length - safeLoc))
        let paraRange = nsText.paragraphRange(for: NSRange(location: safeLoc, length: safeLen))
        markdownLayoutManager.markedParagraphRange = paraRange
        markdownLayoutManager.invalidateGlyphs(forCharacterRange: paraRange, changeInLength: 0, actualCharacterRange: nil)
        markdownLayoutManager.invalidateLayout(forCharacterRange: paraRange, actualCharacterRange: nil)
    }

    private func finishIMEIfNeeded() {
        guard !hasMarkedText() else {
            updateMarkedParagraphRange()
            return
        }
        if wasComposingIME {
            wasComposingIME = false
            markdownLayoutManager.isIMEComposing = false
            let previousMarked = markdownLayoutManager.markedParagraphRange
            markdownLayoutManager.markedParagraphRange = nil
            markdownStorage.flushPendingIMEEdit()
            if let prev = previousMarked, prev.location < markdownStorage.length {
                let clamped = NSRange(location: prev.location, length: min(prev.length, markdownStorage.length - prev.location))
                markdownLayoutManager.invalidateGlyphs(forCharacterRange: clamped, changeInLength: 0, actualCharacterRange: nil)
                markdownLayoutManager.invalidateLayout(forCharacterRange: clamped, actualCharacterRange: nil)
            }
            markdownLayoutManager.updateSelection(selectedRange())
            onDocumentEdited?()
        }
    }

    private func sanitizeTypingAttributes() {
        var attrs = isSourceMode
            ? markdownStorage.theme.defaultSourceAttributes()
            : markdownStorage.theme.defaultBodyAttributes()
        attrs.removeValue(forKey: .markdownSyntaxMarker)
        attrs.removeValue(forKey: .markdownRevealScope)
        attrs.removeValue(forKey: .markdownInlineCode)
        attrs.removeValue(forKey: .markdownLinkURL)
        typingAttributes = attrs
    }

    private func linkURL(at point: NSPoint) -> String? {
        guard let container = textContainer else { return nil }
        let adjusted = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
        let charIndex = markdownLayoutManager.characterIndex(
            for: adjusted,
            in: container,
            fractionOfDistanceBetweenInsertionPoints: nil
        )
        guard charIndex < markdownStorage.length else { return nil }
        return markdownStorage.attribute(.markdownLinkURL, at: charIndex, effectiveRange: nil) as? String
    }
}
