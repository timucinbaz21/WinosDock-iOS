import SwiftUI
import UIKit

/// FAZ 3 — İkincil Ekran sekmesi: PC ekranını canlı gösterir, dokunmayı tıklamaya çevirir.
struct ScreenView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var quality = "720p"
    @State private var fps = 30
    @State private var display = "secondary"
    @State private var fullscreen = false
    @State private var autoKeyboard = false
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
            Color.wdBackground.ignoresSafeArea()
            if connection.screenActive {
                mirroring
            } else {
                idle
            }
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Ekran", text: HelpTexts.screen)
        }
        .onDisappear {
            hideControlsWork?.cancel()
            closeKeyboard()
            if connection.screenActive {
                connection.stopScreen()
            }
        }
        .onChange(of: keyboardOpen) { open in
            if open {
                hideControlsWork?.cancel()
                controlsVisible = true
            } else {
                revealControls()
            }
        }
    }

    // MARK: - Boşta: ayarlar ve anahtar

    private var idle: some View {
        VStack(spacing: 16) {
            header
            VStack(spacing: 12) {
                Image(systemName: "display")
                    .font(.system(size: 46))
                    .foregroundColor(.wdFaint)
                Text("İkincil Ekran")
                    .font(.title3.bold())
                    .foregroundColor(.wdText)
                Text("PC ekranını telefonunda gör; dokunarak tıklama yap, klavyeyle yaz.")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
                    .multilineTextAlignment(.center)
                if connection.state != .paired {
                    Text("Önce Dock sekmesinden bağlan.")
                        .font(.caption)
                        .foregroundColor(.wdWarning)
                }
                Picker("Hedef ekran", selection: $display) {
                    Text("Ana ekran").tag("primary")
                    Text("İkincil ekran (sanal)").tag("secondary")
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)
                Text("İkincil ekran seçiliyse telefon PC'nin sanal ikinci monitörünü gösterir; pencereleri oraya sürükleyebilirsin. Yoksa hata verir.")
                    .font(.caption2)
                    .foregroundColor(.wdFaint)
                    .multilineTextAlignment(.center)
                Picker("Kalite", selection: $quality) {
                    Text("720p").tag("720p")
                    Text("1080p").tag("1080p")
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)
                Picker("Hız", selection: $fps) {
                    Text("30 FPS").tag(30)
                    Text("60 FPS").tag(60)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)
                Toggle("Ekran Yansıtma", isOn: Binding(
                    get: { connection.screenActive },
                    set: { isOn in
                        if isOn {
                            connection.startScreen(quality: quality, fps: fps, display: display)
                        } else {
                            connection.stopScreen()
                        }
                    }))
                    .disabled(connection.state != .paired)
                    .tint(.wdAccent)
                    .frame(maxWidth: 260)
                Toggle("Dokununca klavye açılsın", isOn: $autoKeyboard)
                    .disabled(connection.state != .paired)
                    .tint(.wdAccent)
                    .frame(maxWidth: 260)
                Text("Açıkken yansıyan ekranda bir yere dokununca iPhone klavyesi açılır ve yazdıkların PC'ye gider. Kapalıyken üstteki klavye düğmesini kullan.")
                    .font(.caption2)
                    .foregroundColor(.wdFaint)
                    .multilineTextAlignment(.center)
                if let error = connection.screenError {
                    Text(error)
                        .font(.footnote)
                        .foregroundColor(.wdWarning)
                        .multilineTextAlignment(.center)
                }
                Text("Bu modül ön planda kalmalı. Uygulama arka plana düşerse akış durur (iOS kısıtı).")
                    .font(.caption2)
                    .foregroundColor(.wdFaint)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .wdCard()
            Spacer()
        }
        .padding(16)
    }

    private var header: some View {
        HStack {
            Text("Ekran")
                .font(.title2.bold())
                .foregroundColor(.wdText)
            Spacer()
            Button {
                showHelp = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.title3)
                    .foregroundColor(.wdMuted)
                    .frame(width: 44, height: 44)
            }
        }
    }

    // MARK: - Canlı yansıtma

    private var mirroring: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ScreenSurfaceView(
                image: connection.screenImage,
                screenSize: CGSize(width: connection.screenWidthPixels, height: connection.screenHeightPixels),
                onClick: { x, y, isDouble in
                    revealControls()
                    connection.clickMouse(button: "left", double: isDouble, x: x, y: y)
                    if autoKeyboard && !keyboardOpen && !isDouble {
                        openKeyboard()
                    }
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
                            fullscreen = true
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
                            .font(.caption)
                            .foregroundColor(.wdText)
                        Spacer()
                        mirrorButton(system: "questionmark") {
                            showHelp = true
                        }
                        mirrorButton(system: "stop.fill") {
                            connection.stopScreen()
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.55))
                } else {
                    HStack {
                        Spacer()
                        mirrorButton(system: keyboardOpen ? "keyboard.chevron.compact.down" : "keyboard") {
                            if keyboardOpen {
                                closeKeyboard()
                            } else {
                                openKeyboard()
                            }
                        }
                        mirrorButton(system: "arrow.down.right.and.arrow.up.left") {
                            fullscreen = false
                        }
                    }
                    .padding(12)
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
        .onAppear {
            revealControls()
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
                    .foregroundColor(.wdText)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.wdSurface2))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.wdBorder, lineWidth: 1))
                    .onSubmit { tapKey("enter") }
                    .onChange(of: text) { newValue in
                        handleTextChange(newValue)
                    }
                Button("↵") { tapKey("enter") }
                    .font(.title3)
                    .foregroundColor(.wdAccent)
                    .frame(minWidth: 44, minHeight: 44)
                Button {
                    closeKeyboard()
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .font(.title3)
                        .foregroundColor(.wdMuted)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
        .padding(.top, 6)
        .background(Color.black.opacity(0.7))
    }

    private func screenKey(_ title: String, key: String) -> some View {
        Button {
            tapKey(key)
        } label: {
            Text(title)
                .font(.footnote.monospaced())
                .foregroundColor(.wdText)
                .frame(minWidth: 42, minHeight: 36)
                .padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.wdSurface2))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.wdBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func screenSticky(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.footnote.monospaced().bold())
                .foregroundColor(isOn.wrappedValue ? Color.white : Color.wdText)
                .frame(minWidth: 46, minHeight: 36)
                .padding(.horizontal, 6)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(isOn.wrappedValue ? Color.wdAccent : Color.wdSurface2))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(isOn.wrappedValue ? Color.wdAccent : Color.wdBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func openKeyboard() {
        keyboardOpen = true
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

    private func mirrorButton(system: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            revealControls()
            action()
        }) {
            Image(systemName: system)
                .font(.footnote.bold())
                .foregroundColor(.wdText)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.wdSurface2.opacity(0.9)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.wdBorder, lineWidth: 1))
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
