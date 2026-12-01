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
        let dersSaatleri = (try? ctx.fetch(FetchDescriptor<DersSaati>())) ?? []
        let antrenmanlar = (try? ctx.fetch(FetchDescriptor<AntrenmanGunu>())) ?? []
        let bugun = Date().gunBasi
        let degisiklikler = ((try? ctx.fetch(FetchDescriptor<GunDegisikligi>())) ?? [])
            .filter { $0.tarih >= bugun && $0.tarih < bugun.gunEkle(14) }
        let program = ProgramSnapshot(dersler: dersSaatleri.compactMap(\.dto),
                                      antrenmanlar: antrenmanlar.map(\.dto),
                                      degisiklikler: degisiklikler.map(\.dto),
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
        let gun = antrenman.bitis.gunBasi
        let mevcut = (try? ctx.fetch(FetchDescriptor<SetKaydi>(predicate: #Predicate { $0.tarih == gun }))) ?? []
        for h in antrenman.hareketler where h.tamamlananSet > 0 {
            let baslangicSira = (mevcut.filter { $0.hareket == h.ad }.map(\.sira).max() ?? -1) + 1
            for i in 0..<h.tamamlananSet {
                ctx.insert(SetKaydi(tarih: gun, hareket: h.ad, sira: baslangicSira + i,
                                    kg: h.agirlik > 0 ? h.agirlik : nil, tekrar: h.tekrar,
                                    antrenman: antrenman.bolge, kaynak: "Apple Watch"))
            }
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
