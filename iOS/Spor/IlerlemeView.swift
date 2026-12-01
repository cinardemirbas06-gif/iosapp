import SwiftUI
import SwiftData
import Charts

struct IlerlemeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SetKaydi.tarih) private var setler: [SetKaydi]
    @Query(sort: \VucutOlcumu.tarih) private var olcumler: [VucutOlcumu]
    @Query private var planlar: [AntrenmanGunu]

    @State private var secilenHareket: String?
    @State private var olcumTarihi = Date()
    @State private var kilo = ""
    @State private var yag = ""
    @State private var bel = ""

    private var hareketAdlari: [String] {
        let tumu = Set(planlar.flatMap { $0.hareketler.map(\.ad) } + setler.map(\.hareket)).filter { !$0.isEmpty }
        return tumu.sorted { $0.localizedCompare($1) == .orderedAscending }
    }

    var body: some View {
        let adlar = hareketAdlari
        let kayitli = adlar.filter { ad in setler.contains { $0.hareket == ad && ($0.kg ?? 0) > 0 } }
        let hareket = secilenHareket.flatMap { adlar.contains($0) ? $0 : nil } ?? kayitli.first ?? adlar.first

        ScrollView {
            VStack(spacing: 16) {
                KasKarti(setler: setler)

                Kart("Hareket gelişimi", ikon: "chart.line.uptrend.xyaxis", renk: Renkler.gun) {
                    if adlar.isEmpty {
                        Text("Henüz hareket yok.").foregroundStyle(.secondary)
                    } else {
                        Picker("Hareket", selection: Binding(get: { hareket ?? "" }, set: { secilenHareket = $0 })) {
                            ForEach(adlar, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.menu)
                        Text("Her antrenmandaki en ağır set (kg)").font(.caption).foregroundStyle(.secondary)
                        CizgiGrafik(noktalar: enAgir(hareket ?? ""), birim: "kg")
                    }
                }

                Kart("Haftalık hacim", ikon: "chart.bar.fill", renk: Renkler.gun) {
                    Text("Son 8 hafta · toplam kg × tekrar").font(.caption).foregroundStyle(.secondary)
                    HaftalikHacimGrafik(setler: setler)
                }

                Kart("Vücut ölçüleri", ikon: "figure", renk: Renkler.gun) {
                    olcumFormu
                    Text("Kilo (kg)").font(.caption).foregroundStyle(.secondary)
                    CizgiGrafik(noktalar: olcumler.compactMap { o in o.kilo.map { (o.tarih, $0) } }, birim: "kg")
                    if !olcumler.isEmpty { olcumTablosu }
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .scrollDismissesKeyboard(.interactively)
    }

    private func enAgir(_ ad: String) -> [(Date, Double)] {
        let gruplar = Dictionary(grouping: setler.filter { $0.hareket == ad && ($0.kg ?? 0) > 0 }, by: \.tarih)
        return gruplar.map { ($0.key, $0.value.compactMap(\.kg).max() ?? 0) }.sorted { $0.0 < $1.0 }
    }

    private var olcumFormu: some View {
        VStack(spacing: 8) {
            DatePicker("Tarih", selection: $olcumTarihi, displayedComponents: .date)
            HStack(spacing: 8) {
                olcumAlani("Kilo (kg)", $kilo)
                olcumAlani("Yağ %", $yag)
                olcumAlani("Bel (cm)", $bel)
            }
            Button("Ölçüm ekle") {
                context.insert(VucutOlcumu(tarih: olcumTarihi, kilo: SayiGirdisi.double(kilo),
                                           yag: SayiGirdisi.double(yag), bel: SayiGirdisi.double(bel)))
                try? context.save()
                kilo = ""; yag = ""; bel = ""
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity)
            .disabled([kilo, yag, bel].allSatisfy { SayiGirdisi.double($0) == nil })
        }
    }

    private func olcumAlani(_ ipucu: String, _ metin: Binding<String>) -> some View {
        TextField(ipucu, text: metin)
            .keyboardType(.decimalPad)
            .padding(9)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private var olcumTablosu: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                Text("Tarih"); Text("Kilo"); Text("Yağ %"); Text("Bel"); Text("")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            Divider()
            ForEach(olcumler.reversed()) { o in
                GridRow {
                    Text(Bicim.kisaTarih(o.tarih))
                    Text(o.kilo.map(Bicim.sayi) ?? "–").monospacedDigit()
                    Text(o.yag.map(Bicim.sayi) ?? "–").monospacedDigit()
                    Text(o.bel.map(Bicim.sayi) ?? "–").monospacedDigit()
                    Button(role: .destructive) {
                        context.delete(o)
                        try? context.save()
                    } label: {
                        Image(systemName: "xmark").font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Ölçümü sil")
                }
                .font(.subheadline)
            }
        }
    }
}

// MARK: - Grafikler

private struct CizgiGrafik: View {
    let noktalar: [(Date, Double)]
    let birim: String

    var body: some View {
        if noktalar.count < 2 {
            Text(noktalar.isEmpty ? "Grafik için en az 2 kayıt gerekli."
                 : "Grafik için en az 2 kayıt gerekli (şu an: \(Bicim.sayi(noktalar[0].1)) \(birim)).")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        } else {
            let enDusuk = noktalar.map { $0.1 }.min() ?? 0
            let enYuksek = noktalar.map { $0.1 }.max() ?? 1
            let pay = max((enYuksek - enDusuk) * 0.15, 1)
            Chart {
                ForEach(noktalar.indices, id: \.self) { i in
                    AreaMark(x: .value("Tarih", noktalar[i].0),
                             yStart: .value("Alt", enDusuk - pay),
                             yEnd: .value(birim, noktalar[i].1))
                        .foregroundStyle(Renkler.gun.opacity(0.12))
                    LineMark(x: .value("Tarih", noktalar[i].0), y: .value(birim, noktalar[i].1))
                        .foregroundStyle(Renkler.gun)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    PointMark(x: .value("Tarih", noktalar[i].0), y: .value(birim, noktalar[i].1))
                        .foregroundStyle(Renkler.gun)
                        .annotation(position: .top) {
                            if i == noktalar.count - 1 {
                                Text("\(Bicim.sayi(noktalar[i].1)) \(birim)")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                }
            }
            .chartYScale(domain: (enDusuk - pay)...(enYuksek + pay))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) {
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Bicim.tr))
                }
            }
            .frame(height: 180)
        }
    }
}

private struct HaftaHacmi: Identifiable {
    let hafta: Date
    let ton: Double
    var id: Date { hafta }
}

private struct KasSayisi: Identifiable {
    let grup: String
    let deger: Double
    var id: String { grup }
}

private struct HaftalikHacimGrafik: View {
    let setler: [SetKaydi]

    var body: some View {
        let buHafta = Date().haftaBasi
        let haftalar = (0..<8).reversed().map { buHafta.gunEkle(-7 * $0) }
        let hacimler: [HaftaHacmi] = haftalar.map { h in
            HaftaHacmi(hafta: h, ton: setler.filter { $0.tarih >= h && $0.tarih < h.gunEkle(7) }
                .reduce(0.0) { $0 + $1.hacim } / 1000)
        }
        if hacimler.allSatisfy({ $0.ton == 0 }) {
            Text("Henüz antrenman kaydı yok.")
                .font(.footnote).foregroundStyle(.secondary)
        } else {
            Chart(hacimler) { h in
                BarMark(x: .value("Hafta", Bicim.kisaTarih(h.hafta)), y: .value("Hacim", h.ton))
                    .foregroundStyle(Renkler.gunGradyan)
                    .cornerRadius(5)
            }
            .chartYAxis {
                AxisMarks { d in
                    AxisGridLine()
                    AxisValueLabel { if let v = d.as(Double.self) { Text("\(Bicim.sayi(v))t") } }
                }
            }
            .frame(height: 170)
        }
    }
}

/// Bu hafta hangi kas grubu kaç set çalıştı (ana kas 1, yardımcı ½).
private struct KasKarti: View {
    let setler: [SetKaydi]

    var body: some View {
        let hb = Date().haftaBasi
        let sayim = kasSayimi(setler.filter { $0.tarih >= hb && $0.tarih < hb.gunEkle(7) && $0.dolu })
        let enCok = max(sayim.map(\.deger).max() ?? 1, 1)
        let calismayan = sayim.filter { $0.deger == 0 }.map(\.grup)

        Kart("Bu hafta çalışan kaslar", ikon: "figure.strengthtraining.traditional", renk: Renkler.gun) {
            Text("Set sayısı · ana kas 1, yardımcı kas ½ set sayılır").font(.caption).foregroundStyle(.secondary)
            VStack(spacing: 7) {
                ForEach(sayim) { k in
                    let grup = k.grup, deger = k.deger
                    HStack(spacing: 10) {
                        Text(grup).font(.subheadline).frame(width: 84, alignment: .leading)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color(.tertiarySystemFill))
                                Capsule().fill(Renkler.gunGradyan)
                                    .frame(width: g.size.width * deger / enCok)
                            }
                        }
                        .frame(height: 12)
                        Text(deger > 0 ? Bicim.sayi(deger) : "–")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(deger > 0 ? .primary : .secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }
            if !calismayan.isEmpty {
                Text("Bu hafta hiç çalışmadığın: \(calismayan.joined(separator: ", "))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func kasSayimi(_ setler: [SetKaydi]) -> [KasSayisi] {
        var sayim: [String: Double] = Dictionary(uniqueKeysWithValues: HareketKutuphanesi.kasGruplari.map { ($0, 0) })
        for s in setler {
            guard let b = HareketKutuphanesi.bilgi(s.hareket) else { continue }
            let ana = Set(b.ana.compactMap(HareketKutuphanesi.kasGrubu))
            for g in ana { sayim[g, default: 0] += 1 }
            for g in Set(b.yardimci.compactMap(HareketKutuphanesi.kasGrubu)) where !ana.contains(g) {
                sayim[g, default: 0] += 0.5
            }
        }
        return sayim.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }
            .map { KasSayisi(grup: $0.key, deger: $0.value) }
    }
}
