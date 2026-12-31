import SwiftUI
import AVFoundation

/// FAZ 5 — Kamera sekmesi: telefonu PC'nin kamerası, mikrofonu ve hoparlörü yapar.
struct CameraView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    previewCard
                    controlsCard
                }
                .padding(16)
            }
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Kamera", text: HelpTexts.camera)
        }
        .onDisappear {
            connection.stopCamera()
            connection.stopMic()
            connection.stopSpeaker()
        }
    }

    private var header: some View {
        HStack {
            Text("Kamera")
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

    private var previewCard: some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black)
                if connection.cameraActive {
                    CameraPreviewView(session: connection.camera.session)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "camera")
                            .font(.system(size: 44))
                            .foregroundColor(.wdFaint)
                        Text("Kamera kapalı")
                            .font(.footnote)
                            .foregroundColor(.wdMuted)
                    }
                }
                VStack {
                    HStack {
                        if connection.cameraActive {
                            privacyBadge("● Kamera açık")
                        }
                        if connection.micActive {
                            privacyBadge("● Mikrofon açık")
                        }
                        Spacer()
                    }
                    Spacer()
                }
                .padding(10)
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.wdBorder, lineWidth: 1))

            if let error = connection.cameraError {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(.wdWarning)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .wdCard()
    }

    private func privacyBadge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.bold())
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.red.opacity(0.85)))
    }

    private var controlsCard: some View {
        VStack(spacing: 14) {
            if connection.state != .paired {
                Text("Önce Dock sekmesinden bağlan.")
                    .font(.caption)
                    .foregroundColor(.wdWarning)
            }

            actionButton(
                title: connection.cameraActive ? "Kamerayı Kapat" : "Kamerayı Aç",
                system: connection.cameraActive ? "video.slash.fill" : "video.fill",
                active: connection.cameraActive,
                enabled: connection.state == .paired)
            {
                if connection.cameraActive {
                    connection.stopCamera()
                } else {
                    connection.startCamera()
                }
            }

            Button {
                connection.switchCamera()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                    Text(connection.cameraPosition == "front" ? "Ön kamera · Arka kameraya geç" : "Arka kamera · Ön kameraya geç")
                }
                .font(.footnote.bold())
                .foregroundColor(connection.cameraActive ? .wdText : .wdMuted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.wdSurface2))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.wdBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!connection.cameraActive || connection.state != .paired)

            actionButton(
                title: connection.micActive ? "Mikrofonu Kapat" : "Mikrofonu Aç",
                system: connection.micActive ? "mic.slash.fill" : "mic.fill",
                active: connection.micActive,
                enabled: connection.state == .paired)
            {
                if connection.micActive {
                    connection.stopMic()
                } else {
                    connection.startMic()
                }
            }

            if let error = connection.micError {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(.wdWarning)
                    .multilineTextAlignment(.center)
            }

            actionButton(
                title: connection.speakerActive ? "iPhone Hoparlörünü Kapat" : "iPhone Hoparlörünü Aç",
                system: connection.speakerActive ? "speaker.slash.fill" : "speaker.wave.2.fill",
                active: connection.speakerActive,
                enabled: connection.state == .paired)
            {
                if connection.speakerActive {
                    connection.stopSpeaker()
                } else {
                    connection.startSpeaker()
                }
            }

            if connection.speakerActive {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Ses seviyesi: %\(Int(connection.speakerVolume * 100))")
                        .font(.caption)
                        .foregroundColor(.wdMuted)
                    Slider(
                        value: Binding(
                            get: { connection.speakerVolume },
                            set: { connection.setSpeakerVolume($0) }),
                        in: 0...1)
                        .tint(.wdAccent)
                }
            }

            if let error = connection.speakerError {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(.wdWarning)
                    .multilineTextAlignment(.center)
            }

            Text("Kamera görüntüsü Windows'taki WinosDock uygulamasında önizlenir. Mikrofon açıkken ses PC'de VB-Cable kuruluysa CABLE Input'a, değilse PC hoparlörüne gider. iPhone hoparlörü açıkken PC'nin sesi telefondan gelir. Sekmeden çıkınca hepsi kapanır.")
                .font(.caption2)
                .foregroundColor(.wdFaint)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .wdCard()
    }

    private func actionButton(title: String, system: String, active: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: system)
                Text(title)
            }
            .font(.footnote.bold())
            .foregroundColor(active ? Color.white : Color.wdText)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(active ? Color.red.opacity(0.85) : Color.wdSurface2))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(active ? Color.red.opacity(0.85) : Color.wdBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
    }
}

/// AVCaptureVideoPreviewLayer gösteren UIKit katmanı; oturum CameraPublisher tarafından yönetilir.
struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var previewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = previewLayer.connection, connection.isVideoOrientationSupported {
                switch window?.windowScene?.interfaceOrientation {
                case .landscapeLeft:
                    connection.videoOrientation = .landscapeLeft
                case .landscapeRight:
                    connection.videoOrientation = .landscapeRight
                case .portraitUpsideDown:
                    connection.videoOrientation = .portraitUpsideDown
                default:
                    connection.videoOrientation = .portrait
                }
            }
        }
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        uiView.setNeedsLayout()
    }
}
