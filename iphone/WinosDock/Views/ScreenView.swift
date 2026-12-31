import SwiftUI
import UIKit

/// FAZ 3 — İkincil Ekran sekmesi: yansıtmayı başlatır; tüm yansıtma ayarları dişli (settings) düğmesinde.
/// iOS Ayarlar tarzı gruplanmış form kullanır.
struct ScreenView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var showSettings = false

    var body: some View {
        NavigationView {
            Form {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "display")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundColor(.wdAccent)
                            .frame(width: 76, height: 76)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wdAccent.opacity(0.12)))
                        Text("İkincil Ekran")
                            .font(.title3.bold())
                            .foregroundColor(.wdText)
                        Text("PC ekranını telefonunda gör; dokunarak tıklama yap, klavyeyle yaz.")
                            .font(.footnote)
                            .foregroundColor(.wdMuted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                Section {
                    if connection.state != .paired {
                        Text("Önce Dock sekmesinden bağlan.")
                            .font(.footnote)
                            .foregroundColor(.wdWarning)
                    }
                    if connection.screenActive {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.wdSuccess)
                            Text("Yansıtma açık: \(displayTitle(connection.screenDisplay)) · \(connection.screenQuality) · \(connection.screenFps) FPS")
                                .font(.footnote)
                                .foregroundColor(.wdSuccess)
                        }
                    }
                    Toggle("Ekran Yansıtma", isOn: Binding(
                        get: { connection.screenActive || connection.screenStarting },
                        set: { isOn in
                            if isOn {
                                connection.startScreen()
                            } else {
                                connection.stopScreen()
                            }
                        }))
                        .font(.body)
                        .disabled(connection.state != .paired)
                        .tint(.wdAccent)
                    if let error = connection.screenError {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.wdWarning)
                    }
                } header: {
                    Text("Yansıtma")
                } footer: {
                    Text("Hedef ekran, kalite, hız ve klavye ayarları sağ üstteki dişli düğmesindedir. Bu modül ön planda kalmalı. Uygulama arka plana düşerse akış durur (iOS kısıtı).")
                }
            }
            .navigationTitle("Ekran")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    Button {
                        showHelp = true
                    } label: {
                        Image(systemName: "questionmark.circle")
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Ekran", text: HelpTexts.screen)
        }
        .sheet(isPresented: $showSettings) {
            screenSettings
        }
    }

    private var screenSettings: some View {
        NavigationView {
            Form {
                Section {
                    Picker("Hedef ekran", selection: $connection.screenDisplay) {
                        Text("Ana ekran").tag("primary")
                        Text("İkincil ekran (sanal)").tag("secondary")
                    }
                } header: {
                    Text("Hedef ekran")
                } footer: {
                    Text("İkincil ekran seçiliyse telefon PC'nin sanal ikinci monitörünü gösterir; pencereleri oraya sürükleyebilirsin. Yoksa hata verir.")
                }
                Section {
                    Picker("Kalite", selection: $connection.screenQuality) {
                        Text("720p").tag("720p")
                        Text("1080p").tag("1080p")
                    }
                    Picker("Hız", selection: $connection.screenFps) {
                        Text("30 FPS").tag(30)
                        Text("60 FPS").tag(60)
                    }
                } header: {
                    Text("Görüntü")
                }
                Section {
                    Toggle("Telefonu hoparlör yap", isOn: Binding(
                        get: { connection.speakerActive },
                        set: { isOn in
                            if isOn {
                                connection.startSpeaker()
                            } else {
                                connection.stopSpeaker()
                            }
                        }))
                        .font(.body)
                        .disabled(connection.state != .paired)
                        .tint(.wdAccent)
                    if connection.speakerActive {
                        HStack(spacing: 10) {
                            Image(systemName: connection.speakerVolume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .foregroundColor(.wdMuted)
                            Slider(
                                value: Binding(
                                    get: { connection.speakerVolume },
                                    set: { connection.setSpeakerVolume($0) }),
                                in: 0...1)
                                .tint(.wdAccent)
                            Text("%\(Int(connection.speakerVolume * 100))")
                                .font(.caption.monospacedDigit())
                                .foregroundColor(.wdMuted)
                                .frame(minWidth: 36, alignment: .trailing)
                        }
                    }
                    if let error = connection.speakerError {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.wdWarning)
                    }
                } header: {
                    Text("Hoparlör (ikinci ekran)")
                } footer: {
                    Text("Açıkken PC'nin sesi telefonun hoparlöründen gelir; Windows hoparlörü etkilenmez. Yansıtma ekranındaki hoparlör düğmesi de aynı işi yapar.")
                }
                Section {
                    Toggle("Dokununca klavye açılsın", isOn: $connection.autoKeyboard)
                        .tint(.wdAccent)
                } header: {
                    Text("Klavye")
                } footer: {
                    Text("Açıkken yansıyan ekranda yazı yazılan bir yere (ör. mesaj kutusu, arama alanı) dokununca iPhone klavyesi kendiliğinden açılır. Boş bir yere dokununca açılmaz. Kapalıyken üstteki klavye düğmesini kullan.")
                }
            }
            .navigationTitle("Yansıtma Ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") {
                        showSettings = false
                    }
                    .foregroundColor(.wdAccent)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func displayTitle(_ value: String) -> String {
        value == "primary" ? "Ana ekran" : "İkincil ekran"
    }
}

/// Tam ekran yansıtma: PC ekranı, dokunma/klavye girişi ve 3,5 saniye sonra gizlenen cam (glass) ekran üstü düğmeler.
struct MirrorView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var fullscreen = false
    @State private var keyboardOpen = false
    @State private var text = ""
    @State private var lastSent = ""
    @State private var ctrlSticky = false
    @State private var shiftSticky = false
    @State private var altSticky = false
    @State private var controlsVisible = true
    @State private var hideControlsWork: DispatchWorkItem?
    @FocusState private var textFocused: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScreenSurfaceView(
                image: connection.screenImage,
                screenSize: CGSize(width: connection.screenWidthPixels, height: connection.screenHeightPixels),
                onClick: { x, y, isDouble in
                    revealControls()
                    connection.clickMouse(button: "left", double: isDouble, x: x, y: y)
                },
                onDrag: { action, x, y in
                    revealControls()
                    connection.mouseDrag(action: action, x: x, y: y)
                },
                onScroll: { delta in
                    revealControls()
                    connection.scrollMouse(delta: delta)
                })
                .ignoresSafeArea()
            VStack(spacing: 0) {
                if !fullscreen {
                    HStack(spacing: 10) {
                        mirrorButton(system: "house.fill") {
                            // PC'de Başlat menüsünü açar.
                            connection.pressKey("win")
                        }
                        mirrorButton(system: "arrow.up.left.and.arrow.down.right") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                fullscreen = true
                            }
                        }
                        mirrorButton(system: keyboardOpen ? "keyboard.chevron.compact.down" : "keyboard") {
                            if keyboardOpen {
                                closeKeyboard()
                            } else {
                                openKeyboard()
                            }
                        }
                        Spacer()
                        Text("Yansıtılıyor")
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(.ultraThinMaterial))
                        Spacer()
                        mirrorButton(system: "questionmark") {
                            showHelp = true
                        }
                        mirrorButton(
                            system: connection.speakerActive ? "speaker.slash.fill" : "speaker.wave.2.fill",
                            active: connection.speakerActive) {
                            if connection.speakerActive {
                                connection.stopSpeaker()
                            } else {
                                connection.startSpeaker()
                            }
                        }
                        mirrorButton(system: "stop.fill") {
                            connection.stopScreen()
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                } else {
                    HStack {
                        Spacer()
                        mirrorButton(
                            system: connection.speakerActive ? "speaker.slash.fill" : "speaker.wave.2.fill",
                            active: connection.speakerActive) {
                            if connection.speakerActive {
                                connection.stopSpeaker()
                            } else {
                                connection.startSpeaker()
                            }
                        }
                        mirrorButton(system: keyboardOpen ? "keyboard.chevron.compact.down" : "keyboard") {
                            if keyboardOpen {
                                closeKeyboard()
                            } else {
                                openKeyboard()
                            }
                        }
                        mirrorButton(system: "arrow.down.right.and.arrow.up.left") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                fullscreen = false
                            }
                        }
                    }
                    .padding(12)
                }
                if connection.speakerActive {
                    speakerBar
                }
                Spacer()
                if keyboardOpen {
                    keyboardBar
                }
            }
            .opacity(controlsVisible ? 1 : 0)
            .allowsHitTesting(controlsVisible)
            .animation(.easeInOut(duration: 0.2), value: controlsVisible)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Ekran", text: HelpTexts.screen)
        }
        .onAppear {
            revealControls()
        }
        .onDisappear {
            hideControlsWork?.cancel()
            closeKeyboard()
        }
        .onChange(of: keyboardOpen) { open in
            if open {
                hideControlsWork?.cancel()
                controlsVisible = true
            } else {
                revealControls()
            }
        }
        .onChange(of: connection.textFocusTick) { _ in
            // PC'de yazı alanına dokunuldu: ayar açıksa klavyeyi aç.
            if connection.autoKeyboard && !keyboardOpen {
                openKeyboard()
            }
        }
    }

    /// Ekran üstü düğmeleri gösterir ve 3,5 saniye dokunma olmazsa gizler.
    private func revealControls() {
        hideControlsWork?.cancel()
        if !controlsVisible {
            controlsVisible = true
        }
        let work = DispatchWorkItem {
            if !keyboardOpen && !showHelp {
                controlsVisible = false
            }
        }
        hideControlsWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: work)
    }

    // MARK: - Ekran üstü klavye

    private var keyboardBar: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    screenKey("Esc", key: "esc")
                    screenKey("Tab", key: "tab")
                    screenSticky("Ctrl", isOn: $ctrlSticky)
                    screenSticky("⇧", isOn: $shiftSticky)
                    screenSticky("Alt", isOn: $altSticky)
                    screenKey("←", key: "left")
                    screenKey("↑", key: "up")
                    screenKey("↓", key: "down")
                    screenKey("→", key: "right")
                    screenKey("⌫", key: "backspace")
                    screenKey("↵", key: "enter")
                }
                .padding(.horizontal, 10)
            }
            HStack(spacing: 8) {
                TextField("PC'ye canlı yaz", text: $text)
                    .focused($textFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .foregroundColor(.white)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.14)))
                    .onSubmit { tapKey("enter") }
                    .onChange(of: text) { newValue in
                        handleTextChange(newValue)
                    }
                Button("↵") { tapKey("enter") }
                    .font(.title3)
                    .foregroundColor(.white)
                    .frame(minWidth: 44, minHeight: 44)
                Button {
                    closeKeyboard()
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .font(.title3)
                        .foregroundColor(.white)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .background(.ultraThinMaterial)
        .background(Color.black.opacity(0.35))
    }

    private func screenKey(_ title: String, key: String) -> some View {
        Button {
            tapKey(key)
        } label: {
            Text(title)
                .font(.footnote.monospaced())
                .foregroundColor(.white)
                .frame(minWidth: 42, minHeight: 38)
                .padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(0.16)))
        }
        .buttonStyle(.plain)
    }

    private func screenSticky(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.footnote.monospaced().bold())
                .foregroundColor(isOn.wrappedValue ? Color.white : Color.white.opacity(0.92))
                .frame(minWidth: 46, minHeight: 38)
                .padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(isOn.wrappedValue ? Color.wdAccent : Color.white.opacity(0.16)))
        }
        .buttonStyle(.plain)
    }

    private func openKeyboard() {
        keyboardOpen = true
        revealControls()
        DispatchQueue.main.async {
            textFocused = true
        }
    }

    private func closeKeyboard() {
        textFocused = false
        keyboardOpen = false
        text = ""
        lastSent = ""
        ctrlSticky = false
        shiftSticky = false
        altSticky = false
    }

    private func activeModifiers() -> [String] {
        var modifiers: [String] = []
        if ctrlSticky {
            modifiers.append("ctrl")
        }
        if shiftSticky {
            modifiers.append("shift")
        }
        if altSticky {
            modifiers.append("alt")
        }
        return modifiers
    }

    private func clearModifiers() {
        ctrlSticky = false
        shiftSticky = false
        altSticky = false
    }

    /// Tek tuş gönderir; bekleyen Ctrl/Shift/Alt varsa tuşun etrafına bas-bırak ekler.
    private func tapKey(_ name: String) {
        let modifiers = activeModifiers()
        for modifier in modifiers {
            connection.keyEvent(modifier, action: "down")
        }
        connection.pressKey(name)
        for modifier in modifiers.reversed() {
            connection.keyEvent(modifier, action: "up")
        }
        clearModifiers()
    }

    /// iOS klavyesindeki değişikliği PC'ye anında yansıtır: eklenen kısmı yazar, silinenler için backspace gönderir.
    private func handleTextChange(_ newValue: String) {
        let oldValue = lastSent
        if newValue == oldValue {
            return
        }
        let oldChars = Array(oldValue)
        let newChars = Array(newValue)
        var prefix = 0
        while prefix < oldChars.count && prefix < newChars.count && oldChars[prefix] == newChars[prefix] {
            prefix += 1
        }
        let removals = oldChars.count - prefix
        if removals > 0 {
            for _ in 0..<removals {
                connection.pressKey("backspace")
            }
        }
        let remainder = String(newChars[prefix...])
        if !remainder.isEmpty {
            let modifiers = activeModifiers()
            if modifiers.isEmpty {
                connection.typeText(remainder)
            } else {
                for modifier in modifiers {
                    connection.keyEvent(modifier, action: "down")
                }
                if remainder.count == 1, let ch = remainder.first, ch.isASCII, ch.isLetter || ch.isNumber {
                    connection.pressKey(String(ch).lowercased())
                } else {
                    connection.typeText(remainder)
                }
                for modifier in modifiers.reversed() {
                    connection.keyEvent(modifier, action: "up")
                }
                clearModifiers()
            }
        }
        lastSent = newValue
    }

    /// Yansıtma ekranı hoparlör ses seviyesi (ikinci ekran hoparlörü).
    private var speakerBar: some View {
        HStack(spacing: 10) {
            Image(systemName: connection.speakerVolume < 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .foregroundColor(.white)
            Slider(
                value: Binding(
                    get: { connection.speakerVolume },
                    set: { connection.setSpeakerVolume($0) }),
                in: 0...1)
                .tint(.white)
            Text("%\(Int(connection.speakerVolume * 100))")
                .font(.caption.monospacedDigit())
                .foregroundColor(.white)
                .frame(minWidth: 36, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Capsule().fill(.ultraThinMaterial))
        .background(Capsule().fill(Color.black.opacity(0.35)))
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private func mirrorButton(system: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: {
            revealControls()
            action()
        }) {
            Image(systemName: system)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(Circle().fill(.ultraThinMaterial))
                .background(Circle().fill(active ? Color.red.opacity(0.85) : Color.black.opacity(0.3)))
        }
        .buttonStyle(.plain)
    }
}

/// Ekran görüntüsünü gösteren ve dokunuşları PC piksel koordinatına çeviren UIKit katmanı.
struct ScreenSurfaceView: UIViewRepresentable {
    var image: UIImage?
    var screenSize: CGSize
    let onClick: (Int, Int, Bool) -> Void
    let onDrag: (String, Int, Int) -> Void
    let onScroll: (Int) -> Void

    func makeUIView(context: Context) -> ScreenSurfaceUIView {
        let view = ScreenSurfaceUIView()
        view.onClick = onClick
        view.onDrag = onDrag
        view.onScroll = onScroll
        view.screenSize = screenSize
        return view
    }

    func updateUIView(_ uiView: ScreenSurfaceUIView, context: Context) {
        uiView.screenSize = screenSize
        uiView.onClick = onClick
        uiView.onDrag = onDrag
        uiView.onScroll = onScroll
        uiView.setFrameImage(image)
    }
}

final class ScreenSurfaceUIView: UIView, UIGestureRecognizerDelegate {
    var onClick: ((Int, Int, Bool) -> Void)?
    var onDrag: ((String, Int, Int) -> Void)?
    var onScroll: ((Int) -> Void)?
    var screenSize: CGSize = .zero

    private let imageView = UIImageView()
    private var scrollRemainder: CGFloat = 0
    private var lastTwo: CGPoint = .zero
    private var dragging = false
    private var lastDragPoint: (Int, Int)?

    // İki parmakla yakınlaştırma (pinch) durumu; görüntü yalnızca imageView dönüşümüyle büyütülür.
    private let minZoom: CGFloat = 1
    private let maxZoom: CGFloat = 4
    private var zoomScale: CGFloat = 1
    private var zoomOffset: CGPoint = .zero
    private var pinchStartScale: CGFloat = 1
    private var pinchStartOffset: CGPoint = .zero
    private var pinchAnchor: CGPoint = .zero
    private var pinchActive = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isMultipleTouchEnabled = true
        imageView.contentMode = .scaleAspectFit
        imageView.frame = bounds
        imageView.autoresizingMask = []
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.require(toFail: doubleTap)
        let panOne = UIPanGestureRecognizer(target: self, action: #selector(handlePanOne(_:)))
        panOne.minimumNumberOfTouches = 1
        panOne.maximumNumberOfTouches = 1
        panOne.delegate = self
        let panTwo = UIPanGestureRecognizer(target: self, action: #selector(handlePanTwo(_:)))
        panTwo.minimumNumberOfTouches = 2
        panTwo.maximumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        panTwo.delegate = self
        pinch.delegate = self
        [tap, doubleTap, panOne, panTwo, pinch].forEach { addGestureRecognizer($0) }
    }

    /// Görünümden ayrılırken basılı kalan fare düğmesini bırak (ör. yansıtma durdurulursa).
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil && dragging {
            dragging = false
            if let last = lastDragPoint {
                onDrag?("end", last.0, last.1)
            }
            lastDragPoint = nil
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.bounds = CGRect(origin: .zero, size: bounds.size)
        applyZoom()
    }

    func setFrameImage(_ image: UIImage?) {
        if imageView.image !== image {
            imageView.image = image
        }
    }

    /// İki parmak hareketi hem kaydırma hem yakınlaştırma için birlikte tanınabilir.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }

    private func applyZoom() {
        imageView.transform = CGAffineTransform(scaleX: zoomScale, y: zoomScale)
        imageView.center = CGPoint(x: bounds.midX + zoomOffset.x, y: bounds.midY + zoomOffset.y)
    }

    private func clampZoomOffset() {
        let maxX = max(0, bounds.width * (zoomScale - 1) / 2)
        let maxY = max(0, bounds.height * (zoomScale - 1) / 2)
        zoomOffset.x = min(maxX, max(-maxX, zoomOffset.x))
        zoomOffset.y = min(maxY, max(-maxY, zoomOffset.y))
    }

    private func resetZoom() {
        zoomScale = 1
        zoomOffset = .zero
        applyZoom()
    }

    /// Görüntünün aspect-fit ile çizildiği dikdörtgen (imageView'ın kendi koordinatlarında).
    private func imageRect() -> CGRect {
        let local = imageView.bounds
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0 else {
            return local
        }
        let scale = min(local.width / image.size.width, local.height / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        return CGRect(x: local.midX - width / 2, y: local.midY - height / 2, width: width, height: height)
    }

    /// Dokunuşu (bu görünümün koordinatında) imageView'ın kendi koordinatına çevirir; böylece yakınlaştırma/gezinme doğru piksele gider.
    private func mapPoint(at location: CGPoint) -> (Int, Int)? {
        let point = imageView.convert(location, from: self)
        let rect = imageRect()
        guard rect.width > 0, rect.height > 0, rect.contains(point),
              screenSize.width > 1, screenSize.height > 1 else {
            return nil
        }
        let nx = min(1, max(0, (point.x - rect.minX) / rect.width))
        let ny = min(1, max(0, (point.y - rect.minY) / rect.height))
        return (Int(nx * (screenSize.width - 1)), Int(ny * (screenSize.height - 1)))
    }

    private func mapPoint(_ gesture: UITapGestureRecognizer) -> (Int, Int)? {
        mapPoint(at: gesture.location(in: self))
    }

    /// Tablet tarzı tek parmak: bas → sürükle → bırak (pencere taşıma, metin seçme, kaydırıcı sürükleme).
    @objc private func handlePanOne(_ gesture: UIPanGestureRecognizer) {
        let location = gesture.location(in: self)
        switch gesture.state {
        case .began:
            guard !pinchActive, let (x, y) = mapPoint(at: location) else {
                dragging = false
                return
            }
            dragging = true
            lastDragPoint = (x, y)
            onDrag?("start", x, y)
        case .changed:
            guard dragging, let point = mapPoint(at: location) else { return }
            if let last = lastDragPoint, last.0 == point.0, last.1 == point.1 { return }
            lastDragPoint = point
            onDrag?("move", point.0, point.1)
        case .ended, .cancelled, .failed:
            guard dragging else { return }
            dragging = false
            let end = mapPoint(at: location) ?? lastDragPoint
            if let end {
                lastDragPoint = end
                onDrag?("end", end.0, end.1)
            }
            lastDragPoint = nil
        default:
            break
        }
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        if let (x, y) = mapPoint(gesture) {
            onClick?(x, y, false)
        }
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if let (x, y) = mapPoint(gesture) {
            onClick?(x, y, true)
        }
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        switch gesture.state {
        case .began:
            pinchActive = true
            pinchStartScale = zoomScale
            pinchStartOffset = zoomOffset
            pinchAnchor = gesture.location(in: self)
        case .changed:
            let target = min(maxZoom, max(minZoom, pinchStartScale * gesture.scale))
            let ratio = target / pinchStartScale
            // Parmağın başladığı nokta sabit kalsın: görüntü merkezi o noktadan uzaklaşarak büyür.
            let baseCenter = CGPoint(x: bounds.midX + pinchStartOffset.x, y: bounds.midY + pinchStartOffset.y)
            let newCenter = CGPoint(
                x: pinchAnchor.x + (baseCenter.x - pinchAnchor.x) * ratio,
                y: pinchAnchor.y + (baseCenter.y - pinchAnchor.y) * ratio)
            zoomScale = target
            zoomOffset = CGPoint(x: newCenter.x - bounds.midX, y: newCenter.y - bounds.midY)
            clampZoomOffset()
            applyZoom()
        case .ended, .cancelled, .failed:
            pinchActive = false
            if zoomScale <= minZoom + 0.02 {
                resetZoom()
            } else {
                clampZoomOffset()
                applyZoom()
            }
        default:
            break
        }
    }

    @objc private func handlePanTwo(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        switch gesture.state {
        case .began:
            lastTwo = .zero
            scrollRemainder = 0
        case .changed:
            let step = CGPoint(x: translation.x - lastTwo.x, y: translation.y - lastTwo.y)
            lastTwo = translation
            if zoomScale > 1.05 {
                // Yakınlaştırılmış görüntüde iki parmak sürükleme görüntü içinde gezinir.
                if !pinchActive {
                    zoomOffset.x += step.x
                    zoomOffset.y += step.y
                    clampZoomOffset()
                    applyZoom()
                }
                return
            }
            // Parmak yukarı → sayfa aşağı (doğal kaydırma). Windows tekerlek birimi 120; her 16 pikselde bir tık.
            scrollRemainder += step.y
            let ticks = (scrollRemainder / 16.0).rounded(.towardZero)
            scrollRemainder -= ticks * 16.0
            if ticks != 0 {
                onScroll?(Int(ticks) * 120)
            }
        case .ended, .cancelled, .failed:
            lastTwo = .zero
            scrollRemainder = 0
        default:
            break
        }
    }
}
