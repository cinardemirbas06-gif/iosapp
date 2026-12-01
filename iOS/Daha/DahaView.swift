import SwiftUI
import SwiftData

struct DahaView: View {
    @AppStorage("kullaniciAdi") private var ad = ""

    private struct Bolum: Identifiable {
        let id: String
        let ad: String
        let alt: String
        let ikon: String
        let renkler: [Color]
    }

    private let bolumler = [
        Bolum(id: "okul", ad: "Okul", alt: "Dersler, sınavlar, ödevler", ikon: "graduationcap.fill", renkler: [.purple, .indigo]),
        Bolum(id: "projeler", ad: "Projeler", alt: "Sıradaki adımlar", ikon: "folder.fill", renkler: [.blue, .cyan]),
        Bolum(id: "aliskanliklar", ad: "Alışkanlıklar", alt: "Seri takibi", ikon: "heart.fill", renkler: [.red, .pink]),
        Bolum(id: "harcamalar", ad: "Harcamalar", alt: "Aylık gider", ikon: "creditcard.fill", renkler: [.green, .mint]),
        Bolum(id: "araba", ad: "Araba", alt: "Bakım ve tarihler", ikon: "car.fill", renkler: [.teal, .cyan])
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(bolumler) { b in
                            NavigationLink(value: b.id) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Image(systemName: b.ikon).font(.title2)
                                    Spacer(minLength: 0)
                                    Text(b.ad).font(.headline)
                                    Text(b.alt).font(.caption).opacity(0.9)
                                }
                                .foregroundStyle(.white)
                                .padding(16)
                                .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
                                .background(LinearGradient(colors: b.renkler, startPoint: .topLeading, endPoint: .bottomTrailing),
                                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: b.renkler[0].opacity(0.3), radius: 10, y: 5)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Kart("Ayarlar", ikon: "gearshape.fill", renk: .gray) {
                        TextField("Adın (selamlamada görünür)", text: $ad)
                            .padding(12)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Daha")
            .navigationDestination(for: String.self) { id in
                switch id {
                case "okul": OkulView()
                case "projeler": ProjelerView()
                case "aliskanliklar": AliskanliklarView()
                case "harcamalar": HarcamalarView()
                default: ArabaView()
                }
            }
        }
    }
}

// MARK: - Projeler

struct ProjelerView: View {
    @Environment(\.modelContext) private var context
    @Query private var projeler: [Proje]
    @State private var yeni = ""

    private var sirali: [Proje] {
        let sira = ["Aktif": 0, "Beklemede": 1, "Bitti": 2]
        return projeler.sorted {
            (sira[$0.durum] ?? 3, $0.son ?? .distantPast) < (sira[$1.durum] ?? 3, $1.son ?? .distantPast)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Kart("Projeler", ikon: "folder.fill", renk: .blue, sag: {
                    Rozet(metin: "\(projeler.filter { $0.durum == "Aktif" }.count) aktif", renk: .green)
                }) {
                    HStack {
                        TextField("Yeni proje", text: $yeni)
                            .onSubmit(ekle)
                            .padding(10)
                            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                        Button("Ekle", action: ekle)
                            .buttonStyle(.borderedProminent)
                            .disabled(yeni.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                ForEach(sirali) { ProjeKarti(proje: $0) }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Projeler")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }

    private func ekle() {
        let ad = yeni.trimmingCharacters(in: .whitespaces)
        guard !ad.isEmpty else { return }
        context.insert(Proje(ad: ad))
        try? context.save()
        yeni = ""
    }
}

private struct ProjeKarti: View {
    @Bindable var proje: Proje
    @Environment(\.modelContext) private var context

    var body: some View {
        let gun = proje.son.map { $0.gunFarki(Date()) }
        let bekliyor = proje.bekliyor
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(String(proje.ad.prefix(1)).uppercased(with: Bicim.tr))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 1) {
                    Text(proje.ad).font(.headline)
                    Text(gun == nil ? "Henüz çalışma kaydı yok" : gun == 0 ? "Bugün çalıştın" : "\(gun!) gün önce çalıştın")
                        .font(.caption.weight(bekliyor ? .semibold : .regular))
                        .foregroundStyle(bekliyor ? Color.red : Color.secondary)
                }
                Spacer()
                Button {
                    let durumlar = Secenekler.projeDurumlari
                    let i = durumlar.firstIndex(of: proje.durum) ?? 0
                    proje.durum = durumlar[(i + 1) % durumlar.count]
                    try? context.save()
                } label: {
                    Rozet(metin: proje.durum, renk: proje.durum == "Aktif" ? .green : .gray)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Durumu değiştirir")
            }
            TextField("Sıradaki adım ne?", text: $proje.siradaki, axis: .vertical)
                .padding(10)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Button("Bugün çalıştım") {
                    proje.son = Date().gunBasi
                    proje.durum = "Aktif"
                    try? context.save()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                Spacer()
                Button("Sil", role: .destructive) {
                    context.delete(proje)
                    try? context.save()
                }
                .controlSize(.small)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            if bekliyor {
                RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.red.opacity(0.6), lineWidth: 1.5)
            }
        }
        .opacity(proje.durum == "Bitti" ? 0.6 : 1)
    }
}

// MARK: - Alışkanlıklar

struct AliskanliklarView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Aliskanlik.olusturma) private var aliskanliklar: [Aliskanlik]
    @Query private var kayitlar: [GunKaydi]
    @State private var yeni = ""

    var body: some View {
        let sozluk = Planlama.sozluk(kayitlar)
        List {
            Section {
                ForEach(aliskanliklar) { a in
                    AliskanlikSatiri(aliskanlik: a, kayitlar: sozluk, tamGorunum: true)
                        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                        .listRowSeparator(.hidden)
                }
                .onDelete { indeksler in
                    for i in indeksler { context.delete(aliskanliklar[i]) }
                    try? context.save()
                }
            } footer: {
                Text("Her gün tikle; seri sayacı ve son 7 gün görünür. Silmek için sola kaydır.")
            }
            Section("Yeni alışkanlık") {
                TextField("ör. 20 dk kitap", text: $yeni).onSubmit(ekle)
                Button("Ekle", action: ekle).disabled(yeni.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Alışkanlıklar")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ekle() {
        let ad = yeni.trimmingCharacters(in: .whitespaces)
        guard !ad.isEmpty else { return }
        context.insert(Aliskanlik(ad: ad))
        try? context.save()
        yeni = ""
    }
}

// MARK: - Harcamalar

struct HarcamalarView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Harcama.tarih, order: .reverse) private var harcamalar: [Harcama]

    @State private var ay = Date().ayBasi
    @State private var tutar = ""
    @State private var kategori = "Yemek"
    @State private var not = ""
    @State private var tarih = Date()

    var body: some View {
        let buAy = harcamalar.filter { $0.tarih >= ay && $0.tarih < ay.ayEkle(1) }
        let toplam = buAy.reduce(0) { $0 + $1.tutar }
        let kategoriler = Dictionary(grouping: buAy, by: \.kategori)
            .map { (ad: $0.key, tutar: $0.value.reduce(0) { $0 + $1.tutar }) }
            .sorted { $0.tutar > $1.tutar }
        let enCok = max(kategoriler.first?.tutar ?? 1, 1)

        List {
            Section {
                HStack {
                    Button { ay = ay.ayEkle(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Önceki ay")
                    Spacer()
                    VStack(spacing: 2) {
                        Text(Bicim.ayYil(ay).uppercased(with: Bicim.tr))
                            .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Text(Bicim.para(toplam)).font(.largeTitle.bold().monospacedDigit())
                    }
                    Spacer()
                    Button { ay = ay.ayEkle(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Sonraki ay")
                }
                .buttonStyle(.borderless)

                if kategoriler.isEmpty {
                    Text("Bu ay harcama girilmedi.").foregroundStyle(.secondary)
                }
                ForEach(kategoriler, id: \.ad) { k in
                    HStack(spacing: 10) {
                        Text(k.ad).font(.subheadline).frame(width: 78, alignment: .leading)
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color(.tertiarySystemFill))
                                Capsule().fill(Color.green.gradient).frame(width: g.size.width * k.tutar / enCok)
                            }
                        }
                        .frame(height: 12)
                        Text(Bicim.para(k.tutar)).font(.subheadline.monospacedDigit())
                    }
                }
            }

            Section("Harcama ekle") {
                TextField("Tutar (₺)", text: $tutar).keyboardType(.decimalPad)
                Picker("Kategori", selection: $kategori) {
                    ForEach(Secenekler.harcamaKategorileri, id: \.self) { Text($0) }
                }
                TextField("Not (isteğe bağlı)", text: $not)
                DatePicker("Tarih", selection: $tarih, displayedComponents: .date)
                Button("Ekle") {
                    guard let t = SayiGirdisi.double(tutar), t > 0 else { return }
                    context.insert(Harcama(tarih: tarih, kategori: kategori, tutar: t, not: not))
                    try? context.save()
                    ay = tarih.ayBasi
                    tutar = ""
                    not = ""
                }
                .disabled((SayiGirdisi.double(tutar) ?? 0) <= 0)
            }

            if !buAy.isEmpty {
                Section("Harcamalar") {
                    ForEach(buAy) { h in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(h.not.isEmpty ? h.kategori : "\(h.kategori) · \(h.not)")
                                Text(Bicim.kisaTarih(h.tarih)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Bicim.para(h.tutar)).font(.body.weight(.semibold).monospacedDigit())
                        }
                    }
                    .onDelete { indeksler in
                        for i in indeksler { context.delete(buAy[i]) }
                        try? context.save()
                    }
                }
            }
        }
        .navigationTitle("Harcamalar")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Araba

struct ArabaView: View {
    @Environment(\.modelContext) private var context
    @Query private var ogeler: [AracHatirlatma]
    @State private var yeni = ""

    var body: some View {
        let sirali = ogeler.sorted { ($0.tarih ?? .distantFuture) < ($1.tarih ?? .distantFuture) }
        List {
            Section {
                ForEach(sirali) { AracSatiri(oge: $0) }
                    .onDelete { indeksler in
                        for i in indeksler { context.delete(sirali[i]) }
                        try? context.save()
                    }
            } footer: {
                Text("Muayene, sigorta, kasko, bakım… 30 gün kala Bugün ekranında uyarı çıkar.")
            }
            Section("Yeni hatırlatma") {
                TextField("ör. Lastik değişimi", text: $yeni).onSubmit(ekle)
                Button("Ekle", action: ekle).disabled(yeni.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Araba")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ekle() {
        let ad = yeni.trimmingCharacters(in: .whitespaces)
        guard !ad.isEmpty else { return }
        context.insert(AracHatirlatma(ad: ad))
        try? context.save()
        yeni = ""
    }
}

private struct AracSatiri: View {
    @Bindable var oge: AracHatirlatma
    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(oge.ad).font(.body.weight(.semibold))
                Spacer()
                if let t = oge.tarih {
                    GeriSayimRozeti(gun: Date().gunFarki(t), sicak: 15, ilik: 30)
                }
            }
            if oge.tarih != nil {
                DatePicker("Tarih", selection: Binding(
                    get: { oge.tarih ?? Date() },
                    set: { oge.tarih = $0.gunBasi; try? context.save() }
                ), displayedComponents: .date)
            } else {
                Button("Tarih gir") {
                    oge.tarih = Date().gunBasi
                    try? context.save()
                }
                .buttonStyle(.borderless)
            }
        }
    }
}
