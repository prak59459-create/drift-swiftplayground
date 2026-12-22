import SwiftUI
import UIKit

@main
struct MyApp: App {
    @Environment(\.scenePhase) private var scenePhase: ScenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase, initial: true) { (_: ScenePhase, phase: ScenePhase) in
            UIApplication.shared.isIdleTimerDisabled = (phase == .active)
        }
    }
}
