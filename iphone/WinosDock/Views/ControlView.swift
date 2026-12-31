import SwiftUI
import UIKit

/// FAZ 4 — Uzaktan Kontrol sekmesi: dokunmatik alan fare olur, özel tuşlar ve canlı klavye metin gönderir.
/// iOS tarzı: büyük başlık, yuvarlatılmış yüzeyler, klavye tuşu görünümlü özel tuşlar.
struct ControlView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false
    @State private var keyboardOpen = false
    @State private var text = ""
    @State private var lastSent = ""
    @State private var ctrlSticky = false
    @State private var shiftSticky = false
    @State private var altSticky = false
    @FocusState private var textFocused: Bool

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 12) {
                header
                touchArea
                keysRow
                buttons
                if keyboardOpen {
                    textBar
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Kontrol", text: HelpTexts.control)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("Kontrol")
                .font(.largeTitle.bold())
                .foregroundColor(.wdText)
            Spacer()
            Text(String(format: "%.1fx", connection.pointerSensitivity))
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundColor(.wdAccent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.wdAccent.opacity(0.12)))
            Button {
                showHelp = true
            } label: {
                Image(systemName: "questionmark.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .wdHeaderIcon()
            }
            .buttonStyle(.plain)
        }
    }

    private var touchArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.wdSurface1)
            TouchpadView(
                sensitivity: connection.pointerSensitivity,
                onMove: { dx, dy in connection.moveMouse(dx: dx, dy: dy) },
                onClick: { button, isDouble in connection.clickMouse(button: button, double: isDouble) },
                onScroll: { delta in connection.scrollMouse(delta: delta) })
            VStack(spacing: 8) {
                Image(systemName: "cursorarrow.rays")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundColor(.wdFaint)
                Text("Sürükle: imleç · Tek dokun: sol tık\nÇift dokun: çift tık · İki parmak: kaydır")
                    .font(.caption2)
                    .foregroundColor(.wdFaint)
                    .multilineTextAlignment(.center)
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
    }

    private var keysRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                keyButton("Esc", key: "esc")
                keyButton("Tab", key: "tab")
                stickyButton("Ctrl", isOn: $ctrlSticky)
                stickyButton("⇧", isOn: $shiftSticky)
                stickyButton("Alt", isOn: $altSticky)
                keyButton("←", key: "left")
                keyButton("↑", key: "up")
                keyButton("↓", key: "down")
                keyButton("→", key: "right")
                keyButton("⌫", key: "backspace")
                keyButton("↵", key: "enter")
            }
            .padding(.vertical, 2)
        }
        .frame(height: 42)
    }

    private var buttons: some View {
        HStack(spacing: 10) {
            controlButton("Sol tık", system: "cursorarrow.click") {
                connection.clickMouse(button: "left")
            }
            controlButton("Sağ tık", system: "cursorarrow.click.2") {
                connection.clickMouse(button: "right")
            }
            controlButton(keyboardOpen ? "Klavyeyi Kapat" : "Klavye", system: "keyboard", active: keyboardOpen) {
                keyboardOpen.toggle()
                textFocused = keyboardOpen
            }
        }
    }

    private func controlButton(_ title: String, system: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundColor(active ? Color.white : Color.wdText)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(active ? Color.wdAccent : Color.wdSurface1))
                .shadow(color: Color.black.opacity(0.06), radius: 6, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }

    private func keyButton(_ title: String, key: String) -> some View {
        Button {
            tapKey(key)
        } label: {
            Text(title)
                .font(.footnote.monospaced())
                .foregroundColor(.wdText)
                .frame(minWidth: 42, minHeight: 38)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.wdSurface1))
                .shadow(color: Color.black.opacity(0.08), radius: 1, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func stickyButton(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.footnote.monospaced().bold())
                .foregroundColor(isOn.wrappedValue ? Color.white : Color.wdText)
                .frame(minWidth: 46, minHeight: 38)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isOn.wrappedValue ? Color.wdAccent : Color.wdSurface1))
                .shadow(color: Color.black.opacity(0.08), radius: 1, x: 0, y: 1)
        }
        .buttonStyle(.plain)
    }

    private var textBar: some View {
        HStack(spacing: 8) {
            TextField("PC'ye canlı yaz", text: $text)
                .focused($textFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .foregroundColor(.wdText)
                .padding(11)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.wdSurface1))
                .onSubmit { tapKey("enter") }
                .onChange(of: text) { newValue in
                    handleTextChange(newValue)
                }
            Button("↵") { tapKey("enter") }
                .font(.title3)
                .foregroundColor(.wdAccent)
                .frame(minWidth: 44, minHeight: 44)
        }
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
            // Parmak yukarı → sayfa aşağı (doğal kaydırma). Windows tekerlek birimi 120'dir; her 16 pikselde bir tık.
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
