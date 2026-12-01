import SwiftUI

/// Tek ekran: sıradaki ders + bugünkü antrenman.
struct WatchAnaView: View {
    private let baglanti = WatchBaglanti.shared
    @State private var baslatilan: AntrenmanGunuDTO?

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { zaman in
                let an = zaman.date
                let program = baglanti.program
                List {
                    Section("Sıradaki ders") {
                        if let olay = program.siradakiDers(an) {
                            DersKarti(olay: olay, an: an)
                        } else {
                            Text(program.dersler.isEmpty ? "iPhone'dan ders ekle" : "Yaklaşan ders yok")
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section("Bugünkü antrenman") {
                        if let plan = program.bugunkuAntrenman(an) {
                            AntrenmanOzeti(plan: plan)
                            Button {
                                baslatilan = plan
                            } label: {
                                Label("Başlat", systemImage: "play.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .tint(.orange)
                            .disabled(plan.hareketler.isEmpty)
                        } else {
                            Label("Dinlenme günü", systemImage: "bed.double")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Günüm")
        }
        .fullScreenCover(item: $baslatilan) { plan in
            NavigationStack {
                AntrenmanSeansView(plan: plan)
            }
        }
        .onAppear { baglanti.programIste() }
    }
}

private struct DersKarti: View {
    let olay: DersOlayi
    let an: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(olay.ders.ad)
                .font(.headline)
                .lineLimit(2)
            Text(gunVeSaat)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.blue)
            if !olay.ders.yer.isEmpty {
                Label(olay.ders.yer, systemImage: "mappin.and.ellipse")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text(olay.suruyor(an)
                 ? "Bitmesine \(Saat.kalan(olay.bitis.timeIntervalSince(an)))"
                 : "\(Saat.kalan(olay.baslangic.timeIntervalSince(an))) sonra")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }

    private var gunVeSaat: String {
        let saat = Saat.aralik(olay.ders.baslangic, olay.ders.bitis)
        let takvim = Calendar.current
        if takvim.isDateInToday(olay.baslangic) { return saat }
        if takvim.isDateInTomorrow(olay.baslangic) { return "Yarın \(saat)" }
        return "\(HaftaGunu.ad(olay.ders.gun)) \(saat)"
    }
}

private struct AntrenmanOzeti: View {
    let plan: AntrenmanGunuDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(plan.bolge.isEmpty ? "Antrenman" : plan.bolge)
                .font(.headline)
            Text("\(Saat.metin(plan.saat)) · \(plan.hareketler.count) hareket")
                .font(.subheadline)
                .foregroundStyle(.orange)
            ForEach(plan.hareketler.prefix(3)) { h in
                Text("• \(h.ad)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if plan.hareketler.count > 3 {
                Text("+\(plan.hareketler.count - 3) hareket daha")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
