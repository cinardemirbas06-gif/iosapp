import SwiftUI
import SwiftData

struct SporView: View {
    enum Bolum: String, CaseIterable, Identifiable {
        case kayit = "Kayıt"
        case gecmis = "Geçmiş"
        case beslenme = "Beslenme"
        case ilerleme = "İlerleme"
        case program = "Program"
        var id: Self { self }
    }

    @AppStorage("sporBolum") private var bolum: Bolum = .kayit
    @State private var kayitTarihi = Date().gunBasi

    var body: some View {
        NavigationStack {
            Group {
                switch bolum {
                case .kayit:
                    KayitView(tarih: $kayitTarihi)
                case .gecmis:
                    GecmisView { gun in
                        kayitTarihi = gun
                        bolum = .kayit
                    }
                case .beslenme:
                    BeslenmeView()
                case .ilerleme:
                    IlerlemeView()
                case .program:
                    ProgramView()
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Picker("Bölüm", selection: $bolum) {
                    ForEach(Bolum.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(.bar)
            }
            .navigationTitle("Spor")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// "Nasıl yapılır" sayfasını açmak için.
struct RehberSecimi: Identifiable {
    let ad: String
    var id: String { ad }
}

// MARK: - Kayıt (set set)

struct KayitView: View {
    @Binding var tarih: Date

    @Environment(\.modelContext) private var context
    @Query(sort: \AntrenmanGunu.gun) private var planlar: [AntrenmanGunu]
    @Query private var degisiklikler: [GunDegisikligi]
    @Query(sort: \SetKaydi.sira) private var setler: [SetKaydi]
    @Query private var gunKayitlari: [GunKaydi]

    @State private var rehber: RehberSecimi?
    @State private var yeniHareket = ""
    @State private var yeniSema = ""
    @State private var duzenle = false

    var body: some View {
        let gun = tarih.gunBasi
        let antrenman = Planlama.antrenman(gun, planlar: planlar, degisiklikler: degisiklikler)
        let kayit = gunKayitlari.first { $0.tarih == gun }
        let hareketler = Planlama.hareketler(gun, antrenman: antrenman, kayit: kayit, setler: setler)
        let degisiklik = degisiklikler.first { $0.tarih == gun }

        List {
            Section {
                GunSecici(tarih: $tarih)
                GunPlaniSecici(tarih: gun, antrenman: antrenman, planlar: planlar, degisiklik: degisiklik)
            } header: {
                Text(antrenman?.plan.ad ?? (degisiklik?.off == true ? "Off yaptın" : "Dinlenme günü"))
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .textCase(nil)
            } footer: {
                if antrenman == nil {
                    Text("Yine de gittiysen hangi antrenmanı yaptığını seç; bu gün ona göre kaydedilir.")
                }
            }

            ForEach(hareketler) { h in
                HareketBolumu(hareket: h, tarih: gun,
                              antrenmanAdi: antrenman?.plan.ad ?? "",
                              setler: setler.filter { $0.tarih == gun && $0.hareket == h.ad },
                              sonKayit: Planlama.sonKayit(h.ad, once: gun, setler: setler),
                              duzenle: duzenle,
                              rehberAc: { rehber = RehberSecimi(ad: h.ad) },
                              gundenKaldir: { gundenKaldir(h, antrenman: antrenman) },
                              programdanSil: { programdanSil(h.ad, antrenman: antrenman) })
            }

            if antrenman != nil || !hareketler.isEmpty {
                Section("Hareket ekle") {
                    TextField("Hareket (ör. Pec deck)", text: $yeniHareket)
                    TextField("Set×tekrar (ör. 3×12)", text: $yeniSema)
                    HStack {
                        Button("Sadece bu güne") { hareketEkle(programa: false, antrenman: antrenman) }
                            .buttonStyle(.bordered)
                        Spacer()
                        Button("Programa ekle") { hareketEkle(programa: true, antrenman: antrenman) }
                            .buttonStyle(.borderedProminent)
                            .disabled(antrenman == nil)
                    }
                    .disabled(yeniHareket.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if !hareketler.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button(duzenle ? "Bitti" : "Düzenle") { duzenle.toggle() }
                }
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Tamam") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .sheet(item: $rehber) { r in
            NavigationStack { HareketRehberiView(ad: r.ad) }
                .presentationDetents([.medium, .large])
        }
        .onDisappear { try? context.save() }
    }

    private func hareketEkle(programa: Bool, antrenman: GununAntrenmani?) {
        let ad = yeniHareket.trimmingCharacters(in: .whitespaces)
        guard !ad.isEmpty else { return }
        let kayit = GunKaydi.bul(tarih, context)
        kayit.atlananHareketler.removeAll { $0 == ad }
        if programa, let plan = antrenman?.plan {
            if !plan.hareketler.contains(where: { $0.ad == ad }) {
                let sira = (plan.hareketler.map(\.sira).max() ?? -1) + 1
                plan.hareketler.append(PlanHareket(ad: ad, sema: yeniSema, sira: sira))
            }
            PhoneBaglanti.shared.programiGonder()
        } else if !kayit.ekHareketler.contains(ad) {
            kayit.ekHareketler.append(ad)
        }
        try? context.save()
        yeniHareket = ""
        yeniSema = ""
    }

    private func gundenKaldir(_ h: GunHareketi, antrenman: GununAntrenmani?) {
        let kayit = GunKaydi.bul(tarih, context)
        kayit.ekHareketler.removeAll { $0 == h.ad }
        if antrenman?.plan.hareketler.contains(where: { $0.ad == h.ad }) == true,
           !kayit.atlananHareketler.contains(h.ad) {
            kayit.atlananHareketler.append(h.ad)
        }
        let gun = tarih.gunBasi
        for s in setler where s.tarih == gun && s.hareket == h.ad { context.delete(s) }
        try? context.save()
    }

    private func programdanSil(_ ad: String, antrenman: GununAntrenmani?) {
        guard let plan = antrenman?.plan else { return }
        for h in plan.hareketler where h.ad == ad {
            plan.hareketler.removeAll { $0.id == h.id }
            context.delete(h)
        }
        let gun = tarih.gunBasi
        for s in setler where s.tarih == gun && s.hareket == ad && !s.dolu { context.delete(s) }
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
    }
}

/// ‹ 5 Aralık Cuma › + Bugün
private struct GunSecici: View {
    @Binding var tarih: Date

    var body: some View {
        HStack {
            Button { tarih = tarih.gunEkle(-1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("Önceki gün")
            Spacer()
            VStack(spacing: 0) {
                Text(Calendar.current.isDateInToday(tarih) ? "Bugün" : Bicim.uzunTarih(tarih))
                    .font(.headline)
                if !Calendar.current.isDateInToday(tarih) {
                    Button("Bugüne dön") { tarih = Date().gunBasi }
                        .font(.caption)
                }
            }
            Spacer()
            Button { tarih = tarih.gunEkle(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("Sonraki gün")
                .disabled(Calendar.current.isDateInToday(tarih))
        }
        .buttonStyle(.borderless)
    }
}

/// Günün antrenmanını değiştirme: çipler + "Plana dön" + saat.
struct GunPlaniSecici: View {
    let tarih: Date
    let antrenman: GununAntrenmani?
    let planlar: [AntrenmanGunu]
    let degisiklik: GunDegisikligi?
    @Environment(\.modelContext) private var context

    var body: some View {
        let planli = planlar.first { $0.gun == HaftaGunu.gun(of: tarih) }
        VStack(alignment: .leading, spacing: 8) {
            Cipler(secenekler: planlar.map { ($0.gun, "\($0.ad) · \(HaftaGunu.kisaAd($0.gun))") } + [(0, "Off")],
                   secili: antrenman?.plan.gun ?? 0,
                   renk: antrenman.map { Renkler.antrenman($0.plan.gun) } ?? .gray) { sec($0, planli: planli) }

            if let degisiklik {
                HStack {
                    Text("Plandan farklı · plan: \(planli.map { "\($0.ad) \(Saat.metin($0.saat))" } ?? "Off")")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Plana dön") { plandanSil(degisiklik) }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.borderless)
                }
                if !degisiklik.off {
                    DatePicker("Saat", selection: Binding(
                        get: { Saat.tarih(degisiklik.saat, gun: tarih) },
                        set: { degisiklik.saat = Saat.dakika($0); kaydet() }
                    ), displayedComponents: .hourAndMinute)
                }
            }
        }
    }

    /// 0 = Off, diğerleri haftanın günü (hangi günün antrenmanı)
    private func sec(_ secim: Int, planli: AntrenmanGunu?) {
        let planinkiMi = secim == 0 ? planli == nil : planli?.gun == secim
        if planinkiMi {
            if let degisiklik { plandanSil(degisiklik) }
            return
        }
        let d = degisiklik ?? {
            let yeni = GunDegisikligi(tarih: tarih, off: false)
            context.insert(yeni)
            return yeni
        }()
        d.off = secim == 0
        if secim != 0 {
            d.kaynakGun = secim
            d.saat = planlar.first { $0.gun == secim }?.saat ?? 1080
        }
        kaydet()
    }

    private func plandanSil(_ d: GunDegisikligi) {
        context.delete(d)
        kaydet()
    }

    private func kaydet() {
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
    }
}

/// Bir hareketin bölümü: son kayıt, setler, "+ Set ekle".
private struct HareketBolumu: View {
    let hareket: GunHareketi
    let tarih: Date
    let antrenmanAdi: String
    let setler: [SetKaydi]
    let sonKayit: (tarih: Date, setler: [SetKaydi])?
    let duzenle: Bool
    let rehberAc: () -> Void
    let gundenKaldir: () -> Void
    let programdanSil: () -> Void

    @Environment(\.modelContext) private var context
    @State private var silOnay = false

    var body: some View {
        Section {
            if let bilgi = HareketKutuphanesi.bilgi(hareket.ad) {
                Button(action: rehberAc) {
                    HStack(spacing: 6) {
                        KasCipleri(bilgi: bilgi, sinir: 3)
                        Spacer(minLength: 0)
                        Text("Nasıl yapılır").font(.caption.weight(.semibold))
                        Image(systemName: "chevron.right").font(.caption2)
                    }
                }
                .buttonStyle(.borderless)
            }

            Text(sonKayit.map { "Son (\(Bicim.kisaTarih($0.tarih))): " + $0.setler.map(\.metin).joined(separator: "  ") } ?? "İlk kayıt")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            ForEach(Array(setler.enumerated()), id: \.element.id) { i, s in
                SetSatiri(set: s, numara: i + 1)
            }
            .onDelete { indeksler in
                for i in indeksler { context.delete(setler[i]) }
                try? context.save()
            }

            Button {
                setEkle()
            } label: {
                Label("Set ekle", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
            }
        } header: {
            HStack {
                Text(hareket.ad)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .textCase(nil)
                if hareket.kaynak == .gun {
                    Rozet(metin: "bugüne özel")
                }
                Spacer()
                if !hareket.sema.isEmpty {
                    Text(hareket.sema).font(.caption.monospacedDigit()).textCase(nil)
                }
                if duzenle {
                    Button(role: .destructive) { silOnay = true } label: {
                        Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                    }
                    .accessibilityLabel("\(hareket.ad) kaldır")
                }
            }
        }
        .confirmationDialog("“\(hareket.ad)” kaldırılsın mı?", isPresented: $silOnay, titleVisibility: .visible) {
            Button(Calendar.current.isDateInToday(tarih) ? "Sadece bugünden" : "Sadece bu günden", action: gundenKaldir)
            if hareket.kaynak == .plan {
                Button("Programdan sil", role: .destructive, action: programdanSil)
            }
        } message: {
            if !setler.isEmpty { Text("Bu günün setleri de silinir.") }
        }
    }

    private func setEkle() {
        let onceki = setler.last
        let yeni = SetKaydi(tarih: tarih, hareket: hareket.ad,
                            sira: (setler.map(\.sira).max() ?? -1) + 1,
                            kg: onceki?.kg ?? sonKayit?.setler.first?.kg,
                            antrenman: antrenmanAdi)
        context.insert(yeni)
        try? context.save()
    }
}

/// 1  [ 60 ] kg × [ 10 ] tekrar
private struct SetSatiri: View {
    @Bindable var set: SetKaydi
    let numara: Int

    @State private var kg = ""
    @State private var tekrar = ""

    var body: some View {
        HStack(spacing: 8) {
            Text("\(numara)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Renkler.gun, in: Circle())
            alan("kg", metin: $kg, klavye: .decimalPad)
            Text("×").font(.headline).foregroundStyle(.secondary)
            alan("tekrar", metin: $tekrar, klavye: .numberPad)
            if set.kaynak == "Apple Watch" {
                Image(systemName: "applewatch").foregroundStyle(.secondary)
                    .accessibilityLabel("Apple Watch'tan")
            }
        }
        .onAppear {
            kg = set.kg.map(Bicim.sayi) ?? ""
            tekrar = set.tekrar.map(String.init) ?? ""
        }
        .onChange(of: kg) { _, yeni in set.kg = SayiGirdisi.double(yeni) }
        .onChange(of: tekrar) { _, yeni in set.tekrar = Int(yeni.trimmingCharacters(in: .whitespaces)) }
    }

    private func alan(_ ipucu: String, metin: Binding<String>, klavye: UIKeyboardType) -> some View {
        TextField(ipucu, text: metin)
            .keyboardType(klavye)
            .multilineTextAlignment(.center)
            .font(.body.monospacedDigit().weight(.medium))
            .padding(.vertical, 6)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Ana kaslar koyu, yardımcı kaslar açık çip.
struct KasCipleri: View {
    let bilgi: HareketBilgisi
    var sinir = 10

    var body: some View {
        let kaslar = bilgi.ana.map { ($0, true) } + bilgi.yardimci.map { ($0, false) }
        HStack(spacing: 4) {
            ForEach(Array(kaslar.prefix(sinir).enumerated()), id: \.offset) { _, k in
                Text(k.0)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .foregroundStyle(k.1 ? Color.white : Renkler.gun)
                    .background(k.1 ? Renkler.gun : Renkler.gun.opacity(0.14), in: Capsule())
            }
        }
    }
}
