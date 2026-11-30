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
