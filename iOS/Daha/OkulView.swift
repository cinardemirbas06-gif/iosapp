import SwiftUI
import SwiftData

struct OkulView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Ders.ad) private var dersler: [Ders]
    @Query(sort: \OkulOgesi.tarih) private var ogeler: [OkulOgesi]

    @State private var secilenDers: Ders?
    @State private var tur = "Sınav"
    @State private var baslik = ""
    @State private var tarih = Date()
    @State private var saatVar = false
    @State private var saat = Saat.tarih(10 * 60, gun: .now)
    @State private var acilanDers: Ders?

    var body: some View {
        let sirali = ogeler.sorted { ($0.tamam ? 1 : 0, $0.tarih) < ($1.tamam ? 1 : 0, $1.tarih) }
        let saatler = dersler.flatMap(\.saatler)
        let saatsiz = dersler.filter { $0.saatler.isEmpty }

        List {
            // Sınav & ödevler
            Section {
                Picker("Ders", selection: $secilenDers) {
                    Text("Ders seç").tag(Ders?.none)
                    ForEach(dersler) { Text($0.ad).tag(Ders?.some($0)) }
                }
                Picker("Tür", selection: $tur) {
                    ForEach(Secenekler.okulTurleri, id: \.self) { Text($0) }
                }
                TextField("Konu / açıklama", text: $baslik)
                DatePicker("Tarih", selection: $tarih, displayedComponents: .date)
                Toggle("Saat", isOn: $saatVar.animation())
                if saatVar {
                    DatePicker("Saat", selection: $saat, displayedComponents: .hourAndMinute)
                }
                Button("Ekle", action: ogeEkle)
            } header: {
                Text("Sınav & ödev ekle")
            }

            Section {
                if sirali.isEmpty {
                    Text("Sınav veya ödev eklenmedi. Tarih girince Bugün ekranında geri sayım çıkar.")
                        .foregroundStyle(.secondary)
                }
                ForEach(sirali) { o in
                    HStack(spacing: 12) {
                        OnayKutusu(acik: o.tamam) {
                            o.tamam.toggle()
                            try? context.save()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            UstEtiket(metin: o.etiket)
                            Text(o.baslik.isEmpty ? o.tur : o.baslik).font(.body.weight(.semibold))
                            Text([Bicim.kisaTarih(o.tarih), o.saat.map(Saat.metin) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        if !o.tamam {
                            GeriSayimRozeti(gun: Date().gunFarki(o.tarih))
                        }
                    }
                    .opacity(o.tamam ? 0.6 : 1)
                }
                .onDelete { indeksler in
                    for i in indeksler { context.delete(sirali[i]) }
                    try? context.save()
                }
            } header: {
                Text("Sınav & ödevler")
            }

            // Ders programı
            ForEach(HaftaGunu.tumu, id: \.self) { gun in
                let gunun = saatler.filter { $0.gun == gun }.sorted { $0.baslangic < $1.baslangic }
                if !gunun.isEmpty {
                    Section(HaftaGunu.gun(of: Date()) == gun ? "\(HaftaGunu.ad(gun)) · bugün" : HaftaGunu.ad(gun)) {
                        ForEach(gunun) { s in
                            Button { acilanDers = s.ders } label: {
                                HStack(spacing: 12) {
                                    SaatEtiketi(metin: Saat.metin(s.baslangic))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.ders?.ad ?? "").font(.body.weight(.semibold)).foregroundStyle(.primary)
                                        Text([Saat.aralik(s.baslangic, s.bitis), s.yer, s.ders?.ogretmen ?? ""]
                                            .filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
            }

            if !saatsiz.isEmpty {
                Section("Günü/saati girilmemiş") {
                    ForEach(saatsiz) { d in
                        Button(d.ad.isEmpty ? "Adsız ders" : d.ad) { acilanDers = d }
                    }
                }
            }

            Section {
                Button {
                    let yeni = Ders(ad: "")
                    yeni.saatler.append(DersSaati(gun: HaftaGunu.bugun))
                    context.insert(yeni)
                    acilanDers = yeni
                } label: {
                    Label("Ders ekle", systemImage: "plus")
                }
            } header: {
                Text("Ders programı")
            }
        }
        .navigationTitle("Okul")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $acilanDers) { DersDuzenleView(ders: $0) }
    }

    private func ogeEkle() {
        context.insert(OkulOgesi(tur: tur, baslik: baslik.trimmingCharacters(in: .whitespaces),
                                 tarih: tarih, saat: saatVar ? Saat.dakika(saat) : nil, ders: secilenDers))
        try? context.save()
        baslik = ""
    }
}

struct DersDuzenleView: View {
    @Bindable var ders: Ders
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var silOnay = false
    @State private var silindi = false

    var body: some View {
        Form {
            Section {
                TextField("Ders adı", text: $ders.ad)
                TextField("Öğretim üyesi", text: $ders.ogretmen)
                TextField("Ders kodu", text: $ders.kod)
            }

            Section {
                ForEach(ders.siraliSaatler) { s in
                    DersSaatiSatiri(saat: s)
                }
                .onDelete { indeksler in
                    let sirali = ders.siraliSaatler
                    for i in indeksler {
                        let s = sirali[i]
                        ders.saatler.removeAll { $0.id == s.id }
                        context.delete(s)
                    }
                }
                Button {
                    ders.saatler.append(DersSaati(gun: ders.saatler.last?.gun ?? 1))
                } label: {
                    Label("Ders saati ekle", systemImage: "plus")
                }
            } header: {
                Text("Ders saatleri")
            } footer: {
                Text("Haftada birden fazla saat ekleyebilirsin. Silmek için sola kaydır.")
            }

            Section {
                Button("Dersi sil", role: .destructive) { silOnay = true }
            }
        }
        .navigationTitle(ders.ad.isEmpty ? "Yeni ders" : ders.ad)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Bu ders silinsin mi?", isPresented: $silOnay, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                silindi = true
                dismiss()
                context.delete(ders)
                try? context.save()
                PhoneBaglanti.shared.programiGonder()
            }
        }
        .onDisappear {
            guard !silindi else { return }
            if ders.ad.trimmingCharacters(in: .whitespaces).isEmpty {
                context.delete(ders)
            }
            try? context.save()
            PhoneBaglanti.shared.programiGonder()
        }
    }
}

private struct DersSaatiSatiri: View {
    @Bindable var saat: DersSaati

    var body: some View {
        VStack(spacing: 6) {
            Picker("Gün", selection: $saat.gun) {
                ForEach(HaftaGunu.tumu, id: \.self) { Text(HaftaGunu.ad($0)).tag($0) }
            }
            HStack {
                DatePicker("Başlangıç", selection: baglama(\.baslangic), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                Text("–")
                DatePicker("Bitiş", selection: baglama(\.bitis), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                Spacer()
            }
            TextField("Derslik", text: $saat.yer)
            if saat.bitis <= saat.baslangic {
                Text("Bitiş saati başlangıçtan sonra olmalı.")
                    .font(.caption).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 4)
    }

    private func baglama(_ yol: ReferenceWritableKeyPath<DersSaati, Int>) -> Binding<Date> {
        Binding(get: { Saat.tarih(saat[keyPath: yol], gun: .now) },
                set: { saat[keyPath: yol] = Saat.dakika($0) })
    }
}
