import Foundation
import SwiftData

@Model
final class Ders {
    var id: UUID = UUID()
    var ad: String = ""
    /// 1 = Pazartesi … 7 = Pazar
    var gun: Int = 1
    /// Gece yarısından itibaren dakika
    var baslangic: Int = 540
    var bitis: Int = 590
    var yer: String = ""

    init(ad: String, gun: Int, baslangic: Int, bitis: Int, yer: String) {
        self.ad = ad
        self.gun = gun
        self.baslangic = baslangic
        self.bitis = bitis
        self.yer = yer
    }

    var dto: DersDTO {
        DersDTO(id: id, ad: ad, gun: gun, baslangic: baslangic, bitis: bitis, yer: yer)
    }
}

@Model
final class AntrenmanGunu {
    var id: UUID = UUID()
    var gun: Int = 1
    /// Çalışılan bölge, ör. "Göğüs + Arka kol"
    var bolge: String = ""
    /// Planlanan başlangıç (dakika)
    var saat: Int = 1080
    /// Süre (dakika)
    var sure: Int = 60
    @Relationship(deleteRule: .cascade, inverse: \PlanHareket.antrenmanGunu)
    var hareketler: [PlanHareket] = []

    init(gun: Int, bolge: String = "", saat: Int = 1080, sure: Int = 60) {
        self.gun = gun
        self.bolge = bolge
        self.saat = saat
        self.sure = sure
    }

    var siraliHareketler: [PlanHareket] {
        hareketler.sorted { $0.sira < $1.sira }
    }

    var dto: AntrenmanGunuDTO {
        AntrenmanGunuDTO(id: id, gun: gun, bolge: bolge, saat: saat,
                         hareketler: siraliHareketler.map(\.dto))
    }
}

@Model
final class PlanHareket {
    var id: UUID = UUID()
    var ad: String = ""
    var setSayisi: Int = 3
    var tekrar: Int = 10
    var agirlik: Double = 0
    var sira: Int = 0
    var antrenmanGunu: AntrenmanGunu?

    init(ad: String = "", setSayisi: Int = 3, tekrar: Int = 10, agirlik: Double = 0, sira: Int = 0) {
        self.ad = ad
        self.setSayisi = setSayisi
        self.tekrar = tekrar
        self.agirlik = agirlik
        self.sira = sira
    }

    var dto: HareketDTO {
        HareketDTO(id: id, ad: ad, setSayisi: setSayisi, tekrar: tekrar, agirlik: agirlik)
    }
}

/// Yapılmış bir hareketin kaydı (geçmiş).
@Model
final class AntrenmanKaydi {
    var id: UUID = UUID()
    var tarih: Date = Date()
    var hareket: String = ""
    var setSayisi: Int = 0
    var tekrar: Int = 0
    var agirlik: Double = 0
    /// "iPhone" ya da "Apple Watch"
    var kaynak: String = "iPhone"

    init(tarih: Date, hareket: String, setSayisi: Int, tekrar: Int, agirlik: Double, kaynak: String = "iPhone") {
        self.tarih = tarih
        self.hareket = hareket
        self.setSayisi = setSayisi
        self.tekrar = tekrar
        self.agirlik = agirlik
        self.kaynak = kaynak
    }
}
