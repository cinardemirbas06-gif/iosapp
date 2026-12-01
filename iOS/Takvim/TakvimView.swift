import SwiftUI
import EventKit
import Combine

struct TakvimView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    private let takvim = TakvimServisi.shared
    @State private var secilenGun = Date()
    @State private var etkinlikler: [TakvimEtkinligi] = []

    var body: some View {
        NavigationStack {
            Group {
                if takvim.erisimVar {
                    liste
                } else {
                    izinEkrani
                }
            }
            .navigationTitle("Takvim")
            .toolbar {
                if takvim.erisimVar && !Calendar.current.isDateInToday(secilenGun) {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Bugün") { secilenGun = Date() }
                    }
                }
            }
        }
        .task { yukle() }
        .onChange(of: secilenGun) { _, _ in yukle() }
        .onChange(of: scenePhase) { _, yeni in if yeni == .active { yukle() } }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in yukle() }
    }

    private var liste: some View {
        List {
            Section {
                DatePicker("Gün", selection: $secilenGun, displayedComponents: .date)
                    .datePickerStyle(.graphical)
            }

            Section(secilenGun.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Bicim.tr))) {
                if etkinlikler.isEmpty {
                    Text("Bu gün için etkinlik yok.")
                        .foregroundStyle(.secondary)
                }
                ForEach(etkinlikler) { e in
                    EtkinlikSatiri(etkinlik: e)
                }
            }
        }
        .refreshable { yukle() }
    }

    @ViewBuilder
    private var izinEkrani: some View {
        if takvim.soruldu {
            ContentUnavailableView {
                Label("Takvim erişimi kapalı", systemImage: "calendar.badge.exclamationmark")
            } description: {
                Text("Etkinlikleri görmek için Ayarlar'dan Günüm'e takvim erişimi ver.")
            } actions: {
                Button("Ayarlar'ı aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderedProminent)
            }
        } else {
            ContentUnavailableView {
                Label("Takvimini bağla", systemImage: "calendar")
            } description: {
                Text("Telefonundaki takvim etkinliklerini ders ve antrenmanlarınla birlikte görebilirsin.")
            } actions: {
                Button("Erişim ver") {
                    Task {
                        await takvim.izinIste()
                        yukle()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func yukle() {
        takvim.durumuYenile()
        etkinlikler = takvim.gununEtkinlikleri(secilenGun)
    }
}

private struct EtkinlikSatiri: View {
    let etkinlik: TakvimEtkinligi

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(etkinlik.renk)
                .frame(width: 10, height: 10)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 2) {
                Text(etkinlik.baslik).font(.body.weight(.medium))
                Text(zamanMetni)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let yer = etkinlik.yer {
                    Label(yer, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var zamanMetni: String {
        if etkinlik.tumGun { return "Tüm gün" }
        let f = Date.FormatStyle(date: .omitted, time: .shortened).locale(Bicim.tr)
        return "\(etkinlik.baslangic.formatted(f)) – \(etkinlik.bitis.formatted(f))"
    }
}
