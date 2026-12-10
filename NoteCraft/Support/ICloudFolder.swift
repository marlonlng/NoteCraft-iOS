import Foundation

/// The NoteCraft folder in iCloud Drive, shared with NoteCraft for the Mac. The Files app shows the app's iCloud
/// container as that folder once its `Documents` folder exists.
enum ICloudFolder {
    /// Creates the folder in the background; does nothing when iCloud Drive is off.
    static func prepare() {
        Task.detached(priority: .utility) {
            guard let container = FileManager.default.url(forUbiquityContainerIdentifier: nil) else { return }
            createDocumentsFolder(in: container)
        }
    }

    /// Creates the `Documents` folder inside `container` unless it exists and returns it, or `nil` when that fails.
    @discardableResult
    static func createDocumentsFolder(in container: URL, fileManager: FileManager = .default) -> URL? {
        let documents = container.appendingPathComponent("Documents", isDirectory: true)
        do {
            try fileManager.createDirectory(at: documents, withIntermediateDirectories: true)
            return documents
        } catch {
            return nil
        }
    }
}
