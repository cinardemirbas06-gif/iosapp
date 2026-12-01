import SwiftUI

/// Başlıklı, gölgeli kart (web sürümündeki "block").
struct Kart<Sag: View, Icerik: View>: View {
    let baslik: String?
    let ikon: String?
    let renk: Color
    let sag: Sag
    let icerik: Icerik

    init(_ baslik: String? = nil, ikon: String? = nil, renk: Color = .accentColor,
         @ViewBuilder sag: () -> Sag, @ViewBuilder icerik: () -> Icerik) {
        self.baslik = baslik
        self.ikon = ikon
        self.renk = renk
        self.sag = sag()
        self.icerik = icerik()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let baslik {
                HStack(spacing: 10) {
                    if let ikon {
                        Image(systemName: ikon)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(renk.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    Text(baslik).font(.title3.bold())
                    Spacer(minLength: 0)
                    sag
                }
            }
            icerik
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }
}

extension Kart where Sag == EmptyView {
    init(_ baslik: String? = nil, ikon: String? = nil, renk: Color = .accentColor,
         @ViewBuilder icerik: () -> Icerik) {
        self.init(baslik, ikon: ikon, renk: renk, sag: { EmptyView() }, icerik: icerik)
    }
}

/// Kart içindeki satır zemini.
struct SatirZemini: ViewModifier {
    var renk: Color?

    func body(content: Content) -> some View {
        content
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .leading) {
                if let renk {
                    UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14)
                        .fill(renk)
                        .frame(width: 4)
                }
            }
    }
}

extension View {
    func satir(_ renk: Color? = nil) -> some View { modifier(SatirZemini(renk: renk)) }
}

/// Yuvarlak onay kutusu.
struct OnayKutusu: View {
    let acik: Bool
    let eylem: () -> Void

    var body: some View {
        Button(action: eylem) {
            Image(systemName: acik ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(acik ? Color.green : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: acik) { _, yeni in yeni }
        .accessibilityLabel(acik ? "Tamamlandı" : "Tamamlanmadı")
        .accessibilityAddTraits(.isButton)
    }
}

/// Saat etiketi (monospace kutucuk).
struct SaatEtiketi: View {
    let metin: String
    var renk: Color = .primary

    var body: some View {
        Text(metin)
            .font(.footnote.monospacedDigit().weight(.semibold))
            .foregroundStyle(renk)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// "Yarın", "5 gün" geri sayım rozeti; yaklaştıkça kızarır.
struct GeriSayimRozeti: View {
    let gun: Int
    var sicak = 2
    var ilik = 7

    var body: some View {
        let renk: Color = gun <= sicak ? .red : gun <= ilik ? .orange : Color(.systemGray3)
        Text(Bicim.geriSayim(gun))
            .font(.subheadline.weight(.bold))
            .foregroundStyle(gun <= ilik ? .white : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(renk, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Küçük kapsül rozet.
struct Rozet: View {
    let metin: String
    var renk: Color = .accentColor
    var dolu = false

    var body: some View {
        Text(metin)
            .font(.caption.weight(.bold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(dolu ? .white : renk)
            .background(dolu ? renk : renk.opacity(0.14), in: Capsule())
    }
}

/// Küçük büyük harfli etiket ("DERS", "GÖREV").
struct UstEtiket: View {
    let metin: String

    var body: some View {
        Text(metin.uppercased(with: Bicim.tr))
            .font(.caption2.weight(.bold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }
}

/// Seçim çipleri (yatay kaydırmalı).
struct Cipler<Deger: Hashable>: View {
    let secenekler: [(Deger, String)]
    let secili: Deger?
    var renk: Color = .accentColor
    let sec: (Deger) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(secenekler.indices, id: \.self) { i in
                    let deger = secenekler[i].0
                    let s = deger == secili
                    Button { sec(deger) } label: {
                        Text(secenekler[i].1)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundStyle(s ? .white : .primary)
                            .background(s ? renk : Color(.tertiarySystemGroupedBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// Virgülle ondalık girişi: "62,5" → 62.5
enum SayiGirdisi {
    static func double(_ metin: String) -> Double? {
        let t = metin.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return t.isEmpty ? nil : Double(t)
    }
}
