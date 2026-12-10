import Foundation
import NoteCraftKit
import SwiftUI
import Testing
import UIKit
@testable import NoteCraft

@MainActor
struct SyntaxHighlightTests {
    private func makeTextView(_ text: String) -> UITextView {
        let textView = UITextView(frame: CGRect(x: 0, y: 0, width: 390, height: 600), textContainer: nil)
        textView.text = text
        textView.font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        textView.layoutIfNeeded()
        return textView
    }

    private func color(at index: Int, in textView: UITextView) -> UIColor? {
        textView.textStorage.attribute(.foregroundColor, at: index, effectiveRange: nil) as? UIColor
    }

    @Test func colorsOnlyTheTextInView() async {
        let text = String(repeating: "let value = 1\n", count: 3000)
        let textView = makeTextView(text)
        let highlighter = SyntaxHighlightController(textView: textView)
        highlighter.theme = .paper
        highlighter.language = LanguageCatalog.swift
        await highlighter.waitUntilFinished()
        let keyword = Theme.paper.color(for: .keyword).uiColor
        #expect(color(at: 0, in: textView) == keyword)
        let last = (text as NSString).length - 14
        #expect(color(at: last, in: textView) != keyword)
        #expect(highlighter.coloredCharacters.count < (text as NSString).length / 10)
        textView.layoutManager.ensureLayout(for: textView.textContainer)
        let height = textView.layoutManager.usedRect(for: textView.textContainer).height
        textView.bounds.origin.y = max(0, height - textView.bounds.height)
        highlighter.colorVisibleText()
        #expect(color(at: last, in: textView) == keyword)
    }

    @Test func removesColorsForPlainTextAndMovesThemWithEdits() async {
        let textView = makeTextView("let a = 1\n")
        let highlighter = SyntaxHighlightController(textView: textView)
        highlighter.language = LanguageCatalog.swift
        await highlighter.waitUntilFinished()
        #expect(!highlighter.appliedTokens.isEmpty)
        textView.textStorage.replaceCharacters(in: NSRange(location: 0, length: 0), with: "x")
        highlighter.textDidChange(in: NSRange(location: 0, length: 1), changeInLength: 1)
        #expect(highlighter.coloredCharacters.contains(1))
        #expect(!highlighter.coloredCharacters.contains(0))
        highlighter.isEnabled = false
        #expect(highlighter.appliedTokens.isEmpty)
        #expect(highlighter.coloredCharacters.isEmpty)
        #expect(color(at: 1, in: textView) == Theme.paper.text.uiColor)
    }
}

@MainActor
struct PreviewTests {
    @Test func rendersMarkdownAndOpensWebLinksOutside() {
        let preview = MarkdownPreviewViewController()
        var opened: [URL] = []
        preview.openURL = { opened.append($0) }
        preview.display(text: "# Title\n\n[Site](https://example.com)", theme: .graphite, codeFontName: "", loadsExternalImages: false)
        #expect(preview.renderedHTML.contains("<h1"))
        #expect(preview.renderedHTML.contains("img-src notecraft: data:;"))
        #expect(preview.webView.accessibilityLabel == L10n.Editor.preview)
        preview.handleMessage(["type": "link", "href": "https://example.com"])
        preview.handleMessage(["type": "link", "href": "notes.md"])
        preview.handleMessage(["type": "scroll", "line": 3])
        #expect(opened == [URL(string: "https://example.com")!])
        #expect(MarkdownPreviewViewController.externalURL(for: "www.example.com") == URL(string: "https://www.example.com"))
        #expect(MarkdownPreviewViewController.externalURL(for: "mailto:a@example.com") != nil)
        #expect(MarkdownPreviewViewController.externalURL(for: "../file.md") == nil)
    }
}

@MainActor
struct SettingsTests {
    @Test func storesSettingsAndAnnouncesChanges() {
        let defaults = TestSupport.makeDefaults()
        let store = SettingsStore(defaults: defaults)
        nonisolated(unsafe) var notifications = 0
        let observer = NotificationCenter.default.addObserver(forName: .editorSettingsDidChange, object: store, queue: nil) { _ in
            notifications += 1
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        store.settings.fontSize = 18
        store.settings.fontSize = 18
        store.settings.fontSize = 200
        #expect(notifications == 2)
        #expect(store.settings.fontSize == EditorSettings.fontSizeRange.upperBound)
        #expect(SettingsStore(defaults: defaults).settings.fontSize == EditorSettings.fontSizeRange.upperBound)
    }

    @Test func drawsTheSettings() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        let controller = UIHostingController(rootView: SettingsView(store: SettingsStore(defaults: TestSupport.makeDefaults())))
        window.rootViewController = controller
        window.isHidden = false
        controller.view.layoutIfNeeded()
        let renderer = UIGraphicsImageRenderer(bounds: controller.view.bounds)
        _ = renderer.image { _ in controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true) }
        #expect(controller.view.bounds.width > 0)
        #expect(L10n.Settings.points(14) == "14 pt")
        window.isHidden = true
    }

    @Test func picksTheThemeForTheAppearance() {
        let settings = EditorSettings()
        #expect(settings.resolvedTheme(for: UITraitCollection(userInterfaceStyle: .light)).id == Theme.paper.id)
        #expect(settings.resolvedTheme(for: UITraitCollection(userInterfaceStyle: .dark)).id == Theme.graphite.id)
        let contrast = UITraitCollection { traits in
            traits.userInterfaceStyle = .dark
            traits.accessibilityContrast = .high
        }
        #expect(settings.resolvedTheme(for: contrast).id == Theme.highContrastDark.id)
        #expect(settings.editorFont.fontDescriptor.symbolicTraits.contains(.traitMonoSpace))
    }
}

@MainActor
struct ReviewPromptTests {
    private func makeDueTracker() -> ReviewTracker {
        let tracker = ReviewTracker(defaults: TestSupport.makeDefaults(), version: "9.9")
        let start = Date().addingTimeInterval(-10 * 86_400)
        for day in 0..<5 {
            tracker.recordUse(on: start.addingTimeInterval(Double(day) * 86_400))
        }
        return tracker
    }

    @Test func asksOnceAfterReturningToTheDocumentList() async throws {
        let prompt = ReviewPrompt(tracker: makeDueTracker())
        prompt.delay = .zero
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        var asked = 0
        prompt.quietScene = { scene }
        prompt.request = { _ in asked += 1 }
        prompt.documentDidClose(openedFromOtherApp: true)
        await prompt.waitUntilFinished()
        #expect(asked == 0)
        prompt.documentDidClose(openedFromOtherApp: false)
        await prompt.waitUntilFinished()
        #expect(asked == 1)
        prompt.documentDidClose(openedFromOtherApp: false)
        await prompt.waitUntilFinished()
        #expect(asked == 1)
    }

    @Test func waitsForAQuietMoment() {
        let prompt = ReviewPrompt(tracker: makeDueTracker())
        var asked = 0
        prompt.quietScene = { nil }
        prompt.request = { _ in asked += 1 }
        prompt.requestIfQuiet()
        #expect(asked == 0)
        #expect(prompt.tracker.isDue())
    }
}

@MainActor
struct FilesTests {
    @Test func writesTheDemoDocumentsInBothLanguages() throws {
        let folder = try TestSupport.makeTemporaryFolder()
        let english = try ScreenshotMode.writeDemoDocuments(to: folder, german: false)
        #expect(english.map(\.lastPathComponent) == ["response.json", "Meeting notes.txt", "Release checklist.md", "customers.csv", "nginx.conf", "server.log"])
        let customers = try Data(contentsOf: folder.appendingPathComponent("customers.csv"))
        #expect(try EncodingDetector().decode(customers).encoding == .windows1252)
        #expect(customers.contains(0x0D) && !customers.contains(0xC3))
        #expect(try Data(contentsOf: english[2]) == Data(ScreenshotMode.demoDocuments(german: false)[2].text.utf8))
        let german = ScreenshotMode.demoDocuments(german: true)
        #expect(german.map(\.name).contains("Release-Checkliste.md"))
        #expect(german.first { $0.name == "Release-Checkliste.md" }?.text.contains("Version **1.4**") == true)
        #expect(german.allSatisfy { !$0.text.hasPrefix(" ") && !$0.text.isEmpty })
        #expect(!ScreenshotMode.isActive)
        #expect(ScreenshotMode.appearance == .unspecified)
        #expect(ScreenshotMode.layout == nil)
    }

    @Test func createsEmptyNewDocumentsAndTheICloudFolder() throws {
        let template = try DocumentBrowserViewController.makeNewDocumentTemplate()
        #expect(template.lastPathComponent == L10n.Document.untitled + ".txt")
        #expect(try Data(contentsOf: template).isEmpty)
        let container = try TestSupport.makeTemporaryFolder()
        let documents = try #require(ICloudFolder.createDocumentsFolder(in: container))
        #expect(documents.lastPathComponent == "Documents")
        #expect(ICloudFolder.createDocumentsFolder(in: container) == documents)
        let file = container.appendingPathComponent("file")
        try Data().write(to: file)
        #expect(ICloudFolder.createDocumentsFolder(in: file) == nil)
        #expect(DocumentBrowserViewController.contentTypes.contains(.plainText))
    }

    @Test func createsNewDocumentsThroughTheBrowser() {
        let browser = DocumentBrowserViewController(settingsStore: SettingsStore(defaults: TestSupport.makeDefaults()))
        #expect(browser.allowsDocumentCreation && !browser.allowsPickingMultipleItems)
        var created: (URL?, UIDocumentBrowserViewController.ImportMode)?
        browser.documentBrowser(browser, didRequestDocumentCreationWithHandler: { url, mode in created = (url, mode) })
        #expect(created?.0?.pathExtension == "txt")
        #expect(created?.1 == .move)
    }

    @Test func showsTheNoteCraftFolderInICloudDrive() throws {
        let containers = try #require(Bundle.main.object(forInfoDictionaryKey: "NSUbiquitousContainers") as? [String: [String: Any]])
        #expect(Array(containers.keys) == ["iCloud.com.marlonlange.NoteCraft"])
        #expect(containers.values.first?["NSUbiquitousContainerName"] as? String == "NoteCraft")
        #expect(Bundle.main.object(forInfoDictionaryKey: "UISupportsDocumentBrowser") as? Bool == true)
    }
}
