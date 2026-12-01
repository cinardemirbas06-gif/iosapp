# Günüm — iPhone + Apple Watch

Dersler, antrenman ve takvim etkinlikleri tek yerde.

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
3. `Gunum` şemasını iPhone'a, `GunumWatch` şemasını eşleşmiş saate çalıştır.

Gereksinimler: Xcode 15+, iOS 17+, watchOS 10+.

## Yapı

| Klasör | Hedef | İçerik |
|---|---|---|
| `Shared/` | üçü de | Gün/saat yardımcıları, saate giden program kopyası (Codable), App Group deposu |
| `iOS/` | iPhone | SwiftData modelleri, 4 sekme, WatchConnectivity, EventKit |
| `Watch/` | Saat | Tek ekran, antrenman oturumu (HealthKit), WatchConnectivity |
| `Widget/` | Saat komplikasyonu | Sıradaki ders (dikdörtgen, daire, köşe, satır) |

## Veri akışı

```
iPhone (SwiftData, asıl veri)
  │  updateApplicationContext: dersler + antrenman programı (JSON)
  ▼
Saat ──► App Group (UserDefaults) ──► Komplikasyon (WidgetKit)
  │
  │  transferUserInfo: biten antrenman (hareket, yapılan set, tekrar, ağırlık)
  ▼
iPhone → AntrenmanKaydi (Geçmiş sekmesi)
Saat → HealthKit (geleneksel kuvvet antrenmanı olarak Sağlık'a)
```

- Saatler, gece yarısından itibaren dakika olarak saklanır (09:30 = 570). Günler 1 = Pazartesi … 7 = Pazar şeklindedir.
- Saatte SwiftData yok. Saat, iPhone'un gönderdiği programın salt okunur kopyasıyla çalışır. Asıl veri tek yerde (iPhone) durduğu için çakışma olmaz.

## Bilinen sınırlar

- Antrenman kayıtları hareket başına tutulur. Setler ayrı ayrı (farklı ağırlıklarla) kaydedilmez.
- Saatte antrenman sürerken uygulama kapanıp yeniden açılırsa oturum geri yüklenmez.
- XcodeGen saat uygulamasını iPhone uygulamasına gömmezse Xcode'da kendin ekle: `Gunum` hedefi → Build Phases → *Embed Watch Content* → `GunumWatch.app`.
