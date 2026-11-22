import SwiftUI

@main
struct RapidCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            StationDashboard()
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.45, green: 0.95, blue: 0.72))
        }
    }
}
