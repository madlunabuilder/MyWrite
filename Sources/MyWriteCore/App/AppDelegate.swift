import AppKit

public final class AppDelegate: NSObject, NSApplicationDelegate {
    public private(set) var windowController: MainWindowController?
    private var pendingOpenURLs: [URL] = []

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        let controller = MainWindowController()
        self.windowController = controller
        NSApp.mainMenu = MenuBuilder.buildMainMenu(target: controller)
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)

        let cliArgs = Array(CommandLine.arguments.dropFirst())
        for arg in cliArgs where !arg.hasPrefix("-") {
            let url = URL(fileURLWithPath: arg)
            if FileManager.default.fileExists(atPath: url.path) {
                pendingOpenURLs.append(url)
            }
        }
        if let first = pendingOpenURLs.first {
            controller.openURL(first)
            pendingOpenURLs.removeAll()
        }
    }

    public func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        if let controller = windowController {
            controller.openURL(first)
        } else {
            pendingOpenURLs.append(first)
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
