import SwiftUI
import SwiftData

@main
struct GunumApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Ders.self, AntrenmanGunu.self, PlanHareket.self, AntrenmanKaydi.self)
        } catch {
            fatalError("Veri deposu açılamadı: \(error)")
        }
        PhoneBaglanti.shared.baslat(container: container)
    }

    var body: some Scene {
        WindowGroup {
            AnaSekmeView()
                .environment(\.locale, Bicim.tr)
        }
        .modelContainer(container)
    }
}

struct AnaSekmeView: View {
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            BugunView()
                .tabItem { Label("Bugün", systemImage: "sun.max") }
            DerslerView()
                .tabItem { Label("Dersler", systemImage: "book") }
            AntrenmanView()
                .tabItem { Label("Antrenman", systemImage: "figure.strengthtraining.traditional") }
            TakvimView()
                .tabItem { Label("Takvim", systemImage: "calendar") }
        }
        .onChange(of: scenePhase) { _, yeni in
            if yeni == .active { PhoneBaglanti.shared.programiGonder() }
        }
    }
}

#Preview {
    AnaSekmeView()
        .modelContainer(for: [Ders.self, AntrenmanGunu.self, PlanHareket.self, AntrenmanKaydi.self], inMemory: true)
}
