import NoteCraftKit
import UIKit
import UniformTypeIdentifiers

/// The start screen: the system document browser with iCloud Drive and the other locations of the Files app.
final class DocumentBrowserViewController: UIDocumentBrowserViewController, @preconcurrency UIDocumentBrowserViewControllerDelegate {
    static let contentTypes: [UTType] = [.plainText, .text, .sourceCode, .script, .shellScript, .json, .xml, .html, .commaSeparatedText, .yaml]
        + [UTType("net.daringfireball.markdown")].compactMap { $0 }

    let settingsStore: SettingsStore

    init(settingsStore: SettingsStore = .shared) {
        self.settingsStore = settingsStore
        super.init(forOpening: Self.contentTypes)
        delegate = self
        allowsDocumentCreation = true
        allowsPickingMultipleItems = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// An empty text file in a temporary folder that the browser moves to the chosen place as a new document.
    static func makeNewDocumentTemplate(fileManager: FileManager = .default) throws -> URL {
        let folder = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(L10n.Document.untitled).appendingPathExtension("txt")
        try Data().write(to: url)
        return url
    }

    func documentBrowser(
        _ controller: UIDocumentBrowserViewController,
        didRequestDocumentCreationWithHandler importHandler: @escaping (URL?, UIDocumentBrowserViewController.ImportMode) -> Void
    ) {
        guard let template = try? Self.makeNewDocumentTemplate() else {
            importHandler(nil, .none)
            return
        }
        importHandler(template, .move)
    }

    func documentBrowser(_ controller: UIDocumentBrowserViewController, didPickDocumentsAt documentURLs: [URL]) {
        guard let url = documentURLs.first else { return }
        presentDocument(at: url)
    }

    func documentBrowser(_ controller: UIDocumentBrowserViewController, didImportDocumentAt sourceURL: URL, toDestinationURL destinationURL: URL) {
        presentDocument(at: destinationURL)
    }

    func documentBrowser(_ controller: UIDocumentBrowserViewController, failedToImportDocumentAt documentURL: URL, error: Error?) {
        showError(title: L10n.Document.cantCreate, message: error?.localizedDescription)
    }

    /// Opens a file that another app handed over, such as a file tapped in the Files app.
    func open(_ context: UIOpenURLContext) {
        revealDocument(at: context.url, importIfNeeded: true) { [weak self] url, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let url {
                    self.presentDocument(at: url, openedFromOtherApp: true)
                } else {
                    self.showError(title: L10n.Document.cantOpen, message: error?.localizedDescription)
                }
            }
        }
    }

    /// Opens the file at `url` and shows it in the editor.
    func presentDocument(at url: URL, openedFromOtherApp: Bool = false, layout: MarkdownLayout? = nil) {
        let document = TextDocument(fileURL: url, settings: settingsStore.settings)
        nonisolated(unsafe) let opening = document
        Task {
            guard await opening.open() else {
                showError(title: L10n.Document.cantOpen, message: L10n.Document.cantOpenMessage)
                return
            }
            let editor = EditorViewController(document: document, settingsStore: settingsStore)
            editor.openedFromOtherApp = openedFromOtherApp
            editor.initialMarkdownLayout = layout
            let navigation = UINavigationController(rootViewController: editor)
            navigation.modalPresentationStyle = .fullScreen
            dismiss(animated: false)
            present(navigation, animated: true)
        }
    }

    private func showError(title: String, message: String?) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: L10n.Common.ok, style: .default))
        (presentedViewController ?? self).present(alert, animated: true)
    }
}
