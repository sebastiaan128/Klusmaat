import SwiftUI

// Alle filters van iOS en web samen (web: src/components/jobs/Sidebar.jsx).
struct FiltersView: View {
    @Binding var filters: JobFilters
    let search: JobSearch
    @Environment(\.dismiss) private var dismiss
    @State private var draft: JobFilters
    @State private var placeSuggestions: [String] = []

    init(filters: Binding<JobFilters>, search: JobSearch) {
        _filters = filters
        self.search = search
        _draft = State(initialValue: filters.wrappedValue)
    }

    private var matchCount: Int { search.count(for: draft) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Soort klus", selection: $draft.type) {
                        Text("Alle soorten").tag(JobType?.none)
                        ForEach(JobType.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    .onChange(of: draft.type) { draft.subcategories = [] }
                    LabeledContent("Plaats of postcode") {
                        TextField("bv. Utrecht of 3701 AB", text: $draft.place)
                            .multilineTextAlignment(.trailing)
                            .textContentType(.postalCode)
                            .autocorrectionDisabled()
                    }
                    if !placeSuggestions.isEmpty {
                        ForEach(placeSuggestions, id: \.self) { name in
                            Button(name) {
                                draft.place = name
                                placeSuggestions = []
                            }
                        }
                    }
                    Picker("Afstand", selection: $draft.radiusKm) {
                        ForEach(JobFilters.radii, id: \.self) { Text(JobFilters.radiusLabel($0)).tag($0) }
                    }
                } header: {
                    header("Zoekopdracht")
                } footer: {
                    Text("We gebruiken alleen het midden van de plaats, nooit je exacte adres.")
                }
                .pickerStyle(.menu)
                .listRowBackground(Color.paper)
                .task(id: draft.place) { await suggestPlaces() }

                if let type = draft.type, !type.subcategories.isEmpty {
                    Section {
                        ForEach(type.subcategories) { sub in
                            checkRow(sub.label, isOn: draft.subcategories.contains(sub.value)) {
                                if draft.subcategories.contains(sub.value) { draft.subcategories.remove(sub.value) }
                                else { draft.subcategories.insert(sub.value) }
                            }
                        }
                    } header: {
                        header("Wat precies? (\(type.label))")
                    }
                    .listRowBackground(Color.paper)
                }

                Section {
                    Picker("Binnen of buiten", selection: $draft.setting) {
                        Text("Maakt niet uit").tag(JobSetting?.none)
                        ForEach(JobSetting.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    header("Binnen of buiten")
                }

                Section {
                    ForEach(JobDuration.allCases) { duration in
                        checkRow(duration.label, isOn: draft.durations.contains(duration)) {
                            if draft.durations.contains(duration) { draft.durations.remove(duration) }
                            else { draft.durations.insert(duration) }
                        }
                    }
                } header: {
                    header("Duur")
                }
                .listRowBackground(Color.paper)

                Section {
                    Picker("Wanneer", selection: $draft.timing) {
                        Text("Maakt niet uit").tag(JobTiming?.none)
                        Text(JobTiming.thisWeek.rawValue).tag(Optional(JobTiming.thisWeek))
                        Text(JobTiming.weekend.rawValue).tag(Optional(JobTiming.weekend))
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    header("Wanneer")
                }

                Section {
                    amountRow("Van", amount: $draft.minPrice, placeholder: "€ 0")
                    amountRow("Tot", amount: $draft.maxPrice, placeholder: "€ max")
                } header: {
                    header("Vergoeding")
                }
                .listRowBackground(Color.paper)

                Section {
                    ForEach(JobStatus.allCases) { status in
                        checkRow(status.label, isOn: draft.statuses.contains(status)) {
                            if draft.statuses.contains(status) { draft.statuses.remove(status) }
                            else { draft.statuses.insert(status) }
                        }
                    }
                } header: {
                    header("Status")
                } footer: {
                    Text("Bezig en Afgerond zie je alleen bij je eigen klussen en klussen waar je helpt.")
                }
                .listRowBackground(Color.paper)

                Section {
                    Toggle("Gereedschap aanwezig", isOn: $draft.toolsProvided)
                    Toggle("Afval wordt afgevoerd", isOn: $draft.wasteRemoved)
                    Toggle("Alleen nieuwe klussen", isOn: $draft.onlyNew)
                } header: {
                    header("Extra")
                } footer: {
                    Text("Nieuw betekent: vandaag geplaatst.")
                }
                .listRowBackground(Color.paper)
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Sluiten", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Alles wissen") { draft = JobFilters() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: apply) {
                    Text(matchCount == 0 ? "Geen klussen met deze filters" : "Toon \(jobsLabel(matchCount))")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.brandGreenDark)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .tint(.brandGreen)
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(.uppercase)
    }

    private func checkRow(_ title: String, isOn: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            HStack {
                Text(title)
                Spacer()
                if isOn { Image(systemName: "checkmark").foregroundStyle(Color.brandGreen) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func amountRow(_ title: String, amount: Binding<Double?>, placeholder: String) -> some View {
        LabeledContent(title) {
            TextField(placeholder, value: amount, format: .currency(code: "EUR").locale(JobFormat.locale))
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
        }
    }

    // Plaatsnamen voorstellen terwijl je typt, maar niet bij een postcode (net als op web).
    private func suggestPlaces() async {
        let text = draft.place.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2, !PlaceService.isPostcode(text), text != filters.place else {
            placeSuggestions = []
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        let names = await PlaceService.suggestions(for: text)
        placeSuggestions = names.first == text ? [] : Array(names.prefix(5))
    }

    private func apply() {
        filters = draft
        dismiss()
    }
}
