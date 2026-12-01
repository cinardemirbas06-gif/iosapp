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

    func gununEtkinlikleri(_ gun: Date) -> [TakvimEtkinligi] {
        let bas = Calendar.current.startOfDay(for: gun)
        let bit = Calendar.current.date(byAdding: .day, value: 1, to: bas) ?? bas
        return etkinlikler(baslangic: bas, bitis: bit)
    }
}
