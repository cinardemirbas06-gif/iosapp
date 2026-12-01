import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct GecmisView: View {
    let duzenle: (Date) -> Void

    @Query(sort: \SetKaydi.tarih, order: .reverse) private var setler: [SetKaydi]
    @State private var sadeceBuAy = true

    private struct Gun: Identifiable {
        let tarih: Date
        let antrenman: String
        let hareketler: [(ad: String, setler: [SetKaydi])]
        var id: Date { tarih }
        var setSayisi: Int { hareketler.reduce(0) { $0 + $1.setler.count } }
        var hacim: Double { hareketler.reduce(0) { $0 + $1.setler.reduce(0) { $0 + $1.hacim } } }
    }

    private var gunler: [Gun] {
        let ayBasi = Date().ayBasi
        let dolu = setler.filter { $0.dolu && (!sadeceBuAy || $0.tarih >= ayBasi) }
        return Dictionary(grouping: dolu, by: \.tarih)
            .map { tarih, liste in
                var sira: [String] = []
                for s in liste.sorted(by: { $0.sira < $1.sira }) where !sira.contains(s.hareket) { sira.append(s.hareket) }
                let hareketler = sira.map { ad in (ad: ad, setler: liste.filter { $0.hareket == ad }.sorted { $0.sira < $1.sira }) }
                return Gun(tarih: tarih, antrenman: liste.first { !$0.antrenman.isEmpty }?.antrenman ?? "Antrenman",
                           hareketler: hareketler)
            }
            .sorted { $0.tarih > $1.tarih }
    }

    var body: some View {
        let liste = gunler
        let toplamSet = liste.reduce(0) { $0 + $1.setSayisi }
        let toplamHacim = liste.reduce(0) { $0 + $1.hacim }

        List {
            Section {
                Picker("Aralık", selection: $sadeceBuAy) {
                    Text("Bu ay").tag(true)
                    Text("Tümü").tag(false)
                }
                .pickerStyle(.segmented)

                HStack(spacing: 8) {
                    ozet("Antrenman günü", "\(liste.count)")
                    ozet("Toplam set", "\(toplamSet)", alt: "\(Bicim.sayi(toplamHacim / 1000)) ton hacim")
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))

                ShareLink(item: CSVBelgesi(metin: csv()),
                          preview: SharePreview("antrenman-gecmisi.csv", image: Image(systemName: "tablecells"))) {
                    Label("Tüm geçmişi CSV olarak paylaş", systemImage: "square.and.arrow.up")
                }
                .disabled(setler.isEmpty)
            } footer: {
                Text("CSV dosyası Excel ve Numbers ile açılır.")
            }

            ForEach(liste) { gun in
                Section {
                    ForEach(gun.hareketler, id: \.ad) { h in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(h.ad).font(.body.weight(.semibold))
                            Text(h.setler.map { "\($0.metin)" }.joined(separator: "   "))
                                .font(.callout.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("Hacim \(Int(gun.hacim).formatted(.number.locale(Bicim.tr))) kg")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        Spacer()
                        Button("Düzenle") { duzenle(gun.tarih) }
                            .font(.subheadline.weight(.semibold))
                            .buttonStyle(.borderless)
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(gun.tarih.formatted(.dateTime.day().month(.wide).year().weekday(.wide).locale(Bicim.tr)))
                        HStack {
                            Text(gun.antrenman).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Rozet(metin: "\(gun.setSayisi) set")
                        }
                    }
                    .textCase(nil)
                }
            }
        }
        .overlay {
            if liste.isEmpty {
                ContentUnavailableView(sadeceBuAy ? "Bu ay kayıt yok" : "Henüz kayıt yok",
                                       systemImage: "list.bullet.clipboard",
                                       description: Text("Kayıt sekmesinden set girdiğinde her gün tarihiyle burada birikir."))
                    .padding(.top, 200)
            }
        }
    }

    private func ozet(_ etiket: String, _ deger: String, alt: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            UstEtiket(metin: etiket)
            Text(deger).font(.title2.bold().monospacedDigit())
            if let alt { Text(alt).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    /// Excel'in Türkçe ayarlarıyla açılsın diye ; ayraç ve virgüllü ondalık.
    private func csv() -> String {
        func alan(_ s: String) -> String {
            s.contains(";") || s.contains("\"") || s.contains("\n") ? "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\"" : s
        }
        func sayi(_ d: Double) -> String { Bicim.sayi(d) }
        var satirlar = ["Tarih;Gün;Antrenman;Hareket;Set;Kg;Tekrar;Hacim (kg)"]
        let tumu = setler.filter(\.dolu).sorted { ($0.tarih, $0.hareket, $0.sira) < ($1.tarih, $1.hareket, $1.sira) }
        var sayac: [String: Int] = [:]
        func iso(_ d: Date) -> String {
            let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
            return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        }
        for s in tumu {
            let anahtar = "\(s.tarih.timeIntervalSince1970)-\(s.hareket)"
            sayac[anahtar, default: 0] += 1
            satirlar.append([
                iso(s.tarih),
                HaftaGunu.ad(HaftaGunu.gun(of: s.tarih)),
                alan(s.antrenman),
                alan(s.hareket),
                "\(sayac[anahtar]!)",
                s.kg.map(sayi) ?? "",
                s.tekrar.map(String.init) ?? "",
                sayi(s.hacim)
            ].joined(separator: ";"))
        }
        return "\u{FEFF}" + satirlar.joined(separator: "\r\n")
    }
}

struct CSVBelgesi: Transferable {
    let metin: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data($0.metin.utf8) }
            .suggestedFileName("antrenman-gecmisi.csv")
    }
}

// MARK: - Beslenme

struct BeslenmeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Ogun.saat) private var ogunler: [Ogun]
    @Query private var gunKayitlari: [GunKaydi]

    @State private var yeniAd = ""
    @State private var yeniSaat = Saat.tarih(8 * 60, gun: .now)
    @State private var yeniAciklama = ""

    var body: some View {
        let bugun = Date().gunBasi
        let kayit = gunKayitlari.first { $0.tarih == bugun }
        let yenen = ogunler.filter { kayit?.ogunler.contains($0.id) == true }.count

        List {
            Section {
                if ogunler.isEmpty {
                    Text("Henüz öğün planı yok. Aşağıdan ekle; her gün buradan tiklersin.")
                        .foregroundStyle(.secondary)
                }
                ForEach(ogunler) { o in
                    let yendi = kayit?.ogunler.contains(o.id) == true
                    HStack(alignment: .top, spacing: 12) {
                        SaatEtiketi(metin: Saat.metin(o.saat))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.ad).font(.body.weight(.semibold)).strikethrough(yendi)
                            if !o.aciklama.isEmpty {
                                Text(o.aciklama).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        OnayKutusu(acik: yendi) { degistir(o) }
                    }
                    .opacity(yendi ? 0.6 : 1)
                }
                .onDelete { indeksler in
                    for i in indeksler { context.delete(ogunler[i]) }
                    try? context.save()
                }
            } header: {
                HStack {
                    Text("Bugünkü öğünler")
                    Spacer()
                    if !ogunler.isEmpty { Text("\(yenen)/\(ogunler.count)").monospacedDigit() }
                }
            }

            Section("Öğün ekle") {
                TextField("Öğün (ör. Kahvaltı, Shake)", text: $yeniAd)
                DatePicker("Saat", selection: $yeniSaat, displayedComponents: .hourAndMinute)
                TextField("İçerik (isteğe bağlı)", text: $yeniAciklama, axis: .vertical)
                Button("Ekle") {
                    context.insert(Ogun(ad: yeniAd.trimmingCharacters(in: .whitespaces),
                                        saat: Saat.dakika(yeniSaat), aciklama: yeniAciklama))
                    try? context.save()
                    yeniAd = ""
                    yeniAciklama = ""
                }
                .disabled(yeniAd.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func degistir(_ o: Ogun) {
        let k = GunKaydi.bul(Date(), context)
        if let i = k.ogunler.firstIndex(of: o.id) { k.ogunler.remove(at: i) } else { k.ogunler.append(o.id) }
        try? context.save()
    }
}
