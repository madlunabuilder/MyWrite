import AppKit

public final class SidebarViewController: NSViewController {
    public enum Tab: Int {
        case files = 0
        case outline = 1
    }

    public var onSelectFile: ((URL) -> Void)?
    public var onSelectOutlineItem: ((OutlineItem) -> Void)?
    public var onRequestOpenFolder: (() -> Void)?
    public var onRequestNewFile: (() -> Void)?
    public var onTabDidChange: ((Tab) -> Void)?

    private var fileNodes: [FileTreeNode] = []
    private var outlineItems: [OutlineItem] = []
    private var activeTab: Tab = .files

    private let segmentedControl = NSSegmentedControl(labels: ["文件", "大纲"], trackingMode: .selectOne, target: nil, action: nil)
    private let openFolderButton = NSButton()
    private let newFileButton = NSButton()
    private let filesScrollView = NSScrollView()
    private let outlineScrollView = NSScrollView()
    private let fileOutlineView = NSOutlineView()
    private let headingTableView = NSTableView()
    private let emptyHintLabel = NSTextField(labelWithString: "")

    public override func loadView() {
        self.view = SidebarBackdropView()
        setupLayout()
    }

    public func updateFileTree(_ nodes: [FileTreeNode]) {
        fileNodes = nodes
        fileOutlineView.reloadData()
        updateEmptyHint()
    }

    public func updateOutline(_ items: [OutlineItem]) {
        outlineItems = items
        headingTableView.reloadData()
        updateEmptyHint()
    }

    public func selectTab(_ tab: Tab) {
        activeTab = tab
        segmentedControl.selectedSegment = tab.rawValue
        filesScrollView.isHidden = (tab != .files)
        outlineScrollView.isHidden = (tab != .outline)
        updateEmptyHint()
    }

    private func setupLayout() {
        let headerView = NSView()
        headerView.translatesAutoresizingMaskIntoConstraints = false

        segmentedControl.translatesAutoresizingMaskIntoConstraints = false
        segmentedControl.selectedSegment = 0
        segmentedControl.segmentStyle = .automatic
        segmentedControl.controlSize = .small
        segmentedControl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        segmentedControl.target = self
        segmentedControl.action = #selector(tabChanged(_:))

        configureIconButton(
            openFolderButton,
            symbolName: "folder",
            toolTip: "打开文件夹",
            action: #selector(openFolderClicked)
        )
        configureIconButton(
            newFileButton,
            symbolName: "square.and.pencil",
            toolTip: "新建文档",
            action: #selector(newFileClicked)
        )

        headerView.addSubview(segmentedControl)
        headerView.addSubview(openFolderButton)
        headerView.addSubview(newFileButton)

        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false

        configureFileOutlineView()
        configureHeadingTableView()

        emptyHintLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyHintLabel.font = NSFont.systemFont(ofSize: 12)
        emptyHintLabel.textColor = NSColor.tertiaryLabelColor
        emptyHintLabel.alignment = .center
        emptyHintLabel.lineBreakMode = .byWordWrapping
        emptyHintLabel.maximumNumberOfLines = 2
        emptyHintLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        view.addSubview(headerView)
        view.addSubview(divider)
        view.addSubview(filesScrollView)
        view.addSubview(outlineScrollView)
        view.addSubview(emptyHintLabel)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            headerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            headerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            headerView.heightAnchor.constraint(equalToConstant: 28),

            segmentedControl.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            segmentedControl.trailingAnchor.constraint(lessThanOrEqualTo: openFolderButton.leadingAnchor, constant: -6),
            segmentedControl.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),

            newFileButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            newFileButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            newFileButton.widthAnchor.constraint(equalToConstant: 24),
            newFileButton.heightAnchor.constraint(equalToConstant: 24),

            openFolderButton.trailingAnchor.constraint(equalTo: newFileButton.leadingAnchor, constant: -4),
            openFolderButton.centerYAnchor.constraint(equalTo: headerView.centerYAnchor),
            openFolderButton.widthAnchor.constraint(equalToConstant: 24),
            openFolderButton.heightAnchor.constraint(equalToConstant: 24),

            divider.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: 6),
            divider.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            filesScrollView.topAnchor.constraint(equalTo: divider.bottomAnchor),
            filesScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filesScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filesScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            outlineScrollView.topAnchor.constraint(equalTo: divider.bottomAnchor),
            outlineScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            outlineScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            outlineScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyHintLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyHintLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyHintLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            emptyHintLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16)
        ])

        selectTab(.files)
    }

    private func configureIconButton(_ button: NSButton, symbolName: String, toolTip: String, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.bezelStyle = .texturedRounded
        button.isBordered = false
        button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: toolTip)
        button.contentTintColor = NSColor.secondaryLabelColor
        button.toolTip = toolTip
        button.target = self
        button.action = action
    }

    private func configureFileOutlineView() {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("FileColumn"))
        column.resizingMask = .autoresizingMask
        fileOutlineView.addTableColumn(column)
        fileOutlineView.outlineTableColumn = column
        fileOutlineView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        fileOutlineView.headerView = nil
        fileOutlineView.rowHeight = 26
        fileOutlineView.style = .sourceList
        fileOutlineView.backgroundColor = .clear
        fileOutlineView.dataSource = self
        fileOutlineView.delegate = self

        filesScrollView.translatesAutoresizingMaskIntoConstraints = false
        filesScrollView.documentView = fileOutlineView
        filesScrollView.hasVerticalScroller = true
        filesScrollView.autohidesScrollers = true
        filesScrollView.drawsBackground = false
        filesScrollView.borderType = .noBorder
    }

    private func configureHeadingTableView() {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("OutlineColumn"))
        column.resizingMask = .autoresizingMask
        headingTableView.addTableColumn(column)
        headingTableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        headingTableView.headerView = nil
        headingTableView.rowHeight = 25
        headingTableView.style = .sourceList
        headingTableView.backgroundColor = .clear
        headingTableView.dataSource = self
        headingTableView.delegate = self
        headingTableView.target = self
        headingTableView.action = #selector(outlineRowClicked)

        outlineScrollView.translatesAutoresizingMaskIntoConstraints = false
        outlineScrollView.documentView = headingTableView
        outlineScrollView.hasVerticalScroller = true
        outlineScrollView.autohidesScrollers = true
        outlineScrollView.drawsBackground = false
        outlineScrollView.borderType = .noBorder
    }

    private func updateEmptyHint() {
        switch activeTab {
        case .files:
            emptyHintLabel.stringValue = "打开文件夹以管理章节"
            emptyHintLabel.isHidden = !fileNodes.isEmpty
        case .outline:
            emptyHintLabel.stringValue = "暂无标题大纲"
            emptyHintLabel.isHidden = !outlineItems.isEmpty
        }
    }

    @objc private func tabChanged(_ sender: NSSegmentedControl) {
        if let tab = Tab(rawValue: sender.selectedSegment) {
            selectTab(tab)
            onTabDidChange?(tab)
        }
    }

    @objc private func openFolderClicked() {
        onRequestOpenFolder?()
    }

    @objc private func newFileClicked() {
        onRequestNewFile?()
    }

    @objc private func outlineRowClicked() {
        let row = headingTableView.clickedRow >= 0 ? headingTableView.clickedRow : headingTableView.selectedRow
        guard row >= 0 && row < outlineItems.count else { return }
        onSelectOutlineItem?(outlineItems[row])
    }
}

extension SidebarViewController: NSOutlineViewDataSource, NSOutlineViewDelegate {
    public func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if let node = item as? FileTreeNode {
            return node.children.count
        }
        return fileNodes.count
    }

    public func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if let node = item as? FileTreeNode {
            return node.children[index]
        }
        return fileNodes[index]
    }

    public func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? FileTreeNode)?.isDirectory ?? false
    }

    public func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FileTreeNode else { return nil }
        let cellId = NSUserInterfaceItemIdentifier("FileTreeCell")
        let cell: NSTableCellView
        if let reused = outlineView.makeView(withIdentifier: cellId, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = cellId
            let icon = NSImageView()
            icon.translatesAutoresizingMaskIntoConstraints = false
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            label.font = NSFont.systemFont(ofSize: 13)
            cell.addSubview(icon)
            cell.addSubview(label)
            cell.imageView = icon
            cell.textField = label

            NSLayoutConstraint.activate([
                icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                icon.widthAnchor.constraint(equalToConstant: 15),
                icon.heightAnchor.constraint(equalToConstant: 15),

                label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }

        let symbolName = node.isDirectory ? "folder" : "doc.text"
        cell.imageView?.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        cell.imageView?.contentTintColor = node.isDirectory ? NSColor.controlAccentColor : NSColor.secondaryLabelColor
        cell.textField?.stringValue = node.name
        return cell
    }

    public func outlineViewSelectionDidChange(_ notification: Notification) {
        let row = fileOutlineView.selectedRow
        guard row >= 0, let node = fileOutlineView.item(atRow: row) as? FileTreeNode else { return }
        if node.isDirectory {
            if fileOutlineView.isItemExpanded(node) {
                fileOutlineView.collapseItem(node)
            } else {
                fileOutlineView.expandItem(node)
            }
        } else {
            onSelectFile?(node.url)
        }
    }
}

extension SidebarViewController: NSTableViewDataSource, NSTableViewDelegate {
    public func numberOfRows(in tableView: NSTableView) -> Int {
        outlineItems.count
    }

    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row >= 0 && row < outlineItems.count else { return nil }
        let item = outlineItems[row]
        let cellId = NSUserInterfaceItemIdentifier("OutlineHeadingCell")
        let cell: NSTableCellView
        let leadingConstraintTag = 9001

        if let reused = tableView.makeView(withIdentifier: cellId, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = cellId
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            cell.addSubview(label)
            cell.textField = label

            let leading = label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6)
            leading.identifier = "\(leadingConstraintTag)"
            NSLayoutConstraint.activate([
                leading,
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
        }

        if let leading = cell.constraints.first(where: { $0.identifier == "\(leadingConstraintTag)" }) {
            leading.constant = CGFloat(max(0, item.level - 1)) * 12 + 6
        }
        cell.textField?.stringValue = item.title
        cell.textField?.font = item.level == 1
            ? NSFont.systemFont(ofSize: 13, weight: .semibold)
            : NSFont.systemFont(ofSize: 12.5, weight: .regular)
        cell.textField?.textColor = item.level <= 2 ? NSColor.labelColor : NSColor.secondaryLabelColor
        return cell
    }
}

private final class SidebarBackdropView: NSView {
    private let bgColor = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(calibratedRed: 0.13, green: 0.128, blue: 0.124, alpha: 1.0)
            : NSColor(calibratedRed: 0.965, green: 0.963, blue: 0.958, alpha: 1.0)
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = bgColor.cgColor
    }
}
