import EventKit
import SwiftUI
import Observation

struct TakvimEtkinligi: Identifiable {
    let id: String
    let baslik: String
    let baslangic: Date
    let bitis: Date
    let tumGun: Bool
    let yer: String?
    let renk: Color
}

/// Telefonun takviminden (EventKit) etkinlikleri okur.
@Observable
final class TakvimServisi {
    static let shared = TakvimServisi()

    private let store = EKEventStore()
    private(set) var yetki: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)

    var erisimVar: Bool { yetki == .fullAccess }
    var soruldu: Bool { yetki != .notDetermined }

    func izinIste() async {
        _ = try? await store.requestFullAccessToEvents()
        let yeni = EKEventStore.authorizationStatus(for: .event)
        await MainActor.run { self.yetki = yeni }
    }

    func durumuYenile() {
        yetki = EKEventStore.authorizationStatus(for: .event)
    }

    func etkinlikler(baslangic: Date, bitis: Date) -> [TakvimEtkinligi] {
        guard erisimVar else { return [] }
        let kosul = store.predicateForEvents(withStart: baslangic, end: bitis, calendars: nil)
        return store.events(matching: kosul)
            .sorted { $0.startDate < $1.startDate }
            .map { e in
                TakvimEtkinligi(
                    id: "\(e.eventIdentifier ?? UUID().uuidString)-\(e.startDate.timeIntervalSince1970)",
                    baslik: e.title?.isEmpty == false ? e.title! : "Adsız etkinlik",
                    baslangic: e.startDate,
                    bitis: e.endDate,
                    tumGun: e.isAllDay,
                    yer: e.location?.isEmpty == false ? e.location : nil,
                    renk: e.calendar.map { Color(cgColor: $0.cgColor) } ?? .accentColor
                )
            }
    }

    /// Ay görünümü için: gün başı → etkinlikler (çok günlü etkinlikler her güne yazılır).
    func ayinEtkinlikleri(_ ay: Date) -> [Date: [TakvimEtkinligi]] {
        let bas = ay.ayBasi
        let bit = bas.ayEkle(1)
        var sonuc: [Date: [TakvimEtkinligi]] = [:]
        for e in etkinlikler(baslangic: bas, bitis: bit) {
            var gun = max(e.baslangic, bas).gunBasi
            let son = min(e.bitis.addingTimeInterval(-1), bit.addingTimeInterval(-1))
            while gun <= son {
                sonuc[gun, default: []].append(e)
                gun = gun.gunEkle(1)
            }
        }
        return sonuc
    }

    func gununEtkinlikleri(_ gun: Date) -> [TakvimEtkinligi] {
        let bas = Calendar.current.startOfDay(for: gun)
        let bit = Calendar.current.date(byAdding: .day, value: 1, to: bas) ?? bas
        return etkinlikler(baslangic: bas, bitis: bit)
    }
}
