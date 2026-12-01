import Foundation
import HealthKit
import Observation

/// HealthKit antrenman oturumu. Bitince antrenman Sağlık uygulamasına kaydedilir.
/// Tekil (shared): ekran kapansa bile oturum bitirilene kadar yaşar.
@Observable
final class AntrenmanYoneticisi: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    static let shared = AntrenmanYoneticisi()

    private let saglik = HKHealthStore()
    private var oturum: HKWorkoutSession?
    private var kurucu: HKLiveWorkoutBuilder?

    private(set) var calisiyor = false
    private(set) var baslangic: Date?
    private(set) var nabiz: Double = 0
    private(set) var kalori: Double = 0
    var hata: String?

    private func yetkiIste() async throws {
        let yaz: Set<HKSampleType> = [
            HKObjectType.workoutType(),
            HKQuantityType(.activeEnergyBurned)
        ]
        let oku: Set<HKObjectType> = [
            HKObjectType.workoutType(),
            HKQuantityType(.heartRate),
            HKQuantityType(.activeEnergyBurned)
        ]
        try await saglik.requestAuthorization(toShare: yaz, read: oku)
    }

    @MainActor
    func baslat() async {
        guard !calisiyor else { return }
        hata = nil
        baslangic = Date()
        nabiz = 0
        kalori = 0

        guard HKHealthStore.isHealthDataAvailable() else {
            hata = "Sağlık verisi bu cihazda kullanılamıyor."
            return
        }

        let ayar = HKWorkoutConfiguration()
        ayar.activityType = .traditionalStrengthTraining
        ayar.locationType = .indoor

        do {
            try await yetkiIste()
            let yeniOturum = try HKWorkoutSession(healthStore: saglik, configuration: ayar)
            let yeniKurucu = yeniOturum.associatedWorkoutBuilder()
            yeniKurucu.dataSource = HKLiveWorkoutDataSource(healthStore: saglik, workoutConfiguration: ayar)
            yeniOturum.delegate = self
            yeniKurucu.delegate = self
            oturum = yeniOturum
            kurucu = yeniKurucu

            let an = Date()
            baslangic = an
            yeniOturum.startActivity(with: an)
            try await yeniKurucu.beginCollection(at: an)
            calisiyor = true
        } catch {
            hata = "Sağlık kaydı başlatılamadı. Setleri yine de işaretleyebilirsin."
            oturum = nil
            kurucu = nil
        }
    }

    /// Oturumu bitirir; kayıt, oturum `.ended` durumuna geçince tamamlanır.
    func bitir() {
        guard let oturum else {
            calisiyor = false
            return
        }
        oturum.end()
    }

    // MARK: HKWorkoutSessionDelegate

    func workoutSession(_ workoutSession: HKWorkoutSession,
                        didChangeTo toState: HKWorkoutSessionState,
                        from fromState: HKWorkoutSessionState,
                        date: Date) {
        guard toState == .ended, let kurucu else { return }
        kurucu.endCollection(withEnd: date) { [weak self] _, _ in
            kurucu.finishWorkout { _, hata in
                DispatchQueue.main.async {
                    if hata != nil { self?.hata = "Antrenman Sağlık'a kaydedilemedi." }
                    self?.calisiyor = false
                    self?.oturum = nil
                    self?.kurucu = nil
                }
            }
        }
    }

    func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.hata = "Antrenman oturumu hata verdi."
            self.calisiyor = false
        }
    }

    // MARK: HKLiveWorkoutBuilderDelegate

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let nabizTuru = HKQuantityType(.heartRate)
        let kaloriTuru = HKQuantityType(.activeEnergyBurned)

        let yeniNabiz = collectedTypes.contains(nabizTuru)
            ? workoutBuilder.statistics(for: nabizTuru)?.mostRecentQuantity()?
                .doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            : nil
        let yeniKalori = collectedTypes.contains(kaloriTuru)
            ? workoutBuilder.statistics(for: kaloriTuru)?.sumQuantity()?.doubleValue(for: .kilocalorie())
            : nil

        DispatchQueue.main.async {
            if let yeniNabiz { self.nabiz = yeniNabiz }
            if let yeniKalori { self.kalori = yeniKalori }
        }
    }
}
