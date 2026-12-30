import Foundation

/// Kısayol kaydı (Bölüm 7.4).
struct DockApp: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String?
    let iconType: String?
    let iconData: String?
    let type: String
    let target: String
    let args: String?
    let sortOrder: Int?

    var resolvedIconType: String { iconType ?? "emoji" }

    /// base64 ico/png verisini Data'ya çevirir.
    var iconDataValue: Data? {
        guard let iconData else { return nil }
        return Data(base64Encoded: iconData)
    }
}

struct DockListPayload: Codable, Equatable {
    let apps: [DockApp]
}

/// media.state payload'ı.
struct MediaState: Codable, Equatable {
    let playing: Bool
    let title: String?
    let artist: String?
    let position: Double
    let duration: Double
    let volume: Double?
    let muted: Bool?
}

struct ErrorPayload: Codable, Equatable {
    let code: String
    let message: String
    let ref: String?
}

func decodePayload<T: Decodable>(_ type: T.Type, from value: JSONValue?) -> T? {
    guard let value, let data = try? JSONEncoder().encode(value) else { return nil }
    return try? JSONDecoder().decode(T.self, from: data)
}
