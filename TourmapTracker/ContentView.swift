import SwiftUI

struct ContentView: View {

    @EnvironmentObject private var locationManager: LocationManager
    @State private var session: AuthSession? = TokenStore.shared.load()

    var body: some View {
        Group {
            if let session {
                TrackingView(session: session, onLogout: {
                    self.session = nil
                })
                .environmentObject(locationManager)
            } else {
                LoginView(onLogin: { newSession in
                    self.session = newSession
                })
            }
        }
        .preferredColorScheme(.dark)
    }
}
