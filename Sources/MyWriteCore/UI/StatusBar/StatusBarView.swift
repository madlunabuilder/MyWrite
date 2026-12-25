import AppKit

public final class StatusBarView: NSView {
    public var onToggleSourceMode: (() -> Void)?
    public var onToggleTypewriterMode: (() -> Void)?
    public var onToggleFocusMode: (() -> Void)?

    private let separator = NSBox()
    public let wordCountLabel = NSTextField(labelWithString: "0(0)")
    private let saveStatusLabel = NSTextField(labelWithString: "草稿")

    private let sourceModeButton = NSButton(title: "实时", target: nil, action: nil)
    private let typewriterButton = NSButton(title: "打字机", target: nil, action: nil)
    private let focusButton = NSButton(title: "专注", target: nil, action: nil)

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    public func updateWordCount(_ stats: WordCountStats) {
        wordCountLabel.stringValue = Self.formattedWordCount(stats)
    }

    public static func formattedWordCount(_ stats: WordCountStats) -> String {
        "\(stats.cjkCharacters)(\(stats.totalWithPunctuation))"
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

        wordCountLabel.toolTip = "正文字数(带标点符号的字数)"
        wordCountLabel.alignment = .center
        for label in [wordCountLabel, saveStatusLabel] {
            label.translatesAutoresizingMaskIntoConstraints = false
            label.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            label.textColor = NSColor.secondaryLabelColor
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }

        configureModeButton(sourceModeButton, toolTip: "切换纯源码模式 (⌘/)", action: #selector(sourceClicked))
        configureModeButton(typewriterButton, toolTip: "打字机模式：当前行始终居中 (⌘⇧T)", action: #selector(typewriterClicked))
        configureModeButton(focusButton, toolTip: "专注模式：淡化非当前段落 (⌘⇧F)", action: #selector(focusClicked))
        updateModes(isSourceMode: false, isTypewriterMode: false, isFocusMode: false)

        let rightStack = NSStackView(views: [focusButton, typewriterButton, sourceModeButton])
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightStack.orientation = .horizontal
        rightStack.spacing = 8
        rightStack.alignment = .centerY

        addSubview(separator)
        addSubview(saveStatusLabel)
        addSubview(wordCountLabel)
        addSubview(rightStack)

        let centerXConstraint = wordCountLabel.centerXAnchor.constraint(equalTo: centerXAnchor)
        centerXConstraint.priority = NSLayoutConstraint.Priority(740)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 28),

            separator.topAnchor.constraint(equalTo: topAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),

            saveStatusLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            saveStatusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),

            centerXConstraint,
            wordCountLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            wordCountLabel.leadingAnchor.constraint(greaterThanOrEqualTo: saveStatusLabel.trailingAnchor, constant: 10),
            wordCountLabel.trailingAnchor.constraint(lessThanOrEqualTo: rightStack.leadingAnchor, constant: -10),

            rightStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            rightStack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    private func configureModeButton(_ button: NSButton, toolTip: String, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.isBordered = false
        button.wantsLayer = true
        button.layer?.cornerRadius = 4
        button.toolTip = toolTip
        button.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        button.target = self
        button.action = action
    }

    private func styleModeButton(_ button: NSButton, active: Bool) {
        let accent = NSColor(calibratedRed: 0.851, green: 0.467, blue: 0.341, alpha: 1.0)
        let color = active ? accent : NSColor.secondaryLabelColor
        button.layer?.backgroundColor = active ? accent.withAlphaComponent(0.14).cgColor : NSColor.clear.cgColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: active ? .semibold : .regular),
            .foregroundColor: color
        ]
        button.attributedTitle = NSAttributedString(string: " \(button.title.trimmingCharacters(in: .whitespaces)) ", attributes: attrs)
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
