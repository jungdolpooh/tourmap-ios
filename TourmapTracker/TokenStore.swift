import Foundation

/// Persists the authenticated session using UserDefaults.
/// For production you would migrate to the Keychain; UserDefaults is
/// sufficient for this tracker app and keeps the code dependency-free.
final class TokenStore {

    static let shared = TokenStore()
    private init() {}

    private let defaults = UserDefaults.standard
    private let sessionKey = "tourmap.authSession"

    // MARK: - Public interface

    /// Call once at app launch to warm any in-memory state (reserved for future use).
    func initialize() {
        // Nothing extra needed — load() reads straight from UserDefaults.
    }

    func save(_ session: AuthSession) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(session) {
            defaults.set(data, forKey: sessionKey)
        }
    }

    func load() -> AuthSession? {
        guard let data = defaults.data(forKey: sessionKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AuthSession.self, from: data)
    }

    func clear() {
        defaults.removeObject(forKey: sessionKey)
    }

    /// Returns `true` when the token expires within the next 5 minutes.
    func isExpiringSoon() -> Bool {
        guard let session = load() else { return false }
        return session.expiresAt.timeIntervalSinceNow < 5 * 60
    }
}
