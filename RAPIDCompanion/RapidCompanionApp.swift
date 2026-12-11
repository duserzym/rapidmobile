import SwiftUI

@main
struct RapidCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            StationDashboard()
                .tint(RapidTheme.tint)
        }
    }
}
