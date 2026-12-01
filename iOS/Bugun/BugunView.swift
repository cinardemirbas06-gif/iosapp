import SwiftUI
import SwiftData
import EventKit
import Combine

struct BugunView: View {
    @Binding var sekme: Sekme

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("kullaniciAdi") private var ad = ""

    @Query private var gorevler: [Gorev]
    @Query private var dersSaatleri: [DersSaati]
    @Query private var okul: [OkulOgesi]
    @Query private var planlar: [AntrenmanGunu]
    @Query private var degisiklikler: [GunDegisikligi]
    @Query private var aliskanliklar: [Aliskanlik]
    @Query private var gunKayitlari: [GunKaydi]
    @Query private var projeler: [Proje]
    @Query private var araclar: [AracHatirlatma]
    @Query(sort: \Ogun.saat) private var ogunler: [Ogun]
    @Query private var setler: [SetKaydi]

    private let takvim = TakvimServisi.shared
    @State private var etkinlikler: [TakvimEtkinligi] = []

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { zaman in
                icerik(an: zaman.date)
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { yukle() }
            .task { yukle() }
            .onChange(of: scenePhase) { _, yeni in if yeni == .active { yukle() } }
            .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in yukle() }
        }
    }

    @ViewBuilder
    private func icerik(an: Date) -> some View {
        let bugun = an.gunBasi
        let antrenman = Planlama.antrenman(bugun, planlar: planlar, degisiklikler: degisiklikler)
        let akis = Planlama.akis(bugun, dersSaatleri: dersSaatleri, okul: okul, gorevler: gorevler,
                                 antrenman: antrenman, etkinlikler: etkinlikler)
        let gununGorevleri = gorevler
            .filter { $0.gun == bugun || (!$0.tamam && $0.gun < bugun) }
            .sorted { a, b in
                if a.tamam != b.tamam { return !a.tamam }
                return (a.saat ?? 9999) < (b.saat ?? 9999)
            }
        let kayit = gunKayitlari.first { $0.tarih == bugun }
        let kayitSozlugu = Planlama.sozluk(gunKayitlari)
        let siradaki = akis.first { o in
            guard let b = o.baslangic else { return false }
            if o.gorev?.tamam == true { return false }
            return (o.bitis ?? b) > an
        }
        let yaklasan = Planlama.yaklasanlar(okul: okul, araclar: araclar, bugun: an)
        let bekleyen = projeler.filter(\.bekliyor).sorted { ($0.son ?? .distantPast) < ($1.son ?? .distantPast) }.prefix(3)

        ScrollView {
            VStack(spacing: 16) {
                HeroKart(an: an, ad: ad,
                         gorevler: gununGorevleri,
                         akisSayisi: akis.filter { $0.tur == .etkinlik || $0.tur == .ders }.count,
                         aliskanlikYapilan: aliskanliklar.filter { kayit?.aliskanliklar.contains($0.id) == true }.count,
                         aliskanlikToplam: aliskanliklar.count)

                if let siradaki {
                    SiradakiKart(oge: siradaki, an: an)
                }

                YapilacaklarKart(gorevler: gununGorevleri)

                if !yaklasan.isEmpty || !bekleyen.isEmpty {
                    Kart("Yaklaşanlar", ikon: "bell.fill", renk: .orange) {
                        VStack(spacing: 8) {
                            ForEach(yaklasan) { y in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(y.baslik).font(.body.weight(.semibold))
                                        if !y.alt.isEmpty {
                                            Text(y.alt).font(.footnote).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                    GeriSayimRozeti(gun: y.gun)
                                }
                                .satir()
                            }
                            ForEach(Array(bekleyen)) { p in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        UstEtiket(metin: "Proje")
                                        Text(p.ad).font(.body.weight(.semibold))
                                        Text(p.siradaki.isEmpty ? "Sıradaki adım yazılmamış" : "Sıradaki: \(p.siradaki)")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Rozet(metin: "\((p.son ?? an).gunFarki(an)) gündür yok", renk: .red, dolu: true)
                                }
                                .satir()
                            }
                        }
                    }
                }

                Kart("Günün akışı", ikon: "calendar", renk: .orange) {
                    VStack(spacing: 8) {
                        if !takvim.soruldu {
                            Button("Takvim etkinliklerini de göster") {
                                Task { await takvim.izinIste(); yukle() }
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                        if akis.isEmpty {
                            Text("Bugün saatli bir şey yok.")
                                .font(.subheadline).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        ForEach(akis) { oge in
                            AkisSatiri(oge: oge, an: an) { sekme = .spor }
                        }
                    }
                }

                if !aliskanliklar.isEmpty {
                    let yapilan = aliskanliklar.filter { kayit?.aliskanliklar.contains($0.id) == true }.count
                    Kart("Alışkanlıklar", ikon: "heart.fill", renk: .red, sag: {
                        Rozet(metin: "\(yapilan)/\(aliskanliklar.count)")
                    }) {
                        VStack(spacing: 8) {
                            ForEach(aliskanliklar.sorted { $0.olusturma < $1.olusturma }) { a in
                                AliskanlikSatiri(aliskanlik: a, kayitlar: kayitSozlugu, tamGorunum: false)
                            }
                        }
                    }
                }

                SporOzetKart(antrenman: antrenman,
                             setSayisi: setler.filter { $0.tarih == bugun && $0.dolu }.count,
                             ogunler: ogunler, kayit: kayit) { sekme = .spor }

                NotKart(tarih: bugun)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private func yukle() {
        takvim.durumuYenile()
        etkinlikler = takvim.gununEtkinlikleri(.now)
    }
}

// MARK: - Selamlama kartı

private struct HeroKart: View {
    let an: Date
    let ad: String
    let gorevler: [Gorev]
    let akisSayisi: Int
    let aliskanlikYapilan: Int
    let aliskanlikToplam: Int

    private var selam: String {
        let s = Calendar.current.component(.hour, from: an)
        let metin = s < 12 ? "Günaydın" : s < 18 ? "İyi günler" : "İyi akşamlar"
        return ad.isEmpty ? metin : "\(metin), \(ad)"
    }

    var body: some View {
        let biten = gorevler.filter(\.tamam).count
        let kalan = gorevler.count - biten
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Bicim.uzunTarih(an).uppercased(with: Bicim.tr))
                        .font(.caption.weight(.bold))
                        .tracking(1)
                        .foregroundStyle(.white.opacity(0.85))
                    Text(selam)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.7)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Text(gorevler.isEmpty ? "Boş gün" : kalan > 0 ? "\(kalan) iş kaldı" : "Her şey bitti")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.22), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.35)))
            }
            HStack(spacing: 8) {
                istatistik("\(biten)/\(gorevler.count)", "görev")
                istatistik("\(akisSayisi)", "etkinlik & ders")
                istatistik(aliskanlikToplam == 0 ? "–" : "\(aliskanlikYapilan)/\(aliskanlikToplam)", "alışkanlık")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                Renkler.gunGradyan
                Circle().fill(.white.opacity(0.14)).frame(width: 220, height: 220).offset(x: 150, y: -90)
                Circle().fill(.white.opacity(0.08)).frame(width: 160, height: 160).offset(x: 90, y: 110)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: Renkler.gun.opacity(0.35), radius: 16, y: 8)
        .accessibilityElement(children: .combine)
    }

    private func istatistik(_ deger: String, _ etiket: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(deger)
                .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
            Text(etiket).font(.caption2).opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Sıradaki

private struct SiradakiKart: View {
    let oge: AkisOgesi
    let an: Date

    var body: some View {
        let bas = oge.baslangic ?? an
        let suruyor = bas <= an
        VStack(alignment: .leading, spacing: 6) {
            UstEtiket(metin: suruyor ? "Şu an" : "Sıradaki")
            HStack(alignment: .firstTextBaseline) {
                Text(oge.baslik)
                    .font(.title2.bold())
                    .lineLimit(2)
                Spacer(minLength: 8)
                Text(bas.formatted(.dateTime.hour().minute().locale(Bicim.tr)))
                    .font(.system(.title, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(Renkler.gun)
            }
            if !oge.alt.isEmpty {
                Text(oge.alt).font(.subheadline).foregroundStyle(.secondary)
            }
            Label(suruyor
                  ? "Bitmesine \(Saat.kalan((oge.bitis ?? an).timeIntervalSince(an))) kaldı"
                  : "Başlamasına \(Saat.kalan(bas.timeIntervalSince(an))) kaldı",
                  systemImage: "clock")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Renkler.gun)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Renkler.gunGradyan, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Yapılacaklar

private struct YapilacaklarKart: View {
    let gorevler: [Gorev]
    @Environment(\.modelContext) private var context
    @State private var yeni = ""
    @State private var saatVar = false
    @State private var saat = Date()
    @FocusState private var odak: Bool

    var body: some View {
        Kart("Yapılacaklar", ikon: "checkmark", renk: .green, sag: {
            Rozet(metin: "\(gorevler.filter { !$0.tamam }.count) açık", renk: .green)
        }) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Yeni görev", text: $yeni)
                        .focused($odak)
                        .submitLabel(.done)
                        .onSubmit(ekle)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    if saatVar {
                        DatePicker("Saat", selection: $saat, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                    Button {
                        saatVar.toggle()
                    } label: {
                        Image(systemName: saatVar ? "clock.fill" : "clock")
                    }
                    .accessibilityLabel(saatVar ? "Saati kaldır" : "Saat ekle")
                    Button("Ekle", action: ekle)
                        .buttonStyle(.borderedProminent)
                        .disabled(yeni.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if gorevler.isEmpty {
                    Text("Bugün için görev yok. Saat verirsen günün akışına da girer.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(gorevler) { g in
                    GorevSatiri(gorev: g, tarihGoster: true)
                }
            }
        }
    }

    private func ekle() {
        let metin = yeni.trimmingCharacters(in: .whitespaces)
        guard !metin.isEmpty else { return }
        context.insert(Gorev(metin: metin, gun: Date(), saat: saatVar ? Saat.dakika(saat) : nil))
        try? context.save()
        yeni = ""
        saatVar = false
    }
}

/// Bugün ve Görevler ekranlarında ortak görev satırı.
struct GorevSatiri: View {
    let gorev: Gorev
    var tarihGoster = false
    @Environment(\.modelContext) private var context

    var body: some View {
        let bugun = Date().gunBasi
        let gecikti = !gorev.tamam && gorev.gun < bugun
        HStack(spacing: 12) {
            OnayKutusu(acik: gorev.tamam) {
                gorev.tamam.toggle()
                gorev.tamamTarihi = gorev.tamam ? Date() : nil
                try? context.save()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(gorev.metin)
                    .font(.body.weight(.medium))
                    .strikethrough(gorev.tamam)
                    .foregroundStyle(gorev.tamam ? .secondary : .primary)
                if let alt = altMetin(bugun: bugun, gecikti: gecikti) {
                    Text(alt)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(gecikti ? Color.red : Color.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .satir()
        .opacity(gorev.tamam ? 0.7 : 1)
        .contextMenu {
            Button("Yarına ertele", systemImage: "arrow.turn.down.right") {
                gorev.gun = Date().gunBasi.gunEkle(1)
                try? context.save()
            }
            Button("Sil", systemImage: "trash", role: .destructive) {
                context.delete(gorev)
                try? context.save()
            }
        }
    }

    private func altMetin(bugun: Date, gecikti: Bool) -> String? {
        var parcalar: [String] = []
        if let s = gorev.saat { parcalar.append(Saat.metin(s)) }
        if tarihGoster && gorev.gun != bugun {
            parcalar.append((gecikti ? "Gecikti · " : "") + Bicim.kisaTarih(gorev.gun))
        }
        return parcalar.isEmpty ? nil : parcalar.joined(separator: " · ")
    }
}

// MARK: - Akış satırı

private struct AkisSatiri: View {
    let oge: AkisOgesi
    let an: Date
    let spordaAc: () -> Void
    @Environment(\.modelContext) private var context

    var body: some View {
        let bitti = (oge.bitis ?? oge.baslangic).map { $0 <= an } ?? false
        if oge.tur == .antrenman {
            HStack(alignment: .top, spacing: 12) {
                SaatEtiketi(metin: saatMetni, renk: .white)
                    .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Antrenman · \(oge.baslik)").font(.body.weight(.semibold))
                    Text(oge.alt).font(.footnote).opacity(0.85)
                    if let uyari = oge.uyari {
                        Label(uyari, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote.weight(.bold))
                            .padding(.top, 2)
                    }
                }
                Spacer(minLength: 0)
                Button("Kaydet", action: spordaAc)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(oge.renk)
            }
            .foregroundStyle(.white)
            .padding(12)
            .background(oge.renk.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            HStack(alignment: .top, spacing: 12) {
                SaatEtiketi(metin: saatMetni)
                VStack(alignment: .leading, spacing: 2) {
                    UstEtiket(metin: oge.etiket)
                    Text(oge.baslik)
                        .font(.body.weight(.semibold))
                        .strikethrough(oge.gorev?.tamam == true)
                    if !oge.alt.isEmpty {
                        Text(oge.alt).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if let g = oge.gorev {
                    OnayKutusu(acik: g.tamam) {
                        g.tamam.toggle()
                        g.tamamTarihi = g.tamam ? Date() : nil
                        try? context.save()
                    }
                }
            }
            .satir(oge.renk)
            .opacity(bitti || oge.gorev?.tamam == true ? 0.55 : 1)
        }
    }

    private var saatMetni: String {
        guard let b = oge.baslangic else { return "Gün boyu" }
        return b.formatted(.dateTime.hour().minute().locale(Bicim.tr))
    }
}

// MARK: - Alışkanlık satırı (Bugün + Alışkanlıklar ekranı)

struct AliskanlikSatiri: View {
    let aliskanlik: Aliskanlik
    let kayitlar: [Date: GunKaydi]
    let tamGorunum: Bool
    @Environment(\.modelContext) private var context

    var body: some View {
        let bugun = Date().gunBasi
        let yapildi = kayitlar[bugun]?.aliskanliklar.contains(aliskanlik.id) == true
        let seri = Planlama.seri(aliskanlik, kayitlar: kayitlar)
        HStack(spacing: 12) {
            OnayKutusu(acik: yapildi) {
                let k = GunKaydi.bul(bugun, context)
                if let i = k.aliskanliklar.firstIndex(of: aliskanlik.id) {
                    k.aliskanliklar.remove(at: i)
                } else {
                    k.aliskanliklar.append(aliskanlik.id)
                }
                try? context.save()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(aliskanlik.ad).font(.body.weight(.medium))
                if tamGorunum {
                    HStack(spacing: 3) {
                        ForEach((0..<7).reversed(), id: \.self) { n in
                            let gun = bugun.gunEkle(-n)
                            RoundedRectangle(cornerRadius: 3)
                                .fill(kayitlar[gun]?.aliskanliklar.contains(aliskanlik.id) == true
                                      ? Color.green : Color(.systemGray4))
                                .frame(width: 12, height: 12)
                                .accessibilityLabel(Bicim.kisaTarih(gun))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            if seri > 0 {
                Text("🔥 \(seri) gün")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
            }
        }
        .satir()
    }
}

// MARK: - Spor özeti

private struct SporOzetKart: View {
    let antrenman: GununAntrenmani?
    let setSayisi: Int
    let ogunler: [Ogun]
    let kayit: GunKaydi?
    let ac: () -> Void

    var body: some View {
        let yenen = ogunler.filter { kayit?.ogunler.contains($0.id) == true }.count
        let siradaki = ogunler.first { kayit?.ogunler.contains($0.id) != true }
        Kart("Spor & beslenme", ikon: "dumbbell.fill",
             renk: antrenman.map { Renkler.antrenman($0.plan.gun) } ?? .gray,
             sag: { Button("Aç", action: ac).font(.subheadline.weight(.semibold)) }) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    UstEtiket(metin: "Antrenman")
                    Text(antrenman?.plan.ad ?? "Off").font(.title3.bold())
                    Text(antrenman == nil ? "Dinlenme günü"
                         : setSayisi > 0 ? "\(setSayisi) set kaydedildi"
                         : "Saat \(Saat.metin(antrenman!.saat))")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .satir()
                VStack(alignment: .leading, spacing: 2) {
                    UstEtiket(metin: "Öğünler")
                    Text("\(yenen)/\(ogunler.count)").font(.title3.bold().monospacedDigit())
                    Text(ogunler.isEmpty ? "Öğün planı yok"
                         : siradaki.map { "Sıradaki \(Saat.metin($0.saat)) · \($0.ad)" } ?? "Hepsi tamam")
                        .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .satir()
            }
        }
    }
}

// MARK: - Günün notu

private struct NotKart: View {
    let tarih: Date
    @Environment(\.modelContext) private var context
    @Query private var kayitlar: [GunKaydi]
    @State private var metin = ""
    @State private var yuklendi = false

    init(tarih: Date) {
        self.tarih = tarih
        let hedef = tarih.gunBasi
        _kayitlar = Query(filter: #Predicate<GunKaydi> { $0.tarih == hedef })
    }

    var body: some View {
        Kart("Günün notu", ikon: "note.text", renk: .purple) {
            TextField("Fikirler, hatırlatmalar, günün nasıl geçti…", text: $metin, axis: .vertical)
                .lineLimit(4...10)
                .padding(12)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .onAppear {
            metin = kayitlar.first?.not ?? ""
            yuklendi = true
        }
        .onChange(of: metin) { _, yeni in
            guard yuklendi, yeni != kayitlar.first?.not ?? "" else { return }
            GunKaydi.bul(tarih, context).not = yeni
        }
        .onDisappear { try? context.save() }
    }
}
