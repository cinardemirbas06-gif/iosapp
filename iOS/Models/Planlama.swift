import SwiftUI

/// Bir tarihte yapılacak antrenman (plan + varsa güne özel değişiklik).
struct GununAntrenmani {
    let plan: AntrenmanGunu
    let saat: Int
    /// Plandan farklı mı (başka günün antrenmanı seçilmiş)
    let degisti: Bool
}

/// Günün akışındaki tek bir satır.
struct AkisOgesi: Identifiable {
    enum Tur { case etkinlik, ders, okul, gorev, antrenman }

    let id: String
    let tur: Tur
    let baslik: String
    var alt: String = ""
    /// nil = gün boyu
    var baslangic: Date?
    var bitis: Date?
    var renk: Color
    var gorev: Gorev?
    var uyari: String?

    var etiket: String {
        switch tur {
        case .etkinlik: "Takvim"
        case .ders: "Ders"
        case .okul: "Okul"
        case .gorev: "Görev"
        case .antrenman: "Antrenman"
        }
    }

    var ikon: String {
        switch tur {
        case .etkinlik: "calendar"
        case .ders: "book.fill"
        case .okul: "graduationcap.fill"
        case .gorev: "checkmark.circle"
        case .antrenman: "figure.strengthtraining.traditional"
        }
    }
}

/// Kayıt ekranında bir günün hareketi.
struct GunHareketi: Identifiable {
    enum Kaynak { case plan, gun, kayit }
    let ad: String
    let sema: String
    let kaynak: Kaynak
    var id: String { ad }
}

/// Bugün ekranındaki "Yaklaşanlar" satırı.
struct Yaklasan: Identifiable {
    let id: String
    let baslik: String
    let alt: String
    let gun: Int
}

enum Renkler {
    static let gun = Color(red: 0.04, green: 0.45, blue: 0.52)
    static let gun2 = Color(red: 0.08, green: 0.67, blue: 0.75)
    static let ders = Color.purple
    static let okul = Color.red
    static let etkinlik = Color.orange
    static let gorev = Color.green
    static let antrenmanlar: [Color] = [.blue, .green, .orange, .purple, .red, .teal, .pink]

    /// Haftanın gününe göre antrenman rengi.
    static func antrenman(_ gun: Int) -> Color {
        antrenmanlar[(max(gun, 1) - 1) % antrenmanlar.count]
    }

    static var gunGradyan: LinearGradient {
        LinearGradient(colors: [gun, gun2], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

enum Planlama {

    // MARK: Antrenman

    static func antrenman(_ tarih: Date, planlar: [AntrenmanGunu], degisiklikler: [GunDegisikligi]) -> GununAntrenmani? {
        let gb = tarih.gunBasi
        if let d = degisiklikler.first(where: { $0.tarih == gb }) {
            if d.off { return nil }
            if let p = planlar.first(where: { $0.gun == d.kaynakGun }) {
                return GununAntrenmani(plan: p, saat: d.saat, degisti: true)
            }
        }
        let g = HaftaGunu.gun(of: tarih)
        guard let p = planlar.first(where: { $0.gun == g }) else { return nil }
        return GununAntrenmani(plan: p, saat: p.saat, degisti: false)
    }

    /// O gün kaydedilecek hareketler: plan − atlananlar + güne özel + set girilmiş diğerleri.
    static func hareketler(_ tarih: Date, antrenman: GununAntrenmani?, kayit: GunKaydi?, setler: [SetKaydi]) -> [GunHareketi] {
        let atlanan = Set(kayit?.atlananHareketler ?? [])
        var liste: [GunHareketi] = []
        for h in antrenman?.plan.siraliHareketler ?? [] where !atlanan.contains(h.ad) && !h.ad.isEmpty {
            liste.append(GunHareketi(ad: h.ad, sema: h.sema, kaynak: .plan))
        }
        for ad in kayit?.ekHareketler ?? [] where !liste.contains(where: { $0.ad == ad }) {
            liste.append(GunHareketi(ad: ad, sema: "", kaynak: .gun))
        }
        let gb = tarih.gunBasi
        for s in setler where s.tarih == gb && !liste.contains(where: { $0.ad == s.hareket }) {
            liste.append(GunHareketi(ad: s.hareket, sema: "", kaynak: .kayit))
        }
        return liste
    }

    /// Bir hareketin verilen tarihten önceki son kaydı.
    static func sonKayit(_ hareket: String, once tarih: Date, setler: [SetKaydi]) -> (tarih: Date, setler: [SetKaydi])? {
        let gb = tarih.gunBasi
        let onceki = setler.filter { $0.hareket == hareket && $0.tarih < gb && $0.dolu }
        guard let son = onceki.map(\.tarih).max() else { return nil }
        return (son, onceki.filter { $0.tarih == son }.sorted { $0.sira < $1.sira })
    }

    // MARK: Günün akışı

    static func akis(_ tarih: Date,
                     dersSaatleri: [DersSaati],
                     okul: [OkulOgesi],
                     gorevler: [Gorev],
                     antrenman: GununAntrenmani?,
                     etkinlikler: [TakvimEtkinligi]) -> [AkisOgesi] {
        let gb = tarih.gunBasi
        let hg = HaftaGunu.gun(of: tarih)
        var liste: [AkisOgesi] = []

        for e in etkinlikler {
            liste.append(AkisOgesi(id: "e-\(e.id)", tur: .etkinlik, baslik: e.baslik, alt: e.yer ?? "",
                                   baslangic: e.tumGun ? nil : e.baslangic,
                                   bitis: e.tumGun ? nil : e.bitis, renk: e.renk))
        }
        for s in dersSaatleri where s.gun == hg {
            guard let ders = s.ders, !ders.ad.isEmpty else { continue }
            let alt = [Saat.aralik(s.baslangic, s.bitis), s.yer, ders.ogretmen].filter { !$0.isEmpty }.joined(separator: " · ")
            liste.append(AkisOgesi(id: "d-\(s.id)", tur: .ders, baslik: ders.ad, alt: alt,
                                   baslangic: Saat.tarih(s.baslangic, gun: gb),
                                   bitis: Saat.tarih(s.bitis, gun: gb), renk: Renkler.ders))
        }
        for o in okul where !o.tamam && o.tarih == gb {
            liste.append(AkisOgesi(id: "o-\(o.id)", tur: .okul, baslik: o.etiket, alt: o.baslik,
                                   baslangic: o.saat.map { Saat.tarih($0, gun: gb) }, renk: Renkler.okul))
        }
        for g in gorevler where g.gun == gb {
            guard let saat = g.saat else { continue }
            liste.append(AkisOgesi(id: "g-\(g.id)", tur: .gorev, baslik: g.metin,
                                   baslangic: Saat.tarih(saat, gun: gb), renk: Renkler.gorev, gorev: g))
        }
        if let a = antrenman {
            let bas = a.saat, bit = a.saat + a.plan.sure
            let cakisan = dersSaatleri.filter { $0.gun == hg && $0.baslangic < bit && $0.bitis > bas }
            let uyari = cakisan.isEmpty ? nil :
                "Ders çakışması: " + cakisan.map { "\($0.ders?.ad ?? "Ders") \(Saat.aralik($0.baslangic, $0.bitis))" }
                    .joined(separator: ", ")
            liste.append(AkisOgesi(id: "a-\(a.plan.id)", tur: .antrenman, baslik: a.plan.ad,
                                   alt: "\(a.plan.hareketler.count) hareket",
                                   baslangic: Saat.tarih(bas, gun: gb),
                                   bitis: Saat.tarih(bit, gun: gb),
                                   renk: Renkler.antrenman(a.plan.gun), uyari: uyari))
        }
        return liste.sorted { ($0.baslangic ?? .distantPast) < ($1.baslangic ?? .distantPast) }
    }

    // MARK: Yaklaşanlar

    static func yaklasanlar(okul: [OkulOgesi], araclar: [AracHatirlatma], bugun: Date = Date()) -> [Yaklasan] {
        var liste: [Yaklasan] = []
        for o in okul where !o.tamam {
            let n = bugun.gunFarki(o.tarih)
            guard n >= -1 && n <= 21 else { continue }
            let alt = [o.baslik, o.saat.map(Saat.metin) ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
            liste.append(Yaklasan(id: "o-\(o.id)", baslik: o.etiket, alt: alt, gun: n))
        }
        for a in araclar {
            guard let t = a.tarih else { continue }
            let n = bugun.gunFarki(t)
            guard n <= 30 else { continue }
            liste.append(Yaklasan(id: "a-\(a.id)", baslik: "Araba · \(a.ad)", alt: Bicim.kisaTarih(t), gun: n))
        }
        return liste.sorted { $0.gun < $1.gun }
    }

    // MARK: Alışkanlık serisi

    static func seri(_ aliskanlik: Aliskanlik, kayitlar: [Date: GunKaydi], bugun: Date = Date()) -> Int {
        var gun = bugun.gunBasi
        if kayitlar[gun]?.aliskanliklar.contains(aliskanlik.id) != true { gun = gun.gunEkle(-1) }
        var n = 0
        while kayitlar[gun]?.aliskanliklar.contains(aliskanlik.id) == true {
            n += 1
            gun = gun.gunEkle(-1)
        }
        return n
    }

    static func sozluk(_ kayitlar: [GunKaydi]) -> [Date: GunKaydi] {
        Dictionary(kayitlar.map { ($0.tarih, $0) }, uniquingKeysWith: { a, _ in a })
    }
}
