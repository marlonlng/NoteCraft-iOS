import Foundation
import NoteCraftKit
import Observation

extension Notification.Name {
    static let editorSettingsDidChange = Notification.Name("NoteCraftEditorSettingsDidChange")
}

/// Keeps the editor settings in the user defaults and tells open editors about changes.
@MainActor
@Observable
final class SettingsStore {
    static let shared = SettingsStore()
    static let defaultsKey = "EditorSettings"

    @ObservationIgnored private let defaults: UserDefaults
    private var storedSettings: EditorSettings

    /// The settings, kept within their valid ranges; every change is saved and announced to open editors.
    var settings: EditorSettings {
        get { storedSettings }
        set {
            var clamped = newValue
            clamped.clamp()
            guard clamped != storedSettings else { return }
            storedSettings = clamped
            if let data = try? JSONEncoder().encode(clamped) {
                defaults.set(data, forKey: Self.defaultsKey)
            }
            NotificationCenter.default.post(name: .editorSettingsDidChange, object: self)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey), let stored = try? JSONDecoder().decode(EditorSettings.self, from: data) {
            storedSettings = stored
        } else {
            storedSettings = EditorSettings()
        }
    }
}
