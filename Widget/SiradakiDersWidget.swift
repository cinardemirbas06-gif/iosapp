import WidgetKit
import SwiftUI

// Kadran komplikasyonu: sıradaki ders ve saati.
// Veri, saat uygulamasının App Group'a yazdığı programdan okunur.

struct DersGirdisi: TimelineEntry {
    let date: Date
    let olay: DersOlayi?
}

struct SiradakiDersSaglayici: TimelineProvider {
    func placeholder(in context: Context) -> DersGirdisi {
        let an = Date()
        let ornek = DersDTO(id: UUID(), ad: "Matematik", gun: HaftaGunu.gun(of: an),
                            baslangic: 9 * 60, bitis: 9 * 60 + 50, yer: "B204")
        return DersGirdisi(date: an, olay: DersOlayi(ders: ornek,
                                                     baslangic: Saat.tarih(ornek.baslangic, gun: an),
                                                     bitis: Saat.tarih(ornek.bitis, gun: an)))
    }

    func getSnapshot(in context: Context, completion: @escaping (DersGirdisi) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        let an = Date()
        completion(DersGirdisi(date: an, olay: PaylasilanDepo.yukle().siradakiDers(an)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DersGirdisi>) -> Void) {
        let program = PaylasilanDepo.yukle()
        let simdi = Date()

        // Her dersin başlangıcında ve bitişinde komplikasyon değişir.
        var anlar: Set<Date> = [simdi]
        for olay in program.dersOlaylari(baslangic: simdi, gunSayisi: 2) {
            if olay.baslangic > simdi { anlar.insert(olay.baslangic) }
            if olay.bitis > simdi { anlar.insert(olay.bitis) }
        }

        let girdiler = anlar.sorted().map { DersGirdisi(date: $0, olay: program.siradakiDers($0)) }
        let yarin = Calendar.current.startOfDay(for: simdi.addingTimeInterval(86_400))
        let yenile = max(girdiler.last?.date ?? simdi, yarin)
        completion(Timeline(entries: girdiler, policy: .after(yenile)))
    }
}

struct SiradakiDersGorunumu: View {
    @Environment(\.widgetFamily) private var aile
    let girdi: DersGirdisi

    var body: some View {
        switch aile {
        case .accessoryCircular: dairesel
        case .accessoryCorner: kose
        case .accessoryInline: satir
        default: dikdortgen
        }
    }

    // Saat metni: bugün değilse gün kısaltması ekler.
    private func saatMetni(_ olay: DersOlayi) -> String {
        let saat = Saat.metin(olay.ders.baslangic)
        return Calendar.current.isDate(olay.baslangic, inSameDayAs: girdi.date)
            ? saat
            : "\(HaftaGunu.kisaAd(olay.ders.gun)) \(saat)"
    }

    private var dikdortgen: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let olay = girdi.olay {
                Text(olay.suruyor(girdi.date) ? "ŞU AN" : "SIRADAKİ DERS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.blue)
                Text(olay.ders.ad)
                    .font(.headline)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(olay.ders.yer.isEmpty
                     ? Saat.aralik(olay.ders.baslangic, olay.ders.bitis)
                     : "\(saatMetni(olay)) · \(olay.ders.yer)")
                    .font(.caption)
                    .lineLimit(1)
                if !olay.suruyor(girdi.date) {
                    Text(olay.baslangic, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("SIRADAKİ DERS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.blue)
                Text("Ders yok")
                    .font(.headline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dairesel: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "book.fill")
                    .font(.caption2)
                    .widgetAccentable()
                Text(girdi.olay.map { Saat.metin($0.ders.baslangic) } ?? "--")
                    .font(.system(.caption, design: .rounded).monospacedDigit().weight(.semibold))
                    .minimumScaleFactor(0.6)
            }
        }
    }

    private var kose: some View {
        Image(systemName: "book.fill")
            .font(.title3)
            .widgetAccentable()
            .widgetLabel {
                if let olay = girdi.olay {
                    Text("\(olay.ders.ad) \(saatMetni(olay))")
                } else {
                    Text("Ders yok")
                }
            }
    }

    private var satir: some View {
        Group {
            if let olay = girdi.olay {
                Text("\(Image(systemName: "book.fill")) \(olay.ders.ad) \(saatMetni(olay))")
            } else {
                Text("\(Image(systemName: "book.fill")) Ders yok")
            }
        }
    }
}

struct SiradakiDersWidget: Widget {
    let kind = "SiradakiDers"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SiradakiDersSaglayici()) { girdi in
            SiradakiDersGorunumu(girdi: girdi)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Sıradaki ders")
        .description("Sıradaki dersini ve saatini gösterir.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}

@main
struct GunumWidgetBundle: WidgetBundle {
    var body: some Widget {
        SiradakiDersWidget()
    }
}
