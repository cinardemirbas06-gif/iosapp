import Foundation

enum AppGrubu {
    /// project.yml'deki App Group ile aynı olmalı.
    static let kimlik = "group.com.ornek.gunum"
}

/// Saat uygulaması ile komplikasyonun ortak kullandığı veri (App Group UserDefaults).
enum PaylasilanDepo {
    private static let anahtar = "programSnapshot"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: AppGrubu.kimlik) ?? .standard
    }

    static func kaydet(_ program: ProgramSnapshot) {
        guard let veri = try? JSONEncoder().encode(program) else { return }
        defaults.set(veri, forKey: anahtar)
    }

    static func yukle() -> ProgramSnapshot {
        guard let veri = defaults.data(forKey: anahtar),
              let program = try? JSONDecoder().decode(ProgramSnapshot.self, from: veri)
        else { return ProgramSnapshot() }
        return program
    }
}
