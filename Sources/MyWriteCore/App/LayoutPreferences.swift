import AppKit

public final class LayoutPreferences {
    private enum Keys {
        static let windowFrame = "mywrite.layout.windowFrame"
        static let sidebarWidth = "mywrite.layout.sidebarWidth"
        static let sidebarCollapsed = "mywrite.layout.sidebarCollapsed"
        static let sidebarTab = "mywrite.layout.sidebarTab"
        static let isTypewriterMode = "mywrite.mode.typewriter"
        static let isFocusMode = "mywrite.mode.focus"
        static let isSourceMode = "mywrite.mode.source"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var windowFrame: NSRect? {
        get {
            guard let raw = defaults.string(forKey: Keys.windowFrame) else { return nil }
            let rect = NSRectFromString(raw)
            guard rect.width >= 520, rect.height >= 380 else { return nil }
            return rect
        }
        set {
            if let rect = newValue, rect.width >= 520, rect.height >= 380 {
                defaults.set(NSStringFromRect(rect), forKey: Keys.windowFrame)
            } else {
                defaults.removeObject(forKey: Keys.windowFrame)
            }
        }
    }

    public var sidebarWidth: CGFloat {
        get {
            let value = defaults.double(forKey: Keys.sidebarWidth)
            guard value >= 150 && value <= 520 else { return 220 }
            return CGFloat(value)
        }
        set {
            let clamped = max(150, min(520, newValue))
            defaults.set(Double(clamped), forKey: Keys.sidebarWidth)
        }
    }

    public var isSidebarCollapsed: Bool {
        get { defaults.bool(forKey: Keys.sidebarCollapsed) }
        set { defaults.set(newValue, forKey: Keys.sidebarCollapsed) }
    }

    public var sidebarTabRawValue: Int {
        get { defaults.integer(forKey: Keys.sidebarTab) }
        set { defaults.set(newValue, forKey: Keys.sidebarTab) }
    }

    public var isTypewriterMode: Bool {
        get { defaults.bool(forKey: Keys.isTypewriterMode) }
        set { defaults.set(newValue, forKey: Keys.isTypewriterMode) }
    }

    public var isFocusMode: Bool {
        get { defaults.bool(forKey: Keys.isFocusMode) }
        set { defaults.set(newValue, forKey: Keys.isFocusMode) }
    }

    public var isSourceMode: Bool {
        get { defaults.bool(forKey: Keys.isSourceMode) }
        set { defaults.set(newValue, forKey: Keys.isSourceMode) }
    }
}
