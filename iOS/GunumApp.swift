import SwiftUI
import SwiftData

@main
struct GunumApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Schema(Modeller.tumu))
        } catch {
            fatalError("Veri deposu açılamadı: \(error)")
        }
        PhoneBaglanti.shared.baslat(container: container)
    }

    var body: some Scene {
        WindowGroup {
            AnaSekmeView()
                .environment(\.locale, Bicim.tr)
                .tint(Renkler.gun)
        }
        .modelContainer(container)
    }
}

enum Sekme: String {
    case bugun, gorevler, spor, takvim, daha
}

struct AnaSekmeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sekme") private var sekme: Sekme = .bugun

    var body: some View {
        TabView(selection: $sekme) {
            BugunView(sekme: $sekme)
                .tabItem { Label("Bugün", systemImage: "sun.max") }
                .tag(Sekme.bugun)
            GorevlerView()
                .tabItem { Label("Görevler", systemImage: "checklist") }
                .tag(Sekme.gorevler)
            SporView()
                .tabItem { Label("Spor", systemImage: "dumbbell") }
                .tag(Sekme.spor)
            TakvimView()
                .tabItem { Label("Takvim", systemImage: "calendar") }
                .tag(Sekme.takvim)
            DahaView()
                .tabItem { Label("Daha", systemImage: "square.grid.2x2") }
                .tag(Sekme.daha)
        }
        .onChange(of: scenePhase) { _, yeni in
            if yeni == .active { PhoneBaglanti.shared.programiGonder() }
        }
    }
}

#Preview {
    AnaSekmeView()
        .modelContainer(for: Modeller.tumu, inMemory: true)
}
