import AppKit
import UniformTypeIdentifiers

public final class MainWindowController: NSWindowController, NSWindowDelegate {
    public let preferences: LayoutPreferences
    public let splitViewController: MainSplitViewController
    public let documentManager = DocumentManager()

    private static let welcomeMarkdown = """
    # 欢迎使用 MyWrite

    MyWrite 是一款轻量、极速的 macOS 原生 Markdown 写作软件，专为**网文写作**与**微信公众号写作**打磨。

    ## 核心特性

    - **Typora 风格单栏实时渲染**：光标离开后自动隐藏语法标记，移入即可淡色显示源码
    - *极致流畅*：基于 AppKit + TextKit 1 与段落级增量解析，长篇万字文档零延迟输入
    - ~~告别卡顿~~：中文输入法组合态自动保护，拼音上屏不吞字、不抖动
    - 支持 `行内代码` 与 [Markdown 链接](https://daringfireball.net/projects/markdown/)

    > 专注文字本身，剩下的交给 MyWrite。

    ---

    ### 常用快捷键

    1. `Cmd + /` 切换纯源码模式
    2. `Cmd + Shift + L` 收起或展开左侧栏
    3. `Cmd + 1 ~ 6` 切换标题级别，`Cmd + B` 加粗，`Cmd + I` 斜体，`Cmd + Shift + Q` 引用
    4. `Cmd + Shift + T` 打字机模式，`Cmd + Shift + F` 专注模式

    ```swift
    let editor = "MyWrite v0.1 MVP"
    print(editor)
    ```
    """

    public init(preferences: LayoutPreferences = LayoutPreferences()) {
        self.preferences = preferences
        self.splitViewController = MainSplitViewController(preferences: preferences)

        let defaultRect = NSRect(x: 0, y: 0, width: 1120, height: 740)
        let window = NSWindow(
            contentRect: defaultRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "MyWrite"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.minSize = NSSize(width: 520, height: 380)
        window.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        window.contentViewController = splitViewController

        if let savedFrame = preferences.windowFrame {
            let clamped = Self.clampedFrameToVisibleScreen(savedFrame)
            window.setFrame(clamped, display: false)
        } else {
            window.setContentSize(defaultRect.size)
            window.center()
        }

        super.init(window: window)
        window.delegate = self
        bindControllers()
        restorePreferences()
        loadInitialDocument()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public func openURL(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }

        if isDir.boolValue {
            documentManager.openFolder(at: url)
            splitViewController.sidebarViewController.selectTab(.files)
            updateWindowTitle()
            return
        }

        documentManager.flushAutoSaveIfNeeded(content: splitViewController.editorViewController.textView.string)
        do {
            let content = try documentManager.openFile(at: url)
            splitViewController.editorViewController.loadMarkdown(content)
            if documentManager.rootFolderURL == nil {
                documentManager.openFolder(at: url.deletingLastPathComponent())
            }
            updateWindowTitle()
        } catch {
            presentErrorAlert(title: "无法打开文件", error: error)
        }
    }

    private func bindControllers() {
        let sidebar = splitViewController.sidebarViewController
        let editor = splitViewController.editorViewController

        documentManager.onFileTreeDidUpdate = { nodes in
            sidebar.updateFileTree(nodes)
        }
        documentManager.onSaveStateDidChange = { [weak self] isDirty, url in
            editor.updateSaveStatus(isDirty: isDirty, fileURL: url)
            self?.updateWindowTitle()
        }

        editor.onOutlineDidChange = { items in
            sidebar.updateOutline(items)
        }
        editor.onDocumentEdited = { [weak self] in
            guard let self else { return }
            self.documentManager.markDirty { [weak self] in
                self?.splitViewController.editorViewController.textView.string ?? ""
            }
        }
        editor.onModeDidChange = { [weak self] isSource, isTypewriter, isFocus in
            guard let self else { return }
            self.preferences.isSourceMode = isSource
            self.preferences.isTypewriterMode = isTypewriter
            self.preferences.isFocusMode = isFocus
        }

        sidebar.onSelectFile = { [weak self] url in
            self?.openURL(url)
        }
        sidebar.onSelectOutlineItem = { [weak self] item in
            self?.splitViewController.editorViewController.textView.jumpToRange(item.range)
        }
        sidebar.onRequestOpenFolder = { [weak self] in
            self?.openFolder(nil)
        }
        sidebar.onRequestNewFile = { [weak self] in
            self?.newDocument(nil)
        }
        sidebar.onTabDidChange = { [weak self] tab in
            self?.preferences.sidebarTabRawValue = tab.rawValue
        }
    }

    private func restorePreferences() {
        if let tab = SidebarViewController.Tab(rawValue: preferences.sidebarTabRawValue) {
            splitViewController.sidebarViewController.selectTab(tab)
        }
        let tv = splitViewController.editorViewController.textView
        tv.isSourceMode = preferences.isSourceMode
        tv.isTypewriterMode = preferences.isTypewriterMode
        tv.isFocusMode = preferences.isFocusMode
        splitViewController.applyRestoredLayoutIfNeeded()
    }

    private func persistWindowFrame() {
        guard let frame = window?.frame else { return }
        preferences.windowFrame = frame
    }

    private static func clampedFrameToVisibleScreen(_ frame: NSRect) -> NSRect {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return frame }
        let targetScreen = screens.first { $0.visibleFrame.intersects(frame) } ?? NSScreen.main ?? screens[0]
        let visible = targetScreen.visibleFrame
        let width = min(max(520, frame.width), visible.width)
        let height = min(max(380, frame.height), visible.height)
        let x = max(visible.minX, min(frame.origin.x, visible.maxX - width))
        let y = max(visible.minY, min(frame.origin.y, visible.maxY - height))
        return NSRect(x: x, y: y, width: width, height: height)
    }

    public func windowDidResize(_ notification: Notification) {
        persistWindowFrame()
    }

    public func windowDidMove(_ notification: Notification) {
        persistWindowFrame()
    }

    public func windowWillClose(_ notification: Notification) {
        persistWindowFrame()
    }

    private func loadInitialDocument() {
        splitViewController.editorViewController.loadMarkdown(Self.welcomeMarkdown)
        splitViewController.editorViewController.updateSaveStatus(isDirty: false, fileURL: nil)
        updateWindowTitle()
    }

    private func updateWindowTitle() {
        let name = documentManager.currentFileURL?.lastPathComponent ?? "未命名"
        window?.title = documentManager.isDirty ? "\(name) — 已编辑" : name
        window?.isDocumentEdited = documentManager.isDirty
    }

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        if documentManager.currentFileURL != nil {
            documentManager.flushAutoSaveIfNeeded(content: splitViewController.editorViewController.textView.string)
            return true
        }
        if documentManager.isDirty {
            let alert = NSAlert()
            alert.messageText = "是否保存当前文档？"
            alert.informativeText = "未保存的更改将在关闭后丢失。"
            alert.addButton(withTitle: "保存")
            alert.addButton(withTitle: "不保存")
            alert.addButton(withTitle: "取消")
            let response = alert.runModal()
            if response == .alertFirstButtonReturn {
                saveDocumentAs(nil)
                return !documentManager.isDirty
            } else if response == .alertThirdButtonReturn {
                return false
            }
        }
        return true
    }

    private func presentErrorAlert(title: String, error: Error) {
        let alert = NSAlert(error: error)
        alert.messageText = title
        alert.runModal()
    }

    @objc public func newDocument(_ sender: Any?) {
        documentManager.flushAutoSaveIfNeeded(content: splitViewController.editorViewController.textView.string)
        if let root = documentManager.rootFolderURL {
            do {
                _ = try documentManager.createNewFile(in: root)
                splitViewController.editorViewController.loadMarkdown("")
                updateWindowTitle()
                window?.makeFirstResponder(splitViewController.editorViewController.textView)
            } catch {
                presentErrorAlert(title: "无法新建文件", error: error)
            }
        } else {
            documentManager.newUntitledDocument()
            splitViewController.editorViewController.loadMarkdown("")
            updateWindowTitle()
            window?.makeFirstResponder(splitViewController.editorViewController.textView)
        }
    }

    @objc public func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.plainText, UTType(filenameExtension: "md") ?? .plainText, UTType(filenameExtension: "markdown") ?? .plainText]
        if panel.runModal() == .OK, let url = panel.url {
            openURL(url)
        }
    }

    @objc public func openFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            openURL(url)
        }
    }

    @objc public func saveDocument(_ sender: Any?) {
        let content = splitViewController.editorViewController.textView.string
        if documentManager.currentFileURL != nil {
            do {
                try documentManager.save(content: content)
            } catch {
                presentErrorAlert(title: "保存失败", error: error)
            }
        } else {
            saveDocumentAs(sender)
        }
    }

    @objc public func saveDocumentAs(_ sender: Any?) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = documentManager.currentFileURL?.lastPathComponent ?? "未命名.md"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        if let root = documentManager.rootFolderURL {
            panel.directoryURL = root
        }
        if panel.runModal() == .OK, let url = panel.url {
            let content = splitViewController.editorViewController.textView.string
            do {
                try documentManager.saveAs(content: content, to: url)
            } catch {
                presentErrorAlert(title: "保存失败", error: error)
            }
        }
    }

    @objc public func toggleSidebar(_ sender: Any?) {
        splitViewController.toggleSidebar()
    }

    @objc public func toggleSourceMode(_ sender: Any?) {
        let tv = splitViewController.editorViewController.textView
        tv.toggleSourceMode()
        preferences.isSourceMode = tv.isSourceMode
    }

    @objc public func toggleTypewriterMode(_ sender: Any?) {
        let tv = splitViewController.editorViewController.textView
        tv.toggleTypewriterMode()
        preferences.isTypewriterMode = tv.isTypewriterMode
    }

    @objc public func toggleFocusMode(_ sender: Any?) {
        let tv = splitViewController.editorViewController.textView
        tv.toggleFocusMode()
        preferences.isFocusMode = tv.isFocusMode
    }

    @objc public func formatHeading1(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 1) }
    @objc public func formatHeading2(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 2) }
    @objc public func formatHeading3(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 3) }
    @objc public func formatHeading4(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 4) }
    @objc public func formatHeading5(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 5) }
    @objc public func formatHeading6(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 6) }
    @objc public func formatParagraph(_ sender: Any?) { splitViewController.editorViewController.textView.applyHeading(level: 0) }
    @objc public func formatBold(_ sender: Any?) { splitViewController.editorViewController.textView.toggleBold() }
    @objc public func formatItalic(_ sender: Any?) { splitViewController.editorViewController.textView.toggleItalic() }
    @objc public func formatStrikethrough(_ sender: Any?) { splitViewController.editorViewController.textView.toggleStrikethrough() }
    @objc public func formatInlineCode(_ sender: Any?) { splitViewController.editorViewController.textView.toggleInlineCode() }
    @objc public func formatBlockquote(_ sender: Any?) { splitViewController.editorViewController.textView.toggleBlockquote() }
    @objc public func formatLink(_ sender: Any?) { splitViewController.editorViewController.textView.insertLink() }
}
