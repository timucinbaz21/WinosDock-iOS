import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0)
    }

    // iOS sistem renkleri: açık/koyu görünüme kendiliğinden uyar.
    static let wdBackground = Color(uiColor: .systemGroupedBackground)
    static let wdSurface1 = Color(uiColor: .secondarySystemGroupedBackground)
    static let wdSurface2 = Color(uiColor: .tertiarySystemGroupedBackground)
    static let wdSurface3 = Color(uiColor: .tertiarySystemFill)
    static let wdBorder = Color(uiColor: .separator)
    static let wdText = Color(uiColor: .label)
    static let wdMuted = Color(uiColor: .secondaryLabel)
    static let wdFaint = Color(uiColor: .tertiaryLabel)
    static let wdAccent = Color(uiColor: .systemBlue)
    static let wdSuccess = Color(uiColor: .systemGreen)
    static let wdDanger = Color(uiColor: .systemRed)
    static let wdWarning = Color(uiColor: .systemOrange)
}

/// iOS "inset grouped" kart görünümü: yuvarlatılmış yüzey, ince kenarlık yok.
struct WdCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wdSurface1))
    }
}

extension View {
    func wdCard() -> some View {
        modifier(WdCard())
    }

    /// iOS büyük başlık üstü ikon düğmesi.
    func wdHeaderIcon() -> some View {
        self
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.wdAccent)
            .frame(width: 44, height: 44)
    }
}

/// "?" açıklama sayfası (iOS sayfası gibi).
struct HelpSheet: View {
    let title: String
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(text)
                        .font(.body)
                        .foregroundColor(.wdText)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .wdCard()
                }
                .padding(16)
            }
            .background(Color.wdBackground.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundColor(.wdAccent)
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

/// "?" açıklama metinleri (Bölüm 12, iOS).
enum HelpTexts {
    static let dock = "Dock'ta uygulama kısayolları 1:1 karedir ve ekrana otomatik sığar; uygulama sayısı artınca simgeler kendiliğinden küçülür, sütun sayısı artar, böylece tüm simgeler tek ekranda görünür. Dock, Ekran, Kontrol ve Kamera sekmeleri 3,5 saniye dokunulmazsa gizlenir; ekrana dokununca geri gelir. Simgeye çift dokununca uygulama PC'de açılır. Altta medya çubuğu otomatik olarak en alta kayar ve yalnızca tutamağı görünür. Tutamağa bir kez dokununca yukarı kayar; çalan parçanın adı ve yürütme kontrolleri şeffaf olarak Dock'un üzerine gelir. Tekrar dokununca aşağı kayar. Medya kontrolleri Windows'taki medya oynatıcıyı kontrol eder."
    static let screen = "Telefonun PC'nin ikincil ekranı olur. Ekran Yansıtma anahtarını aç; yansıtma tam ekran açılır ve alttaki sekmeler gizlenir. Görüntüye tek dokunma PC'de sol tık, çift dokunma çift tık yapar. Tablet gibi: parmağını basıp sürükleyince (tek parmak) PC'de basılı tutup sürükler (pencere taşıma, metin seçme, kaydırıcı sürükleme), parmağını kaldırınca bırakır. Fare imleci yansıyan görüntüde görünür. İki parmak kaydırma sayfa kaydırma yapar. İki parmakla kıstırma görüntüyü büyütür/küçültür; büyütülmüşken iki parmak sürükleme görüntü içinde gezinir, tekrar küçültünce iki parmak yine PC'de kaydırır. Üstteki ⌂ düğmesi PC'de Başlat menüsünü açar, büyüteç düğmesi üstteki düğmeleri gizleyip tam ekran yapar. Düğmeler 3,5 saniye dokunulmazsa kendiliğinden gizlenir; ekrana dokununca geri gelir. Klavye düğmesi ekranın altına yazı alanı ve özel tuş sırası (Esc, Tab, Ctrl, Shift, Alt, oklar, sil, enter) açar; klavyeyle yazdıkların PC'ye canlı gider. Hedef ekran, kalite (720p/1080p), hız (30/60 FPS) ve 'Dokununca klavye açılsın' ayarı sağ üstteki dişli (settings) düğmesindedir. Bu ayar açıkken iPhone klavyesi yalnızca PC'de yazı yazılan bir yere (ör. mesaj kutusu) dokununca açılır; boş bir yere dokununca açılmaz. 'İkincil ekran (sanal)' seçiliyse PC'nin sanal ikinci monitörü yansıtılır (Windows'ta ikinci ekran yoksa hata verir). Yansıtma kapanınca yakalama durur; uygulama arka plana düşerse akış durur (iOS kısıtı). Üstteki hoparlör düğmesi (dişli sayfasındaki 'Telefonu hoparlör yap' anahtarıyla aynı) ikinci ekran hoparlörüdür: açıkken PC'nin sesi telefonun hoparlöründen gelir; ses seviyesi kaydırıcısıyla ayarlanır. Yansıtma kapanınca yakalanan ses durur."
    static let control = "Telefon PC'nin faresi ve klavyesi olur. Dokunmatik alanda parmağını sürükle → imleç hareket eder. Tek dokunma sol tık, çift dokunma çift tık, iki parmak kaydırma sayfa kaydırma. Klavye butonu iOS klavyesini açar; yazdığın her harf anında PC'ye gider. Esc, Tab, oklar, silme gibi tuşlar klavyenin üstündedir. Ctrl, Shift, Alt'a bir kez dokun: bir sonraki tuşa uygulanır (örnek: Ctrl + c)."
    static let camera = "Telefon PC'nin kamerası ve mikrofonu olur. Kamera alanı tam ekrandır; düğmeler yalnızca simgedir ve kameranın üstünde durur. Kamera simgesi (video) kamerayı açar/kapatır, mikrofon simgesi mikrofonu açar/kapatır, alttaki ok simgesi ön/arka kamerayı değiştirir. Kamera açıkken görüntü telefondan gelir ve Windows'taki WinosDock uygulamasında canlı görünür. Kapalıyken pil harcanmaz, görüntü ve ses gönderilmez. Kamera veya mikrofon açıkken kırmızı '● açık' göstergesi görünür. Telefon yan çevrilince kamera kapanmaz; yalnızca Kamera sekmesinden çıkınca kapanır. Mikrofon açıkken ses PC'de VB-Cable kuruluysa CABLE Input cihazına gider; Windows'un varsayılan mikrofonu geçici olarak 'CABLE Output' olur (Zoom/WhatsApp gibi uygulamalar telefon mikrofonunu kullanır). Mikrofon kapanınca PC'nin önceki varsayılan mikrofonu otomatik geri gelir. Hoparlör Ekran sekmesindedir."
}
