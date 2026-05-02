import SwiftUI
import CoreLocation

struct TrackingView: View {

    let session: AuthSession
    var onLogout: () -> Void

    @EnvironmentObject private var locationManager: LocationManager
    @State private var showDebugPanel  = false
    @State private var showLogoutAlert = false

    // MARK: - Colours

    private let bgColor      = Color(hex: "#1A0E05")
    private let goldColor    = Color(hex: "#DAA520")
    private let cardColor    = Color(hex: "#2A1A08")
    private let dangerColor  = Color(red: 0.9, green: 0.2, blue: 0.2)

    // MARK: - Computed helpers

    private var hasAlwaysPermission: Bool {
        locationManager.authorizationStatus == .authorizedAlways
    }

    private var trackingDotColor: Color {
        locationManager.isTracking ? .green : .gray
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            bgColor.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {

                    // ── Header ──────────────────────────────────────────
                    headerRow

                    // ── Background permission warning ────────────────────
                    if !hasAlwaysPermission {
                        permissionCard
                    }

                    // ── Account / Debug row ──────────────────────────────
                    accountRow

                    // ── Debug panel ──────────────────────────────────────
                    if showDebugPanel {
                        debugPanel
                    }

                    // ── Map link ─────────────────────────────────────────
                    mapLink

                    // ── Tracking toggle ──────────────────────────────────
                    trackingToggleButton

                    // ── Logout ───────────────────────────────────────────
                    logoutButton

                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }
        }
        .alert("로그아웃 하시겠습니까?", isPresented: $showLogoutAlert) {
            Button("로그아웃", role: .destructive, action: logout)
            Button("취소", role: .cancel) {}
        }
        .onAppear {
            locationManager.requestAlwaysAuthorization()
            if TokenStore.shared.load() != nil && !locationManager.isTracking {
                locationManager.startTracking()
            }
        }
    }

    // MARK: - Sub-views

    private var headerRow: some View {
        HStack {
            Circle()
                .fill(trackingDotColor)
                .frame(width: 12, height: 12)
                .shadow(color: trackingDotColor.opacity(0.8), radius: 4)

            Text(locationManager.isTracking ? "추적 중" : "추적 중지됨")
                .font(.headline)
                .foregroundColor(.white)

            Spacer()

            Text("TOURMAP")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(goldColor)
        }
        .padding(16)
        .background(cardColor)
        .cornerRadius(12)
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.yellow)
                Text("백그라운드 위치 권한 필요")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
            }
            Text("앱 설정에서 위치 접근을 '항상'으로 변경해주세요.")
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))

            Button(action: openAppSettings) {
                Text("설정 열기")
                    .font(.subheadline.bold())
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(goldColor)
                    .cornerRadius(8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow.opacity(0.12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.yellow.opacity(0.4), lineWidth: 1)
        )
        .cornerRadius(12)
    }

    private var accountRow: some View {
        Button(action: { withAnimation { showDebugPanel.toggle() } }) {
            HStack {
                Image(systemName: "person.circle.fill")
                    .font(.title2)
                    .foregroundColor(goldColor)
                Text(session.email)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.85))
                Spacer()
                Image(systemName: showDebugPanel ? "chevron.up" : "chevron.down")
                    .foregroundColor(goldColor.opacity(0.7))
                    .font(.caption)
            }
            .padding(16)
            .background(cardColor)
            .cornerRadius(12)
        }
    }

    @ViewBuilder
    private var debugPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            debugRow(label: "이메일",   value: session.email)
            debugRow(label: "User ID",  value: session.userId)

            if let loc = locationManager.lastLocation {
                debugRow(label: "위도",    value: String(format: "%.6f", loc.coordinate.latitude))
                debugRow(label: "경도",    value: String(format: "%.6f", loc.coordinate.longitude))
                debugRow(label: "정확도", value: "\(Int(locationManager.lastAccuracy)) m")
            } else {
                debugRow(label: "위치",   value: "수신 대기 중…")
            }

            if let t = locationManager.lastRecordedAt {
                debugRow(label: "마지막 전송", value: t.formatted(date: .omitted, time: .standard))
            }

            debugRow(
                label: "토큰 만료",
                value: session.expiresAt.formatted(date: .abbreviated, time: .shortened)
            )

            debugRow(
                label: "위치 권한",
                value: authStatusLabel(locationManager.authorizationStatus)
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .cornerRadius(12)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func debugRow(label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label + ":")
                .font(.caption.bold())
                .foregroundColor(goldColor.opacity(0.8))
                .frame(width: 90, alignment: .leading)
            Text(value)
                .font(.caption)
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.leading)
        }
    }

    private var mapLink: some View {
        Button(action: openMap) {
            HStack {
                Image(systemName: "map.fill")
                    .foregroundColor(goldColor)
                Text("지도 확인 → tourmap-seven.vercel.app")
                    .font(.subheadline)
                    .foregroundColor(goldColor)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundColor(goldColor.opacity(0.6))
            }
            .padding(16)
            .background(cardColor)
            .cornerRadius(12)
        }
    }

    private var trackingToggleButton: some View {
        Button(action: toggleTracking) {
            Text(locationManager.isTracking ? "추적 중지" : "추적 시작")
                .font(.headline)
                .foregroundColor(locationManager.isTracking ? .white : .black)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(locationManager.isTracking ? dangerColor : goldColor)
                .cornerRadius(14)
        }
    }

    private var logoutButton: some View {
        Button(action: { showLogoutAlert = true }) {
            Text("로그아웃")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.5))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
        }
    }

    // MARK: - Actions

    private func toggleTracking() {
        if locationManager.isTracking {
            locationManager.stopTracking()
        } else {
            locationManager.startTracking()
        }
    }

    private func logout() {
        locationManager.stopTracking()
        TokenStore.shared.clear()
        onLogout()
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func openMap() {
        if let url = URL(string: "https://tourmap-seven.vercel.app") {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Helpers

    private func authStatusLabel(_ status: CLAuthorizationStatus) -> String {
        switch status {
        case .notDetermined:      return "결정 안 됨"
        case .restricted:         return "제한됨"
        case .denied:             return "거부됨"
        case .authorizedAlways:   return "항상 허용 ✓"
        case .authorizedWhenInUse: return "앱 사용 중만"
        @unknown default:         return "알 수 없음"
        }
    }
}
