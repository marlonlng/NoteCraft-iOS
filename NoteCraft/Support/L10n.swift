import Foundation
import NoteCraftKit

enum L10n {
    enum Common {
        static let ok = String(localized: "OK")
        static let done = String(localized: "Done")
    }

    enum Document {
        static let untitled = String(localized: "Untitled")
        static let cantCreate = String(localized: "The document can’t be created.")
        static let cantOpen = String(localized: "The document can’t be opened.")
        static let cantOpenMessage = String(localized: "The file may be damaged, or it isn’t a text file.")
    }

    enum Editor {
        static let textEditor = String(localized: "Text Editor")
        static let more = String(localized: "More")
        static let find = String(localized: "Find and Replace")
        static let share = String(localized: "Share")
        static let preview = String(localized: "Preview")
        static let encoding = String(localized: "Encoding")
        static let lineEnding = String(localized: "Line Ending")
        static let language = String(localized: "Language")
        static let detectAutomatically = String(localized: "Detect Automatically")
        static let mixedLineEndings = String(localized: "Mixed Line Endings")
        static let tab = String(localized: "Tab")
        static let hideKeyboard = String(localized: "Hide Keyboard")
        static let cantConvert = String(localized: "The encoding can’t be changed.")

        /// The command that switches to `layout`.
        static func markdownLayout(_ layout: MarkdownLayout) -> String {
            switch layout {
            case .editorAndPreview: String(localized: "Show Editor and Preview")
            case .previewOnly: String(localized: "Show Preview Only")
            case .editorOnly: String(localized: "Show Editor Only")
            }
        }
    }

    enum Errors {
        static func unrepresentableCharacter(character: Character?, line: Int, column: Int, encoding: String) -> String {
            if let character {
                return String(localized: "The character “\(String(character))” in line \(line), column \(column) can’t be saved in the \(encoding) encoding.")
            }
            return String(localized: "The document contains characters that can’t be saved in the \(encoding) encoding.")
        }

        static let unrepresentableRecovery = String(localized: "Choose a Unicode encoding such as UTF-8 under “More › Encoding”, or remove the character.")

        static func undecodable(encoding: String) -> String {
            String(localized: "The file isn’t valid in the \(encoding) encoding.")
        }

        static let undecodableRecovery = String(localized: "Choose another encoding under “More › Encoding”.")
        static let binaryFileTitle = String(localized: "The file can’t be opened as text.")
        static let binaryFileMessage = String(localized: "It seems to contain binary data, such as an image or a program.")
    }

    enum Settings {
        static let title = String(localized: "Settings")
        static let editorSection = String(localized: "Editor")
        static let fontSize = String(localized: "Font Size")
        static let autoIndents = String(localized: "Indent automatically")
        static let checksSpelling = String(localized: "Check spelling")
        static let themesSection = String(localized: "Themes")
        static let lightTheme = String(localized: "Light")
        static let darkTheme = String(localized: "Dark")
        static let themesHelp = String(localized: "NoteCraft switches automatically with the system appearance.")
        static let newDocumentsSection = String(localized: "New Documents")
        static let defaultEncoding = String(localized: "Encoding")
        static let defaultLineEnding = String(localized: "Line ending")
        static let markdownSection = String(localized: "Markdown")
        static let loadsExternalContent = String(localized: "Load images from the internet")
        static let loadsExternalContentHelp = String(localized: "Images from the internet tell their server your IP address.")
        static let rateApp = String(localized: "Rate NoteCraft on the App Store")

        static func points(_ size: Int) -> String {
            String(localized: "\(size) pt")
        }
    }
}
