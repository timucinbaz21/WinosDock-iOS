import Foundation
import UIKit
import Security
import Network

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
    @Published private(set) var screenStarting = false
    @Published private(set) var textFocusTick = 0
    @Published var screenQuality = "720p"
    @Published var screenFps = 30
    @Published var screenDisplay = "secondary"
    @Published var autoKeyboard = false
    @Published private(set) var screenImage: UIImage?
    @Published private(set) var screenWidthPixels = 0
    @Published private(set) var screenHeightPixels = 0
    @Published private(set) var screenError: String?
    @Published private(set) var cameraActive = false
    @Published private(set) var cameraError: String?
    @Published private(set) var cameraPosition = "back"
    @Published private(set) var micActive = false
    @Published private(set) var micError: String?
    @Published private(set) var speakerActive = false
    @Published private(set) var speakerError: String?
    @Published private(set) var speakerVolume: Double = 0.8

    /// Kamera yakalayıcı (FAZ 5): önizleme ve JPEG kare üretimi.
    let camera = CameraPublisher()
    /// Mikrofon/hoparlör ses hattı (FAZ 5).
    let audio = AudioPipeline()

    private var pendingScreenStart = false
    private var pendingCameraStart = false
    private var pendingMicStart = false
    private var pendingSpeakerStart = false

    init() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let wifi = path.usesInterfaceType(.wifi)
            DispatchQueue.main.async {
                self?.isOnWiFi = wifi
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "com.winosdock.pathmonitor"))
        camera.onFrame = { [weak self] jpeg, width, height in
            DispatchQueue.main.async {
                self?.sendCameraFrame(jpeg: jpeg, width: width, height: height)
            }
        }
        camera.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.cameraError = message
            }
        }
        audio.onMicPcm = { [weak self] pcm in
            DispatchQueue.main.async {
                self?.sendMicPcm(pcm)
            }
        }
        audio.onError = { [weak self] message in
            DispatchQueue.main.async {
                self?.lastError = message
            }
        }
    }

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
    private var autoDiscoverer: MdnsDiscoverer?
    private var autoDiscoveryStarted = false
    private var lastDiscoveryConnect: TimeInterval = 0

    /// Telefonun sırayla deneyeceği sunucu adresleri (Wi-Fi, Ethernet, iPhone USB paylaşımı).
    private var candidateHosts: [String] = []
    private var hostIndex = 0
    /// Her adres denemesi için en fazla bu süre beklenir; ulaşılamayan adres sırayı tıkamasın.
    private var connectTimeoutTask: Task<Void, Never>?
    private let pathMonitor = NWPathMonitor()
    private var isOnWiFi = true

    private static let lastFingerprintKey = "winosdock.lastFingerprint"
    private static let lastHostKey = "winosdock.lastHost"
    private static let lastPortKey = "winosdock.lastPort"
    private static let lastHostsKey = "winosdock.lastHosts"

    /// Kayıtlı sunucu var mı (bir kez QR ile eşleştirildiyse true).
    var hasSavedServer: Bool {
        let host = UserDefaults.standard.string(forKey: Self.lastHostKey) ?? ""
        return !host.isEmpty && UserDefaults.standard.string(forKey: Self.lastFingerprintKey) != nil
    }

    private var deviceModel: String { UIDevice.current.model }
    private var deviceFingerprint: String { DeviceIdentity.fingerprint(deviceModel: deviceModel) }

    /// QR içeriğindeki bilgilerle bağlanır; QR'daki diğer adresler de sırayla denenir.
    func pair(payload: PairingPayload) {
        connect(
            host: payload.host,
            port: payload.port,
            token: payload.token,
            fingerprint: payload.certFingerprint,
            alternates: payload.hosts ?? [])
    }

    /// Kayıtlı parmak iziyle (bilinen cihaz) bağlanır.
    func connectKnown(host: String, port: Int) {
        guard let saved = UserDefaults.standard.string(forKey: Self.lastFingerprintKey) else {
            lastError = "Önce QR ile eşleştirme gerekli."
            return
        }
        connect(host: host, port: port, token: nil, fingerprint: saved)
    }

    /// Uygulama açılınca kayıtlı bilgisayara kendiliğinden bağlanır (QR bir kez okutulur).
    /// Bilgisayarın IP'si değiştiyse mDNS keşfiyle yeni adresi bulur. Kablo gerekmez (Wi-Fi).
    func autoConnect() {
        guard !shouldReconnect else { return }
        guard let fingerprint = UserDefaults.standard.string(forKey: Self.lastFingerprintKey),
              let host = UserDefaults.standard.string(forKey: Self.lastHostKey),
              !host.isEmpty else { return }
        let savedPort = UserDefaults.standard.integer(forKey: Self.lastPortKey)
        let port = savedPort > 0 ? savedPort : ProtocolConstants.defaultPort
        let savedHosts = UserDefaults.standard.stringArray(forKey: Self.lastHostsKey) ?? []
        connect(host: host, port: port, token: nil, fingerprint: fingerprint, alternates: savedHosts)
        startAutoDiscovery()
    }

    /// mDNS keşfi: bilgisayarın adresi değişince kayıtlı parmak iziyle yeni adrese bağlanır.
    private func startAutoDiscovery() {
        if !autoDiscoveryStarted {
            autoDiscoveryStarted = true
            let discoverer = autoDiscoverer ?? MdnsDiscoverer()
            autoDiscoverer = discoverer
            discoverer.onService = { [weak self] host, port in
                guard let self else { return }
                let clean = host.hasSuffix(".") ? String(host.dropLast()) : host
                guard !clean.isEmpty, port > 0 else { return }
                if self.state == .paired { return }
                if clean == self.host && port == self.port { return }
                let now = Date().timeIntervalSince1970
                guard now - self.lastDiscoveryConnect > 3 else { return }
                guard let fp = self.fingerprint ?? UserDefaults.standard.string(forKey: Self.lastFingerprintKey) else { return }
                self.lastDiscoveryConnect = now
                self.connect(host: clean, port: port, token: nil, fingerprint: fp)
            }
        }
        autoDiscoverer?.stop()
        autoDiscoverer?.start()
    }

    /// Bağlantıyı başlatır. alternates: bağlantı kurulamazsa sırayla denenecek diğer adresler.
    func connect(host: String, port: Int, token: String?, fingerprint: String?, alternates: [String] = []) {
        var hosts: [String] = []
        func addHost(_ value: String) {
            let item = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !item.isEmpty && !hosts.contains(item) {
                hosts.append(item)
            }
        }
        addHost(host)
        alternates.forEach(addHost)
        if let fingerprint, UserDefaults.standard.string(forKey: Self.lastFingerprintKey) == fingerprint {
            (UserDefaults.standard.stringArray(forKey: Self.lastHostsKey) ?? []).forEach(addHost)
        }
        hosts = Self.orderHosts(hosts, wifi: isOnWiFi)
        self.candidateHosts = hosts
        self.hostIndex = 0
        self.host = hosts.first ?? host
        self.port = port
        self.pendingToken = token
        self.fingerprint = fingerprint
        if let fingerprint {
            UserDefaults.standard.set(fingerprint, forKey: Self.lastFingerprintKey)
            UserDefaults.standard.set(hosts, forKey: Self.lastHostsKey)
            UserDefaults.standard.set(self.host, forKey: Self.lastHostKey)
            UserDefaults.standard.set(port, forKey: Self.lastPortKey)
        }
        shouldReconnect = true
        backoff.reset()
        cancelReconnect()
        openSocket()
    }

    /// Bağlantı kurulamazsa sıradaki aday adrese geçer (ör. Wi-Fi erişilemiyorsa iPhone USB paylaşımı).
    private func rotateHost() {
        guard candidateHosts.count > 1 else { return }
        hostIndex = (hostIndex + 1) % candidateHosts.count
        host = candidateHosts[hostIndex]
    }

    /// Wi-Fi kapalıyken önce Tailscale (100.x), sonra USB paylaşımı (172.20.x) denenir.
    private static func orderHosts(_ hosts: [String], wifi: Bool) -> [String] {
        guard !wifi else { return hosts }
        func rank(_ value: String) -> Int {
            if value.hasPrefix("100.") { return 0 }
            if value.hasPrefix("172.20.") { return 1 }
            return 2
        }
        return hosts.enumerated().sorted { left, right in
            let a = rank(left.element)
            let b = rank(right.element)
            return a != b ? a < b : left.offset < right.offset
        }.map { $0.element }
    }

    /// Bağlantıyı kapatır.
    func disconnect() {
        shouldReconnect = false
        autoDiscoveryStarted = false
        autoDiscoverer?.stop()
        cancelReconnect()
        cancelConnectTimeout()
        heartbeat?.invalidate()
        heartbeat = nil
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        state = .disconnected
        candidateHosts = []
        hostIndex = 0
        dockApps = []
        media = nil
        resetScreen()
        resetMediaState()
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

    func startScreen(quality: String? = nil, fps: Int? = nil, display: String? = nil) {
        let useQuality = quality ?? screenQuality
        let useFps = fps ?? screenFps
        let useDisplay = display ?? screenDisplay
        screenError = nil
        pendingScreenStart = true
        screenStarting = true
        send(type: MessageTypes.screenStart, payload: [
            "quality": .string(useQuality),
            "fps": .number(Double(useFps)),
            "display": .string(useDisplay),
        ])
    }

    func stopScreen() {
        pendingScreenStart = false
        screenStarting = false
        send(type: MessageTypes.screenStop)
    }

    private func resetScreen() {
        pendingScreenStart = false
        screenStarting = false
        screenActive = false
        screenImage = nil
        screenWidthPixels = 0
        screenHeightPixels = 0
        screenError = nil
    }

    // MARK: - Kamera / Mikrofon / Hoparlör (FAZ 5)

    func startCamera() {
        guard state == .paired, !cameraActive else { return }
        cameraError = nil
        pendingCameraStart = true
        send(type: MessageTypes.cameraStart)
    }

    func stopCamera() {
        let wasActive = cameraActive || pendingCameraStart
        pendingCameraStart = false
        cameraError = nil
        cameraActive = false
        camera.stop()
        if wasActive && state == .paired {
            send(type: MessageTypes.cameraStop)
        }
    }

    func switchCamera() {
        guard cameraActive else { return }
        let position = camera.switchCamera()
        cameraPosition = position
        if state == .paired {
            send(type: MessageTypes.cameraSwitch, payload: ["position": .string(position)])
        }
    }

    func startMic() {
        guard state == .paired, !micActive else { return }
        micError = nil
        pendingMicStart = true
        send(type: MessageTypes.micStart)
    }

    func stopMic() {
        let wasActive = micActive || pendingMicStart
        pendingMicStart = false
        micError = nil
        micActive = false
        audio.stopInput()
        if wasActive && state == .paired {
            send(type: MessageTypes.micStop)
        }
    }

    func startSpeaker() {
        guard state == .paired, !speakerActive else { return }
        speakerError = nil
        pendingSpeakerStart = true
        send(type: MessageTypes.speakerStart)
    }

    func stopSpeaker() {
        let wasActive = speakerActive || pendingSpeakerStart
        pendingSpeakerStart = false
        speakerError = nil
        speakerActive = false
        audio.stopOutput()
        if wasActive && state == .paired {
            send(type: MessageTypes.speakerStop)
        }
    }

    func setSpeakerVolume(_ value: Double) {
        let clamped = min(1, max(0, value))
        speakerVolume = clamped
        if speakerActive && state == .paired {
            send(type: MessageTypes.speakerVolume, payload: ["volume": .number(clamped)])
        }
    }

    private func resetMediaState() {
        pendingCameraStart = false
        pendingMicStart = false
        pendingSpeakerStart = false
        cameraActive = false
        micActive = false
        speakerActive = false
        cameraError = nil
        micError = nil
        speakerError = nil
        camera.stop()
        audio.stopInput()
        audio.stopOutput()
    }

    /// 16 bayt başlık: "WDC1", tür (1=kamera, 2=mikrofon), a, b + veri.
    private func makeMediaPacket(kind: Int, a: Int, b: Int, payload: Data) -> Data {
        var data = Data(capacity: 16 + payload.count)
        data.append(contentsOf: [0x57, 0x44, 0x43, 0x31])
        Self.appendInt32BE(&data, kind)
        Self.appendInt32BE(&data, a)
        Self.appendInt32BE(&data, b)
        data.append(payload)
        return data
    }

    private static func appendInt32BE(_ data: inout Data, _ value: Int) {
        var be = UInt32(truncatingIfNeeded: value).bigEndian
        withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
    }

    private func sendCameraFrame(jpeg: Data, width: Int, height: Int) {
        guard cameraActive, let socket else { return }
        socket.send(.data(makeMediaPacket(kind: 1, a: width, b: height, payload: jpeg))) { _ in }
    }

    private func sendMicPcm(_ pcm: Data) {
        guard micActive, let socket else { return }
        socket.send(.data(makeMediaPacket(kind: 2, a: 48000, b: 1, payload: pcm))) { _ in }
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
        cancelConnectTimeout()
        heartbeat?.invalidate()
        heartbeat = nil
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        state = .connecting
        lastError = nil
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
        startReceiving(task)
        sendHello()
        // Token, pairAck gelene kadar saklanır; bağlantı koparsa tekrar denenir.
        if let token = pendingToken {
            sendPair(token: token)
        }
        // Ulaşılamayan adreste uzun süre asılı kalma: 6 saniyede sıradaki adrese geç.
        connectTimeoutTask = Task { [weak self, weak task] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled, let self, let task, self.socket === task, self.state == .connecting else { return }
            self.handleDisconnect(task: task, error: URLError(.timedOut))
        }
    }

    private func cancelConnectTimeout() {
        connectTimeoutTask?.cancel()
        connectTimeoutTask = nil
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
                        if let first = self.firstInt32(data), first == -1 {
                            self.handleSpeakerAudio(data)
                        } else if self.isScreenFrame(data) {
                            self.handleScreenFrame(data)
                        } else {
                            self.handle(text: String(decoding: data, as: UTF8.self))
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    if let self, self.socket === task { self.handleDisconnect(task: task, error: error) }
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

        // Sunucudan ilk mesaj geldiyse gerçekten ulaşıldı.
        if state == .connecting {
            state = .connected
        }

        switch envelope.type {
        case MessageTypes.helloAck:
            if envelope.payload?.objectValue?["known"]?.boolValue == true {
                markPaired()
            } else if pendingToken == nil {
                lastError = "Bu cihaz bilgisayarda tanınmıyor. Windows'ta yeni QR oluşturup okut."
            }
        case MessageTypes.pairAck:
            if envelope.payload?.objectValue?["ok"]?.boolValue == true {
                pendingToken = nil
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
            pendingScreenStart = false
            screenStarting = false
            screenActive = true
        case MessageTypes.screenStopped:
            pendingScreenStart = false
            screenStarting = false
            screenActive = false
            screenImage = nil
        case MessageTypes.cameraStarted:
            pendingCameraStart = false
            cameraError = nil
            if let position = envelope.payload?.objectValue?["position"]?.stringValue {
                cameraPosition = position
            }
            cameraActive = true
            camera.start { [weak self] ok in
                guard let self else { return }
                if !ok {
                    self.cameraActive = false
                    self.pendingCameraStart = false
                    self.send(type: MessageTypes.cameraStop)
                }
            }
        case MessageTypes.cameraStopped:
            pendingCameraStart = false
            cameraActive = false
            camera.stop()
        case MessageTypes.micStarted:
            pendingMicStart = false
            micError = nil
            micActive = true
            audio.startInput { [weak self] ok in
                guard let self else { return }
                if !ok {
                    self.micActive = false
                    self.pendingMicStart = false
                    self.send(type: MessageTypes.micStop)
                }
            }
        case MessageTypes.micStopped:
            pendingMicStart = false
            micActive = false
            audio.stopInput()
        case MessageTypes.speakerStarted:
            pendingSpeakerStart = false
            speakerError = nil
            if let volume = envelope.payload?.objectValue?["volume"]?.doubleValue {
                speakerVolume = min(1, max(0, volume))
            }
            speakerActive = true
            audio.startOutput { [weak self] ok in
                guard let self else { return }
                if !ok {
                    self.speakerActive = false
                    self.pendingSpeakerStart = false
                    self.send(type: MessageTypes.speakerStop)
                }
            }
            send(type: MessageTypes.speakerVolume, payload: ["volume": .number(speakerVolume)])
        case MessageTypes.speakerStopped:
            pendingSpeakerStart = false
            speakerActive = false
            audio.stopOutput()
        case MessageTypes.inputTextFocus:
            if envelope.payload?.objectValue?["focused"]?.boolValue == true {
                textFocusTick += 1
            }
        case MessageTypes.error:
            if let payload: ErrorPayload = decodePayload(ErrorPayload.self, from: envelope.payload) {
                lastError = "\(payload.code): \(payload.message)"
                if payload.code == "E007" {
                    pendingScreenStart = false
                    screenStarting = false
                    screenActive = false
                    screenImage = nil
                    screenError = payload.message
                } else if payload.code == "E005" {
                    pendingCameraStart = false
                    cameraError = payload.message
                } else if payload.code == "E006" {
                    if pendingMicStart {
                        pendingMicStart = false
                        micError = payload.message
                    }
                    if pendingSpeakerStart {
                        pendingSpeakerStart = false
                        speakerError = payload.message
                    }
                } else if payload.code == "E013" {
                    // Token geçersiz/süresi dolmuş olabilir. Token sunucuda tüketildiyse cihaz artık
                    // bilinen cihazdır; hello yeniden gönderilince otomatik eşleşir.
                    pendingToken = nil
                    lastError = payload.message
                    Task { @MainActor [weak self] in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        guard let self, self.shouldReconnect, self.state != .paired else { return }
                        self.openSocket()
                    }
                } else if payload.code == "E011" {
                    if pendingScreenStart {
                        pendingScreenStart = false
                        screenStarting = false
                        screenActive = false
                        screenImage = nil
                        screenError = payload.message
                    }
                    if pendingCameraStart {
                        pendingCameraStart = false
                        cameraError = payload.message
                    }
                    if pendingMicStart {
                        pendingMicStart = false
                        micError = payload.message
                    }
                    if pendingSpeakerStart {
                        pendingSpeakerStart = false
                        speakerError = payload.message
                    }
                }
            }
        default:
            break
        }
    }

    private func firstInt32(_ data: Data) -> Int? {
        guard data.count >= 4 else { return nil }
        let base = data.startIndex
        let raw = (UInt32(data[base]) << 24) | (UInt32(data[base + 1]) << 16) | (UInt32(data[base + 2]) << 8) | UInt32(data[base + 3])
        return Int(Int32(bitPattern: raw))
    }

    /// Hoparlör PCM'i (Windows → iOS): 16 bayt başlık (-1, 48000, 1, örnek sayısı) + s16le mono PCM.
    private func handleSpeakerAudio(_ data: Data) {
        guard speakerActive, data.count > 16 else { return }
        let pcm = data.subdata(in: (data.startIndex + 16)..<data.endIndex)
        audio.enqueuePcm(pcm)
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
        cancelConnectTimeout()
        state = .paired
        pendingToken = nil
        lastError = nil
        backoff.reset()
        // Çalışan adresi ilk sıraya al ve kaydet; sonraki açılışta önce o denenir.
        if let fingerprint {
            if let current = host, let index = candidateHosts.firstIndex(of: current) {
                candidateHosts.remove(at: index)
                candidateHosts.insert(current, at: 0)
                hostIndex = 0
            }
            UserDefaults.standard.set(fingerprint, forKey: Self.lastFingerprintKey)
            UserDefaults.standard.set(port, forKey: Self.lastPortKey)
            if let current = host {
                UserDefaults.standard.set(current, forKey: Self.lastHostKey)
            }
            UserDefaults.standard.set(candidateHosts, forKey: Self.lastHostsKey)
        }
        autoDiscoverer?.stop()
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
        let task = socket
        task.send(.data(data)) { [weak self, weak task] error in
            guard let error else { return }
            Task { @MainActor in
                // Eski (iptal edilmiş) soketin "vazgeçildi" hatası yeni bağlantının mesajını ezmesin.
                guard let self, let task, self.socket === task else { return }
                self.lastError = error.localizedDescription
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

    private func handleDisconnect(task: URLSessionWebSocketTask, error: Error?) {
        // Eski bir soketin geç gelen hatası yeni bağlantıyı bozmasın.
        guard socket === task else { return }
        cancelConnectTimeout()
        let wasPaired = state == .paired
        heartbeat?.invalidate()
        heartbeat = nil
        socket = nil
        session?.invalidateAndCancel()
        session = nil
        resetScreen()
        resetMediaState()
        if state != .disconnected {
            state = .disconnected
        }
        guard shouldReconnect else { return }
        // Eşleşmiş bağlantı kopmuşsa önce aynı adres denenir; eşleşmemişse sıradaki aday adrese geçilir.
        if !wasPaired {
            let failedHost = host ?? ""
            rotateHost()
            // Sıradaki adres beklemeden denenir (geri çekilme yalnızca eşleşmiş bağlantı kopunca büyür).
            backoff = ReconnectBackoff()
            if let urlError = error as? URLError, urlError.code == .cancelled {
                lastError = "Bağlantı kurulamadı: \(failedHost)"
            } else if let urlError = error as? URLError {
                // TLS/ATS/ağ hatasını kullanıcıya olduğu gibi göster (ör. güvenli bağlantı kurulamadı).
                lastError = "Bağlantı kurulamadı: \(failedHost) — \(urlError.localizedDescription)"
            }
        }
        scheduleReconnect()
        if autoDiscoveryStarted {
            // Bağlantı kopunca mDNS'i tazele: bilgisayarın IP'si değişmiş olabilir.
            autoDiscoverer?.stop()
            autoDiscoverer?.start()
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
