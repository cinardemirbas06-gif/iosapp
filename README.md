# Günüm — iPhone + Apple Watch

Günüm web sayfasının yerel (SwiftUI) sürümü: görevler, dersler, antrenman, takvim ve daha fazlası tek yerde.

## Kurulum (Mac'te)

```bash
brew install xcodegen
cd Gunum
xcodegen generate
open Gunum.xcodeproj
```

1. **Kimlikleri değiştir.** `com.ornek.gunum` ve `group.com.ornek.gunum` değerlerini kendi değerlerinle değiştir:
   - `project.yml` (bundle id'ler + iki App Group satırı)
   - `Shared/PaylasilanDepo.swift` → `AppGrubu.kimlik`

   Sonra `xcodegen generate` komutunu yeniden çalıştır.
2. Xcode'da üç hedefin her birinde (Gunum, GunumWatch, GunumWidget) **Signing & Capabilities → Team** alanından takımını seç.
3. `Gunum` şemasını iPhone'a ya da simülatöre, `GunumWatch` şemasını eşleşmiş saate çalıştır.

Gereksinimler: Xcode 15+, iOS 17+, watchOS 10+.

## Ekranlar (web sayfasıyla karşılaştırma)

| Web | iPhone uygulaması |
|---|---|
| Bugün: selamlama, sıradaki, yapılacaklar, yaklaşanlar, günün akışı (ders çakışması uyarısı), alışkanlıklar, spor & beslenme özeti, günün notu | **Bugün** — aynısı |
| Görevler: gecikmiş / bugün / yarın / daha sonra / tamamlanan | **Görevler** — aynısı; kaydırarak sil / yarına ertele |
| Spor: Kayıt, Geçmiş, Beslenme, İlerleme, Program, hareket kütüphanesi | **Spor** — aynısı; geçmiş CSV olarak paylaşılır, grafikler Swift Charts ile |
| Daha → Takvim (ay görünümü) | **Takvim** sekmesi — iPhone takvimi (EventKit) |
| Daha → Okul, Projeler, Alışkanlıklar, Harcamalar, Araba | **Daha** — aynısı |
| Önemli mailler (Gmail) | Yok (aşağıya bak) |
| Asistan | Yok (aşağıya bak) |

**Google Takvim:** iPhone Ayarlar → Takvim → Hesaplar'dan Google hesabını eklersen etkinlikler uygulamaya da gelir.

## Yapı

| Klasör | Hedef | İçerik |
|---|---|---|
| `Shared/` | üçü de | Gün/saat yardımcıları, saate giden program kopyası (Codable), App Group deposu |
| `iOS/Models` | iPhone | SwiftData modelleri, planlama mantığı (günün akışı, çakışma, seri, yaklaşanlar) |
| `iOS/Bugun`, `Gorevler`, `Spor`, `Takvim`, `Daha` | iPhone | Sekmeler |
| `iOS/Ortak` | iPhone | Kart, rozet, onay kutusu gibi ortak bileşenler |
| `Watch/` | Saat | Tek ekran, antrenman oturumu (HealthKit) |
| `Widget/` | Saat komplikasyonu | Sıradaki ders |

## Veri akışı

```
iPhone (SwiftData, asıl veri)
  │  updateApplicationContext: ders saatleri + antrenman programı + 14 günlük "plandan farklı" günler
  ▼
Saat ──► App Group ──► Komplikasyon
  │
  │  transferUserInfo: biten antrenman → her tamamlanan set bir SetKaydi olur
  ▼
iPhone → Spor › Geçmiş   ·   Saat → Sağlık (kuvvet antrenmanı)
```

## Taşınmayanlar ve sınırlar

- **Gmail ve Asistan:** Web sayfası bunları claude.ai bağlayıcıları üzerinden çalıştırıyor. Yerel uygulamada bu altyapı olmadığı için eklenmedi.
- **Hareket fotoğrafları:** Kütüphanedeki yapılış açıklamaları ve kas eşleşmeleri taşındı; fotoğraflar taşınmadı.
- **Haftalık PDF raporu ve Excel:** Geçmiş yalnızca CSV olarak paylaşılıyor (Excel ve Numbers açar).
- **Web sayfasındaki mevcut veriler** (program, set kayıtları, dersler…) uygulamaya kendiliğinden gelmez.
- Saatte antrenman sürerken uygulama kapanıp yeniden açılırsa oturum geri yüklenmez.
- XcodeGen saat uygulamasını iPhone uygulamasına gömmezse Xcode'da kendin ekle: `Gunum` hedefi → Build Phases → *Embed Watch Content* → `GunumWatch.app`.
