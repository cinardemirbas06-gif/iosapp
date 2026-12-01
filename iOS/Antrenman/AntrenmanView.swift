import SwiftUI
import SwiftData

struct AntrenmanView: View {
    enum Bolum: String, CaseIterable, Identifiable {
        case program = "Program"
        case gecmis = "Geçmiş"
        var id: Self { self }
    }

    @State private var bolum: Bolum = .program
    @State private var kayitEkle = false

    var body: some View {
        NavigationStack {
            Group {
                switch bolum {
                case .program: ProgramListesi()
                case .gecmis: GecmisListesi()
                }
            }
            .safeAreaInset(edge: .top) {
                Picker("Bölüm", selection: $bolum) {
                    ForEach(Bolum.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)
                .background(.bar)
            }
            .navigationTitle("Antrenman")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { kayitEkle = true } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .accessibilityLabel("Antrenman kaydı ekle")
                }
            }
            .sheet(isPresented: $kayitEkle) { KayitEkleView() }
        }
    }
}

// MARK: - Haftalık program

private struct ProgramListesi: View {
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
                            ProgramGunuSatiri(gun: gun, plan: plan)
                        }
                        .swipeActions {
                            Button("Kaldır", role: .destructive) { kaldir(plan) }
                        }
                    } else {
                        Button { ekle(gun) } label: {
                            ProgramGunuSatiri(gun: gun, plan: nil)
                        }
                        .foregroundStyle(.primary)
                    }
                }
            } footer: {
                Text("Antrenman eklemek için bir güne dokun. Silmek için sola kaydır.")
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

private struct ProgramGunuSatiri: View {
    let gun: Int
    let plan: AntrenmanGunu?

    var body: some View {
        HStack(spacing: 12) {
            Text(HaftaGunu.kisaAd(gun))
                .font(.subheadline.weight(.semibold))
                .frame(width: 40, height: 40)
                .background(plan == nil ? Color.secondary.opacity(0.12) : Color.orange.opacity(0.2),
                            in: Circle())
                .foregroundStyle(plan == nil ? Color.secondary : Color.orange)

            VStack(alignment: .leading, spacing: 2) {
                if let plan {
                    Text(plan.bolge.isEmpty ? "Antrenman" : plan.bolge)
                        .font(.body.weight(.medium))
                    Text("\(Saat.metin(plan.saat)) · \(plan.hareketler.count) hareket · \(plan.sure) dk")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Dinlenme").foregroundStyle(.secondary)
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

    var body: some View {
        Form {
            Section("Genel") {
                TextField("Bölge (ör. Göğüs + Arka kol)", text: $antrenman.bolge)
                DatePicker("Saat", selection: saatBaglama, displayedComponents: .hourAndMinute)
                Stepper("Süre: \(antrenman.sure) dk", value: $antrenman.sure, in: 15...240, step: 15)
            }

            Section("Hareketler") {
                ForEach(antrenman.siraliHareketler) { hareket in
                    HareketDuzenleSatiri(hareket: hareket)
                }
                .onDelete(perform: hareketSil)

                Button {
                    hareketEkle()
                } label: {
                    Label("Hareket ekle", systemImage: "plus")
                }
            }
        }
        .navigationTitle(HaftaGunu.ad(antrenman.gun))
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .onDisappear {
            try? context.save()
            PhoneBaglanti.shared.programiGonder()
        }
    }

    private var saatBaglama: Binding<Date> {
        Binding(get: { Saat.tarih(antrenman.saat, gun: .now) },
                set: { antrenman.saat = Saat.dakika($0) })
    }

    private func hareketEkle() {
        let sira = (antrenman.hareketler.map(\.sira).max() ?? -1) + 1
        antrenman.hareketler.append(PlanHareket(sira: sira))
    }

    private func hareketSil(_ indeksler: IndexSet) {
        let sirali = antrenman.siraliHareketler
        for i in indeksler {
            let h = sirali[i]
            antrenman.hareketler.removeAll { $0.id == h.id }
            context.delete(h)
        }
    }
}

private struct HareketDuzenleSatiri: View {
    @Bindable var hareket: PlanHareket

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Hareket adı (ör. Bench press)", text: $hareket.ad)
                .font(.headline)
            Stepper("\(hareket.setSayisi) set", value: $hareket.setSayisi, in: 1...10)
            Stepper("\(hareket.tekrar) tekrar", value: $hareket.tekrar, in: 1...50)
            HStack {
                Text("Ağırlık")
                Spacer()
                TextField("0", value: $hareket.agirlik, format: .number.locale(Bicim.tr))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("kg").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Geçmiş

private struct GecmisListesi: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \AntrenmanKaydi.tarih, order: .reverse) private var kayitlar: [AntrenmanKaydi]

    private struct GunGrubu: Identifiable {
        let gun: Date
        let kayitlar: [AntrenmanKaydi]
        var id: Date { gun }
    }

    private var gruplar: [GunGrubu] {
        Dictionary(grouping: kayitlar) { Calendar.current.startOfDay(for: $0.tarih) }
            .map { GunGrubu(gun: $0.key, kayitlar: $0.value) }
            .sorted { $0.gun > $1.gun }
    }

    var body: some View {
        List {
            ForEach(gruplar) { grup in
                Section(grup.gun.formatted(.dateTime.day().month(.wide).year().weekday(.wide).locale(Bicim.tr))) {
                    ForEach(grup.kayitlar) { kayit in
                        KayitSatiri(kayit: kayit)
                    }
                    .onDelete { indeksler in
                        for i in indeksler { context.delete(grup.kayitlar[i]) }
                        try? context.save()
                    }
                }
            }
        }
        .overlay {
            if kayitlar.isEmpty {
                ContentUnavailableView("Henüz kayıt yok",
                                       systemImage: "list.bullet.clipboard",
                                       description: Text("Sağ üstten kayıt ekleyebilir ya da antrenmanı Apple Watch'tan başlatabilirsin."))
            }
        }
    }
}

private struct KayitSatiri: View {
    let kayit: AntrenmanKaydi

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(kayit.hareket).font(.body.weight(.medium))
                Text("\(kayit.setSayisi) set × \(kayit.tekrar) tekrar · \(Bicim.agirlik(kayit.agirlik)) kg")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if kayit.kaynak == "Apple Watch" {
                Image(systemName: "applewatch")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Apple Watch'tan")
            }
        }
    }
}

// MARK: - Kayıt ekle

struct KayitEkleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \AntrenmanGunu.gun) private var gunler: [AntrenmanGunu]

    @State private var hareket = ""
    @State private var setSayisi = 3
    @State private var tekrar = 10
    @State private var agirlik: Double = 0
    @State private var tarih = Date()

    private var gecerli: Bool { !hareket.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Önce bugünün planı, sonra diğer günler.
    private var planHareketleri: [PlanHareket] {
        let bugun = HaftaGunu.bugun
        let sirali = gunler.sorted { ($0.gun == bugun ? 0 : 1, $0.gun) < ($1.gun == bugun ? 0 : 1, $1.gun) }
        return sirali.flatMap(\.siraliHareketler).filter { !$0.ad.isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Hareket", text: $hareket)
                    if !planHareketleri.isEmpty {
                        Menu {
                            ForEach(planHareketleri) { h in
                                Button(h.ad) {
                                    hareket = h.ad
                                    setSayisi = h.setSayisi
                                    tekrar = h.tekrar
                                    agirlik = h.agirlik
                                }
                            }
                        } label: {
                            Label("Programdan seç", systemImage: "list.bullet")
                        }
                    }
                }

                Section {
                    Stepper("\(setSayisi) set", value: $setSayisi, in: 1...20)
                    Stepper("\(tekrar) tekrar", value: $tekrar, in: 1...100)
                    HStack {
                        Text("Ağırlık")
                        Spacer()
                        TextField("0", value: $agirlik, format: .number.locale(Bicim.tr))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text("kg").foregroundStyle(.secondary)
                    }
                }

                Section {
                    DatePicker("Tarih", selection: $tarih)
                }
            }
            .navigationTitle("Antrenman kaydı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        context.insert(AntrenmanKaydi(tarih: tarih,
                                                      hareket: hareket.trimmingCharacters(in: .whitespaces),
                                                      setSayisi: setSayisi, tekrar: tekrar, agirlik: agirlik))
                        try? context.save()
                        dismiss()
                    }
                    .disabled(!gecerli)
                }
            }
        }
    }
}
