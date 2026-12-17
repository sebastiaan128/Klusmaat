import FirebaseAuth
import PhotosUI
import SwiftUI

struct PostJobView: View {
    var onPosted: (String) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var draft = JobDraft(duration: .short)
    @State private var priceText = ""
    @State private var hasFixedDate = true
    @State private var date = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    @State private var placeText = ""
    @State private var placeNotFound = false
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var photoError: String?
    @State private var isShowingCamera = false
    @State private var isShowingCameraDenied = false
    @State private var isSubmitted = false
    @State private var isSaving = false
    @State private var saveError: String?
    @State private var isShowingDiscard = false

    static let summaryLimit = 80

    private func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var price: Double? {
        let text = trimmed(priceText).replacingOccurrences(of: "€", with: "").replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        if text.isEmpty { return 0 }
        guard let value = Double(text), value >= 0, value <= 99_999.99 else { return nil }
        return value
    }

    private var titleError: String? { trimmed(draft.title).isEmpty ? "Vul een titel in." : nil }
    private var typeError: String? { draft.type == nil ? "Kies een categorie." : nil }
    private var summaryError: String? { trimmed(draft.summary).isEmpty ? "Vat je klus samen in één zin." : nil }
    private var descriptionError: String? { trimmed(draft.description).isEmpty ? "Beschrijf je klus." : nil }
    private var priceError: String? { price == nil ? "Voeg een geldig bedrag in." : nil }
    private var placeError: String? {
        if trimmed(placeText).isEmpty { return "Kies een plaats." }
        return placeNotFound ? "Deze plaats kennen we niet." : nil
    }

    private var isValid: Bool {
        [titleError, typeError, summaryError, descriptionError, priceError, placeError].allSatisfy { $0 == nil }
    }

    private var hasChanges: Bool {
        !trimmed(draft.title).isEmpty || draft.type != nil || !trimmed(draft.summary).isEmpty
            || !trimmed(draft.description).isEmpty || !trimmed(priceText).isEmpty || !trimmed(placeText).isEmpty
            || !draft.photos.isEmpty || draft.setting != nil
    }

    private var preview: Job {
        Job(id: "preview", title: trimmed(draft.title).isEmpty ? "Titel van je klus" : draft.title,
            description: trimmed(draft.description).isEmpty ? "Hier komt het begin van je omschrijving" : draft.description,
            summary: draft.summary, type: draft.type, subcategory: draft.subcategory, setting: draft.setting,
            city: trimmed(placeText), price: price ?? 0, requesterId: Auth.auth().currentUser?.uid ?? "",
            createdAt: .now, preferredDate: hasFixedDate ? date : nil, duration: draft.duration,
            toolsProvided: draft.toolsProvided, wasteRemoved: draft.wasteRemoved)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("bv. Heg snoeien in de achtertuin", text: $draft.title)
                        .textInputAutocapitalization(.sentences)
                    Picker("Soort klus", selection: $draft.type) {
                        Text("Kies…").tag(JobType?.none)
                        ForEach(JobType.allCases) { Label($0.label, systemImage: $0.icon).tag(Optional($0)) }
                    }
                    .pickerStyle(.menu)
                    .onChange(of: draft.type) { draft.subcategory = nil }
                    if let type = draft.type, !type.subcategories.isEmpty {
                        Picker("Wat precies?", selection: $draft.subcategory) {
                            Text("Maakt niet uit").tag(String?.none)
                            ForEach(type.subcategories) { Text($0.label).tag(Optional($0.value)) }
                        }
                        .pickerStyle(.menu)
                    }
                    Picker("Binnen of buiten", selection: $draft.setting) {
                        Text("Weet ik niet").tag(JobSetting?.none)
                        ForEach(JobSetting.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    .pickerStyle(.menu)
                } header: {
                    header("Waar heb je hulp bij nodig?")
                } footer: {
                    footer(errors: [titleError, typeError], hint: "Kort en duidelijk, dit zien mensen als eerste.")
                }
                .listRowBackground(Color.paper)

                Section {
                    TextField("bv. 6 meter heg bijknippen, gereedschap ligt klaar", text: $draft.summary, axis: .vertical)
                        .lineLimit(1...2)
                        .onChange(of: draft.summary) {
                            if draft.summary.count > Self.summaryLimit {
                                draft.summary = String(draft.summary.prefix(Self.summaryLimit))
                            }
                        }
                } header: {
                    header("In het kort")
                } footer: {
                    footer(errors: [summaryError],
                           hint: "Eén zin die helpers als eerste lezen. \(draft.summary.count)/\(Self.summaryLimit)")
                }
                .listRowBackground(Color.paper)

                Section {
                    TextField("Wat moet er precies gebeuren? Hoe groot is de klus en is er gereedschap aanwezig?",
                              text: $draft.description, axis: .vertical)
                        .lineLimit(4...10)
                } header: {
                    header("Vertel er meer over")
                } footer: {
                    footer(errors: [descriptionError], hint: "Hoe meer details, hoe sneller iemand kan helpen.")
                }
                .listRowBackground(Color.paper)

                Section {
                    Picker("Wanneer", selection: $hasFixedDate.animation(.snappy)) {
                        Text("Op een vaste dag").tag(true)
                        Text("Datum flexibel").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    if hasFixedDate {
                        DatePicker("Datum", selection: $date, in: Calendar.current.startOfDay(for: .now)...,
                                   displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .environment(\.locale, JobFormat.locale)
                    }
                    Picker("Duur", selection: $draft.duration) {
                        ForEach(JobDuration.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    .pickerStyle(.menu)
                } header: {
                    header("Wanneer en hoe lang")
                } footer: {
                    if !hasFixedDate {
                        Text("Je spreekt de dag samen met de helper af.").foregroundStyle(Color.textSecondary)
                    }
                }
                .listRowBackground(Color.paper)

                Section {
                    LabeledContent("Bedrag") {
                        TextField("€ 0", text: $priceText)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.decimalPad)
                    }
                } header: {
                    header("Wat is de vergoeding?")
                } footer: {
                    footer(errors: [priceError],
                           hint: "Wat de helper verdient voor de hele klus. Laat leeg voor een vrijwillige klus.")
                }
                .listRowBackground(Color.paper)

                Section {
                    TextField("Plaats of postcode, bv. Utrecht of 1234 AB", text: $placeText)
                        .textContentType(.addressCity)
                        .autocorrectionDisabled()
                        .onChange(of: placeText) { placeNotFound = false }
                } header: {
                    header("Waar is de klus?")
                } footer: {
                    footer(errors: [placeError], hint: "We tonen alleen de plaats, nooit je adres.")
                }
                .listRowBackground(Color.paper)

                Section {
                    if draft.photos.count < JobService.maxPhotos {
                        Button("Maak een foto", systemImage: "camera") {
                            Task { await openCamera() }
                        }
                        PhotosPicker(selection: $pickedPhotos, maxSelectionCount: JobService.maxPhotos - draft.photos.count,
                                     matching: .images) {
                            Label("Kies uit je foto's", systemImage: "photo.on.rectangle")
                        }
                    }
                    if !draft.photos.isEmpty {
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(Array(draft.photos.enumerated()), id: \.offset) { index, data in
                                    if let image = UIImage(data: data) {
                                        Image(uiImage: image).resizable().scaledToFill()
                                            .frame(width: 72, height: 72).clipShape(.rect(cornerRadius: 8))
                                            .accessibilityLabel("Foto \(index + 1)")
                                            .overlay(alignment: .topTrailing) {
                                                Button {
                                                    draft.photos.remove(at: index)
                                                } label: {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .symbolRenderingMode(.palette)
                                                        .foregroundStyle(.white, .black.opacity(0.6))
                                                        .padding(4)
                                                }
                                                .buttonStyle(.borderless)
                                                .accessibilityLabel("Verwijder foto \(index + 1)")
                                            }
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    header("Voeg een afbeelding toe")
                } footer: {
                    Text(photoError ?? "\(draft.photos.count) van \(JobService.maxPhotos) · JPG of PNG")
                        .foregroundStyle(photoError == nil ? Color.textSecondary : .red)
                }
                .listRowBackground(Color.paper)
                .onChange(of: pickedPhotos) { Task { await loadPhotos() } }

                Section {
                    Toggle("Gereedschap aanwezig", isOn: $draft.toolsProvided)
                    Toggle("Afval wordt afgevoerd", isOn: $draft.wasteRemoved)
                } header: {
                    header("Extra")
                } footer: {
                    Text(draft.toolsProvided ? "Helpers zien dat het gereedschap klaarligt."
                                             : "Helpers zien dat ze zelf gereedschap moeten meenemen.")
                }
                .listRowBackground(Color.paper)

                Section {
                    JobRow(job: preview, localPhoto: draft.photos.first.flatMap(UIImage.init(data:)))
                        .allowsHitTesting(false)
                } header: {
                    header("Voorbeeld")
                }
                .listRowBackground(Color.paper)

                if let saveError {
                    Section { Text(saveError).foregroundStyle(.red) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Klus plaatsen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuleren", systemImage: "xmark") {
                        if hasChanges { isShowingDiscard = true } else { dismiss() }
                    }
                    .labelStyle(.iconOnly)
                }
            }
            .fullScreenCover(isPresented: $isShowingCamera) {
                CameraPicker { image in
                    addCameraPhoto(image)
                    isShowingCamera = false
                } onCancel: {
                    isShowingCamera = false
                }
                .ignoresSafeArea()
            }
            .alert("Geen toegang tot je camera", isPresented: $isShowingCameraDenied) {
                Button("Open Instellingen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("Annuleren", role: .cancel) {}
            } message: {
                Text("Geef Klusmaat in Instellingen toegang tot je camera om een foto van je klus te maken.")
            }
            .confirmationDialog("Weet je zeker dat je wilt stoppen?", isPresented: $isShowingDiscard,
                                titleVisibility: .visible) {
                Button("Verwijder concept", role: .destructive) { dismiss() }
                Button("Verder bewerken", role: .cancel) {}
            } message: {
                Text("Wat je hebt ingevuld gaat verloren.")
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: submit) {
                    Label(isSaving ? "Bezig met plaatsen..." : "Plaats klus", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.brandGreen)
                .disabled(isSaving)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .tint(.brandGreen)
        .interactiveDismissDisabled(hasChanges)
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(.uppercase)
    }

    @ViewBuilder
    private func footer(errors: [String?], hint: String) -> some View {
        let shown = isSubmitted ? errors.compactMap { $0 } : []
        if shown.isEmpty {
            Text(hint).foregroundStyle(Color.textSecondary)
        } else {
            Text(shown.joined(separator: " ")).foregroundStyle(.red)
        }
    }

    private func loadPhotos() async {
        guard !pickedPhotos.isEmpty else { return }
        photoError = nil
        var skipped = 0
        for item in pickedPhotos {
            guard draft.photos.count < JobService.maxPhotos else { break }
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let jpeg = Self.compressed(image)
            else { skipped += 1; continue }
            draft.photos.append(jpeg)
        }
        pickedPhotos = []
        if skipped > 0 { photoError = "\(skipped) foto('s) overgeslagen. Kies een andere foto." }
    }

    private func openCamera() async {
        photoError = nil
        guard CameraAccess.isAvailable else {
            photoError = "Dit apparaat heeft geen camera. Kies een foto uit je foto's."
            return
        }
        if await CameraAccess.request() {
            isShowingCamera = true
        } else {
            isShowingCameraDenied = true
        }
    }

    private func addCameraPhoto(_ image: UIImage) {
        guard draft.photos.count < JobService.maxPhotos else { return }
        if let jpeg = Self.compressed(image) {
            draft.photos.append(jpeg)
        } else {
            photoError = "Deze foto kon niet worden opgeslagen. Probeer het opnieuw."
        }
    }

    static func compressed(_ image: UIImage, maxSide: CGFloat = 1600) -> Data? {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        for quality in [0.8, 0.6, 0.4] {
            if let data = resized.jpegData(compressionQuality: quality), data.count < 5 * 1024 * 1024 { return data }
        }
        return nil
    }

    private func submit() {
        isSubmitted = true
        saveError = nil
        guard isValid, let price, let uid = Auth.auth().currentUser?.uid else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                guard let place = try await PlaceService.lookUp(placeText) else {
                    placeNotFound = true
                    return
                }
                var draft = draft
                draft.price = price
                draft.place = place
                draft.preferredDate = hasFixedDate ? date : nil
                let id = try await JobService.create(draft, uid: uid)
                dismiss()
                onPosted(id)
            } catch {
                saveError = "Er ging iets mis. Probeer het later opnieuw."
            }
        }
    }
}

#Preview {
    PostJobView()
}
