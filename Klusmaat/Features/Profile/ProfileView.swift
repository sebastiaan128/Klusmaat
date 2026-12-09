import FirebaseAuth
import FirebaseFirestore
import SwiftUI

struct ProfileView: View {
    @State private var profile = ProfileDetails()
    @State private var stats = ProfileStats()
    @State private var isLoading = true
    @State private var listener: ListenerRegistration?
    @State private var isConfirmingSignOut = false

    var body: some View {
        Group {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.paper)
            } else {
                content
            }
        }
        .onAppear(perform: startListening)
        .onDisappear { listener?.remove() }
        .task { await loadStats() }
    }

    private var content: some View {
        ProfilePage {
            VStack(alignment: .leading, spacing: 28) {
                header
                statistics
                about
                personalDetails
                links
                reviews

                Button { isConfirmingSignOut = true } label: {
                    Label("Uitloggen", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.glass)
            }
            .padding(.bottom, 16)
        }
        .toastArea()
        .confirmationDialog("Weet je zeker dat je wilt uitloggen?", isPresented: $isConfirmingSignOut,
                            titleVisibility: .visible) {
            Button("Uitloggen", role: .destructive, action: signOut)
            Button("Annuleren", role: .cancel) {}
        }
        .navigationTitle("Profiel")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { EditProfileView(profile: profile) } label: {
                    Image(systemName: "pencil")
                }
                .accessibilityLabel("Gegevens bewerken")
            }
        }
    }

    private func startListening() {
        guard let user = Auth.auth().currentUser else { return }
        listener?.remove()
        listener = ProfileService().listenToProfile(uid: user.uid) { loaded, error in
            profile = loaded
            isLoading = false
            if let error {
                AppState.shared.show(error, icon: "exclamationmark.triangle.fill", style: .info)
            }
        }
    }

    private func loadStats() async {
        guard let user = Auth.auth().currentUser else { return }
        stats = await ProfileService().loadStats(uid: user.uid)
    }

    private func signOut() {
        if let error = AuthService().signOut() {
            AppState.shared.show(error, icon: "exclamationmark.triangle.fill", style: .info)
        } else {
            AppState.shared.show("Je bent uitgelogd", icon: "rectangle.portrait.and.arrow.right", style: .info)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            ProfilePhoto(profile: profile)

            VStack(alignment: .leading, spacing: 6) {
                Text(profile.name.isEmpty ? "Nieuw profiel" : profile.name)
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if !profile.username.isEmpty {
                    Text("@\(profile.username)")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                if !profile.city.isEmpty {
                    Label(profile.city, systemImage: "mappin.and.ellipse")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                Text("Lid sinds \(profile.memberSince.formatted(.dateTime.month(.wide).year()))")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)

                Label(ratingText, systemImage: "star.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.brandGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.sage.opacity(0.3), in: .capsule)
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var ratingText: String {
        if stats.reviewCount == 0 { return "Nog geen reviews" }
        let rating = stats.rating.formatted(.number.locale(JobFormat.locale).precision(.fractionLength(1)))
        return "\(rating) · \(stats.reviewCount) \(stats.reviewCount == 1 ? "review" : "reviews")"
    }

    // Dezelfde onderdelen als de tabbladen op het profiel op web.
    private var links: some View {
        VStack(spacing: 0) {
            link("Mijn klussen", icon: "list.bullet.clipboard") { AppState.shared.openMyJobs(.posted) }
            Divider().overlay(Color.linen)
            link("Mijn reacties", icon: "hand.raised") { AppState.shared.openMyJobs(.helping) }
            Divider().overlay(Color.linen)
            link("Bewaarde klussen", icon: "heart") { AppState.shared.openMyJobs(.saved) }
        }
    }

    private func link(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.textSecondary)
            }
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var reviews: some View {
        let reviews = Auth.auth().currentUser.flatMap { UserDirectory.shared.profile($0.uid)?.reviews } ?? []
        VStack(alignment: .leading, spacing: 10) {
            Text("Reviews over mij").font(.headline)
            if reviews.isEmpty {
                Text("Geen reviews beschikbaar").foregroundStyle(Color.textSecondary)
            }
            ForEach(reviews) { review in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(review.reviewerName ?? "Onbekende gebruiker").font(.subheadline.weight(.semibold))
                        Spacer()
                        Label(review.rating.formatted(.number.locale(JobFormat.locale)), systemImage: "star.fill")
                            .font(.subheadline)
                    }
                    if !review.text.isEmpty { Text(review.text).foregroundStyle(Color.textSecondary) }
                }
                .padding(12)
                .background(Color.cream, in: .rect(cornerRadius: 14))
            }
        }
    }

    private var statistics: some View {
        HStack(spacing: 16) {
            statistic(stats.jobsPosted, label: "Klussen geplaatst")
            Rectangle()
                .fill(Color.linen)
                .frame(width: 1, height: 36)
                .accessibilityHidden(true)
            statistic(stats.timesHelped, label: "Keer geholpen")
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .background(Color.cream, in: .rect(cornerRadius: 20))
    }

    private func statistic(_ count: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text(count, format: .number)
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Over mij", accessibilityLabel: "Over mij bewerken")
            Text(profile.about.isEmpty ? "Vertel iets over jezelf." : profile.about)
                .font(.body)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var personalDetails: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeader("Persoonsgegevens", accessibilityLabel: "Persoonsgegevens bewerken")
                .padding(.bottom, 4)
            detail("Naam", value: profile.name, icon: "person")
            Divider().overlay(Color.linen)
            detail("Gebruikersnaam", value: profile.username, icon: "at")
            Divider().overlay(Color.linen)
            detail("E-mailadres", value: Auth.auth().currentUser?.email ?? "", icon: "envelope")
            Divider().overlay(Color.linen)
            detail("Woonplaats", value: profile.city, icon: "mappin.and.ellipse")
        }
    }

    private func sectionHeader(_ title: String, accessibilityLabel: String) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.headline)
            Spacer(minLength: 0)
            NavigationLink { EditProfileView(profile: profile) } label: {
                Image(systemName: "pencil")
                    .font(.subheadline)
                    .foregroundStyle(Color.brandGreen)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)
        }
    }

    private func detail(_ label: String, value: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .foregroundStyle(Color.textSecondary)
                .frame(width: 20)
                .padding(.top, 16)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                Text(value.isEmpty ? "-" : value)
                    .font(.body)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { ProfileView() }
}
