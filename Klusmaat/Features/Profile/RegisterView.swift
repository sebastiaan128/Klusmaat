import SwiftUI

struct RegisterView: View {
    var onSignIn: (() -> Void)?

    private enum Field: Hashable {
        case username
        case firstName
        case lastNamePrefix
        case lastName
        case email
        case password
    }

    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var firstName = ""
    @State private var lastNamePrefix = ""
    @State private var lastName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isPasswordHidden = true
    @State private var hasAcceptedTerms = false
    @State private var isRegistering = false
    @State private var errorMessage: String?
    @FocusState private var focusedField: Field?

    // Registreren gaat in twee korte stappen: eerst wie je bent, dan je inloggegevens.
    @State private var step = 1
    @State private var isCheckingUsername = false

    private var canContinue: Bool {
        username.trimmed.lowercased().isValidUsername
            && !firstName.trimmed.isEmpty
            && !lastName.trimmed.isEmpty
            && !isCheckingUsername
    }

    private var canRegister: Bool {
        canContinue && email.trimmed.isValidEmail && password.count >= 6 && hasAcceptedTerms && !isRegistering
    }

    var body: some View {
        ProfilePage {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Stap \(step) van 2")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.brandGreen)
                    Text(step == 1 ? "Nieuw hier? Maak een account" : "Hoe log je in?")
                        .font(.title.bold())
                    Text(step == 1
                         ? "Plaats klussen of help je buren en verdien wat bij."
                         : "Met dit e-mailadres en wachtwoord log je voortaan in.")
                        .foregroundStyle(Color.textSecondary)
                }
                .padding(.bottom, 28)

                Group {
                    if step == 1 { nameFields } else { loginFields }
                }
                .autocorrectionDisabled()

                if step == 2 {
                    terms
                        .padding(.top, 16)
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 16)
                }

                if step == 1 { nextButton.padding(.top, 24) } else { registerButtons.padding(.top, 16) }
                if step == 1 { GoogleSignInButton().padding(.top, 16) }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        Text("Al een account?")
                        loginButton
                    }
                    VStack(spacing: 4) {
                        Text("Al een account?")
                        loginButton
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            }
            .animation(.default, value: step)
            .animation(.default, value: password.count >= 6)
        }
        .navigationTitle("Account aanmaken")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var nameFields: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                AuthInput(icon: "person", isFocused: focusedField == .firstName) {
                    TextField("Voornaam", text: $firstName)
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .firstName)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .lastNamePrefix }
                }
                AuthInput(icon: "person", isFocused: focusedField == .lastNamePrefix) {
                    TextField("Tussenv.", text: $lastNamePrefix)
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .lastNamePrefix)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .lastName }
                        .accessibilityLabel("Tussenvoegsel (optioneel)")
                }
                .frame(maxWidth: 110)
            }
            HStack(spacing: 12) {
                AuthInput(icon: "person", isFocused: focusedField == .lastName) {
                    TextField("Achternaam", text: $lastName)
                        .textContentType(.familyName)
                        .textInputAutocapitalization(.words)
                        .focused($focusedField, equals: .lastName)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .username }
                }
            }
            AuthInput(icon: "at", isFocused: focusedField == .username) {
                TextField("Gebruikersnaam", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .focused($focusedField, equals: .username)
                    .submitLabel(.next)
                    .onSubmit(goToStepTwo)
            }
            Text(!username.isEmpty && !username.trimmed.lowercased().isValidUsername
                 ? "3 tot 20 tekens: letters, cijfers, punt of underscore."
                 : "Zo zien buren je. Later niet meer te veranderen.")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
        }
    }

    // Rood zolang het wachtwoord te kort is, groen vanaf 6 tekens. Leeg veld: gewone rand.
    private var passwordBorderColor: Color? {
        if password.isEmpty { return nil }
        return password.count >= 6 ? .green : .red
    }

    private var loginFields: some View {
        VStack(spacing: 12) {
            AuthInput(icon: "envelope", isFocused: focusedField == .email) {
                TextField("E-mailadres", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .focused($focusedField, equals: .email)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .password }
            }
            AuthInput(icon: "lock", isFocused: focusedField == .password, hasTrailingControl: true,
                      borderColor: passwordBorderColor) {
                Group {
                    if isPasswordHidden {
                        SecureField("Wachtwoord (minstens 6 tekens)", text: $password)
                    } else {
                        TextField("Wachtwoord (minstens 6 tekens)", text: $password)
                    }
                }
                .textContentType(.newPassword)
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .password)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }

                Button {
                    isPasswordHidden.toggle()
                } label: {
                    Image(systemName: isPasswordHidden ? "eye.slash" : "eye")
                        .foregroundStyle(Color.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPasswordHidden ? "Wachtwoord tonen" : "Wachtwoord verbergen")
            }
        }
    }

    private var nextButton: some View {
        Button(action: goToStepTwo) {
            HStack(spacing: 10) {
                if isCheckingUsername { ProgressView().tint(.white) }
                Text("Volgende")
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.glassProminent)
        .tint(.brandGreen)
        .disabled(!canContinue)
    }

    private var registerButtons: some View {
        HStack(spacing: 12) {
            Button {
                errorMessage = nil
                step = 1
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.glass)
            .accessibilityLabel("Terug")
            .disabled(isRegistering)

            Button(action: register) {
                HStack(spacing: 10) {
                    if isRegistering { ProgressView().tint(.white) }
                    Text(isRegistering ? "Account aanmaken..." : "Account aanmaken")
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.glassProminent)
            .tint(.brandGreen)
            .disabled(!canRegister)
        }
    }

    // Checkt meteen of de gebruikersnaam vrij is, zodat je dat niet pas na stap 2 hoort.
    private func goToStepTwo() {
        guard canContinue else { return }
        errorMessage = nil
        isCheckingUsername = true
        ProfileService().isUsernameTaken(username.trimmed.lowercased()) { isTaken in
            isCheckingUsername = false
            switch isTaken {
            case false?:
                step = 2
                focusedField = .email
            case true?:
                errorMessage = "Deze gebruikersnaam is al bezet."
                focusedField = .username
            case nil:
                errorMessage = "Er ging iets mis. Probeer het later opnieuw."
            }
        }
    }

    private var terms: some View {
        HStack(spacing: 4) {
            Button {
                hasAcceptedTerms.toggle()
            } label: {
                Image(systemName: hasAcceptedTerms ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(Color.brandGreen)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ik ga akkoord met de Algemene Voorwaarden")
            .accessibilityValue(hasAcceptedTerms ? "Geselecteerd" : "Niet geselecteerd")

            // Er is nog geen voorwaardenpagina; de tekst zet het vinkje aan of uit.
            Button { hasAcceptedTerms.toggle() } label: {
                Text("Ik ga akkoord met de \(Text("Algemene Voorwaarden").fontWeight(.medium).foregroundStyle(Color.brandGreen))")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        }
    }

    private var loginButton: some View {
        Button("Inloggen") {
            if let onSignIn { onSignIn() } else { dismiss() }
        }
            .fontWeight(.semibold)
            .foregroundStyle(Color.brandGreen)
            .frame(minHeight: 44)
    }

    private func register() {
        guard canRegister else { return }
        focusedField = nil
        errorMessage = nil
        isRegistering = true
        let profile = ProfileDetails(
            username: username.trimmed.lowercased(),
            firstName: firstName.trimmed,
            lastNamePrefix: lastNamePrefix.trimmed,
            lastName: lastName.trimmed
        )
        AppState.shared.isRegistering = true
        AuthService().registerUser(profile, email: email.trimmed, password: password) { error in
            isRegistering = false
            errorMessage = error
            AppState.shared.isRegistering = false
            if error == nil { AppState.shared.show("Welkom! Je account is aangemaakt", icon: "party.popper.fill") }
        }
    }
}

#Preview {
    NavigationStack { RegisterView() }
}
