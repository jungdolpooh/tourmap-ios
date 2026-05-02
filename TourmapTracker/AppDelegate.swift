import UIKit

class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Warm the token store.
        TokenStore.shared.initialize()

        // If the OS relaunched the app due to a significant-location change
        // (UIApplicationLaunchOptionsKey.location), restart tracking automatically.
        if launchOptions?[.location] != nil,
           TokenStore.shared.load() != nil {
            LocationManager.shared.startTracking()
        }

        return true
    }
}

// MARK: - Global singleton for LocationManager
// Keeping a single shared instance prevents the CLLocationManager from being
// deallocated when views disappear.
extension LocationManager {
    static let shared = LocationManager()
}
