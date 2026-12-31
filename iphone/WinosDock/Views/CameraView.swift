import SwiftUI
import AVFoundation

/// FAZ 5 — Kamera sekmesi: telefonu PC'nin kamerası, mikrofonu ve hoparlörü yapar.
/// Kamera alanı tam ekrandır; Kamerayı Aç / Mikrofonu Aç gibi düğmeler iOS Kamera gibi kameranın üstünde durur.
struct CameraView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showHelp = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if connection.cameraActive {
                CameraPreviewView(session: connection.camera.session)
                    .ignoresSafeArea()
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "camera")
                        .font(.system(size: 52, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.35))
                    Text("Kamera kapalı")
                        .font(.footnote)
                        .foregroundColor(Color.white.opacity(0.55))
                }
            }
            VStack(spacing: 0) {
                topBar
                Spacer()
                bottomControls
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

    private var topBar: some View {
        HStack(spacing: 8) {
            Text("Kamera")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(.ultraThinMaterial))
                .background(Capsule().fill(Color.black.opacity(0.35)))
            Spacer()
            if connection.cameraActive {
                privacyBadge("● Kamera açık")
            }
            if connection.micActive {
                privacyBadge("● Mikrofon açık")
            }
            Button {
                showHelp = true
            } label: {
                Image(systemName: "questionmark.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(.ultraThinMaterial))
                    .background(Circle().fill(Color.black.opacity(0.35)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomControls: some View {
        VStack(spacing: 10) {
            if connection.state != .paired {
                Text("Önce Dock sekmesinden bağlan.")
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.orange.opacity(0.85)))
            }
            if let error = connection.cameraError {
                errorText(error)
            }
            if let error = connection.micError {
                errorText(error)
            }
            if let error = connection.speakerError {
                errorText(error)
            }
            if connection.speakerActive {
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
            }
            HStack(spacing: 10) {
                glassButton(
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
                glassButton(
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
            }
            HStack(spacing: 12) {
                roundButton(system: "arrow.triangle.2.circlepath.camera", enabled: connection.cameraActive && connection.state == .paired) {
                    connection.switchCamera()
                }
                Spacer()
                Text(connection.cameraPosition == "front" ? "Ön kamera" : "Arka kamera")
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.ultraThinMaterial))
                    .background(Capsule().fill(Color.black.opacity(0.35)))
                Spacer()
                roundButton(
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
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private func errorText(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.6)))
    }

    private func privacyBadge(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.red.opacity(0.9)))
    }

    private func glassButton(title: String, system: String, active: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: system)
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .font(.footnote.weight(.semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Capsule().fill(.ultraThinMaterial))
            .background(Capsule().fill(active ? Color.red.opacity(0.85) : Color.black.opacity(0.35)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
    }

    private func roundButton(system: String, active: Bool = false, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.footnote.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 46, height: 46)
                .background(Circle().fill(.ultraThinMaterial))
                .background(Circle().fill(active ? Color.red.opacity(0.85) : Color.black.opacity(0.35)))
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
