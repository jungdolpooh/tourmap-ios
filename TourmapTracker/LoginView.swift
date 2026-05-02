import SwiftUI

struct LoginView: View {

    var onLogin: (AuthSession) -> Void

    @State private var email    = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    // MARK: - Colours

    private let bgColor   = Color(hex: "#1A0E05")
    private let goldColor = Color(hex: "#DAA520")
    private let cardColor = Color(hex: "#2A1A08")

    var body: some View {
        ZStack {
            bgColor.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 32) {

                    // Logo / title
                    VStack(spacing: 8) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 52))
                            .foregroundColor(goldColor)
                        Text("TOURMAP")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(goldColor)
                        Text("Tracker")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(.top, 60)

                    // Form card
                    VStack(spacing: 16) {
                        CustomTextField(
                            placeholder: "이메일",
                            text: $email,
                            isSecure: false,
                            goldColor: goldColor
                        )
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .autocorrectionDisabled()

                        CustomTextField(
                            placeholder: "비밀번호",
                            text: $password,
                            isSecure: true,
                            goldColor: goldColor
                        )

                        if let errorMessage {
                            Text(errorMessage)
                                .foregroundColor(.red)
                                .font(.caption)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }

                        // Login button
                        Button(action: login) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(goldColor)
                                if isLoading {
                                    ProgressView()
                                        .tint(.black)
                                } else {
                                    Text("입장하기")
                                        .font(.headline)
                                        .foregroundColor(.black)
                                }
                            }
                            .frame(height: 50)
                        }
                        .disabled(isLoading || email.isEmpty || password.isEmpty)
                        .opacity((isLoading || email.isEmpty || password.isEmpty) ? 0.6 : 1)

                        // Sign-up link
                        Button(action: openSignUp) {
                            Text("회원가입")
                                .font(.subheadline)
                                .foregroundColor(goldColor.opacity(0.8))
                                .underline()
                        }
                    }
                    .padding(24)
                    .background(cardColor)
                    .cornerRadius(16)
                    .padding(.horizontal, 24)

                    Spacer(minLength: 40)
                }
            }
        }
    }

    // MARK: - Actions

    private func login() {
        errorMessage = nil
        isLoading    = true
        Task {
            do {
                let session = try await SupabaseClient.shared.signIn(
                    email: email.trimmingCharacters(in: .whitespaces),
                    password: password
                )
                TokenStore.shared.save(session)
                await MainActor.run {
                    isLoading = false
                    onLogin(session)
                }
            } catch {
                await MainActor.run {
                    isLoading    = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func openSignUp() {
        if let url = URL(string: "https://tourmap-seven.vercel.app/login") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Helpers

private struct CustomTextField: View {

    let placeholder: String
    @Binding var text: String
    let isSecure: Bool
    let goldColor: Color

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .padding()
        .background(Color.white.opacity(0.07))
        .cornerRadius(10)
        .foregroundColor(.white)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(goldColor.opacity(0.4), lineWidth: 1)
        )
    }
}

// MARK: - Color hex extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        switch hex.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (0, 0, 0)
        }
        self.init(
            .sRGB,
            red:   Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: 1
        )
    }
}
