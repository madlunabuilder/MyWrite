import AppKit

public enum MenuBuilder {
    public static func buildMainMenu(target: MainWindowController) -> NSMenu {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "MyWrite")
        appMenu.addItem(withTitle: "关于 MyWrite", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 MyWrite", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "全部显示", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 MyWrite", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "文件")
        addItem(to: fileMenu, title: "新建文档", action: #selector(MainWindowController.newDocument(_:)), key: "n", target: target)
        addItem(to: fileMenu, title: "打开文件或文件夹…", action: #selector(MainWindowController.openDocument(_:)), key: "o", target: target)
        addItem(to: fileMenu, title: "打开文件夹…", action: #selector(MainWindowController.openFolder(_:)), key: "o", modifiers: [.command, .shift], target: target)
        fileMenu.addItem(.separator())
        addItem(to: fileMenu, title: "保存", action: #selector(MainWindowController.saveDocument(_:)), key: "s", target: target)
        addItem(to: fileMenu, title: "另存为…", action: #selector(MainWindowController.saveDocumentAs(_:)), key: "s", modifiers: [.command, .shift], target: target)
        fileMenu.addItem(.separator())
        fileMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        let findItem = editMenu.addItem(withTitle: "查找…", action: #selector(NSTextView.performFindPanelAction(_:)), keyEquivalent: "f")
        findItem.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        let formatMenuItem = NSMenuItem()
        let formatMenu = NSMenu(title: "格式")
        addItem(to: formatMenu, title: "一级标题", action: #selector(MainWindowController.formatHeading1(_:)), key: "1", target: target)
        addItem(to: formatMenu, title: "二级标题", action: #selector(MainWindowController.formatHeading2(_:)), key: "2", target: target)
        addItem(to: formatMenu, title: "三级标题", action: #selector(MainWindowController.formatHeading3(_:)), key: "3", target: target)
        addItem(to: formatMenu, title: "四级标题", action: #selector(MainWindowController.formatHeading4(_:)), key: "4", target: target)
        addItem(to: formatMenu, title: "五级标题", action: #selector(MainWindowController.formatHeading5(_:)), key: "5", target: target)
        addItem(to: formatMenu, title: "六级标题", action: #selector(MainWindowController.formatHeading6(_:)), key: "6", target: target)
        addItem(to: formatMenu, title: "正文段落", action: #selector(MainWindowController.formatParagraph(_:)), key: "0", target: target)
        formatMenu.addItem(.separator())
        addItem(to: formatMenu, title: "加粗", action: #selector(MainWindowController.formatBold(_:)), key: "b", target: target)
        addItem(to: formatMenu, title: "斜体", action: #selector(MainWindowController.formatItalic(_:)), key: "i", target: target)
        addItem(to: formatMenu, title: "删除线", action: #selector(MainWindowController.formatStrikethrough(_:)), key: "x", modifiers: [.command, .shift], target: target)
        addItem(to: formatMenu, title: "行内代码", action: #selector(MainWindowController.formatInlineCode(_:)), key: "e", target: target)
        addItem(to: formatMenu, title: "引用", action: #selector(MainWindowController.formatBlockquote(_:)), key: "q", modifiers: [.command, .shift], target: target)
        addItem(to: formatMenu, title: "插入链接", action: #selector(MainWindowController.formatLink(_:)), key: "k", target: target)
        formatMenuItem.submenu = formatMenu
        mainMenu.addItem(formatMenuItem)

        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: "视图")
        addItem(to: viewMenu, title: "切换侧边栏", action: #selector(MainWindowController.toggleSidebar(_:)), key: "l", modifiers: [.command, .shift], target: target)
        addItem(to: viewMenu, title: "纯源码模式", action: #selector(MainWindowController.toggleSourceMode(_:)), key: "/", target: target)
        viewMenu.addItem(.separator())
        addItem(to: viewMenu, title: "打字机模式", action: #selector(MainWindowController.toggleTypewriterMode(_:)), key: "t", modifiers: [.command, .shift], target: target)
        addItem(to: viewMenu, title: "专注模式", action: #selector(MainWindowController.toggleFocusMode(_:)), key: "f", modifiers: [.command, .shift], target: target)
        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)
        NSApp?.windowsMenu = windowMenu

        return mainMenu
    }

    private static func addItem(
        to menu: NSMenu,
        title: String,
        action: Selector,
        key: String,
        modifiers: NSEvent.ModifierFlags = [.command],
        target: AnyObject
    ) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        menu.addItem(item)
    }
}
