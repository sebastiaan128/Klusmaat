import SwiftUI

struct AuthInput<Content: View>: View {
    let icon: String
    var isFocused = false
    var hasTrailingControl = false
    // Eigen randkleur, bv. rood/groen bij een wachtwoord. Zonder kleur volgt de rand de focus.
    var borderColor: Color?
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color.textSecondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            content
        }
        .font(.body)
        .padding(.leading, 18)
        .padding(.trailing, hasTrailingControl ? 6 : 18)
        .frame(minHeight: 56)
        .background(Color.white.opacity(0.7), in: .capsule)
        .overlay {
            Capsule()
                .stroke(borderColor ?? (isFocused ? Color.brandGreen.opacity(0.45) : Color.linen),
                        lineWidth: borderColor == nil ? 1 : 1.5)
                .allowsHitTesting(false)
        }
    }
}

// "Inloggen met Google", op iOS en web op het inlog- en registratiescherm.
struct GoogleSignInButton: View {
    @State private var isBusy = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Rectangle().fill(Color.linen).frame(height: 1)
                Text("of").font(.footnote).foregroundStyle(Color.textSecondary)
                Rectangle().fill(Color.linen).frame(height: 1)
            }
            .accessibilityHidden(true)
            Button {
                isBusy = true
                Task {
                    errorMessage = await GoogleSignInService.shared.signIn()
                    isBusy = false
                    if errorMessage == nil, AppState.shared.isSignedIn {
                        AppState.shared.show("Je bent ingelogd", icon: "person.crop.circle.badge.checkmark")
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    if isBusy { ProgressView() } else { Text("G").font(.headline.bold()).foregroundStyle(.blue) }
                    Text("Inloggen met Google")
                }
                .font(.headline)
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.glass)
            .disabled(isBusy)
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
    }
}
