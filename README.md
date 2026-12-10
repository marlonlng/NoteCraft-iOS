# NoteCraft for iPhone and iPad

The text editor from [NoteCraft for the Mac](https://github.com/marlonlng/NoteCraft), for iPhone and iPad. It opens plain text files wherever the Files app finds them and keeps their encoding and line endings. Documents in the NoteCraft folder in iCloud Drive are the same on all your devices.

## Highlights

- **Files app and iCloud Drive:** create and open text files in iCloud Drive, on the device or with other file providers. The NoteCraft folder in iCloud Drive is shared with NoteCraft for the Mac.
- **Encodings under control:** detection of UTF-8, UTF-16, byte order marks, declared charsets and legacy encodings; saving keeps encoding and line ending, and converting checks first that every character fits.
- **Line endings:** LF, CRLF and CR detection and conversion, with a note for mixed line endings.
- **Editing:** syntax colors for 32 languages, light, dark and high-contrast themes, find and replace, automatic indentation and a row above the keyboard with a tab key and the characters code needs.
- **Markdown:** syntax colors and a preview with GitHub Flavored Markdown; the preview button switches between editor and preview, and on iPad also shows both side by side.
- **Private:** no accounts, no tracking, no network access – except for images from the internet in the Markdown preview, and only when you allow it in the settings.

## Requirements

- iOS or iPadOS 26 or later
- Xcode 27 or later, Swift 6 with strict concurrency
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) to regenerate the project from `project.yml`

## Build and run

```bash
git clone --recurse-submodules https://github.com/marlonlng/NoteCraft-iOS.git
cd NoteCraft-iOS
xcodegen generate
open NoteCraft.xcodeproj
```

The shared code – encodings, syntax rules, Markdown rendering and search – comes from `NoteCraftKit` in NoteCraft for the Mac, included as the submodule `Vendor/NoteCraft`. To sign for a device, copy `Config/Local.example.xcconfig` to `Config/Local.xcconfig` and enter your team and bundle identifier prefix.

## Tests

```bash
xcodebuild test -scheme NoteCraft -destination 'platform=iOS Simulator,name=iPhone 17'
```

The scheme runs the tests of the app and of `NoteCraftKit`.

## App Store screenshots

Launch arguments prepare the screenshots: `-ScreenshotDemo YES` writes demo documents to NoteCraft on the device, `-ScreenshotDocument <name>` opens one of them, `-ScreenshotLayout editorAndPreview|previewOnly|editorOnly` picks the Markdown layout and `-ScreenshotAppearance light|dark` the appearance. `-AppleLanguages (de)` shows the German demo documents.

## License

Apache License 2.0, see [LICENSE](LICENSE).
