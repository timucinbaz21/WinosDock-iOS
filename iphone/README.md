# WinosDock iOS

iPhone uygulaması (Swift 5.9 + SwiftUI, hedef iOS 15.0+). Telefon Windows bilgisayarın donanım terminali olur.

## Durum (v1.0.0 geliştirme)

| Faz | Kapsam | Durum |
|-----|--------|-------|
| FAZ 0 | Xcode proje iskeleti, protokol modelleri, WebSocket istemcisi | Kod hazır |
| FAZ 1 | QR eşleştirme, mDNS keşfi, sertifika pinning, yeniden bağlanma | Kod hazır |
| FAZ 2 | Dock sekmesi (kısayollar + medya kartı) | Kod hazır |
| FAZ 3 | İkincil ekran (WebRTC) | Sekme iskeleti — WebRTC bağlanacak |
| FAZ 4 | Uzaktan kontrol | Sekme iskeleti — SendInput karşılığı FAZ 4'te |
| FAZ 5 | Kamera / mikrofon / hoparlör | Sekme iskeleti — WebRTC bağlanacak |

> Not: Bu kaynaklar Windows makinesinde yazıldı; burada derlenemedi. macOS + Xcode 15+ ile
> derleyip iPhone'da test etmek gerekir.

## Xcode projesi

Depoda elle yazılmış `.xcodeproj` yoktur; `project.yml` ile XcodeGen kullanılır:

```bash
brew install xcodegen
cd iphone
xcodegen generate
open WinosDock.xcodeproj
```

Alternatif: Xcode'da yeni iOS App projesi açıp `WinosDock/` klasörünü eklersiniz:
- Product Bundle Identifier: `com.winosdock.ios`
- Deployment Target: iOS 15.0
- Info.plist: `WinosDock/Info.plist`
- `UISupportedInterfaceOrientations` portrait + landscape
- SwiftLint: `swiftlint lint --config .swiftlint.yml`

## Kurulum (App Store olmadan)

- **AltStore** (en pratik): bilgisayara AltServer kur → AltStore'u iPhone'a yükle → IPA'yı yükle. Bilgisayar açıkken ve aynı Wi-Fi'dayken 7 günlük imzayı otomatik yeniler.
- **Sideloadly**: her 7 günde bir bilgisayardan elle yükleme.
- **TrollStore**: yalnızca iOS 15.0–17.0 arası sürümlerde kalıcı kurulum.
- **$99/yıl Apple Developer Program** (opsiyonel): 1 yıllık imza, TestFlight.

7 günlük yenileme sınırı ücretsiz Apple ID'nin sınırıdır. iOS 16+ cihazlarda Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu açık olmalıdır.

## Dosya yapısı

```
iphone/
├── project.yml                XcodeGen proje tanımı
├── .swiftlint.yml             SwiftLint kuralları
└── WinosDock/
    ├── Info.plist             yerel ağ, Bonjour, kamera, mikrofon açıklamaları
    ├── Core/                  JSONValue, ProtocolEnvelope, MessageFactory, pinning
    ├── Connection/            ConnectionManager, MdnsDiscoverer, PinningDelegate
    ├── Models/                DockApp, MediaState, ErrorPayload
    └── Views/                 RootView (4 sekme), ConnectView, QrScannerView, DockView, sekmeler
```

## Protokol

Ortak şema: `../shared/protocol.json`. Taşıma wss:// + sertifika parmak izi pinning ile çalışır; `ws://` ve yanlış parmak izi reddedilir. Mesajlar zarf biçimindedir: `{ "v":1, "type":"...", "id":"uuid", "ts":..., "payload":{...} }`. Kontrol kanalı WebSocket; video/ses FAZ 3–5'te WebRTC (H.264 + Opus) olacak.

## Gizli notlar

- Ekran kırıkken Windows'tan erişim yalnızca uygulama açık ve bağlıyken mümkündür; bağlantı kaydı kalıcıdır, erişim değil.
- Uygulama arka planda 30 saniye içinde askıya alınabilir; kamera/mikrofon/ekran modülleri ön planda kalmalıdır.
