import NoteCraftKit
import UIKit

@MainActor
protocol TextDocumentEditor: AnyObject {
    /// The text in the editor, read when the document saves.
    var currentText: String { get }
    /// Shows text that was loaded again, for example after another device changed the file.
    func documentDidReload()
}

/// A plain text file with its encoding, line ending and language, mirroring the document of NoteCraft for the Mac.
///
/// UIDocument calls `load(fromContents:ofType:)` and `contents(forType:)` on the main queue.
@MainActor
final class TextDocument: UIDocument {
    private(set) var text = ""
    private(set) var encoding: TextEncoding
    private(set) var lineEnding: LineEnding
    private(set) var hasMixedLineEndings = false
    private(set) var language: Language = .plainText
    private(set) var isLanguageOverridden = false
    private(set) var indentation: Indentation
    private(set) var isLargeFile = false
    let settings: EditorSettings
    weak var editor: TextDocumentEditor?

    init(fileURL: URL, settings: EditorSettings) {
        self.settings = settings
        encoding = settings.defaultEncoding
        lineEnding = settings.defaultLineEnding
        indentation = settings.indentation
        super.init(fileURL: fileURL)
    }

    nonisolated override func load(fromContents contents: Any, ofType typeName: String?) throws {
        let data = (contents as? Data) ?? Data()
        nonisolated(unsafe) let document = self
        try MainActor.assumeIsolated {
            let decoded = try EncodingDetector(fallbackEncoding: document.settings.fallbackEncoding).decode(data)
            document.apply(decoded)
        }
    }

    nonisolated override func contents(forType typeName: String) throws -> Any {
        nonisolated(unsafe) let document = self
        let data: Data = try MainActor.assumeIsolated {
            if let editor = document.editor {
                document.text = editor.currentText
            }
            return try document.encodedContents()
        }
        return data
    }

    /// The bytes written to the file: the text with the document's line ending in the document's encoding.
    func encodedContents() throws -> Data {
        let output = LineEnding.normalize(settings.preparedForSaving(text), to: lineEnding)
        return try encoding.encode(output)
    }

    private func apply(_ decoded: DecodedText) {
        let detection = LineEnding.detect(in: decoded.text)
        let normalized = LineEnding.normalize(decoded.text, to: .lf)
        encoding = decoded.encoding
        lineEnding = detection.dominant ?? settings.defaultLineEnding
        hasMixedLineEndings = detection.isMixed
        isLargeFile = (normalized as NSString).length > settings.largeFileThreshold
        if !isLanguageOverridden {
            language = Language.detect(fileName: fileURL.lastPathComponent, content: normalized)
        }
        indentation = settings.detectsIndentation ? Indentation.detect(in: normalized) ?? settings.indentation : settings.indentation
        text = normalized
        editor?.documentDidReload()
    }

    /// Uses `encoding` from the next save on, after checking that every character can be represented.
    ///
    /// - Throws: `TextEncodingError.unrepresentableCharacter` naming the first character that doesn't fit.
    func convert(to encoding: TextEncoding) throws {
        guard encoding != self.encoding else { return }
        syncTextFromEditor()
        _ = try encoding.encode(text)
        self.encoding = encoding
        updateChangeCount(.done)
    }

    /// Uses `lineEnding` for every line from the next save on.
    func convert(to lineEnding: LineEnding) {
        guard lineEnding != self.lineEnding || hasMixedLineEndings else { return }
        self.lineEnding = lineEnding
        hasMixedLineEndings = false
        updateChangeCount(.done)
    }

    /// Reads the file again with `encoding`, discarding unsaved changes.
    ///
    /// - Throws: `TextEncodingError.undecodable` when the bytes are invalid in that encoding.
    func reopen(with encoding: TextEncoding) throws {
        let data = try Data(contentsOf: fileURL)
        apply(try EncodingDetector().decode(data, as: encoding))
        undoManager.removeAllActions()
        updateChangeCount(.done)
    }

    /// Sets the syntax language; `nil` returns to automatic detection.
    func setLanguage(_ language: Language?) {
        syncTextFromEditor()
        if let language {
            self.language = language
            isLanguageOverridden = true
        } else {
            isLanguageOverridden = false
            self.language = Language.detect(fileName: fileURL.lastPathComponent, content: text)
        }
    }

    /// Notes an edit, so the document saves itself.
    func textDidChange() {
        updateChangeCount(.done)
    }

    private func syncTextFromEditor() {
        if let editor {
            text = editor.currentText
        }
    }

    /// Keeps the newest version when iCloud reports versions from other devices that conflict with this one.
    func resolveConflicts() {
        guard documentState.contains(.inConflict),
              let others = NSFileVersion.unresolvedConflictVersionsOfItem(at: fileURL), !others.isEmpty else { return }
        let current = NSFileVersion.currentVersionOfItem(at: fileURL)
        let newest = others.max { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }
        if let newest, (newest.modificationDate ?? .distantPast) > (current?.modificationDate ?? .distantPast) {
            _ = try? newest.replaceItem(at: fileURL)
        }
        for version in others {
            version.isResolved = true
        }
        try? NSFileVersion.removeOtherVersionsOfItem(at: fileURL)
        revert(toContentsOf: fileURL)
    }
}
