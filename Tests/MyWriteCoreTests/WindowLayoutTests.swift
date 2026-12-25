import AppKit
import Foundation
import Testing
@testable import MyWriteCore

@Suite("WindowLayout")
struct WindowLayoutTests {
    @Test @MainActor func windowResizesFreelyAndSidebarWidthAdjusts() {
        let controller = MainWindowController()
        guard let window = controller.window else {
            Issue.record("Missing window")
            return
        }
        let splitVC = controller.splitViewController
        splitVC.view.layoutSubtreeIfNeeded()

        window.setContentSize(NSSize(width: 600, height: 420))
        splitVC.view.layoutSubtreeIfNeeded()
        #expect(abs(window.contentLayoutRect.width - 600) < 2)
        #expect(abs(window.contentLayoutRect.height - 420) < 40)

        window.setContentSize(NSSize(width: 1800, height: 1000))
        splitVC.view.layoutSubtreeIfNeeded()
        #expect(abs(window.contentLayoutRect.width - 1800) < 2)

        splitVC.setSidebarWidth(180)
        let w1 = splitVC.splitView.arrangedSubviews[0].frame.width
        #expect(abs(w1 - 180) < 2)

        splitVC.setSidebarWidth(340)
        let w2 = splitVC.splitView.arrangedSubviews[0].frame.width
        #expect(abs(w2 - 340) < 2)

        splitVC.setSidebarWidth(460)
        let w3 = splitVC.splitView.arrangedSubviews[0].frame.width
        #expect(abs(w3 - 460) < 2)

        window.setContentSize(NSSize(width: 2200, height: 1100))
        splitVC.view.layoutSubtreeIfNeeded()
        let sidebarAfterWiden = splitVC.splitView.arrangedSubviews[0].frame.width
        let editorAfterWiden = splitVC.splitView.arrangedSubviews[1].frame.width
        #expect(abs(sidebarAfterWiden - 460) < 5)
        #expect(editorAfterWiden > 1700)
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
