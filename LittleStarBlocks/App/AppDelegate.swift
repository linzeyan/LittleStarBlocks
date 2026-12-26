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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { Pictures.warmUp(model.figures) }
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
