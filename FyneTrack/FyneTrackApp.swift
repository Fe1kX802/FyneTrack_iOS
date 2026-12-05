import SwiftUI

@main
struct FyneTrackApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(store.settings.theme.preferredColorScheme)
        }
    }
}
