import FirebaseAuth
import PhotosUI
import SwiftUI

struct EditProfileView: View {
    private enum Field: Hashable {
        case firstName
        case lastNamePrefix
        case lastName
        case city
        case about
    }

    @State private var draft: ProfileDetails
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isUploadingPhoto = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    init(profile: ProfileDetails) {
        _draft = State(initialValue: profile)
    }

    private var canSave: Bool {
        !draft.firstName.trimmed.isEmpty && !draft.lastName.trimmed.isEmpty && !isSaving && !isUploadingPhoto
    }

    var body: some View {
        ProfilePage {
            VStack(alignment: .leading, spacing: 28) {
                photoSection

                VStack(alignment: .leading, spacing: 16) {
                    Text("Persoonsgegevens")
                        .font(.headline)
                    VStack(spacing: 12) {
                        AuthInput(icon: "person", isFocused: focusedField == .firstName) {
                            TextField("Voornaam", text: $draft.firstName)
                                .textContentType(.givenName)
                                .focused($focusedField, equals: .firstName)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .lastNamePrefix }
                        }
                        AuthInput(icon: "person", isFocused: focusedField == .lastNamePrefix) {
                            TextField("Tussenvoegsel (optioneel)", text: $draft.lastNamePrefix)
                                .textInputAutocapitalization(.never)
                                .focused($focusedField, equals: .lastNamePrefix)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .lastName }
                        }
                        AuthInput(icon: "person", isFocused: focusedField == .lastName) {
                            TextField("Achternaam", text: $draft.lastName)
                                .textContentType(.familyName)
                                .focused($focusedField, equals: .lastName)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .city }
                        }
                        AuthInput(icon: "mappin.and.ellipse", isFocused: focusedField == .city) {
                            TextField("Woonplaats", text: $draft.city)
                                .textContentType(.addressCity)
                                .focused($focusedField, equals: .city)
                                .submitLabel(.next)
                                .onSubmit { focusedField = .about }
                        }
                    }
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()

                    Text("Je gebruikersnaam en e-mailadres kun je niet wijzigen.")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Over mij")
                        .font(.headline)
                    TextField("Over mij", text: $draft.about, axis: .vertical)
                        .font(.body)
                        .lineLimit(4...8)
                        .focused($focusedField, equals: .about)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.7), in: .rect(cornerRadius: 20))
                        .overlay {
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(focusedField == .about ? Color.brandGreen.opacity(0.45) : Color.linen, lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button(action: save) {
                    HStack(spacing: 10) {
                        if isSaving { ProgressView().tint(.white) }
                        Text(isSaving ? "Opslaan..." : "Opslaan")
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.glassProminent)
                .tint(.brandGreen)
                .disabled(!canSave)
            }
        }
        .onChange(of: selectedPhoto) { uploadPhoto() }
        .navigationTitle("Gegevens bewerken")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuleer") { dismiss() }
                    .foregroundStyle(Color.brandGreen)
            }
        }
    }

    private var photoSection: some View {
        HStack(spacing: 16) {
            ProfilePhoto(profile: draft)
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                HStack(spacing: 8) {
                    if isUploadingPhoto { ProgressView() }
                    Text(isUploadingPhoto ? "Uploaden..." : "Kies een profielfoto")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.brandGreen)
            }
            .disabled(isUploadingPhoto)
        }
    }

    private func uploadPhoto() {
        guard let selectedPhoto, let user = Auth.auth().currentUser else { return }
        errorMessage = nil
        isUploadingPhoto = true

        Task {
            let data = try? await selectedPhoto.loadTransferable(type: Data.self)
            guard let data, let jpeg = UIImage(data: data)?.smallJPEG() else {
                isUploadingPhoto = false
                errorMessage = "Deze foto kan niet worden gebruikt. Kies een andere."
                return
            }
            ProfileService().uploadPhoto(jpeg, uid: user.uid) { photoURL, error in
                isUploadingPhoto = false
                errorMessage = error
                if let photoURL { draft.photoURL = photoURL }
            }
        }
    }

    private func save() {
        guard canSave, let user = Auth.auth().currentUser else { return }
        focusedField = nil
        errorMessage = nil
        isSaving = true

        var profile = draft
        profile.firstName = profile.firstName.trimmed
        profile.lastNamePrefix = profile.lastNamePrefix.trimmed
        profile.lastName = profile.lastName.trimmed
        profile.city = profile.city.trimmed
        profile.about = profile.about.trimmed

        ProfileService().saveProfile(profile, uid: user.uid) { error in
            isSaving = false
            errorMessage = error
            if error == nil {
                dismiss()
                AppState.shared.show("Je gegevens zijn opgeslagen")
            }
        }
    }
}

private extension UIImage {
    // Maakt de foto maximaal 800 pixels breed of hoog, zodat hij ruim onder de 2 MB blijft.
    func smallJPEG() -> Data? {
        let scale = min(1, 800 / max(size.width, size.height))
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let resized = UIGraphicsImageRenderer(size: newSize).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
        return resized.jpegData(compressionQuality: 0.7)
    }
}

#Preview {
    NavigationStack { EditProfileView(profile: .example) }
}
