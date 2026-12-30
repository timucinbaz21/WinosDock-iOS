import SwiftUI
import UIKit

/// FAZ 3 — İkincil Ekran sekmesi: PC ekranını canlı gösterir, dokunmayı tıklamaya çevirir.
struct ScreenView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var quality = "720p"
    @State private var fps = 30
    @State private var fullscreen = false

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
            if connection.screenActive {
                connection.stopScreen()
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
                Text("PC ekranını telefonunda gör ve dokunarak tıklama yap.")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
                    .multilineTextAlignment(.center)
                if connection.state != .paired {
                    Text("Önce Dock sekmesinden bağlan.")
                        .font(.caption)
                        .foregroundColor(.wdWarning)
                }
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
                            connection.startScreen(quality: quality, fps: fps)
                        } else {
                            connection.stopScreen()
                        }
                    }))
                    .disabled(connection.state != .paired)
                    .tint(.wdAccent)
                    .frame(maxWidth: 260)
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
                    connection.clickMouse(button: "left", double: isDouble, x: x, y: y)
                },
                onScroll: { delta in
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
                        mirrorButton(system: "arrow.down.right.and.arrow.up.left") {
                            fullscreen = false
                        }
                    }
                    .padding(12)
                }
                Spacer()
            }
        }
    }

    private func mirrorButton(system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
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
    let onScroll: (Int) -> Void

    func makeUIView(context: Context) -> ScreenSurfaceUIView {
        let view = ScreenSurfaceUIView()
        view.onClick = onClick
        view.onScroll = onScroll
        view.screenSize = screenSize
        return view
    }

    func updateUIView(_ uiView: ScreenSurfaceUIView, context: Context) {
        uiView.screenSize = screenSize
        uiView.onClick = onClick
        uiView.onScroll = onScroll
        uiView.setFrameImage(image)
    }
}

final class ScreenSurfaceUIView: UIView {
    var onClick: ((Int, Int, Bool) -> Void)?
    var onScroll: ((Int) -> Void)?
    var screenSize: CGSize = .zero

    private let imageView = UIImageView()
    private var scrollRemainder: CGFloat = 0
    private var lastTwo: CGPoint = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isMultipleTouchEnabled = true
        imageView.contentMode = .scaleAspectFit
        imageView.frame = bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.require(toFail: doubleTap)
        let panTwo = UIPanGestureRecognizer(target: self, action: #selector(handlePanTwo(_:)))
        panTwo.minimumNumberOfTouches = 2
        panTwo.maximumNumberOfTouches = 2
        [tap, doubleTap, panTwo].forEach { addGestureRecognizer($0) }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setFrameImage(_ image: UIImage?) {
        if imageView.image !== image {
            imageView.image = image
        }
    }

    /// Görüntünün aspect-fit ile çizildiği dikdörtgen.
    private func imageRect() -> CGRect {
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0 else {
            return bounds
        }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        return CGRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }

    private func mapPoint(_ gesture: UITapGestureRecognizer) -> (Int, Int)? {
        let point = gesture.location(in: self)
        let rect = imageRect()
        guard rect.width > 0, rect.height > 0, rect.contains(point),
              screenSize.width > 1, screenSize.height > 1 else {
            return nil
        }
        let nx = min(1, max(0, (point.x - rect.minX) / rect.width))
        let ny = min(1, max(0, (point.y - rect.minY) / rect.height))
        return (Int(nx * (screenSize.width - 1)), Int(ny * (screenSize.height - 1)))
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

    @objc private func handlePanTwo(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        switch gesture.state {
        case .began:
            lastTwo = .zero
            scrollRemainder = 0
        case .changed:
            let step = translation.y - lastTwo.y
            lastTwo = translation
            // Parmak yukarı → sayfa aşağı (doğal kaydırma). Windows tekerlek birimi 120; her 16 pikselde bir tık.
            scrollRemainder += step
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
