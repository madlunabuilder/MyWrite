import Foundation

public final class FileTreeNode {
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public var children: [FileTreeNode]

    public init(url: URL, name: String, isDirectory: Bool, children: [FileTreeNode] = []) {
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.children = children
    }

    public static let supportedExtensions: Set<String> = ["md", "markdown", "mdown", "txt"]
    private static let ignoredNames: Set<String> = [".git", ".DS_Store", ".build", ".swiftpm", "node_modules", "DerivedData"]

    public static func buildTree(at rootURL: URL, maxDepth: Int = 8) -> [FileTreeNode] {
        scanDirectory(at: rootURL, depth: 0, maxDepth: maxDepth)
    }

    private static func scanDirectory(at url: URL, depth: Int, maxDepth: Int) -> [FileTreeNode] {
        guard depth <= maxDepth else { return [] }
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isHiddenKey]
        guard let items = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var folders: [FileTreeNode] = []
        var files: [FileTreeNode] = []

        for item in items {
            let name = item.lastPathComponent
            if ignoredNames.contains(name) || name.hasPrefix(".") {
                continue
            }
            let values = try? item.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory ?? false

            if isDir {
                let subChildren = scanDirectory(at: item, depth: depth + 1, maxDepth: maxDepth)
                folders.append(FileTreeNode(url: item, name: name, isDirectory: true, children: subChildren))
            } else {
                let ext = item.pathExtension.lowercased()
                if supportedExtensions.contains(ext) {
                    files.append(FileTreeNode(url: item, name: name, isDirectory: false))
                }
            }
        }

        folders.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        files.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return folders + files
    }
}
