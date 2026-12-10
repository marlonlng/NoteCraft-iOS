import Foundation
import NoteCraftKit
import Testing
import UIKit
@testable import NoteCraft

@MainActor
struct EditorTests {
    private struct Fixture {
        let document: TextDocument
        let editor: EditorViewController
        let window: UIWindow
    }

    private func makeEditor(
        _ text: String,
        fileName: String = "notes.txt",
        sizeClass: UIUserInterfaceSizeClass = .compact,
        configure: (inout EditorSettings) -> Void = { _ in }
    ) async throws -> Fixture {
        let url = try TestSupport.makeTemporaryFolder().appendingPathComponent(fileName)
        try Data(text.utf8).write(to: url)
        let store = SettingsStore(defaults: TestSupport.makeDefaults())
        configure(&store.settings)
        let document = TextDocument(fileURL: url, settings: store.settings)
        nonisolated(unsafe) let opening = document
        #expect(await opening.open())
        let editor = EditorViewController(document: document, settingsStore: store)
        editor.traitOverrides.horizontalSizeClass = sizeClass
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UINavigationController(rootViewController: editor)
        window.isHidden = false
        editor.loadViewIfNeeded()
        window.layoutIfNeeded()
        return Fixture(document: document, editor: editor, window: window)
    }

    @Test func showsTheDocumentWithItsAttributes() async throws {
        let fixture = try await makeEditor("let value = 1\n", fileName: "main.swift")
        let editor = fixture.editor
        #expect(editor.textView.text == "let value = 1\n")
        #expect(editor.currentText == "let value = 1\n")
        #expect(editor.navigationItem.title == "main.swift")
        #expect(editor.navigationItem.subtitle == "UTF-8 · LF · Swift")
        #expect(editor.textView.autocorrectionType == .no && editor.textView.smartQuotesType == .no)
        #expect(editor.textView.isFindInteractionEnabled)
        #expect(editor.textView.inputAccessoryView is KeyboardAccessoryBar)
        #expect(fixture.document.editor === editor)
        #expect(editor.navigationItem.rightBarButtonItems?.count == 1)
    }

    @Test func notesEditsSoTheDocumentSavesItself() async throws {
        let fixture = try await makeEditor("one")
        let textView = fixture.editor.textView
        textView.selectedRange = NSRange(location: 3, length: 0)
        textView.insertText(" two")
        fixture.editor.textViewDidChange(textView)
        #expect(fixture.document.hasUnsavedChanges)
        let data = try #require(try fixture.document.contents(forType: "public.plain-text") as? Data)
        #expect(String(decoding: data, as: UTF8.self) == "one two")
    }

    @Test func indentsNewLinesAndInsertsTabs() async throws {
        let fixture = try await makeEditor("    start")
        let editor = fixture.editor
        let textView = editor.textView
        textView.selectedRange = NSRange(location: 9, length: 0)
        #expect(!editor.textView(textView, shouldChangeTextIn: NSRange(location: 9, length: 0), replacementText: "\n"))
        #expect(textView.text == "    start\n    ")
        #expect(editor.textView(textView, shouldChangeTextIn: NSRange(location: 0, length: 0), replacementText: "x"))
        editor.insertIndentation()
        #expect(textView.text.hasSuffix("        "))
    }

    @Test func switchesMarkdownBetweenEditorAndPreviewWhenNarrow() async throws {
        let fixture = try await makeEditor("# Title\n", fileName: "readme.md")
        let editor = fixture.editor
        #expect(!editor.allowsSideBySide)
        #expect(editor.markdownLayout == .editorOnly)
        #expect(editor.navigationItem.rightBarButtonItems?.count == 2)
        editor.togglePreview()
        #expect(editor.markdownLayout == .previewOnly)
        #expect(editor.textView.isHidden)
        #expect(editor.preview?.renderedHTML.contains("<h1") == true)
        editor.togglePreview()
        #expect(editor.markdownLayout == .editorOnly)
        #expect(!editor.textView.isHidden)
        editor.setMarkdownLayout(.editorAndPreview)
        #expect(editor.markdownLayout == .previewOnly)
        editor.setMarkdownLayout(.editorOnly)
        fixture.document.setLanguage(LanguageCatalog.swift)
        editor.applyDocumentAttributes()
        editor.setMarkdownLayout(.previewOnly)
        #expect(editor.markdownLayout == .editorOnly)
        #expect(editor.navigationItem.rightBarButtonItems?.count == 1)
    }

    @Test func showsEditorAndPreviewSideBySideWhenWide() async throws {
        let fixture = try await makeEditor("# Title\n", fileName: "readme.md", sizeClass: .regular)
        let editor = fixture.editor
        #expect(editor.allowsSideBySide)
        #expect(editor.markdownLayout == .editorAndPreview)
        #expect(!editor.textView.isHidden && editor.preview?.view.isHidden == false)
        editor.togglePreview()
        #expect(editor.markdownLayout == .previewOnly)
        editor.togglePreview()
        #expect(editor.markdownLayout == .editorOnly)
        editor.togglePreview()
        #expect(editor.markdownLayout == .editorAndPreview)
    }

    @Test func opensWithTheRequestedLayout() async throws {
        let url = try TestSupport.makeTemporaryFolder().appendingPathComponent("plan.md")
        try Data("text".utf8).write(to: url)
        let document = TextDocument(fileURL: url, settings: EditorSettings())
        nonisolated(unsafe) let opening = document
        #expect(await opening.open())
        let editor = EditorViewController(document: document, settingsStore: SettingsStore(defaults: TestSupport.makeDefaults()))
        editor.initialMarkdownLayout = .previewOnly
        editor.loadViewIfNeeded()
        #expect(editor.markdownLayout == .previewOnly)
        #expect(MarkdownLayout.allCases.map(\.symbolName) == ["rectangle.split.2x1", "eye", "doc.plaintext"])
    }

    @Test func offersEncodingLineEndingAndLanguageInTheMenu() async throws {
        let fixture = try await makeEditor("text")
        let editor = fixture.editor
        let menu = editor.makeMenu()
        let titles = menu.children.flatMap { ($0 as? UIMenu)?.children ?? [] }.map(\.title)
        #expect(titles.contains(L10n.Editor.encoding))
        #expect(titles.contains(L10n.Editor.lineEnding))
        #expect(titles.contains(L10n.Editor.language))
        #expect(titles.contains(L10n.Settings.title))
        editor.convert(to: .utf16BigEndian)
        #expect(fixture.document.encoding == .utf16BigEndian)
        #expect(editor.navigationItem.subtitle?.hasPrefix("UTF-16 BE") == true)
    }

    @Test func reloadsTextFromTheDocument() async throws {
        let fixture = try await makeEditor("old")
        try fixture.document.load(fromContents: Data("new text".utf8), ofType: nil)
        #expect(fixture.editor.textView.text == "new text")
    }

    @Test func followsSettingsChanges() async throws {
        let fixture = try await makeEditor("text")
        fixture.editor.settingsStore.settings.fontSize = 20
        #expect(fixture.editor.textView.font?.pointSize == 20)
        fixture.editor.settingsStore.settings.checksSpelling = true
        #expect(fixture.editor.textView.spellCheckingType == .yes)
    }

    @Test func insertsSymbolsFromTheKeyboardBar() async throws {
        let fixture = try await makeEditor("")
        let bar = try #require(fixture.editor.textView.inputAccessoryView as? KeyboardAccessoryBar)
        let buttons = bar.allButtons
        #expect(buttons.count == KeyboardAccessoryBar.symbols.count + 2)
        buttons.first { $0.accessibilityLabel == "{" }?.sendActions(for: .primaryActionTriggered)
        buttons.first { $0.accessibilityLabel == L10n.Editor.tab }?.sendActions(for: .primaryActionTriggered)
        #expect(fixture.editor.textView.text == "{    ")
    }
}

extension UIView {
    /// Every button in the view and its subviews.
    var allButtons: [UIButton] {
        subviews.flatMap { ($0 as? UIButton).map { [$0] } ?? $0.allButtons }
    }
}
