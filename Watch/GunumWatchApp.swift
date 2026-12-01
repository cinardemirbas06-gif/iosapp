import SwiftUI

@main
struct GunumWatchApp: App {
    init() {
        WatchBaglanti.shared.baslat()
    }

    var body: some Scene {
        WindowGroup {
            WatchAnaView()
                .environment(\.locale, Bicim.tr)
        }
    }
}
