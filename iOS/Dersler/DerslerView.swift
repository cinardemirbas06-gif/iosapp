import SwiftUI
import SwiftData

struct DerslerView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Ders.gun), SortDescriptor(\Ders.baslangic)])
    private var dersler: [Ders]

    @State private var duzenlenen: Ders?
    @State private var yeniEkle = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(HaftaGunu.tumu, id: \.self) { gun in
                    let gunDersleri = dersler.filter { $0.gun == gun }
                    if !gunDersleri.isEmpty {
                        Section(HaftaGunu.ad(gun)) {
                            ForEach(gunDersleri) { ders in
                                Button { duzenlenen = ders } label: {
                                    DersSatiri(ders: ders)
                                }
                                .foregroundStyle(.primary)
                            }
                            .onDelete { indeksler in
                                sil(indeksler.map { gunDersleri[$0] })
                            }
                        }
                    }
                }
            }
            .overlay {
                if dersler.isEmpty {
                    ContentUnavailableView {
                        Label("Henüz ders yok", systemImage: "book")
                    } description: {
                        Text("Haftalık programını oluşturmak için ders ekle.")
                    } actions: {
                        Button("Ders ekle") { yeniEkle = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Dersler")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { yeniEkle = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Ders ekle")
                }
            }
            .sheet(isPresented: $yeniEkle) { DersDuzenleView(ders: nil) }
            .sheet(item: $duzenlenen) { DersDuzenleView(ders: $0) }
        }
    }

    private func sil(_ silinecekler: [Ders]) {
        for ders in silinecekler { context.delete(ders) }
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
    }
}

private struct DersSatiri: View {
    let ders: Ders

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(Saat.metin(ders.baslangic))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                Text(Saat.metin(ders.bitis))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(width: 48, alignment: .trailing)

            RoundedRectangle(cornerRadius: 2).fill(.blue).frame(width: 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(ders.ad).font(.body.weight(.medium))
                if !ders.yer.isEmpty {
                    Label(ders.yer, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }
}

// MARK: - Ekle / düzenle

struct DersDuzenleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let ders: Ders?

    @State private var ad: String
    @State private var yer: String
    @State private var gun: Int
    @State private var baslangic: Date
    @State private var bitis: Date
    @State private var silOnay = false

    init(ders: Ders?) {
        self.ders = ders
        _ad = State(initialValue: ders?.ad ?? "")
        _yer = State(initialValue: ders?.yer ?? "")
        _gun = State(initialValue: ders?.gun ?? HaftaGunu.bugun)
        _baslangic = State(initialValue: Saat.tarih(ders?.baslangic ?? 9 * 60, gun: .now))
        _bitis = State(initialValue: Saat.tarih(ders?.bitis ?? 9 * 60 + 50, gun: .now))
    }

    private var saatlerGecerli: Bool { Saat.dakika(bitis) > Saat.dakika(baslangic) }
    private var gecerli: Bool {
        !ad.trimmingCharacters(in: .whitespaces).isEmpty && saatlerGecerli
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Ders adı", text: $ad)
                        .textInputAutocapitalization(.words)
                    TextField("Sınıf / yer", text: $yer)
                }

                Section {
                    Picker("Gün", selection: $gun) {
                        ForEach(HaftaGunu.tumu, id: \.self) { g in
                            Text(HaftaGunu.ad(g)).tag(g)
                        }
                    }
                    DatePicker("Başlangıç", selection: $baslangic, displayedComponents: .hourAndMinute)
                    DatePicker("Bitiş", selection: $bitis, displayedComponents: .hourAndMinute)
                } footer: {
                    if !saatlerGecerli {
                        Text("Bitiş saati başlangıçtan sonra olmalı.")
                            .foregroundStyle(.red)
                    }
                }

                if ders != nil {
                    Section {
                        Button("Dersi sil", role: .destructive) { silOnay = true }
                    }
                }
            }
            .navigationTitle(ders == nil ? "Yeni ders" : "Dersi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet", action: kaydet).disabled(!gecerli)
                }
            }
            .confirmationDialog("Bu ders silinsin mi?", isPresented: $silOnay, titleVisibility: .visible) {
                Button("Sil", role: .destructive, action: sil)
            }
        }
    }

    private func kaydet() {
        let temizAd = ad.trimmingCharacters(in: .whitespaces)
        let temizYer = yer.trimmingCharacters(in: .whitespaces)
        if let ders {
            ders.ad = temizAd
            ders.yer = temizYer
            ders.gun = gun
            ders.baslangic = Saat.dakika(baslangic)
            ders.bitis = Saat.dakika(bitis)
        } else {
            context.insert(Ders(ad: temizAd, gun: gun,
                                baslangic: Saat.dakika(baslangic),
                                bitis: Saat.dakika(bitis), yer: temizYer))
        }
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
        dismiss()
    }

    private func sil() {
        guard let ders else { return }
        dismiss()
        context.delete(ders)
        try? context.save()
        PhoneBaglanti.shared.programiGonder()
    }
}
