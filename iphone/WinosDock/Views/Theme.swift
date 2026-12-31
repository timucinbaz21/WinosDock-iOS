import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0)
    }

    static let wdBackground = Color(hex: 0x070b16)
    static let wdSurface1 = Color(hex: 0x0f1626)
    static let wdSurface2 = Color(hex: 0x151d30)
    static let wdSurface3 = Color(hex: 0x1c2740)
    static let wdBorder = Color(hex: 0x26304a)
    static let wdText = Color(hex: 0xe6edf7)
    static let wdMuted = Color(hex: 0x7d8aa5)
    static let wdFaint = Color(hex: 0x4e5a75)
    static let wdAccent = Color(hex: 0x4f8cf7)
    static let wdSuccess = Color(hex: 0x22c55e)
    static let wdDanger = Color(hex: 0xef4444)
    static let wdWarning = Color(hex: 0xf59e0b)
}

struct WdCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.wdSurface1))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.wdBorder, lineWidth: 1))
    }
}

extension View {
    func wdCard() -> some View {
        modifier(WdCard())
    }
}

/// "?" açıklama metinleri (Bölüm 12, iOS).
enum HelpTexts {
    static let dock = "Dock akıllı klavye gibi çalışır. Üstte uygulama kısayolları, altta Windows'ta o an çalan içerik. Medya kontrolleri Windows'taki medya oynatıcıyı kontrol eder. Bir uygulamaya basınca Windows'ta açılır. Otomatik ölçekleme: 2 uygulama büyük, 4 orta, 5+ küçük."
    static let screen = "Telefonun PC'nin ikincil ekranı olur. Ekran Yansıtma anahtarını aç; PC ekranı burada canlı görünür. Görüntüye tek dokunma PC'de sol tık, çift dokunma çift tık yapar. Tablet gibi: parmağını basıp sürükleyince (tek parmak) PC'de basılı tutup sürükler (pencere taşıma, metin seçme, kaydırıcı sürükleme), parmağını kaldırınca bırakır. Fare imleci yansıyan görüntüde görünür. İki parmak kaydırma sayfa kaydırma yapar. İki parmakla kıstırma görüntüyü büyütür/küçültür; büyütülmüşken iki parmak sürükleme görüntü içinde gezinir, tekrar küçültünce iki parmak yine PC'de kaydırır. Üstteki ⌂ düğmesi PC'de Başlat menüsünü açar, büyüteç düğmesi görüntüyü tam ekran yapar. Klavye düğmesi ekranın altına yazı alanı ve özel tuş sırası (Esc, Tab, Ctrl, Shift, Alt, oklar, sil, enter) açar; klavyeyle yazdıkların PC'ye canlı gider. Boştaki 'Dokununca klavye açılsın' anahtarı açıksa yansıyan ekranda bir yere dokununca iPhone klavyesi kendiliğinden açılır. Hedef ekran 'Ana ekran' ise PC'nin birincil ekranı yansıtılır; 'İkincil ekran (sanal)' seçiliyse PC'nin sanal ikinci monitörü yansıtılır (Windows'ta ikinci ekran yoksa hata verir). Kalite 720p veya 1080p, hız 30 veya 60 FPS seçilebilir. Yansıtma kapanınca yakalama durur; uygulama arka plana düşerse akış durur (iOS kısıtı). Ses Windows hoparlöründen gelmeye devam eder."
    static let control = "Telefon PC'nin faresi ve klavyesi olur. Dokunmatik alanda parmağını sürükle → imleç hareket eder. Tek dokunma sol tık, çift dokunma çift tık, iki parmak kaydırma sayfa kaydırma. Klavye butonu iOS klavyesini açar; yazdığın her harf anında PC'ye gider. Esc, Tab, oklar, silme gibi tuşlar klavyenin üstündedir. Ctrl, Shift, Alt'a bir kez dokun: bir sonraki tuşa uygulanır (örnek: Ctrl + c)."
    static let camera = "Telefon PC'nin kamerası, mikrofonu ve hoparlörü olur. Kamera açıkken üstteki önizleme telefondan gelir; görüntü Windows'taki WinosDock uygulamasında canlı görünür. Ön/Arka düğmesi kamerayı değiştirir. Kamera, Mikrofon ve iPhone Hoparlörü büyük düğmelerle açılıp kapanır; kapalıyken pil harcanmaz, görüntü ve ses gönderilmez. Kamera veya mikrofon açıkken kırmızı '● açık' göstergesi görünür. Mikrofon açıkken ses PC'de VB-Cable kuruluysa CABLE Input cihazına gider (Zoom/Teams 'CABLE Output' mikrofonunu görür), değilse PC hoparlöründen duyulur. iPhone hoparlörü açıkken PC'nin sesi telefondan gelir; ses seviyesi kaydırıcıyla ayarlanır. Sekmeden çıkınca hepsi kapanır."
}
