import AppKit

public final class AppDelegate: NSObject, NSApplicationDelegate {
    public private(set) var windowController: MainWindowController?
    private var pendingOpenURLs: [URL] = []

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        ensureMainWindow()

        let cliArgs = Array(CommandLine.arguments.dropFirst())
        for arg in cliArgs where !arg.hasPrefix("-") {
            let url = URL(fileURLWithPath: arg)
            if FileManager.default.fileExists(atPath: url.path) {
                pendingOpenURLs.append(url)
            }
        }
        if let first = pendingOpenURLs.first {
            windowController?.openURL(first)
            pendingOpenURLs.removeAll()
        }
    }

    public func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        if let controller = windowController {
            controller.showWindow(nil)
            controller.openURL(first)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            pendingOpenURLs.append(first)
        }
    }

    public func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        let url = URL(fileURLWithPath: filename)
        application(sender, open: [url])
        return true
    }

    public func application(_ sender: NSApplication, openFiles filenames: [String]) {
        let urls = filenames.map { URL(fileURLWithPath: $0) }
        application(sender, open: urls)
        sender.reply(toOpenOrPrint: .success)
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            ensureMainWindow()
        }
        return true
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func ensureMainWindow() {
        if let existing = windowController {
            existing.showWindow(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let controller = MainWindowController()
        self.windowController = controller
        NSApp.mainMenu = MenuBuilder.buildMainMenu(target: controller)
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
