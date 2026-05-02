import Foundation

// MARK: - AuthSession

struct AuthSession: Codable {
    let accessToken: String
    let refreshToken: String
    let userId: String
    let email: String
    let expiresAt: Date

    enum CodingKeys: String, CodingKey {
        case accessToken
        case refreshToken
        case userId
        case email
        case expiresAt
    }
}

// MARK: - IdleState

struct IdleState {
    /// The anchor position (first fix, or reset after confirmed drift).
    var anchorLat: Double
    var anchorLng: Double

    /// When the user settled within the anchor radius.
    /// nil means the user is currently moving (interval defaults to 30s).
    var idleStartTime: Date?

    /// Timestamp of the most recent upload.
    var lastSentTime: Date?

    /// Consecutive out-of-anchor readings (need 2 to confirm drift).
    var driftCount: Int = 0

    /// Returns how many seconds the user has been idle, or 0 if not idle.
    var idleSeconds: TimeInterval {
        guard let start = idleStartTime else { return 0 }
        return Date().timeIntervalSince(start)
    }

    /// Desired upload interval in seconds based on current idle time.
    var uploadIntervalSeconds: TimeInterval {
        let idle = idleSeconds
        if idle < 10 * 60 {        // 0–10 min
            return 30
        } else if idle < 30 * 60 { // 10–30 min
            return 3 * 60
        } else if idle < 2 * 3600 { // 30 min–2 hr
            return 10 * 60
        } else {                    // 2 hr+
            return 30 * 60
        }
    }
}

// MARK: - Supabase API response shapes

struct SignInResponse: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int
    let user: UserInfo

    enum CodingKeys: String, CodingKey {
        case accessToken  = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn    = "expires_in"
        case user
    }
}

struct UserInfo: Decodable {
    let id: String
    let email: String?
}

struct SupabaseError: Decodable {
    let message: String?
    let error: String?
    let errorDescription: String?

    enum CodingKeys: String, CodingKey {
        case message
        case error
        case errorDescription = "error_description"
    }

    var localizedDescription: String {
        errorDescription ?? message ?? error ?? "Unknown error"
    }
}
