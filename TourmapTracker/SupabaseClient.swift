import Foundation

enum SupabaseClientError: LocalizedError {
    case invalidURL
    case httpError(Int, String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .httpError(let code, let message):
            return "HTTP \(code): \(message)"
        case .decodingError(let message):
            return "Decoding error: \(message)"
        }
    }
}

final class SupabaseClient {

    static let shared = SupabaseClient()
    private init() {}

    // MARK: - Constants

    private let supabaseURL  = "https://kjgbnjenuemibkkxmupn.supabase.co"
    private let anonKey      = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImtqZ2JuamVudWVtaWJra3htdXBuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ2ODkxNjMsImV4cCI6MjA5MDI2NTE2M30.uuLWiZtZ1ICJ2HBkUeos_kEnd5vAqQipDjaAh40q0wY"

    private let session = URLSession.shared

    // MARK: - Auth

    func signIn(email: String, password: String) async throws -> AuthSession {
        let url = URL(string: "\(supabaseURL)/auth/v1/token?grant_type=password")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey,            forHTTPHeaderField: "apikey")

        let body: [String: String] = ["email": email, "password": password]
        request.httpBody = try JSONEncoder().encode(body)

        return try await performAuthRequest(request)
    }

    func refreshToken(_ session: AuthSession) async throws -> AuthSession {
        let url = URL(string: "\(supabaseURL)/auth/v1/token?grant_type=refresh_token")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey,            forHTTPHeaderField: "apikey")

        let body: [String: String] = ["refresh_token": session.refreshToken]
        request.httpBody = try JSONEncoder().encode(body)

        return try await performAuthRequest(request)
    }

    // MARK: - Visits

    func insertVisit(
        session: AuthSession,
        lat: Double,
        lng: Double,
        accuracy: Double,
        recordedAt: Date
    ) async throws {
        let url = URL(string: "\(supabaseURL)/rest/v1/visits")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json",        forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey,                    forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("return=minimal",           forHTTPHeaderField: "Prefer")

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let recordedAtStr = formatter.string(from: recordedAt)

        let body: [String: Any] = [
            "user_id":     session.userId,
            "lat":         lat,
            "lng":         lng,
            "accuracy":    accuracy,
            "recorded_at": recordedAtStr
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await self.session.data(for: request)
        guard let http = response as? HTTPURLResponse else { return }

        if !(200..<300).contains(http.statusCode) {
            let message = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw SupabaseClientError.httpError(http.statusCode, message)
        }
    }

    // MARK: - Private helpers

    private func performAuthRequest(_ request: URLRequest) async throws -> AuthSession {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SupabaseClientError.decodingError("No HTTP response")
        }

        if !(200..<300).contains(http.statusCode) {
            // Try to decode a Supabase error body for a friendly message.
            if let errBody = try? JSONDecoder().decode(SupabaseError.self, from: data) {
                throw SupabaseClientError.httpError(http.statusCode, errBody.localizedDescription)
            }
            let raw = String(data: data, encoding: .utf8) ?? "Unknown"
            throw SupabaseClientError.httpError(http.statusCode, raw)
        }

        let decoder = JSONDecoder()
        guard let signInResp = try? decoder.decode(SignInResponse.self, from: data) else {
            let raw = String(data: data, encoding: .utf8) ?? ""
            throw SupabaseClientError.decodingError("Could not decode auth response: \(raw)")
        }

        let expiresAt = Date().addingTimeInterval(TimeInterval(signInResp.expiresIn))
        return AuthSession(
            accessToken:  signInResp.accessToken,
            refreshToken: signInResp.refreshToken,
            userId:       signInResp.user.id,
            email:        signInResp.user.email ?? "",
            expiresAt:    expiresAt
        )
    }
}
