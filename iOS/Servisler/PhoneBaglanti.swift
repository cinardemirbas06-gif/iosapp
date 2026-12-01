import Foundation
import SwiftData
import WatchConnectivity

/// iPhone ↔ Apple Watch senkronu.
/// - iPhone programı (dersler + antrenman planı) `updateApplicationContext` ile saate yollar.
/// - Saat bitirdiği antrenmanı `transferUserInfo` ile yollar; burada SwiftData'ya yazılır.
final class PhoneBaglanti: NSObject, WCSessionDelegate {
    static let shared = PhoneBaglanti()

    private var container: ModelContainer?

    func baslat(container: ModelContainer) {
        self.container = container
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Veri her değiştiğinde çağrılır (her yerden çağrılabilir).
    func programiGonder() {
        Task { @MainActor in self.programiGonderAna() }
    }

    @MainActor
    private func programiGonderAna() {
        guard let container, WCSession.isSupported() else { return }
        let oturum = WCSession.default
        guard oturum.activationState == .activated, oturum.isPaired, oturum.isWatchAppInstalled else { return }

        let ctx = container.mainContext
        let dersler = (try? ctx.fetch(FetchDescriptor<Ders>())) ?? []
        let antrenmanlar = (try? ctx.fetch(FetchDescriptor<AntrenmanGunu>())) ?? []
        let program = ProgramSnapshot(dersler: dersler.map(\.dto),
                                      antrenmanlar: antrenmanlar.map(\.dto),
                                      guncelleme: Date())
        guard let veri = try? JSONEncoder().encode(program) else { return }
        do {
            try oturum.updateApplicationContext([SyncAnahtar.program: veri])
        } catch {
            print("Saate gönderilemedi: \(error)")
        }
    }

    @MainActor
    private func kaydet(_ antrenman: TamamlananAntrenman) {
        guard let ctx = container?.mainContext else { return }
        for h in antrenman.hareketler where h.tamamlananSet > 0 {
            ctx.insert(AntrenmanKaydi(tarih: antrenman.bitis, hareket: h.ad,
                                      setSayisi: h.tamamlananSet, tekrar: h.tekrar,
                                      agirlik: h.agirlik, kaynak: "Apple Watch"))
        }
        try? ctx.save()
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        programiGonder()
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Saat değiştirildiğinde yeni saat için yeniden etkinleştir.
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        programiGonder()
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if message[SyncAnahtar.istek] as? String == SyncAnahtar.program {
            programiGonder()
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let veri = userInfo[SyncAnahtar.antrenman] as? Data,
              let antrenman = try? JSONDecoder().decode(TamamlananAntrenman.self, from: veri)
        else { return }
        Task { @MainActor in self.kaydet(antrenman) }
    }
}
