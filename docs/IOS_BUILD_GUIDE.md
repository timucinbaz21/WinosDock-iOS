================================================================================
WİNOSDOCK — iOS DERLEME VE KURULUM REHBERİ (MAC'SİZ, WINDOWS ÜZERİNDEN)
Dosya yolu : docs/IOS_BUILD_GUIDE.md
Hedef      : Proje klasörüne bakan geliştirici/ajan bu dosyayı referans alır
Sürüm      : 1.2 (Bölüm 4.1 çelişkisi düzeltildi, .gitignore eklendi)
================================================================================

--------------------------------------------------------------------------------
0. AMAÇ VE KAPSAM
--------------------------------------------------------------------------------
Bu rehber, WinosDock iOS uygulamasını (Swift kaynakları) Mac bilgisayar
olmadan, yalnızca Windows üzerinden derleyip iPhone'a yüklemeyi anlatır.

Yöntem:
  - Derleme: GitHub Actions (bulutta macOS runner) → imzasız IPA üretir.
  - Kurulum: Sideloadly (Windows) → IPA'yı iPhone'a yükler, ücretsiz
    Apple ID ile imzalar.

Sonuç:
  - Mac gerekmez.
  - Ücret gerekmez (ücretsiz Apple ID yeterli).
  - 7 günlük imza sınırı vardır (AltStore ile otomatikleştirilebilir).

Hedef kitle: Program kurma bilgisi olmayan kullanıcı. Adımlar sırayla
ve ekran tarifiyle yazılmıştır.

ÖNEMLİ NOT 1: Kullanıcının Windows bilgisayarında Apple Devices
uygulaması zaten kurulu. Bu nedenle iTunes (klasik sürüm) kurulumu
GEREKMEZ. Apple Devices, Sideloadly'nin ihtiyaç duyduğu Apple Mobile
Device Support sürücüsünü zaten sağlar. Bölüm 2.4'e bakınız.

ÖNEMLİ NOT 2: iOS kaynakları repoya "iphone/" klasörü OLDUĞU GİBİ
yüklenir (içindekileri köke değil). Workflow bu yapıyı otomatik
tanır. Bölüm 4.1 ve Bölüm 5'e bakınız.

--------------------------------------------------------------------------------
1. PROJE KLASÖR YAPISI (ajan için referans)
--------------------------------------------------------------------------------
WinosDock/
├── windows/                     → Windows uygulaması (C#/.NET 10/WPF)
│   ├── WinosDock.sln
│   ├── src/
│   └── tests/
├── iphone/                      → iOS uygulaması (Swift/SwiftUI)  ← BURASI
│   ├── project.yml              → XcodeGen proje tanımı
│   ├── WinosDock/
│   │   ├── App/
│   │   ├── Features/
│   │   ├── Core/
│   │   └── Resources/
│   └── WinosDockTests/
├── shared/
│   └── protocol.json
├── docs/
│   ├── IOS_BUILD_GUIDE.md       → BU DOSYA
│   ├── tasks/                   → görev tahtası (varsa)
│   └── worklog/                 → çalışma kayıtları (varsa)
├── .github/
│   └── workflows/
│       └── build-ios.yml        → GitHub Actions workflow (bu rehberde)
├── README.md
├── CHANGELOG.md
├── LICENSE
└── .gitignore

GitHub reposu (iOS derleme için) şu yapıda olacak:

WinosDock-iOS/                  → GitHub reposu (public)
├── .gitignore
├── README.md
├── .github/
│   └── workflows/
│       └── build-ios.yml
└── iphone/                     → iphone/ klasörü OLDUĞU GİBİ yüklenir
    ├── project.yml
    ├── WinosDock/
    │   ├── App/
    │   ├── Features/
    │   ├── Core/
    │   └── Resources/
    └── WinosDockTests/

Ajan notu:
  - iOS kaynakları iphone/ altındadır; repoya iphone/ klasörü olarak
    yüklenir (içeriği köke DEĞİL).
  - Workflow dosyası .github/workflows/build-ios.yml olarak eklenir.
  - IPA çıktısı GitHub Actions artifact'ı olarak indirilir.
  - Windows uygulaması ayrı çalışır; bu rehber yalnızca iOS tarafını kapsar.

--------------------------------------------------------------------------------
2. ÖN KOŞULLAR (kullanıcı bunları hazırlar)
--------------------------------------------------------------------------------
2.1 GitHub hesabı
  - Ücretsiz. github.com/signup adresinden açılır.
  - Public (herkese açık) repo kullanılacak. Sebep: GitHub Actions
    ücretsiz kotası public repolarda sınırsızdır.
  - Private repo kullanılırsa: ayda 2000 dakika Actions kotası vardır;
    macOS runner 10x pahalı olduğu için ~200 dakika macOS derlemesi
    yapılabilir. Bir derleme 5-10 dakika sürer; ayda ~20-40 derleme
    yapılabilir. Bu da yeterlidir ama public daha rahattır.

2.2 Apple ID
  - Ücretsiz normal Apple ID (Apple Developer hesabı DEĞİL).
  - iPhone'da oturum açmış olmalı (Ayarlar → Apple ID).
  - Sideloadly imzalama için kullanılacak.

2.3 Sideloadly (Windows)
  - sideloadly.io adresinden indirilir.
  - Windows 10/11'de çalışır.
  - Kurulum: exe'yi çift tıkla, "Next" → "Install" → "Finish".

2.4 Apple Devices (ZATEN KURULU — ek kurulum gerekmez)
  - Kullanıcının Windows bilgisayarında Apple Devices uygulaması
    zaten kurulu.
  - Bu uygulama, Sideloadly'nin ihtiyaç duyduğu Apple Mobile Device
    Support sürücüsünü de kurar.
  - iTunes (klasik sürüm) kurmaya GEREK YOK.
  - Ek sürücü kurulumu gerekmez.
  - Doğrulama: iPhone'u USB ile bağla, Apple Devices uygulamasında
    iPhone görünüyorsa Sideloadly de görür.

  ÖNEMLİ ÇAKIŞMA NOTU:
  - Apple Devices + iTunes (klasik) aynı anda kurulu OLMAMALI.
  - Sadece Apple Devices kurulu → sorun yok, Sideloadly çalışır.
  - Hem Apple Devices hem iTunes klasik kurulu → iTunes klasik
    sürümünü kaldır (Apple Devices yeterli).
  - Sadece iTunes klasik kurulu → o da çalışır, Apple Devices'e
    gerek yok.

  TEST:
  - Sideloadly'yi açmadan önce iPhone'u USB ile bağla.
  - Apple Devices uygulamasını aç, iPhone'un göründüğünü doğrula.
  - Görünüyorsa Sideloadly de görür → Bölüm 7'ye geç.
  - Görünmüyorsa:
      * Farklı USB port dene.
      * Kabloyu değiştir (orijinal kablo tercih et).
      * iPhone'da "Bu bilgisayara güven" uyarısını onayla.
      * Bilgisayarı yeniden başlat.

2.5 iPhone'da geliştirici modu (iOS 16+)
  - iOS 16 ve sonrası için: Ayarlar → Gizlilik ve Güvenlik →
    Geliştirici Modu → Aç → yeniden başlat → onayla.
  - iOS 15'te bu adım yoktur.

2.6 USB kablosu
  - iPhone'u Windows'a bağlayacak bir kablo.
  - iPhone'da "Bu bilgisayara güven" uyarısı çıkarsa "Güven" seçilir.
  - iPhone kilit ekranında olmalı; şifre gir.

--------------------------------------------------------------------------------
3. ADIM 1 — GITHUB REPOSU OLUŞTURMA
--------------------------------------------------------------------------------
3.1 GitHub'a giriş yap (github.com).
3.2 Sağ üstteki "+" → "New repository".
3.3 Ayarlar:
    - Repository name : WinosDock-iOS
    - Description     : (boş bırakılabilir)
    - Public          : SEÇİLİ (ücretsiz Actions için)
    - Add a README    : işaretli
    - .gitignore      : None (sonra elle ekleyeceğiz)
    - License         : None
3.4 "Create repository" butonuna bas.

--------------------------------------------------------------------------------
4. ADIM 2 — iOS KAYNAKLARINI REPOYA YÜKLEME
--------------------------------------------------------------------------------
4.1 Yöntem A — GitHub web arayüzü (kolay, program kurmadan):
    - Repo sayfasında "Add file" → "Upload files".
    - Bilgisayardaki iphone/ klasörünü OLDUĞU GİBİ sürükle
      (içindekileri köke DEĞİL, klasörü olduğu gibi).
    - Yani repoda şu yapı oluşmalı:
        iphone/
          project.yml
          WinosDock/
            App/
            Features/
            Core/
            Resources/
          WinosDockTests/
    - "Commit changes" → "Commit changes".

    ALTERNATİF (sürükle-bırak klasör çalışmazsa): "Add file" →
    "Create new file" ile dosyaları tek tek ekle, dosya adı kutusuna
    tam yolu yaz (örn. iphone/project.yml). GitHub klasörleri otomatik
    oluşturur.

4.2 Yöntem B — Git komutuyla (program kurmayı biliyorsan):
    - Git for Windows kuruluysa:
      cd iphone
      git init
      git remote add origin https://github.com/<kullanici>/WinosDock-iOS.git
      git add .
      git commit -m "feat: iOS kaynakları eklendi"
      git push -u origin main

    Not: Bu yöntemle iphone/ klasörünün İÇİNDEKİLER repo köküne
    yüklenir (iphone/ klasörü oluşmaz). Bu da çalışır — workflow hem
    kök hem iphone/ altındaki project.yml'yi arar.

4.3 .gitignore ekleme (opsiyonel ama önerilir):
    - Repo sayfasında "Add file" → "Create new file".
    - Dosya adı: .gitignore
    - İçerik:
      .DS_Store
      build/
      DerivedData/
      *.xcarchive
      *.ipa
      *.xcuserstate
      xcuserdata/
    - "Commit changes".

4.4 Doğrulama:
    - Repo ana sayfasında iphone/ klasörü (veya project.yml + WinosDock/)
      görünmeli.
    - .github/ klasörü HENÜZ yok; bir sonraki adımda oluşturulacak.

--------------------------------------------------------------------------------
5. ADIM 3 — WORKFLOW DOSYASINI EKLEME
--------------------------------------------------------------------------------
5.1 GitHub repo sayfasında "Add file" → "Create new file".
5.2 Dosya adı kutusuna tam yol yaz:
    .github/workflows/build-ios.yml
    (GitHub "workflows" klasörünü otomatik oluşturur.)
5.3 İçeriği kopyala-yapıştır:

--- BAŞLANGIÇ: .github/workflows/build-ios.yml ---
name: Build Unsigned IPA

on:
  workflow_dispatch:   # Sadece elle tetiklendiğinde çalışır
  push:
    branches: [ main ]
    paths:
      - 'iphone/**'
      - 'project.yml'
      - 'WinosDock/**'
      - 'WinosDockTests/**'
      - '.github/workflows/build-ios.yml'

jobs:
  build:
    runs-on: macos-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v4

      - name: Set up XcodeGen
        run: brew install xcodegen
        continue-on-error: true

      - name: Generate Xcode project (project.yml varsa)
        run: |
          if [ -f project.yml ]; then
            xcodegen generate
          elif [ -f iphone/project.yml ]; then
            cd iphone && xcodegen generate && cd ..
          else
            echo "project.yml yok, mevcut .xcodeproj kullanılacak"
          fi

      - name: Locate Xcode project
        id: locate
        run: |
          if [ -d iphone/WinosDock.xcodeproj ]; then
            echo "projdir=iphone" >> $GITHUB_OUTPUT
            echo "projpath=iphone/WinosDock.xcodeproj" >> $GITHUB_OUTPUT
          else
            echo "projdir=." >> $GITHUB_OUTPUT
            echo "projpath=WinosDock.xcodeproj" >> $GITHUB_OUTPUT
          fi

      - name: Build (unsigned archive)
        run: |
          cd ${{ steps.locate.outputs.projdir }}
          xcodebuild clean archive \
            -project $(basename ${{ steps.locate.outputs.projpath }}) \
            -scheme WinosDock \
            -sdk iphoneos \
            -destination 'generic/platform=iOS' \
            -configuration Release \
            -archivePath $PWD/build/WinosDock.xcarchive \
            CODE_SIGN_IDENTITY="" \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGNING_ALLOWED=NO

      - name: Package unsigned IPA
        run: |
          cd ${{ steps.locate.outputs.projdir }}
          mkdir -p Payload
          cp -R build/WinosDock.xcarchive/Products/Applications/WinosDock.app Payload/
          zip -r ../WinosDock-unsigned.ipa Payload

      - name: Upload IPA artifact
        uses: actions/upload-artifact@v4
        with:
          name: WinosDock-unsigned-ipa
          path: WinosDock-unsigned.ipa
          if-no-files-found: error
          retention-days: 30
--- SON: .github/workflows/build-ios.yml ---

5.4 "Commit changes" → "Commit changes" (main branch'e).

Notlar:
  - Workflow, hem repo kökünde project.yml hem iphone/project.yml
    durumunu destekler. Senin klasör yapına göre otomatik bulur.
  - "scheme WinosDock" adı, Xcode projesindeki scheme adıyla
    eşleşmelidir. Eşleşmezse workflow "scheme not found" hatası verir;
    o zaman iphone/project.yml içindeki scheme adını kontrol et.
  - "retention-days: 30" → IPA 30 gün boyunca indirilebilir kalır.
    Daha sonra tekrar indirmek istersen aynı workflow'u yeniden
    tetikleyebilirsin.
  - "-destination 'generic/platform=iOS'" satırı, bazı Xcode
    sürümlerinde archive komutunun doğru çalışması için gereklidir.
    Sorun çıkarsa bu satırı kaldırmayı dene.

--------------------------------------------------------------------------------
6. ADIM 4 — ACTIONS'I ÇALIŞTIRMA
--------------------------------------------------------------------------------
6.1 Repo sayfasında üstteki "Actions" sekmesine tıkla.
6.2 Sol listede "Build Unsigned IPA" workflow'una tıkla.
6.3 Sağda "Run workflow" butonuna bas.
6.4 Açılan pencerede:
    - Use workflow from : main
    - "Run workflow" butonuna bas.
6.5 İşlem başlar. Sayfayı yenile; "Build Unsigned IPA" satırında sarı
    bir daire (çalışıyor) görünür.
6.6 5-10 dakika bekle. Yeşil onay işareti çıkınca işlem tamamlandı.
6.7 Workflow çalışmasına tıkla; alt kısımda "Artifacts" bölümü
    görünür. "WinosDock-unsigned-ipa" satırına tıkla → ZIP iner.
6.8 ZIP'i aç; içinde WinosDock-unsigned.ipa dosyası vardır.

Sorun giderme:
  - Kırmızı çarpı çıkarsa: workflow çalışmasına tıkla, hatalı adımı aç,
    log'u oku. En sık hatalar:
      * "scheme not found" → project.yml'deki scheme adını kontrol et.
      * "project.yml not found" → kaynakları yanlış klasöre yüklemişsin.
        iphone/ klasörü olduğu gibi repoda mı? (Bölüm 4.1)
      * "xcodegen: command not found" → brew install adımı başarısız
        olmuş; workflow'u yeniden çalıştır.
      * "Provisioning profile" hatası → workflow'da
        CODE_SIGNING_ALLOWED=NO var; bu hatayı almamalısın. Alırsan
        workflow'u kontrol et.
      * "generic/platform=iOS destination" hatası → -destination
        satırını kaldırıp tekrar dene.

--------------------------------------------------------------------------------
7. ADIM 5 — SIDELOADLY KURULUMU (Windows)
--------------------------------------------------------------------------------
7.1 sideloadly.io adresine git.
7.2 "Download Sideloadly" butonuna bas (Windows için).
7.3 İndirilen SideloadlySetup.exe dosyasını çift tıkla.
7.4 Kurulum sihirbazı:
    - "Next" → "Install" → "Finish".
7.5 Başlat menüsünde "Sideloadly" görünür. Aç.
7.6 İlk açılışta Windows Defender "bilinmeyen yayıncı" uyarısı
    verirse "Yine de çalıştır" seçilir. Sideloadly açık kaynak ve
    güvenilir bir araçtır.

NOT: Apple Devices zaten kurulu olduğu için ek sürücü kurulumu
gerekmez. Sideloadly doğrudan cihazı görür (Bölüm 2.4'teki testi
geçtiysen).

--------------------------------------------------------------------------------
8. ADIM 6 — iPHONE'A YÜKLEME
--------------------------------------------------------------------------------
8.1 iPhone'u USB ile Windows'a bağla.
8.2 iPhone'da "Bu bilgisayara güven" uyarısı çıkarsa "Güven" seç.
    (iPhone kilit ekranında olmalı; şifre gir.)
8.3 Apple Devices uygulamasında iPhone'un göründüğünü doğrula
    (Bölüm 2.4 testi).
8.4 Sideloadly penceresinde:
    - "IPA File" kutusuna WinosDock-unsigned.ipa dosyasını sürükle
      (veya tıkla, dosya seç).
    - "Apple ID" kutusuna ücretsiz Apple ID'ni yaz
      (örn. kullanici@icloud.com).
    - "Start" butonuna bas.
8.5 Sideloadly Apple ID şifresini sorar. Gir.
8.6 İki adımlı doğrulama (2FA) açıksa: Apple telefonuna kod gönderir.
    Sideloadly penceresinde bir kutu açılır, kodu gir.
8.7 Yükleme başlar. 1-3 dakika sürer. "Done" yazısı çıkınca tamamlandı.
8.8 iPhone'da uygulama simgesi ana ekranda görünür.

Sorun giderme:
  - "Unable to connect to device" → Apple Devices iPhone'u görüyor mu?
    Görünüyorsa bilgisayarı yeniden başlat, farklı USB port dene.
    Görünmüyorsa Bölüm 2.4'teki test adımlarını uygula.
  - "Apple ID authentication failed" → Apple ID'de 2FA açık olmalı
    (Apple hesabı ayarlarından). Şifreyi kontrol et.
  - "Maximum App IDs reached" → Ücretsiz hesapta 10 uygulama ID'si
    sınırı var. Sideloadly'de farklı bir Bundle ID dene (örn.
    com.winosdock.ios2). Ama senin senaryoda ilk kurulumda sorun
    olmaz.
  - "Unable to install" → iPhone'da Geliştirici Modu açık mı (iOS 16+)?
    Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu.
  - "Bundle ID already in use" → Sideloadly'de Advanced Options
    bölümünden Bundle ID'yi değiştir (örn. com.winosdock.ios2).

--------------------------------------------------------------------------------
9. ADIM 7 — iPHONE'DA GELİŞTİRİCİYE GÜVENME
--------------------------------------------------------------------------------
9.1 Uygulamayı ilk açmaya çalıştığında "Güvenilmeyen Geliştirici"
    uyarısı çıkar.
9.2 Ayarlar → Genel → VPN ve Cihaz Yönetimi → Geliştirici Uygulaması
    bölümüne git.
9.3 Apple ID'ne tıkla.
9.4 "Geliştiriciye Güven" butonuna bas.
9.5 Onayla.
9.6 Ana ekrana dön, WinosDock simgesine tıkla. Uygulama açılır.

--------------------------------------------------------------------------------
10. ADIM 8 — QR EŞLEŞTİRME
--------------------------------------------------------------------------------
10.1 Windows'ta WinosDock uygulamasını aç (zaten açıksa dokunma).
10.2 "Cihaz" sekmesine git.
10.3 "QR Oluştur" butonuna bas. Ekranda QR kod çıkar:
     - Adres: 192.168.68.53:47610 (senin ağına göre değişir)
     - Token: tek kullanımlık, 5 dakika geçerli.
10.4 iPhone'da WinosDock uygulamasını aç.
10.5 "QR Okut" (veya "Tara") butonuna bas.
10.6 Kamerayı Windows ekranındaki QR koda tut.
10.7 Eşleştirme tamamlanır:
     - Windows parmak izini kaydeder.
     - iPhone "Bağlı" durumuna geçer.
     - Dock otomatik açılır.
10.8 Windows'ta "Cihaz" sekmesinde "1 cihaz bağlı" yazar.

--------------------------------------------------------------------------------
11. 7 GÜNLÜK İMZA SINIRI VE ALTSTORE İLE OTOMATİK YENİLEME
--------------------------------------------------------------------------------
11.1 Ücretsiz Apple ID ile imzalanan her uygulama 7 gün sonra açılmaz
     olur. Uygulama simgesine tıkladığında "Güvenilmeyen Geliştirici"
     veya "Uygulama artık kullanılamıyor" uyarısı çıkar.

11.2 Çözüm A — AltStore ile otomatik yenileme (önerilen):
     - Bilgisayara AltServer kur (altstore.io).
     - iPhone'a AltStore yükle (AltServer üzerinden).
     - WinosDock'u AltStore içine ekle (IPA'yı AltStore'a sürükle).
     - iPhone şarjdayken ve aynı Wi-Fi ağındayken AltStore, 7 günlük
       imzayı otomatik yeniler.
     - Bilgisayar açık olmalı (AltServer çalışır durumda).
     Not: AltStore kurulumu Sideloadly'den biraz daha karmaşıktır ama
     bir kez kurulunca otomatik çalışır.

11.3 Çözüm B — Sideloadly ile manuel yenileme:
     - Her 7 günde bir bilgisayardan Sideloadly'yi aç, IPA'yı tekrar
       yükle. 2 dakikalık iş.

11.4 Çözüm C — $99/yıl Apple Developer Program (opsiyonel):
     - 1 yıllık imza. TestFlight ile kolay kurulum.
     - Kişisel kullanımda gereksiz masraf.

--------------------------------------------------------------------------------
12. SORUN GİDERME — SIK KARŞILAŞILAN DURUMLAR
--------------------------------------------------------------------------------
S1. "Windows Apple Mobile Device görmüyor"
    → Apple Devices kurulu ve açık mı? iPhone görünüyor mu?
    → Bilgisayarı yeniden başlat. Farklı USB port dene.
    → Kablo orijinal mi?
    → Apple Devices + iTunes (klasik) çakışması var mı? (Bölüm 2.4)

S2. "GitHub Actions workflow çalışmıyor"
    → Actions sekmesinde workflow görünüyor mu? Görünmüyorsa
      .github/workflows/build-ios.yml dosya yolu yanlış olabilir.
    → "Run workflow" butonu görünmüyorsa workflow_dispatch eksik
      olabilir.

S3. "Build başarısız: scheme not found"
    → iphone/project.yml içindeki scheme adı "WinosDock" mu?
    → Workflow'daki "-scheme WinosDock" satırını kontrol et.

S4. "IPA yükleniyor ama uygulama açılmıyor"
    → iPhone'da Geliştirici Modu açık mı (iOS 16+)?
    → Ayarlar → Genel → VPN ve Cihaz Yönetimi → Geliştiriciye Güven
      yapıldı mı?
    → 7 gün geçti mi? (Süre dolduysa yeniden yükle.)

S5. "QR okutuluyor ama eşleşmiyor"
    → Windows ve iPhone aynı Wi-Fi ağında mı?
    → Windows güvenlik duvarı 47610 portunu engelliyor olabilir.
      Windows Defender Firewall → Gelen kurallar → 47610 TCP izin ver.
    → Token 5 dakika içinde kullanıldı mı? (Süre dolduysa yeni QR üret.)

S6. "Sideloadly Apple ID kabul etmiyor"
    → Apple ID'de 2FA açık olmalı.
    → Şifre doğru mu?
    → Apple ID'de "Uygulama özel şifresi" oluşturup onu dene
      (appleid.apple.com → Güvenlik → Uygulama özel şifreleri).

S7. "GitHub Actions kotası bitti"
    → Public repo kullanıyorsan kota yoktur.
    → Private repo kullanıyorsan aylık 2000 dakika biter; public'e
      geç veya ay sonunu bekle.

--------------------------------------------------------------------------------
13. AJAN İÇİN NOTLAR (proje klasörüne bakan geliştirici/ajan)
--------------------------------------------------------------------------------
A1. Bu rehber yalnızca iOS tarafını kapsar. Windows uygulaması
    windows/ altında ayrı çalışır; bu rehberde değişiklik yapmaz.

A2. Workflow dosyası .github/workflows/build-ios.yml olarak repoya
    eklenir. iphone/ klasörü repoya OLDUĞU GİBİ yüklenir (içeriği
    köke değil). Repo yapısı:
        WinosDock-iOS/
          .github/workflows/build-ios.yml
          iphone/project.yml
          iphone/WinosDock/...
          iphone/WinosDockTests/...

A3. IPA çıktısı GitHub Actions artifact'ıdır. İndirme linki:
    Actions → Build Unsigned IPA → son çalışma → Artifacts →
    WinosDock-unsigned-ipa.

A4. Sideloadly kurulumu kullanıcı tarafındadır; ajan bunu
    otomatikleştirmez. Apple Devices zaten kurulu olduğu için
    iTunes klasik kurulumu gerekmez.

A5. 7 günlük imza sınırı Apple'ın kısıtıdır; ajan bunu aşamaz.
    AltStore entegrasyonu kullanıcı tarafındadır.

A6. Bu rehberdeki komutlar ve yollar v1.1 belgesindeki
    "Bölüm 0 Uyarı 1" ile tutarlıdır. Belge güncellenirse bu rehber
    de güncellenmelidir.

A7. Workflow'daki "scheme WinosDock" adı, iphone/project.yml'deki
    scheme adıyla birebir eşleşmelidir. Eşleşmezse build başarısız
    olur.

A8. Workflow, hem repo kökünde hem iphone/ altında project.yml
    arar. iphone/ klasörü olduğu gibi yüklendiğinde "iphone/project.yml"
    yolu bulunur.

A9. Apple Devices + iTunes (klasik) çakışması: kullanıcıda Apple
    Devices kurulu; iTunes klasik kurulmamalı. Bu rehberde iTunes
    klasik kurulumu yoktur.

A10. LICENSE dosyası: v1.1 belgesinde "kişisel lisans" tanımlı.
     LICENSE dosyasına "All rights reserved" yazılabilir veya MIT
     tercih edilebilir. Repo public olduğu için kod görünür olur;
     lisans türü kullanıcı tercihine bağlı.

A11. README.md ve CHANGELOG.md içerikleri bu rehberin kapsamı
     dışındadır. Ayrı dosyalar; kullanıcı veya ajan doldurabilir.

--------------------------------------------------------------------------------
14. ÖZET — KULLANICI İÇİN ADIM SIRASI
--------------------------------------------------------------------------------
1. GitHub hesabı aç (ücretsiz).
2. WinosDock-iOS adında public repo oluştur.
3. iphone/ klasörünü OLDUĞU GİBİ repoya yükle.
4. .gitignore dosyasını ekle (opsiyonel ama önerilir).
5. .github/workflows/build-ios.yml dosyasını ekle (bu rehberdeki içerik).
6. Actions → Build Unsigned IPA → Run workflow.
7. 5-10 dakika bekle. Artifacts'tan IPA'yı indir.
8. Windows'a Sideloadly kur. (Apple Devices zaten kurulu → ek sürücü
   gerekmez.)
9. iPhone'u USB ile bağla. Apple Devices'te göründüğünü doğrula.
   Sideloadly ile IPA'yı yükle.
10. iPhone'da Geliştiriciye Güven yap.
11. Windows'ta QR üret, iPhone'da okut, eşleştir.
12. Dock açılır, kullanmaya başla.
13. 7 gün sonra: AltStore (otomatik) veya Sideloadly (manuel) ile
    yenile.

--------------------------------------------------------------------------------
15. KAYNAKÇA
--------------------------------------------------------------------------------
- GitHub Actions dokümantasyonu: docs.github.com/actions
- Sideloadly: sideloadly.io
- AltStore: altstore.io
- XcodeGen: github.com/yonaskolb/XcodeGen
- Apple Devices: Microsoft Store (Apple resmi)
- WinosDock v1.1 belgesi: docs/WINOSDOCK_PLAN_v1.1.txt (veya ana plan)
================================================================================