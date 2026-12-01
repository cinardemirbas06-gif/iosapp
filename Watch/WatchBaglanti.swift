import Foundation
import Observation
import WatchConnectivity
import WidgetKit

/// Saat tarafı senkron: iPhone'dan programı alır, App Group'a yazar (komplikasyon okur),
/// biten antrenmanı iPhone'a yollar.
@Observable
final class WatchBaglanti: NSObject, WCSessionDelegate {
    static let shared = WatchBaglanti()

    private(set) var program: ProgramSnapshot = PaylasilanDepo.yukle()

    func baslat() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// iPhone erişilebilirse güncel programı ister.
    func programIste() {
        let oturum = WCSession.default
        guard oturum.activationState == .activated, oturum.isReachable else { return }
        oturum.sendMessage([SyncAnahtar.istek: SyncAnahtar.program], replyHandler: nil, errorHandler: nil)
    }

    /// Garantili teslim: iPhone uygulaması kapalı olsa bile sıraya alınır.
    func antrenmanGonder(_ antrenman: TamamlananAntrenman) {
        guard let veri = try? JSONEncoder().encode(antrenman) else { return }
        WCSession.default.transferUserInfo([SyncAnahtar.antrenman: veri])
    }

    private func isle(_ baglam: [String: Any]) {
        guard let veri = baglam[SyncAnahtar.program] as? Data,
              let yeni = try? JSONDecoder().decode(ProgramSnapshot.self, from: veri)
        else { return }
        DispatchQueue.main.async {
            guard yeni.guncelleme >= self.program.guncelleme else { return }
            self.program = yeni
            PaylasilanDepo.kaydet(yeni)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated else { return }
        isle(session.receivedApplicationContext)
        programIste()
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        isle(applicationContext)
    }
}
