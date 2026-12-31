import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var model: AppModel?

    func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        #if PROBE
            if Probe.takesOver(window) {
                self.window = window
                return
            }
            Probe.prepare()
        #endif
        #if PROBE
            let model = AppModel(store: Probe.store, sound: SoundBox(isSilent: Probe.isSilent))
        #else
            let model = AppModel()
        #endif
        window.rootViewController = RootController(rootView: RootView(app: model))
        window.makeKeyAndVisible()
        self.model = model
        self.window = window
        #if PROBE
            Probe.run(model)
        #endif
        Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            let side = ShelfView.side(in: window.bounds.height)
            await Pictures.warmUp(Array(model.shelf.prefix(9)), side: side)
        }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        if model?.isUnsaved == true { model?.saveNow() }
    }

    func sceneWillResignActive(_ scene: UIScene) {
        model?.saveNow()
        model?.sound.stop()
    }
}

final class RootController: UIHostingController<RootView> {
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var prefersStatusBarHidden: Bool { true }
}
