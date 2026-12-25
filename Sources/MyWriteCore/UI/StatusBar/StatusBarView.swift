import AppKit

public final class StatusBarView: NSView {
    public var onToggleSourceMode: (() -> Void)?
    public var onToggleTypewriterMode: (() -> Void)?
    public var onToggleFocusMode: (() -> Void)?

    private let separator = NSBox()
    private let cjkCountLabel = NSTextField(labelWithString: "中文 0 字")
    private let totalCountLabel = NSTextField(labelWithString: "含标点 0 字")
    private let saveStatusLabel = NSTextField(labelWithString: "草稿")

    private let sourceModeButton = NSButton(title: "实时", target: nil, action: nil)
    private let typewriterButton = NSButton(title: "打字机", target: nil, action: nil)
    private let focusButton = NSButton(title: "专注", target: nil, action: nil)

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    public func updateWordCount(_ stats: WordCountStats) {
        let cjkStr = Self.numberFormatter.string(from: NSNumber(value: stats.cjkCharacters)) ?? "\(stats.cjkCharacters)"
        let totalStr = Self.numberFormatter.string(from: NSNumber(value: stats.totalWithPunctuation)) ?? "\(stats.totalWithPunctuation)"
        cjkCountLabel.stringValue = "中文 \(cjkStr) 字"
        totalCountLabel.stringValue = "含标点 \(totalStr) 字"
    }

    public func updateSaveStatus(isDirty: Bool, fileURL: URL?) {
        if fileURL == nil {
            saveStatusLabel.stringValue = isDirty ? "未保存草稿" : "草稿"
        } else {
            saveStatusLabel.stringValue = isDirty ? "未保存" : "已保存"
        }
    }

    public func updateModes(isSourceMode: Bool, isTypewriterMode: Bool, isFocusMode: Bool) {
        sourceModeButton.title = isSourceMode ? "源码" : "实时"
        styleModeButton(sourceModeButton, active: isSourceMode)
        styleModeButton(typewriterButton, active: isTypewriterMode)
        styleModeButton(focusButton, active: isFocusMode)
    }

    public override var wantsUpdateLayer: Bool { true }

    public override func updateLayer() {
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    private func setupUI() {
        wantsLayer = true

        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false

        for label in [cjkCountLabel, totalCountLabel, saveStatusLabel] {
            label.translatesAutoresizingMaskIntoConstraints = false
            label.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            label.textColor = NSColor.secondaryLabelColor
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }

        configureModeButton(sourceModeButton, action: #selector(sourceClicked))
        configureModeButton(typewriterButton, action: #selector(typewriterClicked))
        configureModeButton(focusButton, action: #selector(focusClicked))
        updateModes(isSourceMode: false, isTypewriterMode: false, isFocusMode: false)

        let leftStack = NSStackView(views: [cjkCountLabel, totalCountLabel, saveStatusLabel])
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftStack.orientation = .horizontal
        leftStack.spacing = 14
        leftStack.alignment = .centerY

        let rightStack = NSStackView(views: [focusButton, typewriterButton, sourceModeButton])
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightStack.orientation = .horizontal
        rightStack.spacing = 8
        rightStack.alignment = .centerY

        addSubview(separator)
        addSubview(leftStack)
        addSubview(rightStack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),

            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),

            leftStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: rightStack.leadingAnchor, constant: -10),
            leftStack.centerYAnchor.constraint(equalTo: centerYAnchor),

            rightStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            rightStack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    private func configureModeButton(_ button: NSButton, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = false
        button.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        button.target = self
        button.action = action
    }

    private func styleModeButton(_ button: NSButton, active: Bool) {
        button.contentTintColor = active ? NSColor.controlAccentColor : NSColor.secondaryLabelColor
        let color = active ? NSColor.controlAccentColor : NSColor.secondaryLabelColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: active ? .semibold : .regular),
            .foregroundColor: color
        ]
        button.attributedTitle = NSAttributedString(string: button.title, attributes: attrs)
    }

    @objc private func sourceClicked() {
        onToggleSourceMode?()
    }

    @objc private func typewriterClicked() {
        onToggleTypewriterMode?()
    }

    @objc private func focusClicked() {
        onToggleFocusMode?()
    }
}
