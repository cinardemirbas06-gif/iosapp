import Foundation

/// Haftanın günleri: 1 = Pazartesi … 7 = Pazar (Türkiye'deki hafta düzeni).
enum HaftaGunu {
    static let adlar = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]
    static let kisaAdlar = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
    static let tumu = Array(1...7)

    static func ad(_ gun: Int) -> String {
        (1...7).contains(gun) ? adlar[gun - 1] : "?"
    }

    static func kisaAd(_ gun: Int) -> String {
        (1...7).contains(gun) ? kisaAdlar[gun - 1] : "?"
    }

    /// Bir tarihin haftanın kaçıncı günü olduğu (1 = Pazartesi).
    static func gun(of tarih: Date, calendar: Calendar = .current) -> Int {
        let w = calendar.component(.weekday, from: tarih) // 1 = Pazar, 2 = Pazartesi …
        return ((w + 5) % 7) + 1
    }

    static var bugun: Int { gun(of: Date()) }
}

/// Saatler gece yarısından itibaren dakika olarak saklanır (ör. 09:30 = 570).
enum Saat {
    static func metin(_ dakika: Int) -> String {
        String(format: "%02d:%02d", dakika / 60, dakika % 60)
    }

    static func aralik(_ bas: Int, _ bit: Int) -> String {
        "\(metin(bas)) – \(metin(bit))"
    }

    /// Verilen günün, verilen dakikasına denk gelen tarih.
    static func tarih(_ dakika: Int, gun: Date, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: dakika / 60, minute: dakika % 60, second: 0, of: gun)
            ?? calendar.startOfDay(for: gun)
    }

    static func dakika(_ tarih: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: tarih)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// "1 sa 20 dk", "12 dk", "1 dk'dan az"
    static func kalan(_ saniye: TimeInterval) -> String {
        let dk = Int(saniye / 60)
        if dk < 1 { return "1 dk'dan az" }
        let gun = dk / 1440, sa = (dk % 1440) / 60, d = dk % 60
        if gun > 0 { return sa > 0 ? "\(gun) gün \(sa) sa" : "\(gun) gün" }
        if sa > 0 { return d > 0 ? "\(sa) sa \(d) dk" : "\(sa) sa" }
        return "\(d) dk"
    }
}

extension Date {
    var gunBasi: Date { Calendar.current.startOfDay(for: self) }

    func gunEkle(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: n, to: self) ?? self
    }

    /// Bu tarihten hedefe kaç gün var (gün başlarına göre; geçmişse negatif).
    func gunFarki(_ hedef: Date) -> Int {
        Calendar.current.dateComponents([.day], from: gunBasi, to: hedef.gunBasi).day ?? 0
    }

    /// Haftanın pazartesisi.
    var haftaBasi: Date { gunBasi.gunEkle(-(HaftaGunu.gun(of: self) - 1)) }

    var ayBasi: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self)) ?? gunBasi
    }

    func ayEkle(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .month, value: n, to: self) ?? self
    }
}

enum Bicim {
    static let tr = Locale(identifier: "tr_TR")

    static func sayi(_ d: Double) -> String {
        d.formatted(.number.precision(.fractionLength(0...1)).locale(tr))
    }

    static func agirlik(_ kg: Double) -> String { sayi(kg) }

    static func para(_ d: Double) -> String {
        "₺" + d.formatted(.number.precision(.fractionLength(0...2)).locale(tr))
    }

    /// "5 Ara"
    static func kisaTarih(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.abbreviated).locale(tr))
    }

    /// "5 Aralık Cuma"
    static func uzunTarih(_ d: Date) -> String {
        d.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(tr))
    }

    /// "Aralık 2026"
    static func ayYil(_ d: Date) -> String {
        d.formatted(.dateTime.month(.wide).year().locale(tr))
    }

    /// "Bugün", "Yarın", "5 gün", "2 gün geçti"
    static func geriSayim(_ n: Int) -> String {
        if n < 0 { return "\(-n) gün geçti" }
        if n == 0 { return "Bugün" }
        if n == 1 { return "Yarın" }
        return "\(n) gün"
    }
}
