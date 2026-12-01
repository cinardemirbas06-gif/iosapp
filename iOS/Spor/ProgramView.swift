import SwiftUI
import SwiftData

// MARK: - Haftalık düzen

struct ProgramView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \AntrenmanGunu.gun) private var gunler: [AntrenmanGunu]
    @State private var acilan: AntrenmanGunu?

    var body: some View {
        List {
            Section {
                ForEach(HaftaGunu.tumu, id: \.self) { gun in
                    if let plan = gunler.first(where: { $0.gun == gun }) {
                        NavigationLink {
                            ProgramGunuView(antrenman: plan)
                        } label: {
                            ProgramSatiri(gun: gun, plan: plan)
                        }
                        .swipeActions {
                            Button("Off yap", role: .destructive) { kaldir(plan) }
                        }
                    } else {
                        Button { ekle(gun) } label: {
                            ProgramSatiri(gun: gun, plan: nil)
                        }
                        .foregroundStyle(.primary)
                    }
                }
            } header: {
                Text("Haftalık düzen")
            } footer: {
                Text("Antrenman eklemek için bir güne dokun. Off yapmak için sola kaydır.")
            }

            Section {
                NavigationLink {
                    KutuphaneView()
                } label: {
                    Label("Hareket kütüphanesi", systemImage: "books.vertical")
                }
            } footer: {
                Text("Kas grubuna göre hareketler, yapılışları ve programına ekleme.")
            }
        }
        .navigationDestination(item: $acilan) { ProgramGunuView(antrenman: $0) }
    }

    private func ekle(_ gun: Int) {
        let yeni = AntrenmanGunu(gun: gun)
        context.insert(yeni)
        try? context.save()
        acilan = yeni
    }

    private func kaldir(_ plan: AntrenmanGunu) {
        context.delete(plan)
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
    }
}

private struct ProgramSatiri: View {
    let gun: Int
    let plan: AntrenmanGunu?

    var body: some View {
        let renk = plan == nil ? Color.secondary : Renkler.antrenman(gun)
        HStack(spacing: 12) {
            Text(HaftaGunu.kisaAd(gun))
                .font(.subheadline.weight(.bold))
                .frame(width: 42, height: 42)
                .foregroundStyle(plan == nil ? Color.secondary : Color.white)
                .background(plan == nil ? AnyShapeStyle(Color(.tertiarySystemFill)) : AnyShapeStyle(renk.gradient),
                            in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(HaftaGunu.ad(gun)).font(.caption).foregroundStyle(.secondary)
                if let plan {
                    Text(plan.ad).font(.body.weight(.semibold))
                    Text("\(Saat.metin(plan.saat)) · \(plan.hareketler.count) hareket · \(plan.sure) dk")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Off").foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if plan == nil {
                Image(systemName: "plus.circle").foregroundStyle(.tint)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Bir günün programı

struct ProgramGunuView: View {
    @Environment(\.modelContext) private var context
    @Bindable var antrenman: AntrenmanGunu
    @State private var yeniAd = ""
    @State private var yeniSema = ""
    @State private var rehber: RehberSecimi?

    var body: some View {
        Form {
            Section("Genel") {
                TextField("Antrenman adı (ör. İtiş)", text: $antrenman.bolge)
                DatePicker("Saat", selection: Binding(
                    get: { Saat.tarih(antrenman.saat, gun: .now) },
                    set: { antrenman.saat = Saat.dakika($0) }
                ), displayedComponents: .hourAndMinute)
                Stepper("Süre: \(antrenman.sure) dk", value: $antrenman.sure, in: 15...240, step: 15)
            }

            Section {
                ForEach(antrenman.siraliHareketler) { h in
                    HareketDuzenleSatiri(hareket: h) {
                        rehber = RehberSecimi(ad: h.ad)
                    }
                }
                .onDelete(perform: sil)
                .onMove(perform: tasi)
            } header: {
                HStack {
                    Text("Hareketler")
                    Spacer()
                    EditButton().font(.caption.weight(.semibold)).textCase(nil)
                }
            } footer: {
                Text("Set, tekrar ve ağırlık Apple Watch'taki antrenman ekranında kullanılır.")
            }

            Section("Hareket ekle") {
                TextField("Hareket adı", text: $yeniAd)
                TextField("Set×tekrar (ör. 3×10-12)", text: $yeniSema)
                Button("Ekle") {
                    ekle(yeniAd, sema: yeniSema)
                    yeniAd = ""
                    yeniSema = ""
                }
                .disabled(yeniAd.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle(HaftaGunu.ad(antrenman.gun))
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $rehber) { r in
            NavigationStack { HareketRehberiView(ad: r.ad) }
                .presentationDetents([.medium, .large])
        }
        .onDisappear {
            try? context.save()
            PhoneBaglanti.shared.programiGonder()
        }
    }

    private func ekle(_ ad: String, sema: String) {
        let temiz = ad.trimmingCharacters(in: .whitespaces)
        guard !temiz.isEmpty, !antrenman.hareketler.contains(where: { $0.ad == temiz }) else { return }
        let (set, tekrar) = SemaCozucu.coz(sema)
        let sira = (antrenman.hareketler.map(\.sira).max() ?? -1) + 1
        antrenman.hareketler.append(PlanHareket(ad: temiz, sema: sema, setSayisi: set ?? 3, tekrar: tekrar ?? 10, sira: sira))
    }

    private func sil(_ indeksler: IndexSet) {
        let sirali = antrenman.siraliHareketler
        for i in indeksler {
            let h = sirali[i]
            antrenman.hareketler.removeAll { $0.id == h.id }
            context.delete(h)
        }
    }

    private func tasi(_ kaynak: IndexSet, _ hedef: Int) {
        var sirali = antrenman.siraliHareketler
        sirali.move(fromOffsets: kaynak, toOffset: hedef)
        for (i, h) in sirali.enumerated() { h.sira = i }
    }
}

private struct HareketDuzenleSatiri: View {
    @Bindable var hareket: PlanHareket
    let rehberAc: () -> Void
    @State private var agirlik = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("Hareket adı", text: $hareket.ad).font(.headline)
                if HareketKutuphanesi.bilgi(hareket.ad) != nil {
                    Button(action: rehberAc) {
                        Image(systemName: "info.circle")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Nasıl yapılır")
                }
            }
            TextField("Set×tekrar (ör. 3×10-12)", text: $hareket.sema)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            Stepper("\(hareket.setSayisi) set", value: $hareket.setSayisi, in: 1...10)
            Stepper("\(hareket.tekrar) tekrar", value: $hareket.tekrar, in: 1...50)
            HStack {
                Text("Ağırlık")
                Spacer()
                TextField("0", text: $agirlik)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("kg").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .onAppear { agirlik = hareket.agirlik > 0 ? Bicim.sayi(hareket.agirlik) : "" }
        .onChange(of: agirlik) { _, yeni in hareket.agirlik = SayiGirdisi.double(yeni) ?? 0 }
    }
}

/// "3×10-12" → (3, 10)
enum SemaCozucu {
    static func coz(_ sema: String) -> (Int?, Int?) {
        let parcalar = sema.replacingOccurrences(of: "x", with: "×")
            .replacingOccurrences(of: "X", with: "×")
            .split(separator: "×")
        guard parcalar.count == 2 else { return (nil, nil) }
        let set = Int(parcalar[0].trimmingCharacters(in: .whitespaces))
        let tekrar = Int(parcalar[1].prefix { $0.isNumber })
        return (set, tekrar)
    }
}

// MARK: - Kütüphane

struct KutuphaneView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \AntrenmanGunu.gun) private var gunler: [AntrenmanGunu]
    @State private var grup = "Göğüs"
    @State private var hedefGun: Int?
    @State private var rehber: RehberSecimi?

    var body: some View {
        let anahtarlar = HareketKutuphanesi.veri
            .filter { $0.value.ana.contains { HareketKutuphanesi.kasGrubu($0) == grup } }
            .map(\.key)
            .sorted()
        let hedef = gunler.first { $0.gun == hedefGun } ?? gunler.first

        List {
            Section {
                Cipler(secenekler: HareketKutuphanesi.kasGruplari.map { ($0, $0) }, secili: grup) { grup = $0 }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                if !gunler.isEmpty {
                    Picker("Eklenecek gün", selection: Binding(get: { hedef?.gun ?? 0 }, set: { hedefGun = $0 })) {
                        ForEach(gunler) { g in
                            Text("\(g.ad) · \(HaftaGunu.kisaAd(g.gun))").tag(g.gun)
                        }
                    }
                }
            } footer: {
                Text("\(HareketKutuphanesi.veri.count) hareket · Dokunarak yapılışına bak.")
            }

            Section(grup) {
                ForEach(anahtarlar, id: \.self) { k in
                    let ad = HareketKutuphanesi.gorunenAd(k)
                    let bilgi = HareketKutuphanesi.veri[k]!
                    let programda = hedef?.hareketler.contains {
                        HareketKutuphanesi.anahtar($0.ad) == k
                    } == true
                    HStack(spacing: 10) {
                        Button { rehber = RehberSecimi(ad: ad) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(ad).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                KasCipleri(bilgi: bilgi, sinir: 3)
                            }
                        }
                        .buttonStyle(.plain)
                        Spacer(minLength: 0)
                        if programda {
                            Rozet(metin: "Programda", renk: .green)
                        } else if let hedef {
                            Button("Ekle") {
                                let sira = (hedef.hareketler.map(\.sira).max() ?? -1) + 1
                                hedef.hareketler.append(PlanHareket(ad: ad, sema: "3×10-12", sira: sira))
                                try? context.save()
                                PhoneBaglanti.shared.programiGonder()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                }
            }
        }
        .navigationTitle("Hareket kütüphanesi")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $rehber) { r in
            NavigationStack { HareketRehberiView(ad: r.ad) }
                .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - Nasıl yapılır

struct HareketRehberiView: View {
    let ad: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            if let bilgi = HareketKutuphanesi.bilgi(ad) {
                VStack(alignment: .leading, spacing: 16) {
                    KasCipleri(bilgi: bilgi)
                    Text("Koyu renk: ana kas · açık renk: yardımcı kas")
                        .font(.caption).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(bilgi.ipuclari.enumerated()), id: \.offset) { i, ipucu in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(i + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(Renkler.gun, in: Circle())
                                Text(ipucu).font(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ContentUnavailableView("Bu hareket kütüphanede yok", systemImage: "questionmark.circle")
            }
        }
        .navigationTitle(ad)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Kapat") { dismiss() }
            }
        }
    }
}
