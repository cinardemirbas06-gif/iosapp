import SwiftUI
import SwiftData
import EventKit
import Combine

struct TakvimView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @Query private var gorevler: [Gorev]
    @Query private var dersSaatleri: [DersSaati]
    @Query private var okul: [OkulOgesi]
    @Query private var planlar: [AntrenmanGunu]
    @Query private var degisiklikler: [GunDegisikligi]
    @Query private var setler: [SetKaydi]
    @Query private var gunKayitlari: [GunKaydi]
    @Query private var harcamalar: [Harcama]
    @Query private var ogunler: [Ogun]

    private let takvim = TakvimServisi.shared
    @State private var ay = Date().ayBasi
    @State private var secili = Date().gunBasi
    @State private var ayEtkinlikleri: [Date: [TakvimEtkinligi]] = [:]
    @State private var sporaGit = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Kart {
                        ayBasligi
                        AyIzgarasi(ay: ay, secili: $secili, isaretler: isaret)
                        HStack(spacing: 12) {
                            nokta(.orange, "etkinlik/okul")
                            nokta(.green, "görev")
                            nokta(.blue, "antrenman")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        if !takvim.erisimVar { izinNotu }
                    }
                    gunKarti
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Takvim")
            .toolbar {
                if !Calendar.current.isDateInToday(secili) {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Bugün") {
                            secili = Date().gunBasi
                            ay = Date().ayBasi
                        }
                    }
                }
            }
            .navigationDestination(isPresented: $sporaGit) {
                KayitView(tarih: $secili)
                    .navigationTitle("Antrenman kaydı")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { yukle() }
        .onChange(of: ay) { _, _ in yukle() }
        .onChange(of: scenePhase) { _, yeni in if yeni == .active { yukle() } }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in yukle() }
    }

    // MARK: Parçalar

    private var ayBasligi: some View {
        HStack {
            Button { ay = ay.ayEkle(-1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Önceki ay")
            Spacer()
            Text(Bicim.ayYil(ay)).font(.title3.bold())
            Spacer()
            Button { ay = ay.ayEkle(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("Sonraki ay")
        }
        .buttonStyle(.bordered)
    }

    private func nokta(_ renk: Color, _ ad: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(renk).frame(width: 7, height: 7)
            Text(ad)
        }
    }

    @ViewBuilder
    private var izinNotu: some View {
        if takvim.soruldu {
            Button("Takvim erişimi kapalı · Ayarlar'ı aç") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .font(.footnote)
        } else {
            Button("Telefon takvimini bağla") {
                Task { await takvim.izinIste(); yukle() }
            }
            .font(.footnote.weight(.semibold))
        }
    }

    private var gunKarti: some View {
        let antrenman = Planlama.antrenman(secili, planlar: planlar, degisiklikler: degisiklikler)
        let akis = Planlama.akis(secili, dersSaatleri: dersSaatleri, okul: okul, gorevler: gorevler,
                                 antrenman: antrenman, etkinlikler: ayEtkinlikleri[secili] ?? [])
        let saatsizGorevler = gorevler.filter { $0.gun == secili && $0.saat == nil }
        let gunSetleri = setler.filter { $0.tarih == secili && $0.dolu }
        let kayit = gunKayitlari.first { $0.tarih == secili }
        let yenen = ogunler.filter { kayit?.ogunler.contains($0.id) == true }.map(\.ad)
        let harcama = harcamalar.filter { $0.tarih == secili }.reduce(0) { $0 + $1.tutar }
        let degisiklik = degisiklikler.first { $0.tarih == secili }

        return Kart(Bicim.uzunTarih(secili)) {
            VStack(spacing: 8) {
                ForEach(akis) { o in
                    HStack(alignment: .top, spacing: 12) {
                        SaatEtiketi(metin: o.baslangic.map { $0.formatted(.dateTime.hour().minute().locale(Bicim.tr)) } ?? "Gün boyu")
                        VStack(alignment: .leading, spacing: 2) {
                            UstEtiket(metin: o.etiket)
                            Text(o.baslik).font(.body.weight(.semibold))
                            if !o.alt.isEmpty { Text(o.alt).font(.footnote).foregroundStyle(.secondary) }
                            if let u = o.uyari {
                                Label(u, systemImage: "exclamationmark.triangle.fill")
                                    .font(.footnote.weight(.semibold)).foregroundStyle(.orange)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .satir(o.renk)
                }
                ForEach(saatsizGorevler) { GorevSatiri(gorev: $0) }
                if akis.isEmpty && saatsizGorevler.isEmpty {
                    Text("Bu gün için etkinlik ya da görev yok.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !gunSetleri.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        UstEtiket(metin: "Antrenman kaydı")
                        let adlar = gunSetleri.sorted { $0.sira < $1.sira }.reduce(into: [String]()) { if !$0.contains($1.hareket) { $0.append($1.hareket) } }
                        ForEach(adlar, id: \.self) { ad in
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ad).font(.subheadline.weight(.semibold))
                                Text(gunSetleri.filter { $0.hareket == ad }.sorted { $0.sira < $1.sira }
                                    .map { "\($0.metin)" }.joined(separator: "   "))
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            .satir()
                        }
                    }
                }
                if !yenen.isEmpty { not("Yenen: " + yenen.joined(separator: " · ")) }
                if harcama > 0 { not("Harcama: " + Bicim.para(harcama)) }
                if let n = kayit?.not, !n.isEmpty { not("Not: " + n) }

                if !planlar.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        UstEtiket(metin: "Bu günün antrenmanı")
                        GunPlaniSecici(tarih: secili, antrenman: antrenman, planlar: planlar, degisiklik: degisiklik)
                    }
                    .padding(.top, 4)
                }
                if secili <= Date().gunBasi && antrenman != nil {
                    Button("Antrenman kaydını aç") { sporaGit = true }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func not(_ metin: String) -> some View {
        Text(metin)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    /// Bir günün altındaki noktalar ve etiket.
    private func isaret(_ gun: Date) -> GunIsareti {
        let etkinlik = !(ayEtkinlikleri[gun] ?? []).isEmpty || okul.contains { $0.tarih == gun && !$0.tamam }
        let gorev = gorevler.contains { $0.gun == gun }
        let spor = setler.contains { $0.tarih == gun && $0.dolu }
        var etiket: String?
        if let d = degisiklikler.first(where: { $0.tarih == gun }) {
            etiket = d.off ? "Off" : planlar.first { $0.gun == d.kaynakGun }?.ad
        }
        return GunIsareti(etkinlik: etkinlik, gorev: gorev, spor: spor, etiket: etiket)
    }

    private func yukle() {
        takvim.durumuYenile()
        ayEtkinlikleri = takvim.ayinEtkinlikleri(ay)
    }
}

struct GunIsareti {
    var etkinlik = false
    var gorev = false
    var spor = false
    var etiket: String?
}

/// Pazartesiden başlayan ay ızgarası.
private struct AyIzgarasi: View {
    let ay: Date
    @Binding var secili: Date
    let isaretler: (Date) -> GunIsareti

    private let sutunlar = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        let ilk = ay.ayBasi
        let bosluk = HaftaGunu.gun(of: ilk) - 1
        let gunSayisi = Calendar.current.range(of: .day, in: .month, for: ilk)?.count ?? 30
        let bugun = Date().gunBasi

        LazyVGrid(columns: sutunlar, spacing: 5) {
            ForEach(HaftaGunu.kisaAdlar, id: \.self) { ad in
                Text(ad).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            ForEach(0..<bosluk, id: \.self) { i in
                Color.clear.frame(height: 1).id("bos-\(i)")
            }
            ForEach(0..<gunSayisi, id: \.self) { i in
                let gun = ilk.gunEkle(i)
                let isaret = isaretler(gun)
                let seciliMi = gun == secili
                Button { secili = gun } label: {
                    VStack(spacing: 2) {
                        Text("\(i + 1)").font(.subheadline.weight(.semibold).monospacedDigit())
                        Text(isaret.etiket ?? " ")
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(seciliMi ? .white.opacity(0.85) : .secondary)
                        HStack(spacing: 3) {
                            if isaret.etkinlik { Circle().fill(.orange).frame(width: 6, height: 6) }
                            if isaret.gorev { Circle().fill(.green).frame(width: 6, height: 6) }
                            if isaret.spor { Circle().fill(.blue).frame(width: 6, height: 6) }
                        }
                        .frame(height: 6)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(seciliMi ? .white : .primary)
                    .background(seciliMi ? AnyShapeStyle(Renkler.gun) : AnyShapeStyle(Color(.tertiarySystemGroupedBackground)),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        if gun == bugun && !seciliMi {
                            RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Renkler.gun, lineWidth: 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Bicim.uzunTarih(gun))
            }
        }
    }
}
