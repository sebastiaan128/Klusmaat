import FirebaseAuth
import SwiftUI

struct HomeView: View {
    @State private var search = JobSearch()
    @State private var isShowingFilters = false
    @State private var isLocating = false
    @FocusState private var isSearchFocused: Bool
    private let store = JobStore.shared
    private var userId: String? { AppState.shared.isSignedIn ? Auth.auth().currentUser?.uid : nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    locationMenu
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                    if let message = search.locationMessage {
                        Label(message, systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                    }
                    CategoryBar(selected: $search.filters.type) { search.count(type: $0) }
                    resultsHeader
                    content
                }
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Color.paper)
            .toastArea()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .safeAreaBar(edge: .top, spacing: 0) {
                HStack(spacing: 10) {
                    searchBar
                    NavigationLink { ProfileView() } label: {
                        ProfilePhoto(profile: AppState.shared.profile, size: 44)
                            .frame(width: 48, height: 48)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("Profiel")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
            }
            .sheet(isPresented: $isShowingFilters) {
                FiltersView(filters: $search.filters, search: search)
                    .presentationDragIndicator(.visible)
            }
            .tint(.textPrimary)
            .onAppear { search.setJobs(store.jobs, userId: userId) }
            .onChange(of: store.jobs) { search.setJobs(store.jobs, userId: userId) }
            .onChange(of: userId) { search.setJobs(store.jobs, userId: userId) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if store.isLoading && store.jobs.isEmpty {
            ProgressView("Klussen laden…")
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
        } else if let error = store.errorMessage, store.jobs.isEmpty {
            ContentUnavailableView("De klussen konden niet worden geladen", systemImage: "wifi.exclamationmark",
                                   description: Text(error))
        } else if search.results.isEmpty {
            ContentUnavailableView {
                Label("Geen klussen gevonden", systemImage: "magnifyingglass")
            } description: {
                Text("Probeer een andere zoekterm, pas je filters aan of vergroot de afstand.")
            } actions: {
                Button("Wis zoekopdracht") {
                    search.query = ""
                    search.filters = JobFilters()
                }
                .tint(.brandGreen)
            }
        } else {
            LazyVStack(spacing: 0) {
                ForEach(search.results) { job in
                    VStack(alignment: .leading, spacing: 0) {
                        NavigationLink {
                            JobDetailView(jobId: job.id, fallback: job, searchLocation: search.location)
                        } label: {
                            JobRow(job: job)
                        }
                        .buttonStyle(.plain)
                        JobRowSummary(job: job)
                    }
                    Divider().overlay(Color.linen)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Color.textSecondary)
                .accessibilityHidden(true)

            TextField("Zoek een klus", text: $search.query)
                .focused($isSearchFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit { isSearchFocused = false }
                .accessibilityLabel("Zoek een klus")

            if !search.query.isEmpty {
                Button {
                    search.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zoekterm wissen")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, search.query.isEmpty ? 16 : 4)
        .frame(minHeight: 48)
        .glassEffect(.regular, in: .capsule)
    }

    private var locationMenu: some View {
        Menu {
            Picker("Afstand", selection: $search.filters.radiusKm) {
                ForEach(JobFilters.radii, id: \.self) { km in
                    Text(JobFilters.radiusLabel(km)).tag(km)
                }
            }
            Button("Gebruik mijn locatie", systemImage: "location") { useCurrentLocation() }
            Button("Plaats of postcode wijzigen", systemImage: "mappin.and.ellipse") { isShowingFilters = true }
        } label: {
            HStack(spacing: 6) {
                if isLocating {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.brandGreen)
                }
                Text(search.filters.locationLabel)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.textPrimary)
            .frame(minHeight: 32)
        }
    }

    private var resultsHeader: some View {
        HStack(spacing: 18) {
            Text(jobsLabel(search.results.count))
                .fontWeight(.semibold)
            Spacer(minLength: 0)
            Menu {
                Picker("Sorteren", selection: $search.sortOrder) {
                    ForEach(JobSortOrder.allCases) { order in Text(order.rawValue).tag(order) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(search.sortOrder.rawValue)
                    Image(systemName: "chevron.down").font(.caption2)
                }
            }
            Button { isShowingFilters = true } label: {
                Label(search.filters.refinementCount > 0 ? "Filters (\(search.filters.refinementCount))" : "Filters",
                      systemImage: "slider.horizontal.3")
            }
            .accessibilityLabel("Filters")
        }
        .font(.subheadline)
        .foregroundStyle(Color.textPrimary)
        .padding(.horizontal, 20)
        .padding(.top, 16)
    }

    private func useCurrentLocation() {
        isLocating = true
        Task {
            defer { isLocating = false }
            if let postcode = await LocationService.currentPostalCode() {
                search.filters.place = postcode
            } else {
                AppState.shared.show("Je locatie kon niet worden bepaald. Vul je postcode zelf in.",
                                     icon: "location.slash", style: .info)
            }
        }
    }
}

#Preview { HomeView() }
