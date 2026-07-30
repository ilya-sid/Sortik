import SwiftUI

@main
struct SortikApp: App {
    @StateObject private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .preferredColorScheme(settings.colorScheme)
                .frame(minWidth: 700, minHeight: 520)
        }
        .windowResizability(.contentMinSize)
    }
}
