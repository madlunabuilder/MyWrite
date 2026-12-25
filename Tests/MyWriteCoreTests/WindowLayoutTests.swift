import AppKit
import Foundation
import Testing
@testable import MyWriteCore

@Suite("WindowLayout")
struct WindowLayoutTests {
    private func makeIsolatedPreferences() -> LayoutPreferences {
        let suiteName = "com.mywrite.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return LayoutPreferences(defaults: defaults)
    }

    @Test @MainActor func windowResizesFreelyAndSidebarWidthAdjustsWithoutClipping() {
        let prefs = makeIsolatedPreferences()
        let controller = MainWindowController(preferences: prefs)
        guard let window = controller.window else {
            Issue.record("Missing window")
            return
        }
        let splitVC = controller.splitViewController
        let editorVC = splitVC.editorViewController
        splitVC.view.layoutSubtreeIfNeeded()

        window.setContentSize(NSSize(width: 600, height: 420))
        splitVC.view.layoutSubtreeIfNeeded()
        #expect(abs(window.contentLayoutRect.width - 600) < 2)
        #expect(abs(window.contentLayoutRect.height - 420) < 40)

        window.setContentSize(NSSize(width: 1100, height: 740))
        splitVC.view.layoutSubtreeIfNeeded()
        splitVC.setSidebarWidth(180)
        splitVC.setSidebarWidth(460)
        editorVC.view.layoutSubtreeIfNeeded()

        let clipBounds = editorVC.scrollView.contentView.bounds
        #expect(clipBounds.origin.x == 0)
        #expect(editorVC.textView.frame.origin.x == 0)
        #expect(abs(editorVC.textView.frame.width - clipBounds.width) < 2)
        #expect(editorVC.textContainer.containerSize.width <= clipBounds.width - 55)

        window.setContentSize(NSSize(width: 2200, height: 1100))
        splitVC.view.layoutSubtreeIfNeeded()
        let sidebarAfterWiden = splitVC.splitView.arrangedSubviews[0].frame.width
        let editorAfterWiden = splitVC.splitView.arrangedSubviews[1].frame.width
        #expect(abs(sidebarAfterWiden - 460) < 5)
        #expect(editorAfterWiden > 1700)
    }

    @Test @MainActor func layoutPreferencesPersistWindowSizeAndSidebarWidth() {
        let prefs = makeIsolatedPreferences()
        let savedWindowFrame = NSRect(x: 120, y: 120, width: 1280, height: 820)
        prefs.windowFrame = savedWindowFrame
        prefs.sidebarWidth = 310
        prefs.isSidebarCollapsed = false
        prefs.isFocusMode = true

        let restored = MainWindowController(preferences: prefs)
        guard let window = restored.window else {
            Issue.record("Missing window")
            return
        }
        restored.splitViewController.view.layoutSubtreeIfNeeded()

        #expect(abs(window.frame.width - 1280) < 2 || window.frame.width <= (NSScreen.main?.visibleFrame.width ?? 1280))
        #expect(abs(restored.splitViewController.splitView.arrangedSubviews[0].frame.width - 310) < 3)
        #expect(restored.splitViewController.editorViewController.textView.isFocusMode)

        let statusBar = restored.splitViewController.editorViewController.statusBar
        statusBar.layoutSubtreeIfNeeded()
        let labelMidX = statusBar.wordCountLabel.frame.midX
        let barMidX = statusBar.bounds.midX
        #expect(abs(labelMidX - barMidX) < 3)
    }

    @Test func readTextFileSupportsGB18030Fallback() throws {
        let fm = FileManager.default
        let tempFile = fm.temporaryDirectory.appendingPathComponent("gb18030-\(UUID().uuidString).md")
        defer { try? fm.removeItem(at: tempFile) }

        let text = "# 中文标题\n这是 GB18030 编码测试。"
        let encRaw = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        )
        let data = try #require(text.data(using: String.Encoding(rawValue: encRaw)))
        try data.write(to: tempFile)

        let loaded = try DocumentManager.readTextFile(at: tempFile)
        #expect(loaded == text)
    }
}
