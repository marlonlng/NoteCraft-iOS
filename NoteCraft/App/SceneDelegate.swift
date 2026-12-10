import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let browser = DocumentBrowserViewController()
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = browser
        window.makeKeyAndVisible()
        self.window = window
        if ScreenshotMode.isActive {
            prepareScreenshot(in: window, browser: browser)
        } else if let context = connectionOptions.urlContexts.first {
            browser.open(context)
        }
    }

    private func prepareScreenshot(in window: UIWindow, browser: DocumentBrowserViewController) {
        window.overrideUserInterfaceStyle = ScreenshotMode.appearance
        guard let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let urls = try? ScreenshotMode.writeDemoDocuments(to: folder, german: Bundle.main.preferredLocalizations.first == "de"),
              let url = urls.first(where: { $0.lastPathComponent == ScreenshotMode.documentName }) else { return }
        browser.presentDocument(at: url, layout: ScreenshotMode.layout)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        if !AppDelegate.isRunningTests {
            ReviewPrompt.shared.recordUse()
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let context = URLContexts.first, let browser = window?.rootViewController as? DocumentBrowserViewController else { return }
        browser.open(context)
    }
}
