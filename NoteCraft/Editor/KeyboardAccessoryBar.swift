import UIKit

/// The row above the keyboard with a tab key and the characters that code needs often but the keyboard hides.
final class KeyboardAccessoryBar: UIInputView {
    static let symbols = ["{", "}", "(", ")", "[", "]", "<", ">", "\"", "'", "=", ":", ";", "/", "\\", "|", "#", "*", "-", "_", "`", "$", "&", "~"]

    private weak var editor: EditorViewController?

    init(editor: EditorViewController) {
        self.editor = editor
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 48), inputViewStyle: .keyboard)
        allowsSelfSizing = true
        let tab = makeButton(title: "⇥", accessibilityLabel: L10n.Editor.tab) { [weak self] in
            self?.editor?.insertIndentation()
        }
        let keys = Self.symbols.map { symbol in
            makeButton(title: symbol, accessibilityLabel: symbol) { [weak self] in
                self?.editor?.textView.insertText(symbol)
            }
        }
        let row = UIStackView(arrangedSubviews: [tab] + keys)
        row.axis = .horizontal
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(row)
        let hide = makeButton(image: UIImage(systemName: "keyboard.chevron.compact.down"), accessibilityLabel: L10n.Editor.hideKeyboard) { [weak self] in
            self?.editor?.textView.resignFirstResponder()
        }
        hide.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)
        addSubview(hide)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            scroll.trailingAnchor.constraint(equalTo: hide.leadingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            scroll.heightAnchor.constraint(equalToConstant: 36),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            hide.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            hide.centerYAnchor.constraint(equalTo: scroll.centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func makeButton(title: String? = nil, image: UIImage? = nil, accessibilityLabel: String, action: @escaping () -> Void) -> UIButton {
        var configuration = UIButton.Configuration.gray()
        configuration.title = title
        configuration.image = image
        configuration.cornerStyle = .medium
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)
        configuration.attributedTitle = title.map {
            AttributedString($0, attributes: AttributeContainer([.font: UIFont.monospacedSystemFont(ofSize: 17, weight: .medium)]))
        }
        let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in action() })
        button.accessibilityLabel = accessibilityLabel
        return button
    }
}
