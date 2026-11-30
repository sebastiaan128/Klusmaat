import SwiftUI

struct AccountView: View {
    enum Screen: String, CaseIterable, Identifiable {
        case register = "Account aanmaken"
        case login = "Inloggen"
        var id: Self { self }
    }

    @State private var screen = Screen.login

    var body: some View {
        NavigationStack {
            Group {
                switch screen {
                case .register: RegisterView { switchTo(.login) }
                case .login: LoginView { switchTo(.register) }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { switcher }
            .toastArea()
        }
    }

    private var switcher: some View {
        Picker("Kies", selection: $screen.animation(.snappy)) {
            ForEach(Screen.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color.paper)
    }

    private func switchTo(_ screen: Screen) {
        withAnimation(.snappy) { self.screen = screen }
    }
}

#Preview {
    AccountView()
}
