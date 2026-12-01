import Foundation

// iPhone'daki SwiftData verisinin saate ve komplikasyona giden sade (Codable) kopyası.

struct DersDTO: Codable, Hashable, Identifiable {
    var id: UUID
    var ad: String
    var gun: Int
    var baslangic: Int
    var bitis: Int
    var yer: String
}

struct HareketDTO: Codable, Hashable, Identifiable {
    var id: UUID
    var ad: String
    var setSayisi: Int
    var tekrar: Int
    var agirlik: Double
}

struct AntrenmanGunuDTO: Codable, Hashable, Identifiable {
    var id: UUID
    var gun: Int
    var bolge: String
    var saat: Int
    var hareketler: [HareketDTO]
}

/// Belirli bir günün plandan farklı olması (off ya da başka bir günün antrenmanı).
struct GunDegisikligiDTO: Codable, Hashable {
    var tarih: Date
    var off: Bool
    var kaynakGun: Int
    var saat: Int
}

struct ProgramSnapshot: Codable, Equatable {
    var dersler: [DersDTO] = []
    var antrenmanlar: [AntrenmanGunuDTO] = []
    var degisiklikler: [GunDegisikligiDTO]? = nil
    var guncelleme: Date = .distantPast
}

/// Belirli bir tarihe yerleştirilmiş ders.
struct DersOlayi: Hashable {
    let ders: DersDTO
    let baslangic: Date
    let bitis: Date

    func suruyor(_ an: Date) -> Bool { baslangic <= an && an < bitis }
}

extension ProgramSnapshot {
    func bugunkuAntrenman(_ tarih: Date = Date()) -> AntrenmanGunuDTO? {
        if let d = degisiklikler?.first(where: { Calendar.current.isDate($0.tarih, inSameDayAs: tarih) }) {
            if d.off { return nil }
            if var plan = antrenmanlar.first(where: { $0.gun == d.kaynakGun }) {
                plan.saat = d.saat
                return plan
            }
        }
        let g = HaftaGunu.gun(of: tarih)
        return antrenmanlar.first { $0.gun == g }
    }

    /// Şu an süren ya da sıradaki ders (bir hafta ileriye bakar).
    func siradakiDers(_ an: Date = Date(), calendar: Calendar = .current) -> DersOlayi? {
        dersOlaylari(baslangic: an, gunSayisi: 8, calendar: calendar).first { $0.bitis > an }
    }

    func dersOlaylari(baslangic: Date, gunSayisi: Int, calendar: Calendar = .current) -> [DersOlayi] {
        let ilkGun = calendar.startOfDay(for: baslangic)
        var sonuc: [DersOlayi] = []
        for i in 0..<gunSayisi {
            guard let gunTarihi = calendar.date(byAdding: .day, value: i, to: ilkGun) else { continue }
            let g = HaftaGunu.gun(of: gunTarihi, calendar: calendar)
            for d in dersler where d.gun == g {
                sonuc.append(DersOlayi(
                    ders: d,
                    baslangic: Saat.tarih(d.baslangic, gun: gunTarihi, calendar: calendar),
                    bitis: Saat.tarih(d.bitis, gun: gunTarihi, calendar: calendar)
                ))
            }
        }
        return sonuc.sorted { $0.baslangic < $1.baslangic }
    }
}

// MARK: - Saatten iPhone'a giden antrenman sonucu

struct TamamlananHareket: Codable, Hashable {
    var ad: String
    var tamamlananSet: Int
    var tekrar: Int
    var agirlik: Double
}

struct TamamlananAntrenman: Codable {
    var id: UUID
    var bolge: String
    var baslangic: Date
    var bitis: Date
    var hareketler: [TamamlananHareket]
}

/// WatchConnectivity sözlük anahtarları.
enum SyncAnahtar {
    static let program = "program"
    static let antrenman = "antrenman"
    static let istek = "istek"
}
