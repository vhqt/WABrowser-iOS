import SwiftUI

@main
struct WABrowserApp: App {
    @StateObject private var store = BrowserStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            BrowserRootView(store: store)
                .preferredColorScheme(store.preferredColorScheme)
                .onChange(of: scenePhase) { newPhase in
                    store.handleScenePhaseChange(newPhase)
                }
        }
    }
}
