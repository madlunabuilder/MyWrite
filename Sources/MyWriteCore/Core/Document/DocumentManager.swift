import Foundation

public final class DocumentManager {
    public private(set) var currentFileURL: URL?
    public private(set) var rootFolderURL: URL?
    public private(set) var rootNodes: [FileTreeNode] = []
    public private(set) var isDirty: Bool = false

    public var onFileTreeDidUpdate: (([FileTreeNode]) -> Void)?
    public var onSaveStateDidChange: ((Bool, URL?) -> Void)?

    private var autoSaveWorkItem: DispatchWorkItem?
    private let autoSaveDelay: TimeInterval
    private var folderWatcherSource: DispatchSourceFileSystemObject?
    private var folderWatcherFD: Int32 = -1

    public init(autoSaveDelay: TimeInterval = 1.5) {
        self.autoSaveDelay = autoSaveDelay
    }

    deinit {
        stopWatchingFolder()
    }

    public func openFile(at url: URL) throws -> String {
        cancelAutoSave()
        let content = try String(contentsOf: url, encoding: .utf8)
        currentFileURL = url
        isDirty = false
        onSaveStateDidChange?(false, url)
        return content
    }

    public func openFolder(at url: URL) {
        rootFolderURL = url
        reloadFileTree()
        startWatchingFolder(at: url)
    }

    public func reloadFileTree() {
        guard let root = rootFolderURL else {
            rootNodes = []
            onFileTreeDidUpdate?([])
            return
        }
        rootNodes = FileTreeNode.buildTree(at: root)
        onFileTreeDidUpdate?(rootNodes)
    }

    public func newUntitledDocument() {
        cancelAutoSave()
        currentFileURL = nil
        isDirty = false
        onSaveStateDidChange?(false, nil)
    }

    public func createNewFile(in directory: URL, baseName: String = "未命名") throws -> URL {
        let fm = FileManager.default
        var candidate = directory.appendingPathComponent("\(baseName).md")
        var suffix = 1
        while fm.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(baseName) \(suffix).md")
            suffix += 1
        }
        try "".write(to: candidate, atomically: true, encoding: .utf8)
        currentFileURL = candidate
        isDirty = false
        reloadFileTree()
        onSaveStateDidChange?(false, candidate)
        return candidate
    }

    public func markDirty(contentProvider: @escaping () -> String) {
        if !isDirty {
            isDirty = true
            onSaveStateDidChange?(true, currentFileURL)
        }
        guard currentFileURL != nil else { return }
        scheduleAutoSave(contentProvider: contentProvider)
    }

    public func save(content: String) throws {
        cancelAutoSave()
        guard let url = currentFileURL else { return }
        try content.write(to: url, atomically: true, encoding: .utf8)
        isDirty = false
        onSaveStateDidChange?(false, url)
    }

    public func saveAs(content: String, to url: URL) throws {
        cancelAutoSave()
        try content.write(to: url, atomically: true, encoding: .utf8)
        currentFileURL = url
        isDirty = false
        if let root = rootFolderURL, url.path.hasPrefix(root.path) {
            reloadFileTree()
        }
        onSaveStateDidChange?(false, url)
    }

    public func cancelAutoSave() {
        autoSaveWorkItem?.cancel()
        autoSaveWorkItem = nil
    }

    public func flushAutoSaveIfNeeded(content: String) {
        guard isDirty, currentFileURL != nil else { return }
        try? save(content: content)
    }

    private func scheduleAutoSave(contentProvider: @escaping () -> String) {
        autoSaveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.isDirty, self.currentFileURL != nil else { return }
            let text = contentProvider()
            try? self.save(content: text)
        }
        autoSaveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + autoSaveDelay, execute: item)
    }

    private func startWatchingFolder(at url: URL) {
        stopWatchingFolder()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        folderWatcherFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            self?.reloadFileTree()
        }
        source.setCancelHandler { [fd] in
            close(fd)
        }
        folderWatcherSource = source
        source.resume()
    }

    private func stopWatchingFolder() {
        folderWatcherSource?.cancel()
        folderWatcherSource = nil
        folderWatcherFD = -1
    }
}
