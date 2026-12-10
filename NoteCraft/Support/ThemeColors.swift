import NoteCraftKit
import SwiftUI
import UIKit

extension HexColor {
    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    var color: Color {
        Color(uiColor: uiColor)
    }
}

extension EditorSettings {
    /// The editor font, falling back to the monospaced system font.
    var editorFont: UIFont {
        let size = CGFloat(fontSize)
        if fontName != EditorSettings.systemFontName, let font = UIFont(name: fontName, size: size) {
            return font
        }
        return UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// The theme for the given appearance, switching to a high-contrast theme when the system asks for more contrast.
    func resolvedTheme(for traits: UITraitCollection) -> Theme {
        let isDark = traits.userInterfaceStyle == .dark
        if traits.accessibilityContrast == .high {
            return isDark ? .highContrastDark : .highContrastLight
        }
        return theme(isDark: isDark)
    }
}
