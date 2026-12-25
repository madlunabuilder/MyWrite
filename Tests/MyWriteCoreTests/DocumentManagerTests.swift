import Foundation
import Testing
@testable import MyWriteCore

@Suite("DocumentManager")
struct DocumentManagerTests {
    @Test func createSaveOpenAndBuildFileTree() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("MyWriteTests-\(UUID().uuidString)")
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        let subDir = tempDir.appendingPathComponent("第一卷")
        try fm.createDirectory(at: subDir, withIntermediateDirectories: true)
        try "# 第二章".write(to: subDir.appendingPathComponent("第2章.md"), atomically: true, encoding: .utf8)
        try "# 第十章".write(to: subDir.appendingPathComponent("第10章.md"), atomically: true, encoding: .utf8)
        try "ignored".write(to: tempDir.appendingPathComponent(".hidden.md"), atomically: true, encoding: .utf8)
        try "ignored".write(to: tempDir.appendingPathComponent("image.png"), atomically: true, encoding: .utf8)

        let manager = DocumentManager(autoSaveDelay: 0.05)
        manager.openFolder(at: tempDir)

        #expect(manager.rootNodes.count == 1)
        #expect(manager.rootNodes[0].isDirectory)
        #expect(manager.rootNodes[0].name == "第一卷")
        #expect(manager.rootNodes[0].children.map(\.name) == ["第2章.md", "第10章.md"])

        let createdURL = try manager.createNewFile(in: tempDir, baseName: "新章")
        #expect(createdURL.lastPathComponent == "新章.md")
        try manager.save(content: "# 新章\n正文测试。")
        #expect(!manager.isDirty)

        let reopened = try manager.openFile(at: createdURL)
        #expect(reopened == "# 新章\n正文测试。")
    }
}
