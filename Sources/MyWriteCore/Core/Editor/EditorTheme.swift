import AppKit

public struct EditorTheme {
    public let backgroundColor: NSColor
    public let textColor: NSColor
    public let mutedTextColor: NSColor
    public let syntaxMarkerColor: NSColor
    public let focusDimmedTextColor: NSColor
    public let headingColor: NSColor
    public let linkColor: NSColor
    public let blockquoteTextColor: NSColor
    public let blockquoteBarColor: NSColor
    public let inlineCodeTextColor: NSColor
    public let inlineCodeBackgroundColor: NSColor
    public let codeBlockBackgroundColor: NSColor
    public let codeBlockTextColor: NSColor
    public let horizontalRuleColor: NSColor
    public let listMarkerColor: NSColor

    public let bodyFontSize: CGFloat
    public let codeFontSize: CGFloat
    public let lineHeightMultiple: CGFloat
    public let maxColumnWidth: CGFloat

    public init(
        backgroundColor: NSColor,
        textColor: NSColor,
        mutedTextColor: NSColor,
        syntaxMarkerColor: NSColor,
        focusDimmedTextColor: NSColor,
        headingColor: NSColor,
        linkColor: NSColor,
        blockquoteTextColor: NSColor,
        blockquoteBarColor: NSColor,
        inlineCodeTextColor: NSColor,
        inlineCodeBackgroundColor: NSColor,
        codeBlockBackgroundColor: NSColor,
        codeBlockTextColor: NSColor,
        horizontalRuleColor: NSColor,
        listMarkerColor: NSColor,
        bodyFontSize: CGFloat = 16,
        codeFontSize: CGFloat = 14,
        lineHeightMultiple: CGFloat = 1.65,
        maxColumnWidth: CGFloat = 760
    ) {
        self.backgroundColor = backgroundColor
        self.textColor = textColor
        self.mutedTextColor = mutedTextColor
        self.syntaxMarkerColor = syntaxMarkerColor
        self.focusDimmedTextColor = focusDimmedTextColor
        self.headingColor = headingColor
        self.linkColor = linkColor
        self.blockquoteTextColor = blockquoteTextColor
        self.blockquoteBarColor = blockquoteBarColor
        self.inlineCodeTextColor = inlineCodeTextColor
        self.inlineCodeBackgroundColor = inlineCodeBackgroundColor
        self.codeBlockBackgroundColor = codeBlockBackgroundColor
        self.codeBlockTextColor = codeBlockTextColor
        self.horizontalRuleColor = horizontalRuleColor
        self.listMarkerColor = listMarkerColor
        self.bodyFontSize = bodyFontSize
        self.codeFontSize = codeFontSize
        self.lineHeightMultiple = lineHeightMultiple
        self.maxColumnWidth = maxColumnWidth
    }

    public static let `default` = EditorTheme(
        backgroundColor: NSColor.textBackgroundColor,
        textColor: NSColor.labelColor,
        mutedTextColor: NSColor.secondaryLabelColor,
        syntaxMarkerColor: NSColor.tertiaryLabelColor,
        focusDimmedTextColor: NSColor.labelColor.withAlphaComponent(0.24),
        headingColor: NSColor.labelColor,
        linkColor: NSColor.linkColor,
        blockquoteTextColor: NSColor.secondaryLabelColor,
        blockquoteBarColor: NSColor(calibratedRed: 0.851, green: 0.467, blue: 0.341, alpha: 0.72),
        inlineCodeTextColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedRed: 0.922, green: 0.553, blue: 0.388, alpha: 1.0)
                : NSColor(calibratedRed: 0.765, green: 0.345, blue: 0.220, alpha: 1.0)
        },
        inlineCodeBackgroundColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedWhite: 1.0, alpha: 0.08)
                : NSColor(calibratedWhite: 0.0, alpha: 0.055)
        },
        codeBlockBackgroundColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedWhite: 1.0, alpha: 0.055)
                : NSColor(calibratedWhite: 0.0, alpha: 0.038)
        },
        codeBlockTextColor: NSColor.labelColor.withAlphaComponent(0.92),
        horizontalRuleColor: NSColor.separatorColor,
        listMarkerColor: NSColor.secondaryLabelColor,
        maxColumnWidth: 780
    )

    public var bodyFont: NSFont {
        NSFont(name: "PingFangSC-Regular", size: bodyFontSize)
            ?? NSFont.systemFont(ofSize: bodyFontSize, weight: .regular)
    }

    public var boldFont: NSFont {
        NSFont(name: "PingFangSC-Semibold", size: bodyFontSize)
            ?? NSFont.systemFont(ofSize: bodyFontSize, weight: .semibold)
    }

    public var italicFont: NSFont {
        let base = bodyFont
        let descriptor = base.fontDescriptor.withSymbolicTraits(.italic)
        return NSFont(descriptor: descriptor, size: bodyFontSize)
            ?? NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
    }

    public var boldItalicFont: NSFont {
        let base = boldFont
        let descriptor = base.fontDescriptor.withSymbolicTraits([.bold, .italic])
        return NSFont(descriptor: descriptor, size: bodyFontSize)
            ?? NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
    }

    public var monospaceFont: NSFont {
        NSFont.monospacedSystemFont(ofSize: codeFontSize, weight: .regular)
    }

    public var sourceModeFont: NSFont {
        NSFont.monospacedSystemFont(ofSize: bodyFontSize - 1.5, weight: .regular)
    }

    public func headingFont(level: Int) -> NSFont {
        let size: CGFloat
        switch level {
        case 1: size = bodyFontSize * 1.75
        case 2: size = bodyFontSize * 1.45
        case 3: size = bodyFontSize * 1.25
        case 4: size = bodyFontSize * 1.12
        case 5: size = bodyFontSize * 1.04
        default: size = bodyFontSize * 0.96
        }
        return NSFont(name: "PingFangSC-Semibold", size: size)
            ?? NSFont.systemFont(ofSize: size, weight: .semibold)
    }

    public func paragraphStyle(for blockKind: MarkdownBlockKind, listIndentLevel: Int = 0) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = lineHeightMultiple
        style.paragraphSpacing = 8

        switch blockKind {
        case .heading1:
            style.lineHeightMultiple = 1.35
            style.paragraphSpacingBefore = 20
            style.paragraphSpacing = 12
        case .heading2:
            style.lineHeightMultiple = 1.4
            style.paragraphSpacingBefore = 18
            style.paragraphSpacing = 10
        case .heading3:
            style.lineHeightMultiple = 1.45
            style.paragraphSpacingBefore = 14
            style.paragraphSpacing = 8
        case .heading4, .heading5, .heading6:
            style.lineHeightMultiple = 1.5
            style.paragraphSpacingBefore = 10
            style.paragraphSpacing = 6
        case .blockquote:
            style.firstLineHeadIndent = 18
            style.headIndent = 18
            style.paragraphSpacing = 8
        case .unorderedList:
            let indent = CGFloat(listIndentLevel) * 18 + 22
            style.firstLineHeadIndent = indent
            style.headIndent = indent
            style.paragraphSpacing = 5
        case .orderedList:
            let indent = CGFloat(listIndentLevel) * 18
            style.firstLineHeadIndent = indent
            style.headIndent = indent + 22
            style.paragraphSpacing = 5
        case .horizontalRule:
            style.lineHeightMultiple = 1.4
            style.paragraphSpacingBefore = 10
            style.paragraphSpacing = 10
        case .fencedCodeDelimiter, .fencedCodeBody:
            style.lineHeightMultiple = 1.45
            style.firstLineHeadIndent = 14
            style.headIndent = 14
            style.tailIndent = -14
            style.paragraphSpacing = 0
        case .paragraph:
            break
        }
        return style
    }

    public func sourceParagraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.55
        style.paragraphSpacing = 4
        return style
    }

    public func defaultBodyAttributes() -> [NSAttributedString.Key: Any] {
        [
            .font: bodyFont,
            .foregroundColor: textColor,
            .paragraphStyle: paragraphStyle(for: .paragraph)
        ]
    }

    public func defaultSourceAttributes() -> [NSAttributedString.Key: Any] {
        [
            .font: sourceModeFont,
            .foregroundColor: textColor,
            .paragraphStyle: sourceParagraphStyle()
        ]
    }
}
