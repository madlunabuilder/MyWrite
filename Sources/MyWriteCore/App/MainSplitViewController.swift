import AppKit

public final class MainSplitViewController: NSSplitViewController {
    public let sidebarViewController = SidebarViewController()
    public let editorViewController = EditorViewController()
    public let preferences: LayoutPreferences
    public private(set) var sidebarItem: NSSplitViewItem?
    public private(set) var editorItem: NSSplitViewItem?
    private var didApplyRestoredLayout = false
    private var isRestoringLayout = false

    public init(preferences: LayoutPreferences = LayoutPreferences()) {
        self.preferences = preferences
        super.init(nibName: nil, bundle: nil)
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()

        splitView.isVertical = true
        splitView.dividerStyle = .thin

        let sidebar = NSSplitViewItem(viewController: sidebarViewController)
        sidebar.minimumThickness = 150
        sidebar.maximumThickness = 520
        sidebar.canCollapse = true
        sidebar.holdingPriority = NSLayoutConstraint.Priority(260)
        self.sidebarItem = sidebar

        let editor = NSSplitViewItem(viewController: editorViewController)
        editor.minimumThickness = 300
        editor.maximumThickness = NSSplitViewItem.unspecifiedDimension
        editor.holdingPriority = NSLayoutConstraint.Priority(250)
        self.editorItem = editor

        addSplitViewItem(sidebar)
        addSplitViewItem(editor)
    }

    public override func viewDidAppear() {
        super.viewDidAppear()
        applyRestoredLayoutIfNeeded()
    }

    public func applyRestoredLayoutIfNeeded() {
        guard !didApplyRestoredLayout else { return }
        didApplyRestoredLayout = true
        isRestoringLayout = true
        let savedCollapsed = preferences.isSidebarCollapsed
        let savedWidth = preferences.sidebarWidth
        sidebarItem?.isCollapsed = savedCollapsed
        if !savedCollapsed {
            splitView.setPosition(savedWidth, ofDividerAt: 0)
        }
        splitView.layoutSubtreeIfNeeded()
        editorViewController.textView.updateContainerInsets()
        isRestoringLayout = false
    }

    public override func splitViewDidResizeSubviews(_ notification: Notification) {
        super.splitViewDidResizeSubviews(notification)
        editorViewController.textView.updateContainerInsets()
        guard didApplyRestoredLayout, !isRestoringLayout else { return }
        if let item = sidebarItem {
            preferences.isSidebarCollapsed = item.isCollapsed
            if !item.isCollapsed, let sidebarView = splitView.arrangedSubviews.first {
                let width = sidebarView.frame.width
                if width >= 150 && width <= 520 {
                    preferences.sidebarWidth = width
                }
            }
        }
    }

    public func setSidebarWidth(_ width: CGFloat) {
        let clamped = max(150, min(520, width))
        splitView.setPosition(clamped, ofDividerAt: 0)
        splitView.layoutSubtreeIfNeeded()
        editorViewController.textView.updateContainerInsets()
        preferences.sidebarWidth = clamped
    }

    public func toggleSidebar() {
        guard let item = sidebarItem else { return }
        let targetCollapsed = !item.isCollapsed
        preferences.isSidebarCollapsed = targetCollapsed
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            item.animator().isCollapsed = targetCollapsed
        }
    }
}
