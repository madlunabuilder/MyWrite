import AppKit

public final class EditorViewController: NSViewController {
    public let markdownStorage: MarkdownTextStorage
    public let markdownLayoutManager: MarkdownLayoutManager
    public let textContainer: NSTextContainer
    public let textView: MarkdownTextView
    public let scrollView = NSScrollView()
    public let statusBar = StatusBarView()

    public var onOutlineDidChange: (([OutlineItem]) -> Void)?
    public var onDocumentEdited: (() -> Void)?

    private var wordCountWorkItem: DispatchWorkItem?
    private let wordCountQueue = DispatchQueue(label: "com.mywrite.wordcount", qos: .userInitiated)
    private var frameObserver: NSObjectProtocol?

    public init() {
        let stack = MarkdownTextView.makeEditor()
        self.markdownStorage = stack.storage
        self.markdownLayoutManager = stack.layoutManager
        self.textContainer = stack.textContainer
        self.textView = stack.textView
        super.init(nibName: nil, bundle: nil)
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        if let observer = frameObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public override func loadView() {
        let container = EditorBackdropView()
        container.backdropColor = markdownStorage.theme.backgroundColor
        self.view = container
        setupUI()
        bindCallbacks()
    }

    public override func viewDidLayout() {
        super.viewDidLayout()
        textView.updateContainerInsets()
    }

    public func loadMarkdown(_ text: String) {
        textView.loadMarkdown(text)
        scheduleWordCount(immediate: true)
    }

    public func updateSaveStatus(isDirty: Bool, fileURL: URL?) {
        statusBar.updateSaveStatus(isDirty: isDirty, fileURL: fileURL)
    }

    private func setupUI() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = markdownStorage.theme.backgroundColor
        scrollView.documentView = textView

        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true

        statusBar.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(scrollView)
        view.addSubview(statusBar)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            statusBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        frameObserver = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: scrollView.contentView,
            queue: .main
        ) { [weak self] _ in
            self?.textView.updateContainerInsets()
        }
    }

    private func bindCallbacks() {
        markdownStorage.onOutlineDidChange = { [weak self] items in
            self?.onOutlineDidChange?(items)
        }

        textView.onDocumentEdited = { [weak self] in
            self?.scheduleWordCount(immediate: false)
            self?.onDocumentEdited?()
        }

        textView.onModeDidChange = { [weak self] in
            guard let self else { return }
            self.statusBar.updateModes(
                isSourceMode: self.textView.isSourceMode,
                isTypewriterMode: self.textView.isTypewriterMode,
                isFocusMode: self.textView.isFocusMode
            )
        }

        statusBar.onToggleSourceMode = { [weak self] in
            self?.textView.toggleSourceMode()
        }
        statusBar.onToggleTypewriterMode = { [weak self] in
            self?.textView.toggleTypewriterMode()
        }
        statusBar.onToggleFocusMode = { [weak self] in
            self?.textView.toggleFocusMode()
        }
    }

    private func scheduleWordCount(immediate: Bool) {
        wordCountWorkItem?.cancel()
        let snapshot = textView.string
        let item = DispatchWorkItem { [weak self] in
            let stats = WordCountEngine.count(markdown: snapshot)
            DispatchQueue.main.async { [weak self] in
                self?.statusBar.updateWordCount(stats)
            }
        }
        wordCountWorkItem = item
        if immediate {
            wordCountQueue.async(execute: item)
        } else {
            wordCountQueue.asyncAfter(deadline: .now() + 0.12, execute: item)
        }
    }
}

private final class EditorBackdropView: NSView {
    var backdropColor: NSColor = .textBackgroundColor {
        didSet { needsDisplay = true }
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = backdropColor.cgColor
    }
}
