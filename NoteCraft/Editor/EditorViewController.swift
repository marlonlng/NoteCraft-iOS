import NoteCraftKit
import UIKit

/// Edits one text document: a plain text view with syntax colors, find and replace, and for Markdown a preview.
final class EditorViewController: UIViewController {
    let document: TextDocument
    let settingsStore: SettingsStore
    let textView = UITextView(usingTextLayoutManager: false)
    /// Whether another app handed the document over, such as the Files app; NoteCraft then doesn't ask for a rating.
    var openedFromOtherApp = false
    /// The Markdown layout to start with; without it, wide windows open Markdown with the preview beside the text.
    var initialMarkdownLayout: MarkdownLayout?
    private(set) var highlighter: SyntaxHighlightController!
    private(set) var preview: MarkdownPreviewViewController?
    private(set) var theme: Theme = .paper
    private var stack: UIStackView!
    private var previewUpdateTask: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []

    init(document: TextDocument, settingsStore: SettingsStore = .shared) {
        self.document = document
        self.settingsStore = settingsStore
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    isolated deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    var settings: EditorSettings {
        settingsStore.settings
    }

    var isMarkdownDocument: Bool {
        document.language == LanguageCatalog.markdown
    }

    /// The layout on screen; without a preview it is the editor alone.
    private(set) var markdownLayout: MarkdownLayout = .editorOnly

    var isPreviewVisible: Bool {
        markdownLayout.showsPreview
    }

    /// Whether the window is wide enough for editor and preview side by side.
    var allowsSideBySide: Bool {
        traitCollection.horizontalSizeClass == .regular
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureTextView()
        stack = UIStackView(arrangedSubviews: [textView])
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
        highlighter = SyntaxHighlightController(textView: textView)
        textView.text = document.text
        document.editor = self
        configureNavigationItem()
        applySettings()
        applyDocumentAttributes()
        textView.selectedRange = NSRange(location: 0, length: 0)
        if let initialMarkdownLayout {
            setMarkdownLayout(initialMarkdownLayout)
        } else if settings.opensMarkdownPreview, allowsSideBySide {
            setMarkdownLayout(.editorAndPreview)
        }
        observeChanges()
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitAccessibilityContrast.self, UITraitHorizontalSizeClass.self]) { (controller: EditorViewController, _) in
            controller.applyTheme()
            controller.layoutPreview()
            controller.configureNavigationItem()
        }
    }

    private func configureTextView() {
        textView.delegate = self
        textView.textStorage.delegate = self
        textView.autocorrectionType = .no
        textView.autocapitalizationType = .none
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.inlinePredictionType = .no
        textView.writingToolsBehavior = .none
        textView.isFindInteractionEnabled = true
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 24, right: 8)
        textView.accessibilityLabel = L10n.Editor.textEditor
        textView.inputAccessoryView = KeyboardAccessoryBar(editor: self)
    }

    private func observeChanges() {
        observers.append(NotificationCenter.default.addObserver(forName: .editorSettingsDidChange, object: settingsStore, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.applySettings()
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: UIDocument.stateChangedNotification, object: document, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.documentStateDidChange()
            }
        })
    }

    /// Applies spelling, font and theme from the settings.
    func applySettings() {
        textView.spellCheckingType = settings.checksSpelling ? .yes : .no
        textView.font = settings.editorFont
        applyTheme()
        refreshPreview()
    }

    /// Applies the language, the large-file mode and the subtitle of the document.
    func applyDocumentAttributes() {
        highlighter.isEnabled = !document.isLargeFile
        highlighter.language = document.language
        updateSubtitle()
        configureNavigationItem()
        if !isMarkdownDocument {
            setMarkdownLayout(.editorOnly)
        }
    }

    /// The theme that matches the current appearance, applied to text, background and syntax colors.
    func applyTheme() {
        theme = settings.resolvedTheme(for: traitCollection)
        let background = theme.background.uiColor
        view.backgroundColor = background
        textView.backgroundColor = background
        textView.tintColor = UIColor.tintColor
        textView.typingAttributes = baseTextAttributes
        let storage = textView.textStorage
        let selection = textView.selectedRange
        storage.beginEditing()
        storage.setAttributes(baseTextAttributes, range: NSRange(location: 0, length: storage.length))
        storage.endEditing()
        textView.selectedRange = selection
        highlighter.theme = theme
        overrideUserInterfaceStyle = .unspecified
        refreshPreview()
    }

    var baseTextAttributes: [NSAttributedString.Key: Any] {
        let font = settings.editorFont
        let paragraph = NSMutableParagraphStyle()
        let spaceWidth = (" " as NSString).size(withAttributes: [.font: font]).width
        paragraph.tabStops = []
        paragraph.defaultTabInterval = spaceWidth * CGFloat(document.indentation.width)
        paragraph.lineHeightMultiple = CGFloat(settings.lineHeightMultiple)
        return [.font: font, .foregroundColor: theme.text.uiColor, .paragraphStyle: paragraph]
    }

    /// Shows encoding, line ending and language below the document name.
    func updateSubtitle() {
        let lineEnding = document.hasMixedLineEndings ? L10n.Editor.mixedLineEndings : document.lineEnding.shortName
        navigationItem.subtitle = [document.encoding.shortName, lineEnding, document.language.displayName].joined(separator: " · ")
    }

    private func documentStateDidChange() {
        if document.documentState.contains(.inConflict) {
            document.resolveConflicts()
        }
    }

    /// Saves and closes the document, then returns to the document browser.
    @objc func closeDocument() {
        previewUpdateTask?.cancel()
        nonisolated(unsafe) let closing = document
        let openedFromOtherApp = openedFromOtherApp
        Task {
            await closing.close()
            dismiss(animated: true)
            ReviewPrompt.shared.documentDidClose(openedFromOtherApp: openedFromOtherApp)
        }
    }

    /// Inserts the document's indentation unit at the caret.
    func insertIndentation() {
        textView.insertText(document.indentation.unit)
    }

    /// Shows the editor, the preview or both; in narrow windows editor and preview take turns.
    func setMarkdownLayout(_ layout: MarkdownLayout) {
        let layout = isMarkdownDocument ? layout : .editorOnly
        guard layout != markdownLayout else { return }
        markdownLayout = layout
        if layout.showsPreview {
            (preview ?? makePreview()).view.isHidden = false
            refreshPreview()
        } else {
            preview?.view.isHidden = true
        }
        layoutPreview()
        configureNavigationItem()
    }

    /// Switches to the next layout: editor and preview, then only the preview, then only the editor.
    @objc func togglePreview() {
        setMarkdownLayout(markdownLayout.next(allowsSideBySide: allowsSideBySide))
    }

    private func makePreview() -> MarkdownPreviewViewController {
        let preview = MarkdownPreviewViewController()
        addChild(preview)
        stack.addArrangedSubview(preview.view)
        preview.didMove(toParent: self)
        self.preview = preview
        return preview
    }

    private func layoutPreview() {
        if markdownLayout == .editorAndPreview, !allowsSideBySide {
            markdownLayout = .previewOnly
        }
        textView.isHidden = !markdownLayout.showsEditor
        if textView.isHidden {
            textView.resignFirstResponder()
        }
    }

    /// Renders the preview again shortly after the last change.
    func schedulePreviewUpdate() {
        guard isPreviewVisible else { return }
        previewUpdateTask?.cancel()
        previewUpdateTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            self?.refreshPreview()
        }
    }

    /// Renders the preview immediately with the current text and theme.
    func refreshPreview() {
        guard isPreviewVisible, let preview else { return }
        preview.display(text: textView.text, theme: theme, codeFontName: settings.fontName, loadsExternalImages: settings.loadsExternalContent)
    }
}

extension EditorViewController: UITextViewDelegate, NSTextStorageDelegate {
    nonisolated func textStorage(
        _ textStorage: NSTextStorage,
        didProcessEditing editedMask: NSTextStorage.EditActions,
        range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        MainActor.assumeIsolated {
            highlighter?.textDidChange(in: editedRange, changeInLength: delta)
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        document.textDidChange()
        schedulePreviewUpdate()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        highlighter?.colorVisibleText()
    }

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        guard text == "\n", settings.autoIndents else { return true }
        let lineBreak = document.indentation.lineBreak(at: range.location, in: textView.text as NSString)
        textView.replace(range, withText: lineBreak.text)
        return false
    }
}

extension EditorViewController: TextDocumentEditor {
    var currentText: String {
        textView.text
    }

    func documentDidReload() {
        guard isViewLoaded else { return }
        let selection = textView.selectedRange
        textView.text = document.text
        let length = (textView.text as NSString).length
        textView.selectedRange = NSRange(location: min(selection.location, length), length: 0)
        applyTheme()
        applyDocumentAttributes()
        highlighter.schedule(after: .zero)
        refreshPreview()
    }
}

extension UITextView {
    /// Replaces `range` with `text` through the input system, so undo and the delegate see the change.
    func replace(_ range: NSRange, withText text: String) {
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length),
              let textRange = textRange(from: start, to: end) else { return }
        replace(textRange, withText: text)
    }
}
