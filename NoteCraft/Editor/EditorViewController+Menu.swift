import NoteCraftKit
import SwiftUI
import UIKit

extension EditorViewController {
    /// The close button, the preview button for Markdown and the menu with encoding, line ending, language and more.
    func configureNavigationItem() {
        navigationItem.title = document.fileURL.lastPathComponent
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.closeDocument()
        })
        var items = [UIBarButtonItem(image: UIImage(systemName: "ellipsis"), menu: makeMenu())]
        items.last?.accessibilityLabel = L10n.Editor.more
        if isMarkdownDocument {
            let preview = UIBarButtonItem(
                image: UIImage(systemName: markdownLayout.symbolName),
                primaryAction: UIAction { [weak self] _ in self?.togglePreview() }
            )
            preview.accessibilityLabel = L10n.Editor.markdownLayout(markdownLayout.next(allowsSideBySide: allowsSideBySide))
            items.append(preview)
        }
        navigationItem.rightBarButtonItems = items
    }

    func makeMenu() -> UIMenu {
        UIMenu(children: [
            UIMenu(options: .displayInline, children: [
                UIAction(title: L10n.Editor.find, image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
                    self?.textView.findInteraction?.presentFindNavigator(showingReplace: true)
                },
                UIAction(title: L10n.Editor.share, image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
                    self?.share()
                }
            ]),
            UIMenu(options: .displayInline, children: [makeEncodingMenu(), makeLineEndingMenu(), makeLanguageMenu()]),
            UIMenu(options: .displayInline, children: [
                UIAction(title: L10n.Settings.title, image: UIImage(systemName: "gearshape")) { [weak self] _ in
                    self?.showSettings()
                }
            ])
        ])
    }

    private func makeEncodingMenu() -> UIMenu {
        let groups = TextEncoding.menuGroups.map { group in
            UIMenu(options: .displayInline, children: group.map { encoding in
                UIAction(title: encoding.displayName, state: encoding == document.encoding ? .on : .off) { [weak self] _ in
                    self?.convert(to: encoding)
                }
            })
        }
        return UIMenu(title: L10n.Editor.encoding, subtitle: document.encoding.displayName, image: UIImage(systemName: "character.textbox"), children: groups)
    }

    private func makeLineEndingMenu() -> UIMenu {
        let actions = LineEnding.allCases.map { lineEnding in
            UIAction(title: lineEnding.displayName, state: lineEnding == document.lineEnding && !document.hasMixedLineEndings ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.document.convert(to: lineEnding)
                self.documentAttributesDidChange()
            }
        }
        return UIMenu(title: L10n.Editor.lineEnding, subtitle: document.lineEnding.displayName, image: UIImage(systemName: "return"), children: actions)
    }

    private func makeLanguageMenu() -> UIMenu {
        let automatic = UIAction(title: L10n.Editor.detectAutomatically, state: document.isLanguageOverridden ? .off : .on) { [weak self] _ in
            self?.setLanguage(nil)
        }
        let languages = ([Language.plainText] + LanguageCatalog.all.sorted { $0.name < $1.name }).map { language in
            UIAction(title: language.displayName, state: document.isLanguageOverridden && language == document.language ? .on : .off) { [weak self] _ in
                self?.setLanguage(language)
            }
        }
        return UIMenu(
            title: L10n.Editor.language,
            subtitle: document.language.displayName,
            image: UIImage(systemName: "chevron.left.forwardslash.chevron.right"),
            children: [UIMenu(options: .displayInline, children: [automatic]), UIMenu(options: .displayInline, children: languages)]
        )
    }

    private func setLanguage(_ language: Language?) {
        document.setLanguage(language)
        documentAttributesDidChange()
    }

    /// Uses `encoding` for the next save, or explains which character it can't represent.
    func convert(to encoding: TextEncoding) {
        do {
            try document.convert(to: encoding)
            documentAttributesDidChange()
        } catch {
            let localized = error as? LocalizedError
            let message = [localized?.errorDescription ?? error.localizedDescription, localized?.recoverySuggestion].compactMap { $0 }.joined(separator: " ")
            showAlert(title: L10n.Editor.cantConvert, message: message)
        }
    }

    private func documentAttributesDidChange() {
        applyDocumentAttributes()
        applyTheme()
    }

    private func share() {
        let controller = UIActivityViewController(activityItems: [document.fileURL], applicationActivities: nil)
        controller.popoverPresentationController?.sourceItem = navigationItem.rightBarButtonItems?.first
        present(controller, animated: true)
    }

    func showSettings() {
        let settings = UIHostingController(rootView: SettingsView(store: settingsStore))
        settings.modalPresentationStyle = .formSheet
        present(settings, animated: true)
    }

    func showAlert(title: String, message: String?) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.Common.ok, style: .default))
        present(alert, animated: true)
    }
}

extension MarkdownLayout {
    /// The symbol for the layout on screen.
    var symbolName: String {
        switch self {
        case .editorAndPreview: "rectangle.split.2x1"
        case .previewOnly: "eye"
        case .editorOnly: "doc.plaintext"
        }
    }
}
