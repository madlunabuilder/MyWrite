import AppKit

public final class MainSplitViewController: NSSplitViewController {
    public let sidebarViewController = SidebarViewController()
    public let editorViewController = EditorViewController()
    private var sidebarItem: NSSplitViewItem?

    public override func viewDidLoad() {
        super.viewDidLoad()

        let sidebar = NSSplitViewItem(sidebarWithViewController: sidebarViewController)
        sidebar.minimumThickness = 190
        sidebar.maximumThickness = 360
        sidebar.canCollapse = true
        sidebar.holdingPriority = .defaultLow
        self.sidebarItem = sidebar

        let editor = NSSplitViewItem(viewController: editorViewController)
        editor.minimumThickness = 460
        editor.holdingPriority = .defaultHigh

        addSplitViewItem(sidebar)
        addSplitViewItem(editor)
    }

    public func toggleSidebar() {
        guard let item = sidebarItem else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            item.animator().isCollapsed.toggle()
        }
    }
}
