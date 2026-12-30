import Foundation
import UIKit
import Security

/// WebSocket bağlantı yöneticisi: wss + sertifika pinning, hello/pair, heartbeat,
/// üstel yeniden bağlanma ve Dock/medya komutları (FAZ 0-2).
@MainActor
final class ConnectionManager: ObservableObject {
    enum ConnectionState: Equatable {
        case disconnected
        case connecting
        case connected
        case paired
        case failed(String)
    }

    @Published private(set) var state: ConnectionState = .disconnected
    @Published private(set) var dockApps: [DockApp] = []
    @Published private(set) var media: MediaState?
    @Published private(set) var lastError: String?
    @Published private(set) var host: String?
    @Published private(set) var pointerSensitivity: Double = 1.0
    @Published private(set) var screenActive = false
    @Published private(set) var screenImage: UIImage?
    @Published private(set) var screenWidthPixels = 0
    @Published private(set) var screenHeightPixels = 0
    @Published private(set) var screenError: String?

    private var port: Int = ProtocolConstants.defaultPort
    private var fingerprint: String?
    private var pendingToken: String?
    private var session: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var heartbeat: Timer?
    private var reconnectTask: Task<Void, Never>?
    private var backoff = ReconnectBackoff()
    private var shouldReconnect = false

    private static let lastFingerprintKey = "winosdock.lastFingerprint"

    private var deviceModel: String { UIDevice.current.model }
    private var deviceFingerprint: String { DeviceIdentity.fingerprint(deviceModel: deviceModel) }

    /// QR içeriğindeki bilgilerle bağlanır.
    func pair(payload: PairingPayload) {
        connect(host: payload.host, port: payload.port, token: payload.token, fingerprint: payload.certFingerprint)
    }

    /// Kayıtlı parmak iziyle (bilinen cihaz) bağlanır.
    func connectKnown(host: String, port: Int) {
        guard let saved = UserDefaults.standard.string(forKey: Self.lastFingerprintKey) else {
            lastError = "Önce QR ile eşleştirme gerekli."
            return
        }
        connect(host: host, port: port, token: nil, fingerprint: saved)
    }

    /// Bağlantıyı başlatır.
    func connect(host: String, port: Int, token: String?, fingerprint: String?) {
        self.host = host
        self.port = port
        self.pendingToken = token
        self.fingerprint = fingerprint
        if let fingerprint {
            UserDefaults.standard.set(fingerprint, forKey: Self.lastFingerprintKey)
        }
        shouldReconnect = true
        backoff.reset()
        cancelReconnect()
        openSocket()
    }

    /// Bağlantıyı kapatır.
    func disconnect() {
        shouldReconnect = false
        cancelReconnect()
        heartbeat?.invalidate()
        heartbeat = nil
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        state = .disconnected
        dockApps = []
        media = nil
        resetScreen()
    }

    // MARK: - Komutlar

    func requestDockList() {
        send(type: MessageTypes.dockList)
    }

    func requestMediaState() {
        send(type: MessageTypes.mediaGetState)
    }

    func launch(appId: String) {
        send(type: MessageTypes.dockLaunch, payload: ["appId": .string(appId)])
    }

    func mediaCommand(_ action: String) {
        send(type: MessageTypes.mediaCommand, payload: ["action": .string(action)])
    }

    func seek(to position: Double) {
        send(type: MessageTypes.mediaCommand, payload: ["action": .string("seek"), "position": .number(position)])
    }

    func setVolume(_ volume: Double) {
        send(type: MessageTypes.mediaVolume, payload: ["volume": .number(volume)])
    }

    // MARK: - Uzaktan kontrol (FAZ 4)

    func moveMouse(dx: Int, dy: Int) {
        send(type: MessageTypes.inputMouseMove, payload: ["dx": .number(Double(dx)), "dy": .number(Double(dy))])
    }

    func clickMouse(button: String, double: Bool = false, x: Int? = nil, y: Int? = nil) {
        var payload: [String: JSONValue] = ["button": .string(button), "double": .bool(double)]
        if let x, let y {
            payload["x"] = .number(Double(x))
            payload["y"] = .number(Double(y))
        }
        send(type: MessageTypes.inputMouseClick, payload: payload)
    }

    /// Tablet tarzı doğrudan dokunma: start = parmak bas, move = sürükle, end = parmak kalk.
    func mouseDrag(action: String, x: Int, y: Int) {
        send(type: MessageTypes.inputMouseDrag, payload: [
            "action": .string(action),
            "x": .number(Double(x)),
            "y": .number(Double(y)),
        ])
    }

    // MARK: - Ekran yansıtma (FAZ 3)

    func startScreen(quality: String = "720p", fps: Int = 30, display: String = "primary") {
        screenError = nil
        send(type: MessageTypes.screenStart, payload: [
            "quality": .string(quality),
            "fps": .number(Double(fps)),
            "display": .string(display),
        ])
    }

    func stopScreen() {
        send(type: MessageTypes.screenStop)
    }

    private func resetScreen() {
        screenActive = false
        screenImage = nil
        screenWidthPixels = 0
        screenHeightPixels = 0
        screenError = nil
    }

    func scrollMouse(delta: Int) {
        send(type: MessageTypes.inputMouseScroll, payload: ["delta": .number(Double(delta))])
    }

    func typeText(_ text: String) {
        guard !text.isEmpty else { return }
        send(type: MessageTypes.inputText, payload: ["text": .string(text)])
    }

    /// Tek başına tuş (bas-bırak).
    func pressKey(_ key: String) {
        send(type: MessageTypes.inputKey, payload: ["key": .string(key)])
    }

    /// Modifier tuşunu basılı tut / bırak (ctrl, shift, alt).
    func keyEvent(_ key: String, action: String) {
        send(type: MessageTypes.inputKey, payload: ["key": .string(key), "action": .string(action)])
    }

    // MARK: - Soket

    private func openSocket() {
        guard let host, let fingerprint else {
            state = .failed("Bağlantı bilgisi eksik.")
            return
        }
        state = .connecting
        let configuration = URLSessionConfiguration.ephemeral
        let delegate = PinningDelegate(expectedFingerprint: fingerprint)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        self.session = session

        var components = URLComponents()
        components.scheme = "wss"
        components.host = host
        components.port = port
        components.path = "/"
        guard let url = components.url else {
            state = .failed("Geçersiz sunucu adresi.")
            return
        }

        let task = session.webSocketTask(with: url)
        task.maximumMessageSize = 4 * 1024 * 1024
        socket = task
        task.resume()
        state = .connected
        startReceiving(task)
        let token = pendingToken
        pendingToken = nil
        sendHello()
        if let token {
            sendPair(token: token)
        }
    }

    private func startReceiving(_ task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    switch message {
                    case .string(let text):
                        self.handle(text: text)
                    case .data(let data):
                        if self.isScreenFrame(data) {
                            self.handleScreenFrame(data)
                        } else {
                            self.handle(text: String(decoding: data, as: UTF8.self))
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    self?.handleDisconnect(error: error)
                    return
                }
            }
        }
    }

    private func handle(text: String) {
        guard let data = text.data(using: .utf8),
              let envelope = try? JSONDecoder().decode(ProtocolEnvelope.self, from: data) else {
            return
        }

        switch envelope.type {
        case MessageTypes.helloAck:
            if envelope.payload?.objectValue?["known"]?.boolValue == true {
                markPaired()
            }
        case MessageTypes.pairAck:
            if envelope.payload?.objectValue?["ok"]?.boolValue == true {
                markPaired()
            } else {
                lastError = "Eşleştirme reddedildi."
            }
        case MessageTypes.dockList:
            if let payload: DockListPayload = decodePayload(DockListPayload.self, from: envelope.payload) {
                dockApps = payload.apps
            }
        case MessageTypes.mediaState:
            if let payload: MediaState = decodePayload(MediaState.self, from: envelope.payload) {
                media = payload
            }
        case MessageTypes.settingsChanged:
            if let value = envelope.payload?.objectValue?["pointerSensitivity"]?.doubleValue {
                pointerSensitivity = min(3.0, max(0.5, value))
            }
        case MessageTypes.screenStarted:
            if let object = envelope.payload?.objectValue {
                if let width = object["screenWidth"]?.doubleValue, let height = object["screenHeight"]?.doubleValue {
                    screenWidthPixels = Int(width)
                    screenHeightPixels = Int(height)
                }
            }
            screenError = nil
            screenActive = true
        case MessageTypes.screenStopped:
            screenActive = false
            screenImage = nil
        case MessageTypes.error:
            if let payload: ErrorPayload = decodePayload(ErrorPayload.self, from: envelope.payload) {
                lastError = "\(payload.code): \(payload.message)"
                if payload.code == "E007" || payload.code == "E011" {
                    screenActive = false
                    screenImage = nil
                    screenError = payload.message
                }
            }
        default:
            break
        }
    }

    private func isScreenFrame(_ data: Data) -> Bool {
        data.count > 16 && data[data.startIndex + 16] == 0xFF && data[data.startIndex + 17] == 0xD8
    }

    /// İkili kare: 16 bayt büyük-endian başlık (ekranW, ekranH, kareW, kareH) + JPEG.
    private func handleScreenFrame(_ data: Data) {
        guard data.count > 16 else { return }
        let base = data.startIndex
        func int32(_ offset: Int) -> Int {
            let b0 = Int(data[base + offset]) << 24
            let b1 = Int(data[base + offset + 1]) << 16
            let b2 = Int(data[base + offset + 2]) << 8
            let b3 = Int(data[base + offset + 3])
            return b0 | b1 | b2 | b3
        }
        let screenWidth = int32(0)
        let screenHeight = int32(4)
        let jpeg = data.subdata(in: (base + 16)..<data.endIndex)
        guard let image = UIImage(data: jpeg) else { return }
        if screenWidth > 0 && screenHeight > 0 {
            screenWidthPixels = screenWidth
            screenHeightPixels = screenHeight
        }
        screenImage = image
    }

    private func markPaired() {
        state = .paired
        backoff.reset()
        startHeartbeat()
        requestDockList()
        requestMediaState()
    }

    private func sendHello() {
        send(type: MessageTypes.hello, payload: [
            "deviceModel": .string(deviceModel),
            "fingerprint": .string(deviceFingerprint),
            "publicKey": .string(DeviceIdentity.publicKey),
        ])
    }

    private func sendPair(token: String) {
        send(type: MessageTypes.pair, payload: [
            "token": .string(token),
            "deviceModel": .string(deviceModel),
            "fingerprint": .string(deviceFingerprint),
            "publicKey": .string(DeviceIdentity.publicKey),
        ])
    }

    private func send(type: String, payload: [String: JSONValue]? = nil) {
        guard let socket else { return }
        let envelope = MessageFactory.build(type: type, payload: payload)
        guard let data = try? MessageFactory.encode(envelope) else { return }
        socket.send(.data(data)) { [weak self] error in
            if let error {
                Task { @MainActor in self?.lastError = error.localizedDescription }
            }
        }
    }

    private func startHeartbeat() {
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.send(type: MessageTypes.ping, payload: ["ts": .number(Date().timeIntervalSince1970 * 1000)])
            }
        }
    }

    private func handleDisconnect(error: Error?) {
        heartbeat?.invalidate()
        heartbeat = nil
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return
        }
        resetScreen()
        if state != .disconnected {
            state = .disconnected
        }
        if shouldReconnect {
            scheduleReconnect()
        }
    }

    private func scheduleReconnect() {
        cancelReconnect()
        let delay = backoff.nextDelay()
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.openSocket()
        }
    }

    private func cancelReconnect() {
        reconnectTask?.cancel()
        reconnectTask = nil
    }
}

/// URLSession sertifika pinning: yalnızca beklenen parmak iziyle eşleşen sertifikaya izin verir.
final class PinningDelegate: NSObject, URLSessionDelegate {
    private let expectedFingerprint: String

    init(expectedFingerprint: String) {
        self.expectedFingerprint = expectedFingerprint
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        let der = SecCertificateCopyData(leaf) as Data
        if CertificateFingerprint.matches(der: der, expected: expectedFingerprint) {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}
