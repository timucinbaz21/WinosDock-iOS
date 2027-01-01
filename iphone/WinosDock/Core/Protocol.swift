import Foundation
import CryptoKit
import Security

/// Protokol sabitleri (Bölüm 7.1).
enum ProtocolConstants {
    static let version = 1
    static let defaultPort = 47610
    static let maxMessageBytes = 64 * 1024
    static let maxLargeMessageBytes = 256 * 1024
    static let serviceType = "_winosdock._tcp"
}

/// Tanımlı mesaj tipleri.
enum MessageTypes {
    static let hello = "hello"
    static let helloAck = "helloAck"
    static let pair = "pair"
    static let pairAck = "pairAck"
    static let ping = "ping"
    static let pong = "pong"
    static let bye = "bye"
    static let error = "error"
    static let dockList = "dock.list"
    static let dockLaunch = "dock.launch"
    static let dockLaunchAck = "dock.launchAck"
    static let mediaGetState = "media.getState"
    static let mediaState = "media.state"
    static let mediaCommand = "media.command"
    static let mediaVolume = "media.volume"
    static let mediaCommandAck = "media.commandAck"
    static let settingsChanged = "settings.changed"
    static let screenStart = "screen.start"
    static let screenStop = "screen.stop"
    static let screenStarted = "screen.started"
    static let screenStopped = "screen.stopped"
    static let inputMouseMove = "input.mouseMove"
    static let inputMouseClick = "input.mouseClick"
    static let inputMouseDrag = "input.mouseDrag"
    static let inputMouseScroll = "input.mouseScroll"
    static let inputKey = "input.key"
    static let inputText = "input.text"
    static let inputTextFocus = "input.textFocus"
    static let cameraStart = "camera.start"
    static let cameraStop = "camera.stop"
    static let cameraSwitch = "camera.switch"
    static let cameraStarted = "camera.started"
    static let cameraStopped = "camera.stopped"
    static let micStart = "mic.start"
    static let micStop = "mic.stop"
    static let micStarted = "mic.started"
    static let micStopped = "mic.stopped"
    static let speakerStart = "speaker.start"
    static let speakerStop = "speaker.stop"
    static let speakerStarted = "speaker.started"
    static let speakerStopped = "speaker.stopped"
    static let speakerVolume = "speaker.volume"
}

/// Zarf: { "v":1, "type":"...", "id":"uuid", "ts":..., "payload":{...} }
struct ProtocolEnvelope: Codable, Equatable {
    let v: Int
    let type: String
    let id: String?
    let ts: Int64
    let payload: JSONValue?
}

/// Zarf üretici.
enum MessageFactory {
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static func build(type: String, payload: [String: JSONValue]? = nil, id: String? = nil) -> ProtocolEnvelope {
        ProtocolEnvelope(
            v: ProtocolConstants.version,
            type: type,
            id: id ?? UUID().uuidString,
            ts: Int64(Date().timeIntervalSince1970 * 1000),
            payload: payload.map { .object($0) } ?? .object([:]))
    }

    static func encode(_ envelope: ProtocolEnvelope) throws -> Data {
        try encoder.encode(envelope)
    }

    static func error(code: String, message: String, ref: String? = nil) -> ProtocolEnvelope {
        var payload: [String: JSONValue] = ["code": .string(code), "message": .string(message)]
        if let ref { payload["ref"] = .string(ref) }
        return build(type: MessageTypes.error, payload: payload, id: ref)
    }
}

/// Pairing QR içeriği. hosts: Windows'un önerdiği diğer adresler (telefon sırayla dener).
struct PairingPayload: Codable, Equatable {
    let host: String
    let port: Int
    let token: String
    let certFingerprint: String
    let hosts: [String]?

    static func parse(_ json: String) -> PairingPayload? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(PairingPayload.self, from: data)
    }
}

/// Sertifika parmak izi: "sha256:<hex>".
enum CertificateFingerprint {
    static func compute(der: Data) -> String {
        let digest = SHA256.hash(data: der)
        return "sha256:" + digest.map { String(format: "%02x", $0) }.joined()
    }

    static func matches(der: Data, expected: String?) -> Bool {
        guard let expected else { return false }
        let actual = compute(der: der)
        return actual.caseInsensitiveCompare(expected.trimmingCharacters(in: .whitespaces)) == .orderedSame
    }
}

/// Cihaz parmak izi: SHA-256(public key + device model).
/// Anahtar Keychain'de saklanır; uygulama yeniden kurulsa (Sideloadly ile yeni IPA) bile
/// cihaz aynı parmak iziyle tanınır, QR kodu bir daha okutmak gerekmez.
enum DeviceIdentity {
    private static let keyName = "winosdock.publicKey"
    private static let keychainService = "com.winosdock.identity"
    private static let keychainAccount = "publicKey"

    static var publicKey: String {
        if let existing = loadFromKeychain() {
            // Eski sürümden kalan UserDefaults kopyası varsa güncelle.
            UserDefaults.standard.set(existing, forKey: keyName)
            return existing
        }
        if let legacy = UserDefaults.standard.string(forKey: keyName), !legacy.isEmpty {
            saveToKeychain(legacy)
            return legacy
        }
        let key = Curve25519.Signing.PrivateKey()
        let value = key.publicKey.rawRepresentation.base64EncodedString()
        saveToKeychain(value)
        UserDefaults.standard.set(value, forKey: keyName)
        return value
    }

    private static func loadFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty else {
            return nil
        }
        return value
    }

    private static func saveToKeychain(_ value: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            _ = SecItemAdd(add as CFDictionary, nil)
        }
    }

    static func fingerprint(deviceModel: String) -> String {
        let material = publicKey + "|" + deviceModel
        let digest = SHA256.hash(data: Data(material.utf8))
        return "sha256:" + digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// Yeniden bağlanma geri çekilmesi: 1-2-4-8-16 sn.
struct ReconnectBackoff {
    private static let steps: [TimeInterval] = [1, 2, 4, 8, 16]
    private var attempt = 0

    mutating func nextDelay() -> TimeInterval {
        let index = min(attempt, Self.steps.count - 1)
        attempt += 1
        return Self.steps[index]
    }

    mutating func reset() {
        attempt = 0
    }
}
