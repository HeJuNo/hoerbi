import Foundation

// Tokens and the last usage snapshot live in App Group defaults so app and widget see the same data.
// shortcut: App Group UserDefaults instead of a shared keychain group (no extra signing capability), move to keychain if threats change.
enum SharedStore {
    private static var defaults: UserDefaults {
        let group = Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? ""
        return UserDefaults(suiteName: group) ?? .standard
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private static let tokensKey = "tokens"
    private static let snapshotKey = "snapshot"

    static func loadTokens() -> OAuthTokens? {
        guard let data = defaults.data(forKey: tokensKey) else { return nil }
        return try? decoder.decode(OAuthTokens.self, from: data)
    }

    static func saveTokens(_ tokens: OAuthTokens) {
        guard let data = try? encoder.encode(tokens) else { return }
        defaults.set(data, forKey: tokensKey)
    }

    static func loadSnapshot() -> UsageSnapshot? {
        guard let data = defaults.data(forKey: snapshotKey) else { return nil }
        return try? decoder.decode(UsageSnapshot.self, from: data)
    }

    static func saveSnapshot(_ snapshot: UsageSnapshot) {
        guard let data = try? encoder.encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
    }

    static func clear() {
        defaults.removeObject(forKey: tokensKey)
        defaults.removeObject(forKey: snapshotKey)
    }
}
