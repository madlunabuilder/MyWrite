import AppKit

public final class MainSplitViewController: NSSplitViewController {
    public let sidebarViewController = SidebarViewController()
    public let editorViewController = EditorViewController()
    public private(set) var sidebarItem: NSSplitViewItem?
    public private(set) var editorItem: NSSplitViewItem?
    private var didSetInitialDividerPosition = false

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
        if !didSetInitialDividerPosition {
            didSetInitialDividerPosition = true
            let currentSidebarWidth = splitView.arrangedSubviews.first?.frame.width ?? 0
            if currentSidebarWidth < 150 || currentSidebarWidth > 520 {
                splitView.setPosition(220, ofDividerAt: 0)
            }
        }
    }

    public func setSidebarWidth(_ width: CGFloat) {
        let clamped = max(150, min(520, width))
        splitView.setPosition(clamped, ofDividerAt: 0)
        splitView.layoutSubtreeIfNeeded()
    }

    public func toggleSidebar() {
        guard let item = sidebarItem else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            item.animator().isCollapsed.toggle()
        }
    }
}
