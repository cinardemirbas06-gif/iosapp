import SwiftUI
import SwiftData

struct GorevlerView: View {
    @Environment(\.modelContext) private var context
    @Query private var gorevler: [Gorev]

    @State private var metin = ""
    @State private var tarih = Date()
    @State private var saatVar = false
    @State private var saat = Date()

    private struct Grup: Identifiable {
        let ad: String
        let liste: [Gorev]
        var id: String { ad }
    }

    private var gruplar: [Grup] {
        let bugun = Date().gunBasi, yarin = bugun.gunEkle(1)
        let acik = gorevler.filter { !$0.tamam }
            .sorted { ($0.gun, $0.saat ?? 9999) < ($1.gun, $1.saat ?? 9999) }
        let tamam = gorevler.filter(\.tamam)
            .sorted { ($0.tamamTarihi ?? .distantPast) > ($1.tamamTarihi ?? .distantPast) }
        return [
            Grup(ad: "Gecikmiş", liste: acik.filter { $0.gun < bugun }),
            Grup(ad: "Bugün", liste: acik.filter { $0.gun == bugun }),
            Grup(ad: "Yarın", liste: acik.filter { $0.gun == yarin }),
            Grup(ad: "Daha sonra", liste: acik.filter { $0.gun > yarin }),
            Grup(ad: "Tamamlanan", liste: Array(tamam.prefix(15)))
        ].filter { !$0.liste.isEmpty }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Yeni görev") {
                    TextField("Ne yapılacak?", text: $metin)
                        .submitLabel(.done)
                        .onSubmit(ekle)
                    DatePicker("Tarih", selection: $tarih, displayedComponents: .date)
                    Toggle("Saat", isOn: $saatVar.animation())
                    if saatVar {
                        DatePicker("Saat", selection: $saat, displayedComponents: .hourAndMinute)
                    }
                    Button("Ekle", action: ekle)
                        .disabled(metin.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                ForEach(gruplar) { grup in
                    Section("\(grup.ad) · \(grup.liste.count)") {
                        ForEach(grup.liste) { g in
                            GorevListeSatiri(gorev: g, tarihGoster: grup.ad != "Bugün")
                                .swipeActions(edge: .trailing) {
                                    Button("Sil", systemImage: "trash", role: .destructive) {
                                        context.delete(g)
                                        try? context.save()
                                    }
                                }
                                .swipeActions(edge: .leading) {
                                    if !g.tamam {
                                        Button("Yarın", systemImage: "arrow.turn.down.right") {
                                            g.gun = Date().gunBasi.gunEkle(1)
                                            try? context.save()
                                        }
                                        .tint(.orange)
                                    }
                                }
                        }
                    }
                }
            }
            .overlay {
                if gorevler.isEmpty {
                    ContentUnavailableView("Hiç görev yok", systemImage: "checklist",
                                           description: Text("Yukarıdan tarih ve saatle ekleyebilirsin."))
                        .padding(.top, 260)
                }
            }
            .navigationTitle("Görevler")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Rozet(metin: "\(gorevler.filter { !$0.tamam }.count) açık", renk: .green)
                }
            }
        }
    }

    private func ekle() {
        let m = metin.trimmingCharacters(in: .whitespaces)
        guard !m.isEmpty else { return }
        context.insert(Gorev(metin: m, gun: tarih, saat: saatVar ? Saat.dakika(saat) : nil))
        try? context.save()
        metin = ""
    }
}

private struct GorevListeSatiri: View {
    let gorev: Gorev
    let tarihGoster: Bool
    @Environment(\.modelContext) private var context

    var body: some View {
        let gecikti = !gorev.tamam && gorev.gun < Date().gunBasi
        HStack(spacing: 12) {
            OnayKutusu(acik: gorev.tamam) {
                gorev.tamam.toggle()
                gorev.tamamTarihi = gorev.tamam ? Date() : nil
                try? context.save()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(gorev.metin)
                    .strikethrough(gorev.tamam)
                    .foregroundStyle(gorev.tamam ? .secondary : .primary)
                if let alt = alt(gecikti: gecikti) {
                    Text(alt)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(gecikti ? Color.red : Color.secondary)
                }
            }
        }
    }

    private func alt(gecikti: Bool) -> String? {
        var p: [String] = []
        if let s = gorev.saat { p.append(Saat.metin(s)) }
        if tarihGoster { p.append((gecikti ? "Gecikti · " : "") + Bicim.kisaTarih(gorev.gun)) }
        return p.isEmpty ? nil : p.joined(separator: " · ")
    }
}
