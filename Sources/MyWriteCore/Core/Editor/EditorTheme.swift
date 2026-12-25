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
    public let bodyLineSpacing: CGFloat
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
        bodyLineSpacing: CGFloat = 4.5,
        maxColumnWidth: CGFloat = 780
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
        self.bodyLineSpacing = bodyLineSpacing
        self.maxColumnWidth = maxColumnWidth
    }

    public static let `default` = EditorTheme(
        backgroundColor: NSColor.textBackgroundColor,
        textColor: NSColor.labelColor,
        mutedTextColor: NSColor.secondaryLabelColor,
        syntaxMarkerColor: NSColor.tertiaryLabelColor,
        focusDimmedTextColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedWhite: 1.0, alpha: 0.22)
                : NSColor(calibratedWhite: 0.0, alpha: 0.22)
        },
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
                ? NSColor(calibratedWhite: 1.0, alpha: 0.09)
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

    public var emptyLineFont: NSFont {
        NSFont.systemFont(ofSize: 10, weight: .regular)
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
        case 1: size = bodyFontSize * 1.62
        case 2: size = bodyFontSize * 1.32
        case 3: size = bodyFontSize * 1.15
        case 4: size = bodyFontSize * 1.06
        case 5: size = bodyFontSize * 1.0
        default: size = bodyFontSize * 0.94
        }
        return NSFont(name: "PingFangSC-Semibold", size: size)
            ?? NSFont.systemFont(ofSize: size, weight: .semibold)
    }

    public func emptyLineParagraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.0
        style.lineSpacing = 0
        style.paragraphSpacing = 0
        style.paragraphSpacingBefore = 0
        return style
    }

    public func paragraphStyle(for blockKind: MarkdownBlockKind, listIndentLevel: Int = 0) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineHeightMultiple = 1.0
        style.lineSpacing = bodyLineSpacing
        style.paragraphSpacing = 4

        switch blockKind {
        case .heading1:
            style.lineSpacing = 4
            style.paragraphSpacingBefore = 10
            style.paragraphSpacing = 4
        case .heading2:
            style.lineSpacing = 3.5
            style.paragraphSpacingBefore = 8
            style.paragraphSpacing = 3
        case .heading3:
            style.lineSpacing = 3
            style.paragraphSpacingBefore = 6
            style.paragraphSpacing = 2
        case .heading4, .heading5, .heading6:
            style.lineSpacing = 3
            style.paragraphSpacingBefore = 4
            style.paragraphSpacing = 2
        case .blockquote:
            style.lineSpacing = 4
            style.firstLineHeadIndent = 16
            style.headIndent = 16
            style.paragraphSpacing = 4
        case .unorderedList:
            let indent = CGFloat(listIndentLevel) * 18 + 20
            style.lineSpacing = 4
            style.firstLineHeadIndent = indent
            style.headIndent = indent
            style.paragraphSpacing = 3
        case .orderedList:
            let indent = CGFloat(listIndentLevel) * 18
            style.lineSpacing = 4
            style.firstLineHeadIndent = indent
            style.headIndent = indent + 22
            style.paragraphSpacing = 3
        case .horizontalRule:
            style.lineSpacing = 0
            style.paragraphSpacingBefore = 6
            style.paragraphSpacing = 6
        case .fencedCodeDelimiter, .fencedCodeBody:
            style.lineSpacing = 3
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
        style.lineHeightMultiple = 1.0
        style.lineSpacing = 4
        style.paragraphSpacing = 2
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
