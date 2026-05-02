import CoreLocation
import Combine
import Foundation

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {

    // MARK: - Published state

    @Published var lastLocation: CLLocation?
    @Published var isTracking: Bool = false
    @Published var lastAccuracy: Double = 0
    @Published var lastRecordedAt: Date?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    // MARK: - Private

    private let clManager = CLLocationManager()
    private var idleState: IdleState?
    private var isFirstFix = true
    private let anchorRadius: Double = 50   // metres

    // MARK: - Init

    override init() {
        super.init()
        clManager.delegate                  = self
        clManager.desiredAccuracy           = kCLLocationAccuracyBest
        clManager.distanceFilter            = 10
        clManager.pausesLocationUpdatesAutomatically = false
        if #available(iOS 11.0, *) {
            clManager.showsBackgroundLocationIndicator = true
        }
        authorizationStatus = clManager.authorizationStatus
    }

    // MARK: - Public

    func requestAlwaysAuthorization() {
        clManager.requestAlwaysAuthorization()
    }

    func startTracking() {
        guard !isTracking else { return }
        clManager.allowsBackgroundLocationUpdates = true
        clManager.startUpdatingLocation()
        isTracking  = true
        isFirstFix  = true
        idleState   = nil
    }

    func stopTracking() {
        clManager.stopUpdatingLocation()
        clManager.allowsBackgroundLocationUpdates = false
        isTracking = false
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        // Reject stale or inaccurate fixes.
        guard location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= 200,
              location.timestamp.timeIntervalSinceNow > -30
        else { return }

        lastLocation   = location
        lastAccuracy   = location.horizontalAccuracy

        let lat = location.coordinate.latitude
        let lng = location.coordinate.longitude

        // -- First fix: always send and initialise idle state.
        if isFirstFix {
            isFirstFix = false
            idleState  = IdleState(
                anchorLat:    lat,
                anchorLng:    lng,
                idleStartTime: Date(),
                lastSentTime:  nil,
                driftCount:    0
            )
            sendLocation(location)
            return
        }

        guard var state = idleState else { return }

        // -- Distance from current anchor.
        let anchor = CLLocation(latitude: state.anchorLat, longitude: state.anchorLng)
        let distance = location.distance(from: anchor)

        if distance > anchorRadius {
            state.driftCount += 1
            if state.driftCount >= 2 {
                // Confirmed drift: move anchor to current position and clear idle timer
                // (user is actively moving, so upload interval resets to 30s when they stop).
                state.anchorLat     = lat
                state.anchorLng     = lng
                state.idleStartTime = nil   // will be set once they stop moving
                state.driftCount    = 0
            }
        } else {
            // Within radius: reset drift counter, start idle timer if not already running.
            state.driftCount = 0
            if state.idleStartTime == nil {
                state.idleStartTime = Date()
            }
        }

        // -- Decide whether to upload.
        let now          = Date()
        let interval     = state.uploadIntervalSeconds
        let elapsed      = now.timeIntervalSince(state.lastSentTime ?? .distantPast)

        if elapsed >= interval {
            sendLocation(location)
            state.lastSentTime = now
        }

        idleState = state
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("[LocationManager] error: \(error.localizedDescription)")
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
    }

    // iOS 14 and below fallback
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        authorizationStatus = status
    }

    // MARK: - Upload

    private func sendLocation(_ location: CLLocation) {
        let lat       = location.coordinate.latitude
        let lng       = location.coordinate.longitude
        let accuracy  = location.horizontalAccuracy
        let timestamp = location.timestamp

        lastRecordedAt = timestamp

        Task {
            do {
                // Refresh token if needed.
                var session: AuthSession
                if let stored = TokenStore.shared.load() {
                    if TokenStore.shared.isExpiringSoon() {
                        session = try await SupabaseClient.shared.refreshToken(stored)
                        TokenStore.shared.save(session)
                    } else {
                        session = stored
                    }
                } else {
                    print("[LocationManager] No session — skipping upload")
                    return
                }

                try await SupabaseClient.shared.insertVisit(
                    session:    session,
                    lat:        lat,
                    lng:        lng,
                    accuracy:   accuracy,
                    recordedAt: timestamp
                )
                print("[LocationManager] Uploaded (%.5f, %.5f) acc=\(Int(accuracy))m")
            } catch {
                print("[LocationManager] Upload failed: \(error.localizedDescription)")
            }
        }
    }
}
