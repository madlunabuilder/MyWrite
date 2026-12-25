import Foundation

public enum MarkdownBlockKind: Int, Equatable, Sendable {
    case paragraph = 0
    case heading1 = 1
    case heading2 = 2
    case heading3 = 3
    case heading4 = 4
    case heading5 = 5
    case heading6 = 6
    case blockquote = 7
    case unorderedList = 8
    case orderedList = 9
    case horizontalRule = 10
    case fencedCodeDelimiter = 11
    case fencedCodeBody = 12

    public var headingLevel: Int? {
        switch self {
        case .heading1: return 1
        case .heading2: return 2
        case .heading3: return 3
        case .heading4: return 4
        case .heading5: return 5
        case .heading6: return 6
        default: return nil
        }
    }

    public static func heading(level: Int) -> MarkdownBlockKind {
        switch level {
        case 1: return .heading1
        case 2: return .heading2
        case 3: return .heading3
        case 4: return .heading4
        case 5: return .heading5
        default: return .heading6
        }
    }
}

public enum MarkdownTokenKind: Equatable, Sendable {
    case headingContent(level: Int)
    case bold
    case italic
    case boldItalic
    case strikethrough
    case inlineCode
    case blockquoteContent
    case orderedListNumber
    case horizontalRule
    case fencedCodeDelimiter
    case fencedCodeBody
    case linkText(url: String)
    case syntaxMarker
}

public struct MarkdownToken: Equatable, Sendable {
    public let range: NSRange
    public let kind: MarkdownTokenKind
    public let isSyntaxMarker: Bool
    public let revealScope: NSRange

    public init(
        range: NSRange,
        kind: MarkdownTokenKind,
        isSyntaxMarker: Bool = false,
        revealScope: NSRange? = nil
    ) {
        self.range = range
        self.kind = kind
        self.isSyntaxMarker = isSyntaxMarker
        self.revealScope = revealScope ?? range
    }
}

public struct ParsedParagraph: Equatable, Sendable {
    public let range: NSRange
    public let contentRange: NSRange
    public let blockKind: MarkdownBlockKind
    public let tokens: [MarkdownToken]
    public let headingLevel: Int?
    public let headingTitle: String?
    public let listIndentLevel: Int

    public init(
        range: NSRange,
        contentRange: NSRange,
        blockKind: MarkdownBlockKind,
        tokens: [MarkdownToken],
        headingLevel: Int? = nil,
        headingTitle: String? = nil,
        listIndentLevel: Int = 0
    ) {
        self.range = range
        self.contentRange = contentRange
        self.blockKind = blockKind
        self.tokens = tokens
        self.headingLevel = headingLevel
        self.headingTitle = headingTitle
        self.listIndentLevel = listIndentLevel
    }
}

public struct OutlineItem: Equatable, Sendable {
    public let level: Int
    public let title: String
    public let range: NSRange

    public init(level: Int, title: String, range: NSRange) {
        self.level = level
        self.title = title
        self.range = range
    }
}

public struct IncrementalParseResult: Equatable, Sendable {
    public let dirtyRange: NSRange
    public let paragraphs: [ParsedParagraph]
    public let outlineChanged: Bool

    public init(dirtyRange: NSRange, paragraphs: [ParsedParagraph], outlineChanged: Bool) {
        self.dirtyRange = dirtyRange
        self.paragraphs = paragraphs
        self.outlineChanged = outlineChanged
    }
}
