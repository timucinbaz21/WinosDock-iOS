import SwiftUI
import UIKit

/// FAZ 4 — Uzaktan Kontrol sekmesi: dokunmatik alan fare olur, düğmeler tıklama, klavye metin gönderir.
struct ControlView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var keyboardOpen = false
    @State private var text = ""
    @FocusState private var textFocused: Bool

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 12) {
                header
                touchArea
                buttons
                if keyboardOpen {
                    textBar
                }
            }
            .padding(16)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Kontrol", text: HelpTexts.control)
        }
    }

    private var header: some View {
        HStack {
            Text("Kontrol")
                .font(.title2.bold())
                .foregroundColor(.wdText)
            Spacer()
            Text(String(format: "%.1fx", connection.pointerSensitivity))
                .font(.caption)
                .foregroundColor(.wdMuted)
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

    private var touchArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.wdSurface1)
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.wdBorder, lineWidth: 1)
            TouchpadView(
                sensitivity: connection.pointerSensitivity,
                onMove: { dx, dy in connection.moveMouse(dx: dx, dy: dy) },
                onClick: { button, isDouble in connection.clickMouse(button: button, double: isDouble) },
                onScroll: { delta in connection.scrollMouse(delta: delta) })
            VStack(spacing: 6) {
                Image(systemName: "cursorarrow.rays")
                    .font(.system(size: 34))
                    .foregroundColor(.wdFaint)
                Text("Sürükle: imleç · Tek dokun: sol tık\nÇift dokun: çift tık · İki parmak: kaydır")
                    .font(.caption2)
                    .foregroundColor(.wdFaint)
                    .multilineTextAlignment(.center)
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            controlButton("Sol tık", system: "cursorarrow.click") {
                connection.clickMouse(button: "left")
            }
            controlButton("Sağ tık", system: "cursorarrow.click.2") {
                connection.clickMouse(button: "right")
            }
            controlButton(keyboardOpen ? "Klavyeyi Kapat" : "Klavye", system: "keyboard") {
                keyboardOpen.toggle()
                textFocused = keyboardOpen
            }
        }
    }

    private func controlButton(_ title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(.subheadline)
                .foregroundColor(.wdText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.wdSurface2))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.wdBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var textBar: some View {
        HStack(spacing: 8) {
            TextField("PC'ye yazılacak metin", text: $text)
                .focused($textFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .foregroundColor(.wdText)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.wdSurface2))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.wdBorder, lineWidth: 1))
                .onSubmit { sendText() }
            Button("Gönder") { sendText() }
                .foregroundColor(.wdAccent)
                .frame(minHeight: 44)
        }
    }

    private func sendText() {
        let value = text
        guard !value.isEmpty else { return }
        connection.typeText(value)
        text = ""
    }
}

/// UIKit tabanlı dokunmatik alan: çoklu dokunuş ve iki parmak hareketini ayırt eder.
struct TouchpadView: UIViewRepresentable {
    var sensitivity: Double
    let onMove: (Int, Int) -> Void
    let onClick: (String, Bool) -> Void
    let onScroll: (Int) -> Void

    func makeUIView(context: Context) -> TouchpadUIView {
        let view = TouchpadUIView()
        view.sensitivity = sensitivity
        view.onMove = onMove
        view.onClick = onClick
        view.onScroll = onScroll
        return view
    }

    func updateUIView(_ uiView: TouchpadUIView, context: Context) {
        uiView.sensitivity = sensitivity
        uiView.onMove = onMove
        uiView.onClick = onClick
        uiView.onScroll = onScroll
    }
}

final class TouchpadUIView: UIView {
    var sensitivity: Double = 1.0
    var onMove: ((Int, Int) -> Void)?
    var onClick: ((String, Bool) -> Void)?
    var onScroll: ((Int) -> Void)?

    private var moveRemainder: CGPoint = .zero
    private var scrollRemainder: CGFloat = 0
    private var lastOne: CGPoint = .zero
    private var lastTwo: CGPoint = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        doubleTap.numberOfTouchesRequired = 1
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.numberOfTouchesRequired = 1
        tap.require(toFail: doubleTap)
        let twoFingerTap = UITapGestureRecognizer(target: self, action: #selector(handleTwoFingerTap(_:)))
        twoFingerTap.numberOfTouchesRequired = 2
        let panOne = UIPanGestureRecognizer(target: self, action: #selector(handlePanOne(_:)))
        panOne.minimumNumberOfTouches = 1
        panOne.maximumNumberOfTouches = 1
        let panTwo = UIPanGestureRecognizer(target: self, action: #selector(handlePanTwo(_:)))
        panTwo.minimumNumberOfTouches = 2
        panTwo.maximumNumberOfTouches = 2

        [doubleTap, tap, twoFingerTap, panOne, panTwo].forEach { addGestureRecognizer($0) }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        onClick?("left", false)
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        onClick?("left", true)
    }

    @objc private func handleTwoFingerTap(_ gesture: UITapGestureRecognizer) {
        onClick?("right", false)
    }

    @objc private func handlePanOne(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        switch gesture.state {
        case .began:
            lastOne = .zero
            moveRemainder = .zero
        case .changed:
            let step = CGPoint(x: translation.x - lastOne.x, y: translation.y - lastOne.y)
            lastOne = translation
            let scaledX = step.x * CGFloat(sensitivity) + moveRemainder.x
            let scaledY = step.y * CGFloat(sensitivity) + moveRemainder.y
            let dx = scaledX.rounded(.towardZero)
            let dy = scaledY.rounded(.towardZero)
            moveRemainder = CGPoint(x: scaledX - dx, y: scaledY - dy)
            if dx != 0 || dy != 0 {
                onMove?(Int(dx), Int(dy))
            }
        case .ended, .cancelled, .failed:
            lastOne = .zero
            moveRemainder = .zero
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
            let step = translation.y - lastTwo.y
            lastTwo = translation
            // Parmak yukarı → tekerlek aşağı (iOS'taki doğal kaydırma gibi).
            scrollRemainder += step / 6.0
            let delta = scrollRemainder.rounded(.towardZero)
            scrollRemainder -= delta
            if delta != 0 {
                onScroll?(Int(delta))
            }
        case .ended, .cancelled, .failed:
            lastTwo = .zero
            scrollRemainder = 0
        default:
            break
        }
    }
}
