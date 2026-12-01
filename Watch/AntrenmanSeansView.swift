import SwiftUI
import WatchKit

/// Saatte başlatılan antrenman: setleri işaretle, bitirince Sağlık'a ve iPhone'a kaydet.
struct AntrenmanSeansView: View {
    let plan: AntrenmanGunuDTO

    @Environment(\.dismiss) private var dismiss
    private let yonetici = AntrenmanYoneticisi.shared

    /// hareket id → tamamlanan set sayısı
    @State private var tamamlanan: [UUID: Int] = [:]
    @State private var baslangic = Date()
    @State private var bitirOnay = false

    private var toplamSet: Int { plan.hareketler.reduce(0) { $0 + $1.setSayisi } }
    private var yapilanSet: Int { tamamlanan.values.reduce(0, +) }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(yonetici.baslangic ?? baslangic, style: .timer)
                        .font(.system(.title2, design: .rounded).monospacedDigit().weight(.semibold))
                        .foregroundStyle(.orange)
                    HStack(spacing: 10) {
                        Label(yonetici.nabiz > 0 ? "\(Int(yonetici.nabiz))" : "--", systemImage: "heart.fill")
                            .foregroundStyle(.red)
                        Label("\(Int(yonetici.kalori)) kcal", systemImage: "flame.fill")
                            .foregroundStyle(.secondary)
                    }
                    .font(.footnote.monospacedDigit())
                    Text("\(yapilanSet)/\(toplamSet) set")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear)

                if let hata = yonetici.hata {
                    Text(hata).font(.footnote).foregroundStyle(.yellow)
                }
            }

            ForEach(plan.hareketler) { hareket in
                HareketSatiri(hareket: hareket, yapilan: tamamlanan[hareket.id] ?? 0) {
                    setIsaretle(hareket)
                } geriAl: {
                    let mevcut = tamamlanan[hareket.id] ?? 0
                    tamamlanan[hareket.id] = max(0, mevcut - 1)
                }
            }

            Section {
                Button(role: .destructive) {
                    bitirOnay = true
                } label: {
                    Label("Bitir", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(plan.bolge.isEmpty ? "Antrenman" : plan.bolge)
        .task { await yonetici.baslat() }
        .confirmationDialog("Antrenman bitsin mi?", isPresented: $bitirOnay) {
            Button("Bitir ve kaydet") { bitir() }
            Button("Vazgeç", role: .cancel) {}
        }
    }

    private func setIsaretle(_ hareket: HareketDTO) {
        let mevcut = tamamlanan[hareket.id] ?? 0
        guard mevcut < hareket.setSayisi else { return }
        tamamlanan[hareket.id] = mevcut + 1
        WKInterfaceDevice.current().play(mevcut + 1 == hareket.setSayisi ? .success : .click)
    }

    private func bitir() {
        let bitis = Date()
        let sonuc = TamamlananAntrenman(
            id: UUID(),
            bolge: plan.bolge,
            baslangic: yonetici.baslangic ?? baslangic,
            bitis: bitis,
            hareketler: plan.hareketler.map {
                TamamlananHareket(ad: $0.ad, tamamlananSet: tamamlanan[$0.id] ?? 0,
                                  tekrar: $0.tekrar, agirlik: $0.agirlik)
            }
        )
        yonetici.bitir()
        WatchBaglanti.shared.antrenmanGonder(sonuc)
        dismiss()
    }
}

private struct HareketSatiri: View {
    let hareket: HareketDTO
    let yapilan: Int
    let isaretle: () -> Void
    let geriAl: () -> Void

    private var bitti: Bool { yapilan >= hareket.setSayisi }

    var body: some View {
        Button(action: isaretle) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(hareket.ad.isEmpty ? "Hareket" : hareket.ad)
                        .font(.headline)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    if bitti {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                }
                Text("\(hareket.tekrar) tekrar · \(Bicim.agirlik(hareket.agirlik)) kg")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(0..<hareket.setSayisi, id: \.self) { i in
                        Circle()
                            .fill(i < yapilan ? Color.orange : Color.secondary.opacity(0.3))
                            .frame(width: 12, height: 12)
                    }
                }
                if !bitti {
                    Text("Seti tamamlamak için dokun")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .swipeActions {
            Button("Geri al", systemImage: "arrow.uturn.backward", action: geriAl)
                .tint(.gray)
        }
        .accessibilityLabel("\(hareket.ad), \(yapilan) / \(hareket.setSayisi) set")
        .accessibilityHint("Bir seti tamamlandı olarak işaretler")
    }
}
