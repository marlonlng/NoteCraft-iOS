import Foundation
import NoteCraftKit
import Testing
import UIKit
@testable import NoteCraft

@MainActor
struct TextDocumentTests {
    private func makeFile(_ data: Data, name: String) throws -> URL {
        let url = try TestSupport.makeTemporaryFolder().appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    private func open(_ url: URL, settings: EditorSettings = EditorSettings()) async -> TextDocument {
        let document = TextDocument(fileURL: url, settings: settings)
        nonisolated(unsafe) let opening = document
        #expect(await opening.open())
        return document
    }

    private func close(_ document: TextDocument) async {
        nonisolated(unsafe) let closing = document
        await closing.close()
    }

    @Test func readsEncodingLineEndingAndLanguage() async throws {
        let data = try #require("Grüße\r\nZweite Zeile\r\n".data(using: .windowsCP1252))
        let document = await open(try makeFile(data, name: "notes.txt"))
        #expect(document.encoding == .windows1252)
        #expect(document.lineEnding == .crlf)
        #expect(!document.hasMixedLineEndings)
        #expect(document.text == "Grüße\nZweite Zeile\n")
        #expect(document.language == .plainText)
        #expect(try document.encodedContents() == data)
        await close(document)
    }

    @Test func detectsMarkdownAndIndentation() async throws {
        let document = await open(try makeFile(Data("# Title\n\n- item\n    - nested\n".utf8), name: "readme.md"))
        #expect(document.language == LanguageCatalog.markdown)
        #expect(document.indentation.width == 4)
        document.setLanguage(LanguageCatalog.swift)
        #expect(document.language == LanguageCatalog.swift && document.isLanguageOverridden)
        document.setLanguage(nil)
        #expect(document.language == LanguageCatalog.markdown && !document.isLanguageOverridden)
        await close(document)
    }

    @Test func reportsMixedLineEndingsAndConvertsThem() async throws {
        let document = await open(try makeFile(Data("a\r\nb\nc\r\n".utf8), name: "mixed.txt"))
        #expect(document.hasMixedLineEndings)
        document.convert(to: .lf)
        #expect(document.lineEnding == .lf && !document.hasMixedLineEndings)
        #expect(document.hasUnsavedChanges)
        #expect(try document.encodedContents() == Data("a\nb\nc\n".utf8))
        await close(document)
    }

    @Test func convertsOnlyToEncodingsThatFitTheText() async throws {
        let document = await open(try makeFile(Data("Zoë 日本".utf8), name: "text.txt"))
        #expect(throws: TextEncodingError.self) {
            try document.convert(to: .isoLatin1)
        }
        #expect(document.encoding == .utf8)
        try document.convert(to: .utf16LittleEndian)
        #expect(document.encoding == .utf16LittleEndian)
        #expect(try document.encodedContents().prefix(2) == Data([0xFF, 0xFE]))
        await close(document)
    }

    @Test func reopensWithAnotherEncoding() async throws {
        let data = try #require("Ärger".data(using: .isoLatin1))
        let document = await open(try makeFile(data, name: "latin.txt"))
        try document.reopen(with: .macRoman)
        #expect(document.encoding == .macRoman)
        #expect(document.text != "Ärger")
        try document.reopen(with: .isoLatin1)
        #expect(document.text == "Ärger")
        await close(document)
    }

    @Test func savesTheEditorText() async throws {
        let url = try makeFile(Data("old".utf8), name: "save.txt")
        let document = await open(url)
        let editor = StubEditor(text: "new text")
        document.editor = editor
        let data = try #require(try document.contents(forType: "public.plain-text") as? Data)
        #expect(String(decoding: data, as: UTF8.self) == "new text")
        #expect(document.text == "new text")
        await close(document)
    }

    @Test func tellsTheEditorAboutReloads() async throws {
        let url = try makeFile(Data("first".utf8), name: "reload.txt")
        let document = await open(url)
        let editor = StubEditor(text: "first")
        document.editor = editor
        try document.load(fromContents: Data("second".utf8), ofType: nil)
        #expect(editor.reloads == 1)
        #expect(document.text == "second")
        await close(document)
    }

    @Test func refusesBinaryFiles() throws {
        let document = TextDocument(fileURL: URL(fileURLWithPath: "/tmp/image.png"), settings: EditorSettings())
        #expect(throws: TextEncodingError.self) {
            try document.load(fromContents: Data([0x89, 0x50, 0x4E, 0x47, 0x00, 0x00, 0x00, 0x0D]), ofType: nil)
        }
        let error = TextEncodingError.binaryContent
        #expect(error.errorDescription == L10n.Errors.binaryFileTitle)
        #expect(error.recoverySuggestion == L10n.Errors.binaryFileMessage)
        #expect(TextEncodingError.undecodable(encoding: .utf8).recoverySuggestion == L10n.Errors.undecodableRecovery)
        let unrepresentable = TextEncodingError.unrepresentableCharacter(character: "ë", line: 1, column: 3, encoding: .isoLatin1)
        #expect(unrepresentable.errorDescription?.contains("ë") == true)
        #expect(unrepresentable.recoverySuggestion == L10n.Errors.unrepresentableRecovery)
    }
}

@MainActor
final class StubEditor: TextDocumentEditor {
    var currentText: String
    var reloads = 0

    init(text: String) {
        currentText = text
    }

    func documentDidReload() {
        reloads += 1
    }
}
