import NoteCraftKit
import StoreKit
import UIKit

/// Asks for an App Store rating in a quiet moment: about two seconds after someone returned from a document to the
/// document list, unless the document came from another app or a sheet is open. There is no question of its own first.
@MainActor
final class ReviewPrompt {
    static let shared = ReviewPrompt(tracker: ReviewTracker(version: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))

    let tracker: ReviewTracker
    var delay: Duration = .seconds(2)
    var request: @MainActor (UIWindowScene) -> Void = { AppStore.requestReview(in: $0) }
    /// The scene to ask in, or `nil` when the moment isn't quiet.
    var quietScene: @MainActor () -> UIWindowScene? = ReviewPrompt.frontScene
    private var pending: Task<Void, Never>?

    init(tracker: ReviewTracker) {
        self.tracker = tracker
    }

    func recordUse() {
        tracker.recordUse()
    }

    /// Asks after a short pause when someone closed a document they opened in NoteCraft.
    func documentDidClose(openedFromOtherApp: Bool) {
        guard !openedFromOtherApp, !ScreenshotMode.isActive, tracker.isDue() else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            guard let delay = self?.delay else { return }
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.requestIfQuiet()
        }
    }

    /// Waits until a scheduled request has run.
    func waitUntilFinished() async {
        await pending?.value
    }

    func requestIfQuiet() {
        guard tracker.isDue(), let scene = quietScene() else { return }
        tracker.recordRequest()
        request(scene)
    }

    /// The scene in front while the document list shows without a sheet or another screen on top.
    static func frontScene() -> UIWindowScene? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard let scene, let root = scene.keyWindow?.rootViewController, root.presentedViewController == nil else { return nil }
        return scene
    }
}
