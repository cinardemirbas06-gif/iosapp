import SwiftUI
import SwiftData
import EventKit
import Combine

struct GunOgesi: Identifiable {
    enum Tur { case ders, antrenman, etkinlik }

    let id: String
    let tur: Tur
    let baslik: String
    let altBaslik: String
    let baslangic: Date
    let bitis: Date
    var tumGun = false
    var renk: Color

    var ikon: String {
        switch tur {
        case .ders: "book.fill"
        case .antrenman: "figure.strengthtraining.traditional"
        case .etkinlik: "calendar"
        }
    }

    var turAdi: String {
        switch tur {
        case .ders: "Ders"
        case .antrenman: "Antrenman"
        case .etkinlik: "Etkinlik"
        }
    }
}

struct BugunView: View {
    @Query(sort: \Ders.baslangic) private var dersler: [Ders]
    @Query private var antrenmanlar: [AntrenmanGunu]
    @Environment(\.scenePhase) private var scenePhase

    private let takvim = TakvimServisi.shared
    @State private var etkinlikler: [TakvimEtkinligi] = []

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { zaman in
                let an = zaman.date
                let liste = ogeler(an)
                List {
                    Section {
                        SiradakiKart(oge: liste.first { !$0.tumGun && $0.bitis > an }, an: an)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    } header: {
                        Text(an.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Bicim.tr)))
                    }

                    Section("Bugünün akışı") {
                        if liste.isEmpty {
                            Text("Bugün için ders, antrenman ya da etkinlik yok.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(liste) { oge in
                            OgeSatiri(oge: oge, an: an)
                        }
                    }

                    if !takvim.soruldu {
                        Section {
                            Button("Takvim etkinliklerini de göster") {
                                Task { await takvim.izinIste(); yukle() }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Bugün")
            .refreshable { yukle() }
            .task { yukle() }
            .onChange(of: scenePhase) { _, yeni in if yeni == .active { yukle() } }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in yukle() }
        }
    }

    private func yukle() {
        takvim.durumuYenile()
        etkinlikler = takvim.gununEtkinlikleri(.now)
    }

    private func ogeler(_ an: Date) -> [GunOgesi] {
        let bugun = HaftaGunu.gun(of: an)
        var sonuc: [GunOgesi] = []

        for d in dersler where d.gun == bugun {
            sonuc.append(GunOgesi(id: "d-\(d.id)", tur: .ders, baslik: d.ad,
                                  altBaslik: d.yer,
                                  baslangic: Saat.tarih(d.baslangic, gun: an),
                                  bitis: Saat.tarih(d.bitis, gun: an), renk: .blue))
        }
        for a in antrenmanlar where a.gun == bugun {
            let bas = Saat.tarih(a.saat, gun: an)
            sonuc.append(GunOgesi(id: "a-\(a.id)", tur: .antrenman,
                                  baslik: a.bolge.isEmpty ? "Antrenman" : a.bolge,
                                  altBaslik: "\(a.hareketler.count) hareket",
                                  baslangic: bas,
                                  bitis: bas.addingTimeInterval(TimeInterval(a.sure * 60)),
                                  renk: .orange))
        }
        for e in etkinlikler {
            sonuc.append(GunOgesi(id: "e-\(e.id)", tur: .etkinlik, baslik: e.baslik,
                                  altBaslik: e.yer ?? "", baslangic: e.baslangic, bitis: e.bitis,
                                  tumGun: e.tumGun, renk: e.renk))
        }
        // Tüm gün etkinlikleri en üstte, sonra saat sırası.
        return sonuc.sorted {
            if $0.tumGun != $1.tumGun { return $0.tumGun }
            return $0.baslangic < $1.baslangic
        }
    }
}

// MARK: - Sıradaki kartı

private struct SiradakiKart: View {
    let oge: GunOgesi?
    let an: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let oge {
                let suruyor = oge.baslangic <= an
                Label(suruyor ? "Şu an" : "Sıradaki", systemImage: suruyor ? "record.circle" : "clock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))

                Text(oge.baslik)
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Image(systemName: oge.ikon)
                    Text(saatMetni(oge))
                    if !oge.altBaslik.isEmpty {
                        Text("·")
                        Text(oge.altBaslik).lineLimit(1)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))

                Text(suruyor
                     ? "Bitmesine \(Saat.kalan(oge.bitis.timeIntervalSince(an))) kaldı"
                     : "Başlamasına \(Saat.kalan(oge.baslangic.timeIntervalSince(an))) kaldı")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.top, 2)
            } else {
                Label("Sıradaki", systemImage: "checkmark.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text("Bugün için kalan bir şey yok")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background((oge?.renk ?? .green).gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func saatMetni(_ oge: GunOgesi) -> String {
        let f = Date.FormatStyle(date: .omitted, time: .shortened).locale(Bicim.tr)
        return "\(oge.baslangic.formatted(f)) – \(oge.bitis.formatted(f))"
    }
}

// MARK: - Liste satırı

private struct OgeSatiri: View {
    let oge: GunOgesi
    let an: Date

    var body: some View {
        let bitti = !oge.tumGun && oge.bitis <= an
        HStack(spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                if oge.tumGun {
                    Text("Tüm gün").font(.caption.weight(.semibold))
                } else {
                    Text(oge.baslangic.formatted(.dateTime.hour().minute().locale(Bicim.tr)))
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                    Text(oge.bitis.formatted(.dateTime.hour().minute().locale(Bicim.tr)))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 52, alignment: .trailing)

            RoundedRectangle(cornerRadius: 2)
                .fill(oge.renk)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(oge.baslik).font(.body.weight(.medium)).lineLimit(2)
                HStack(spacing: 4) {
                    Image(systemName: oge.ikon)
                    Text(oge.altBaslik.isEmpty ? oge.turAdi : "\(oge.turAdi) · \(oge.altBaslik)")
                        .lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .opacity(bitti ? 0.45 : 1)
    }
}
