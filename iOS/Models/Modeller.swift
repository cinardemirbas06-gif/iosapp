import Foundation
import SwiftData

enum Modeller {
    static let tumu: [any PersistentModel.Type] = [
        Gorev.self,
        Ders.self, DersSaati.self, OkulOgesi.self,
        AntrenmanGunu.self, PlanHareket.self, GunDegisikligi.self, SetKaydi.self,
        Ogun.self, GunKaydi.self, Aliskanlik.self,
        Proje.self, Harcama.self, AracHatirlatma.self, VucutOlcumu.self
    ]
}

enum Secenekler {
    static let okulTurleri = ["Sınav", "Vize", "Final", "Ödev", "Quiz", "Proje"]
    static let projeDurumlari = ["Aktif", "Beklemede", "Bitti"]
    static let harcamaKategorileri = ["Yemek", "Market", "Yakıt", "Ulaşım", "Eğlence", "Abonelik", "Okul", "Spor", "Giyim", "Diğer"]
}

// MARK: - Görevler

@Model
final class Gorev {
    var id: UUID = UUID()
    var metin: String = ""
    /// Gün başı
    var gun: Date = Date()
    /// Dakika (isteğe bağlı)
    var saat: Int?
    var tamam: Bool = false
    var tamamTarihi: Date?

    init(metin: String, gun: Date, saat: Int? = nil) {
        self.metin = metin
        self.gun = gun.gunBasi
        self.saat = saat
    }
}

// MARK: - Okul

@Model
final class Ders {
    var id: UUID = UUID()
    var ad: String = ""
    var ogretmen: String = ""
    var kod: String = ""
    @Relationship(deleteRule: .cascade, inverse: \DersSaati.ders)
    var saatler: [DersSaati] = []
    @Relationship(deleteRule: .nullify, inverse: \OkulOgesi.ders)
    var ogeler: [OkulOgesi] = []

    init(ad: String) {
        self.ad = ad
    }

    var siraliSaatler: [DersSaati] {
        saatler.sorted { ($0.gun, $0.baslangic) < ($1.gun, $1.baslangic) }
    }
}

@Model
final class DersSaati {
    var id: UUID = UUID()
    /// 1 = Pazartesi … 7 = Pazar
    var gun: Int = 1
    var baslangic: Int = 540
    var bitis: Int = 590
    var yer: String = ""
    var ders: Ders?

    init(gun: Int = 1, baslangic: Int = 540, bitis: Int = 590, yer: String = "") {
        self.gun = gun
        self.baslangic = baslangic
        self.bitis = bitis
        self.yer = yer
    }

    var dto: DersDTO? {
        guard let ders, !ders.ad.isEmpty else { return nil }
        return DersDTO(id: id, ad: ders.ad, gun: gun, baslangic: baslangic, bitis: bitis, yer: yer)
    }
}

/// Sınav, vize, final, ödev, quiz, proje teslimi.
@Model
final class OkulOgesi {
    var id: UUID = UUID()
    var tur: String = "Sınav"
    var baslik: String = ""
    var tarih: Date = Date()
    var saat: Int?
    var tamam: Bool = false
    var ders: Ders?

    init(tur: String, baslik: String, tarih: Date, saat: Int?, ders: Ders?) {
        self.tur = tur
        self.baslik = baslik
        self.tarih = tarih.gunBasi
        self.saat = saat
        self.ders = ders
    }

    var etiket: String {
        if let ad = ders?.ad, !ad.isEmpty { return "\(ad) · \(tur)" }
        return tur
    }
}

// MARK: - Spor

/// Haftanın bir gününün antrenmanı (ör. Pazartesi → İtiş).
@Model
final class AntrenmanGunu {
    var id: UUID = UUID()
    var gun: Int = 1
    /// Antrenmanın adı, ör. "İtiş" ya da "Göğüs + Arka kol"
    var bolge: String = ""
    var saat: Int = 1080
    var sure: Int = 75
    @Relationship(deleteRule: .cascade, inverse: \PlanHareket.antrenmanGunu)
    var hareketler: [PlanHareket] = []

    init(gun: Int, bolge: String = "", saat: Int = 1080, sure: Int = 75) {
        self.gun = gun
        self.bolge = bolge
        self.saat = saat
        self.sure = sure
    }

    var ad: String { bolge.isEmpty ? "Antrenman" : bolge }

    var siraliHareketler: [PlanHareket] {
        hareketler.sorted { $0.sira < $1.sira }
    }

    var dto: AntrenmanGunuDTO {
        AntrenmanGunuDTO(id: id, gun: gun, bolge: ad, saat: saat,
                         hareketler: siraliHareketler.map(\.dto))
    }
}

@Model
final class PlanHareket {
    var id: UUID = UUID()
    var ad: String = ""
    /// Serbest yazım, ör. "3×10-12"
    var sema: String = ""
    var setSayisi: Int = 3
    var tekrar: Int = 10
    var agirlik: Double = 0
    var sira: Int = 0
    var antrenmanGunu: AntrenmanGunu?

    init(ad: String = "", sema: String = "", setSayisi: Int = 3, tekrar: Int = 10, agirlik: Double = 0, sira: Int = 0) {
        self.ad = ad
        self.sema = sema
        self.setSayisi = setSayisi
        self.tekrar = tekrar
        self.agirlik = agirlik
        self.sira = sira
    }

    var dto: HareketDTO {
        HareketDTO(id: id, ad: ad, setSayisi: setSayisi, tekrar: tekrar, agirlik: agirlik)
    }
}

/// Bir günün plandan farklı olması: off ya da başka günün antrenmanı.
@Model
final class GunDegisikligi {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var off: Bool = false
    /// Hangi haftanın gününün antrenmanı yapılacak
    var kaynakGun: Int = 1
    var saat: Int = 1080

    init(tarih: Date, off: Bool, kaynakGun: Int = 1, saat: Int = 1080) {
        self.tarih = tarih.gunBasi
        self.off = off
        self.kaynakGun = kaynakGun
        self.saat = saat
    }

    var dto: GunDegisikligiDTO {
        GunDegisikligiDTO(tarih: tarih, off: off, kaynakGun: kaynakGun, saat: saat)
    }
}

/// Tek bir set: kg × tekrar.
@Model
final class SetKaydi {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var hareket: String = ""
    var sira: Int = 0
    var kg: Double?
    var tekrar: Int?
    /// Antrenmanın adı (ör. "İtiş")
    var antrenman: String = ""
    /// "iPhone" ya da "Apple Watch"
    var kaynak: String = "iPhone"

    init(tarih: Date, hareket: String, sira: Int, kg: Double? = nil, tekrar: Int? = nil,
         antrenman: String = "", kaynak: String = "iPhone") {
        self.tarih = tarih.gunBasi
        self.hareket = hareket
        self.sira = sira
        self.kg = kg
        self.tekrar = tekrar
        self.antrenman = antrenman
        self.kaynak = kaynak
    }

    var dolu: Bool { kg != nil || tekrar != nil }
    var hacim: Double { (kg ?? 0) * Double(tekrar ?? 0) }
    var metin: String {
        "\(kg.map(Bicim.sayi) ?? "–")×\(tekrar.map(String.init) ?? "–")"
    }
}

@Model
final class Ogun {
    var id: UUID = UUID()
    var ad: String = ""
    var saat: Int = 480
    var aciklama: String = ""

    init(ad: String, saat: Int, aciklama: String = "") {
        self.ad = ad
        self.saat = saat
        self.aciklama = aciklama
    }
}

// MARK: - Günlük kayıt (not, öğünler, alışkanlıklar, güne özel hareketler)

@Model
final class GunKaydi {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var not: String = ""
    var ogunler: [UUID] = []
    var aliskanliklar: [UUID] = []
    /// O gün programdan çıkarılan hareketler
    var atlananHareketler: [String] = []
    /// O güne özel eklenen hareketler
    var ekHareketler: [String] = []

    init(tarih: Date) {
        self.tarih = tarih.gunBasi
    }
}

@Model
final class Aliskanlik {
    var id: UUID = UUID()
    var ad: String = ""
    var olusturma: Date = Date()

    init(ad: String) {
        self.ad = ad
    }
}

// MARK: - Daha

@Model
final class Proje {
    var id: UUID = UUID()
    var ad: String = ""
    var siradaki: String = ""
    var son: Date?
    var durum: String = "Aktif"

    init(ad: String) {
        self.ad = ad
        self.son = Date().gunBasi
    }

    /// 7 gündür dokunulmamış aktif proje
    var bekliyor: Bool {
        guard durum == "Aktif", let son else { return false }
        return son.gunFarki(Date()) >= 7
    }
}

@Model
final class Harcama {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var kategori: String = "Diğer"
    var tutar: Double = 0
    var not: String = ""

    init(tarih: Date, kategori: String, tutar: Double, not: String) {
        self.tarih = tarih.gunBasi
        self.kategori = kategori
        self.tutar = tutar
        self.not = not
    }
}

@Model
final class AracHatirlatma {
    var id: UUID = UUID()
    var ad: String = ""
    var tarih: Date?

    init(ad: String) {
        self.ad = ad
    }
}

@Model
final class VucutOlcumu {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var kilo: Double?
    var yag: Double?
    var bel: Double?

    init(tarih: Date, kilo: Double?, yag: Double?, bel: Double?) {
        self.tarih = tarih.gunBasi
        self.kilo = kilo
        self.yag = yag
        self.bel = bel
    }
}

// MARK: - Yardımcılar

extension GunKaydi {
    /// O günün kaydını bulur, yoksa oluşturur.
    static func bul(_ tarih: Date, _ context: ModelContext) -> GunKaydi {
        let hedef = tarih.gunBasi
        let tanim = FetchDescriptor<GunKaydi>(predicate: #Predicate { $0.tarih == hedef })
        if let mevcut = try? context.fetch(tanim).first { return mevcut }
        let yeni = GunKaydi(tarih: hedef)
        context.insert(yeni)
        return yeni
    }
}
