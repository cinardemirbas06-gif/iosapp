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

enum Bicim {
    static let tr = Locale(identifier: "tr_TR")

    static func agirlik(_ kg: Double) -> String {
        kg.formatted(.number.precision(.fractionLength(0...1)).locale(tr))
    }
}
