import AVFoundation
import CoreImage
import UIKit

/// Kamera yayını (FAZ 5): AVCaptureSession (yalnız video), 1280x720, en çok 15 kare/sn JPEG üretir.
/// Kareler ConnectionManager üzerinden ikili WebSocket mesajıyla Windows'a gider; WebRTC kullanılmaz.
final class CameraPublisher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.winosdock.camera.session")
    private let videoQueue = DispatchQueue(label: "com.winosdock.camera.video")
    private let ciContext = CIContext(options: nil)
    private let output = AVCaptureVideoDataOutput()
    private var currentInput: AVCaptureDeviceInput?
    private var configured = false
    private var lastSent: CFAbsoluteTime = 0
    private let minInterval: CFTimeInterval = 1.0 / 15.0
    private let jpegQuality: CGFloat = 0.85

    private(set) var position: AVCaptureDevice.Position = .back

    /// Telefonun o anki yönü: kareler dönünce yan çıkmaz, akış donmadan sürer.
    private var deviceOrientation: UIDeviceOrientation = .portrait

    /// Kare hazır: (JPEG, genişlik, yükseklik). Arka planda çağrılır.
    var onFrame: ((Data, Int, Int) -> Void)?
    /// Hata mesajı; ana iş parçacığında çağrılır.
    var onError: ((String) -> Void)?

    override init() {
        super.init()
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(orientationChanged),
            name: UIDevice.orientationDidChangeNotification,
            object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func orientationChanged() {
        let orientation = UIDevice.current.orientation
        if orientation.isPortrait || orientation.isLandscape {
            deviceOrientation = orientation
        }
    }

    static func requestPermission(_ completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        default:
            completion(false)
        }
    }

    /// Yakalamayı başlatır. İzin yoksa veya oturum açılamazsa completion(false) ve onError çağrılır.
    func start(completion: @escaping (Bool) -> Void) {
        Self.requestPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.onError?("Kamera izni verilmedi. Ayarlar → WinosDock → Kamera iznini aç.")
                completion(false)
                return
            }
            self.sessionQueue.async {
                let ok = self.configureIfNeeded(position: nil)
                if ok && !self.session.isRunning {
                    self.session.startRunning()
                }
                DispatchQueue.main.async { completion(ok) }
            }
        }
    }

    /// Yakalamayı durdurur.
    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    /// Ön/arka geçiş; yeni yönü döner ("front" / "back").
    func switchCamera() -> String {
        let next: AVCaptureDevice.Position = position == .back ? .front : .back
        position = next
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.configureIfNeeded(position: next), !self.session.isRunning, self.configured {
                self.session.startRunning()
            }
        }
        return next == .front ? "front" : "back"
    }

    private func configureIfNeeded(position target: AVCaptureDevice.Position?) -> Bool {
        let wanted = target ?? position
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.hd1280x720) {
            session.sessionPreset = .hd1280x720
        }
        guard let device = Self.cameraDevice(for: wanted) else {
            DispatchQueue.main.async { [weak self] in
                self?.onError?("Kamera bulunamadı.")
            }
            return false
        }
        do {
            let input = try AVCaptureDeviceInput(device: device)
            if let current = currentInput {
                session.removeInput(current)
            }
            if session.canAddInput(input) {
                session.addInput(input)
                currentInput = input
            } else {
                return false
            }
            if !configured {
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)]
                output.setSampleBufferDelegate(self, queue: videoQueue)
                if session.canAddOutput(output) {
                    session.addOutput(output)
                }
                configured = true
            }
            position = wanted
            return true
        } catch {
            DispatchQueue.main.async { [weak self] in
                self?.onError?("Kamera açılamadı: \(error.localizedDescription)")
            }
            return false
        }
    }

    private static func cameraDevice(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: position)
        return discovery.devices.first
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(for: .video)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastSent < minInterval {
            return
        }
        lastSent = now
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        let isBack = position == .back
        autoreleasepool {
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            let oriented = ciImage.oriented(imageOrientation(isBack: isBack))
            guard let cgImage = ciContext.createCGImage(oriented, from: oriented.extent) else {
                return
            }
            guard let data = UIImage(cgImage: cgImage).jpegData(compressionQuality: jpegQuality) else {
                return
            }
            onFrame?(data, cgImage.width, cgImage.height)
        }
    }

    /// Sensör yataydır; telefonun o anki yönüne göre kareyi çevirir (ön kamera aynalı).
    private func imageOrientation(isBack: Bool) -> CGImagePropertyOrientation {
        switch deviceOrientation {
        case .portraitUpsideDown:
            return isBack ? .left : .rightMirrored
        case .landscapeLeft:
            return isBack ? .up : .upMirrored
        case .landscapeRight:
            return isBack ? .down : .downMirrored
        default:
            return isBack ? .right : .leftMirrored
        }
    }
}
