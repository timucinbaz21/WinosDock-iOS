import SwiftUI
import AVFoundation

/// FAZ 5 — Kamera sekmesi: telefonu PC'nin kamerası ve mikrofonu yapar.
/// Kamera alanı tam ekrandır; düğmeler yalnızca simgedir ve kameranın üstünde durur.
/// Hoparlör (ikinci ekran hoparlörü) Ekran sekmesindedir.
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
        VStack(spacing: 12) {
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
            HStack(spacing: 22) {
                iconToggle(
                    system: connection.cameraActive ? "video.slash.fill" : "video.fill",
                    active: connection.cameraActive,
                    label: connection.cameraActive ? "Kamerayı kapat" : "Kamerayı aç",
                    enabled: connection.state == .paired)
                {
                    if connection.cameraActive {
                        connection.stopCamera()
                    } else {
                        connection.startCamera()
                    }
                }
                iconToggle(
                    system: connection.micActive ? "mic.slash.fill" : "mic.fill",
                    active: connection.micActive,
                    label: connection.micActive ? "Mikrofonu kapat" : "Mikrofonu aç",
                    enabled: connection.state == .paired)
                {
                    if connection.micActive {
                        connection.stopMic()
                    } else {
                        connection.startMic()
                    }
                }
            }
            HStack(spacing: 10) {
                Spacer()
                roundButton(system: "arrow.triangle.2.circlepath.camera", enabled: connection.cameraActive && connection.state == .paired) {
                    connection.switchCamera()
                }
                Text(connection.cameraPosition == "front" ? "Ön kamera" : "Arka kamera")
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(.ultraThinMaterial))
                    .background(Capsule().fill(Color.black.opacity(0.35)))
                Spacer()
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

    /// Yalnızca simgeli büyük cam düğme (kamera / mikrofon aç-kapat).
    private func iconToggle(system: String, active: Bool, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 62, height: 62)
                .background(Circle().fill(.ultraThinMaterial))
                .background(Circle().fill(active ? Color.red.opacity(0.85) : Color.black.opacity(0.35)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(label)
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
            updateVideoOrientation()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateVideoOrientation()
        }

        /// Önizleme katmanının yönünü ekranın o anki yönüne göre günceller.
        func updateVideoOrientation() {
            guard let connection = previewLayer.connection, connection.isVideoOrientationSupported else { return }
            let target: AVCaptureVideoOrientation
            switch window?.windowScene?.interfaceOrientation {
            case .landscapeLeft:
                target = .landscapeLeft
            case .landscapeRight:
                target = .landscapeRight
            case .portraitUpsideDown:
                target = .portraitUpsideDown
            default:
                target = .portrait
            }
            if connection.videoOrientation != target {
                connection.videoOrientation = target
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

    /// Görünüm kalkarken oturumu önizleme katmanından ayır (eski katman oturumu tutup donma yapmasın).
    static func dismantleUIView(_ uiView: PreviewUIView, coordinator: ()) {
        uiView.previewLayer.session = nil
    }
}
