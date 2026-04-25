import Cocoa

class SearchBar: NSView {

    let textField = NSTextField()
    private let prevButton = NSButton()
    private let nextButton = NSButton()
    private let closeButton = NSButton()
    private let statusLabel = NSTextField(labelWithString: "")

    var onSearch: ((String, Bool) -> Void)?       // 回车 / 上下按钮触发，forward 表示方向
    var onQueryChanged: ((String) -> Void)?        // 输入变化时触发（重新建索引）
    var onClose: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.95).cgColor
        layer?.cornerRadius = 6
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.borderWidth = 0.5

        textField.placeholderString = "Find"
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.font = .systemFont(ofSize: 12)
        textField.delegate = self
        textField.target = self
        textField.action = #selector(textFieldEnter)
        textField.translatesAutoresizingMaskIntoConstraints = false

        configureButton(prevButton, symbol: "chevron.up", action: #selector(prevTapped))
        configureButton(nextButton, symbol: "chevron.down", action: #selector(nextTapped))
        configureButton(closeButton, symbol: "xmark", action: #selector(closeTapped))

        statusLabel.font = .systemFont(ofSize: 10)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.alignment = .right
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        addSubview(textField)
        addSubview(statusLabel)
        addSubview(prevButton)
        addSubview(nextButton)
        addSubview(closeButton)

        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
            textField.trailingAnchor.constraint(equalTo: statusLabel.leadingAnchor, constant: -6),

            statusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: prevButton.leadingAnchor, constant: -6),
            statusLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 40),

            prevButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            prevButton.trailingAnchor.constraint(equalTo: nextButton.leadingAnchor, constant: -2),
            prevButton.widthAnchor.constraint(equalToConstant: 22),
            prevButton.heightAnchor.constraint(equalToConstant: 22),

            nextButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            nextButton.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -2),
            nextButton.widthAnchor.constraint(equalToConstant: 22),
            nextButton.heightAnchor.constraint(equalToConstant: 22),

            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            closeButton.widthAnchor.constraint(equalToConstant: 22),
            closeButton.heightAnchor.constraint(equalToConstant: 22),
        ])
    }

    private func configureButton(_ button: NSButton, symbol: String, action: Selector) {
        if #available(macOS 11.0, *) {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        } else {
            button.title = symbol
        }
        button.bezelStyle = .recessed
        button.isBordered = false
        button.target = self
        button.action = action
        button.translatesAutoresizingMaskIntoConstraints = false
    }

    @objc private func textFieldEnter() {
        triggerSearch(forward: true)
    }

    @objc private func prevTapped() { triggerSearch(forward: false) }
    @objc private func nextTapped() { triggerSearch(forward: true) }
    @objc private func closeTapped() { onClose?() }

    func triggerSearch(forward: Bool) {
        onSearch?(textField.stringValue, forward)
    }

    func setStatus(matchCount: Int, currentIndex: Int) {
        if matchCount == 0 {
            if textField.stringValue.isEmpty {
                statusLabel.stringValue = ""
            } else {
                statusLabel.stringValue = "0 results"
                statusLabel.textColor = .systemRed
            }
        } else {
            statusLabel.stringValue = "\(currentIndex)/\(matchCount)"
            statusLabel.textColor = .secondaryLabelColor
        }
    }
}

extension SearchBar: NSTextFieldDelegate {
    func controlTextDidChange(_ obj: Notification) {
        onQueryChanged?(textField.stringValue)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            onClose?()
            return true
        }
        // Shift+Enter 上一项
        if commandSelector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) {
            triggerSearch(forward: false)
            return true
        }
        return false
    }
}
