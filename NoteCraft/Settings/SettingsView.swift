import NoteCraftKit
import SwiftUI

/// The settings for the editor, shared by all documents.
struct SettingsView: View {
    @Bindable var store: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.Settings.editorSection) {
                    Stepper(value: $store.settings.fontSize, in: 10...32, step: 1) {
                        LabeledContent(L10n.Settings.fontSize, value: L10n.Settings.points(Int(store.settings.fontSize)))
                    }
                    Toggle(L10n.Settings.autoIndents, isOn: $store.settings.autoIndents)
                    Toggle(L10n.Settings.checksSpelling, isOn: $store.settings.checksSpelling)
                }
                Section {
                    Picker(L10n.Settings.lightTheme, selection: $store.settings.lightThemeID) {
                        ForEach(Theme.all.filter { !$0.isDark }) { theme in
                            Text(theme.displayName).tag(theme.id)
                        }
                    }
                    Picker(L10n.Settings.darkTheme, selection: $store.settings.darkThemeID) {
                        ForEach(Theme.all.filter(\.isDark)) { theme in
                            Text(theme.displayName).tag(theme.id)
                        }
                    }
                } header: {
                    Text(L10n.Settings.themesSection)
                } footer: {
                    Text(L10n.Settings.themesHelp)
                }
                Section {
                    Picker(L10n.Settings.defaultEncoding, selection: $store.settings.defaultEncoding) {
                        ForEach(TextEncoding.allCases, id: \.self) { encoding in
                            Text(encoding.displayName).tag(encoding)
                        }
                    }
                    Picker(L10n.Settings.defaultLineEnding, selection: $store.settings.defaultLineEnding) {
                        ForEach(LineEnding.allCases, id: \.self) { lineEnding in
                            Text(lineEnding.displayName).tag(lineEnding)
                        }
                    }
                } header: {
                    Text(L10n.Settings.newDocumentsSection)
                }
                Section {
                    Toggle(L10n.Settings.loadsExternalContent, isOn: $store.settings.loadsExternalContent)
                } header: {
                    Text(L10n.Settings.markdownSection)
                } footer: {
                    Text(L10n.Settings.loadsExternalContentHelp)
                }
                Section {
                    Button(L10n.Settings.rateApp) {
                        openURL(ReviewTracker.writeReviewURL)
                    }
                }
            }
            .navigationTitle(L10n.Settings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.Common.done) { dismiss() }
                }
            }
        }
    }
}
