import FirebaseAuth
import SwiftUI

struct JobDetailView: View {
    let jobId: String
    var fallback: Job?
    var searchLocation: Place?

    private let activity = JobActivity.shared
    private let store = JobStore.shared
    @State private var isShowingOffer = false
    @State private var isShowingWithdrawal = false
    @State private var isShowingStatus = false
    @State private var isDescriptionExpanded = false
    @State private var confirmation: OwnerAction?
    @State private var isWorking = false

    private var userId: String? { AppState.shared.isSignedIn ? Auth.auth().currentUser?.uid : nil }

    private var job: Job? {
        guard var job = store.job(id: jobId) ?? fallback else { return nil }
        job.distanceKm = searchLocation?.distanceKm(toLatitude: job.latitude, longitude: job.longitude)
        return job
    }

    var body: some View {
        Group {
            if let job, canSee(job, userId: userId) {
                detail(job)
            } else {
                ContentUnavailableView("Klus niet beschikbaar", systemImage: "eye.slash",
                                       description: Text("Deze klus is afgerond of verwijderd."))
            }
        }
        .background(Color.paper)
        .toolbarVisibility(.hidden, for: .tabBar)
        .onAppear { AppState.shared.isTabBarHidden = true }
        .onDisappear { AppState.shared.isTabBarHidden = false }
    }

    private func detail(_ job: Job) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                PhotoGallery(job: job)
                    .frame(height: 350)
                content(job)
            }
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                ToastOverlay()
                if job.status == .open { actionBar(job) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
        .toolbar { toolbar(job) }
        .sheet(isPresented: $isShowingOffer) {
            OfferHelpView(job: job, posterFirstName: UserDirectory.shared.profile(job.requesterId)?.firstName)
                .presentationDetents([.medium, .large])
        }
        .alert(job.status.label, isPresented: $isShowingStatus) {
            Button("OK") {}
        } message: {
            Text(job.status.explanation)
        }
        .confirmationDialog(confirmation?.question ?? "", isPresented: isConfirming, titleVisibility: .visible,
                            presenting: confirmation) { action in
            Button(action.title, role: action == .finish ? nil : .destructive) { perform(action, on: job) }
            Button("Annuleren", role: .cancel) {}
        } message: { action in
            Text(action.message)
        }
        .tint(.textPrimary)
    }

    @ToolbarContentBuilder
    private func toolbar(_ job: Job) -> some ToolbarContent {
        let isSaved = activity.savedIDs.contains(job.id)
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                withAnimation(.snappy) { activity.toggleSaved(job) }
                AppState.shared.show(isSaved ? "Klus niet meer bewaard" : "Klus bewaard",
                                     icon: isSaved ? "heart.slash" : "heart.fill",
                                     style: isSaved ? .info : .success)
            } label: {
                Image(systemName: isSaved ? "heart.fill" : "heart")
                    .foregroundStyle(isSaved ? Color.brandGreen : Color.textPrimary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(isSaved ? "Niet meer bewaren" : "Bewaren")
            ShareLink(item: URL(string: "https://klusmaat-3f614.web.app/job/\(job.id)")!,
                      subject: Text(job.title),
                      message: Text([job.title, JobFormat.listPrice(job, isOwn: false), job.city]
                        .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Klus delen")
        }
    }

    private func content(_ job: Job) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            if activity.offeredIDs.contains(job.id) && job.status == .open { helpingBanner(job) }
            if activity.owns(job) && JobService.shouldAskIfFinished(job) { finishedQuestion(job) }

            VStack(alignment: .leading, spacing: 8) {
                Button { isShowingStatus = true } label: {
                    Label(job.status.label, systemImage: "info.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(job.status == .open ? Color.brandGreen : Color.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.sage.opacity(0.35), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Uitleg over de status")
                Text(job.title)
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if let createdAt = job.createdAt {
                    Text("Geplaatst op \(JobFormat.longDate(createdAt)) · \(JobFormat.postedAgo(createdAt))")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
            }

            pills(job)
            requirements(job)

            VStack(alignment: .leading, spacing: 6) {
                Text("In het kort")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(Color.brandGreen)
                Text(job.shortSummary)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.sage.opacity(0.3), in: .rect(cornerRadius: 16))
            .accessibilityElement(children: .combine)

            if hasMoreDescription(job) {
                VStack(alignment: .leading, spacing: 12) {
                    Button {
                        withAnimation(.smooth(duration: 0.35)) { isDescriptionExpanded.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(isDescriptionExpanded ? "Minder tonen" : "Lees meer")
                            Image(systemName: "chevron.down")
                                .rotationEffect(.degrees(isDescriptionExpanded ? 180 : 0))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.brandGreen)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(isDescriptionExpanded ? "Verbergt de volledige omschrijving" : "Toont de volledige omschrijving")

                    if isDescriptionExpanded {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Omschrijving").font(.headline)
                            Text(job.description)
                                .font(.body)
                                .foregroundStyle(Color.textSecondary)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
            }

            HStack(spacing: 0) {
                fact(value: JobFormat.distance(job.distanceKm) ?? job.city, caption: job.distanceKm == nil ? "Plaats" : "Afstand")
                Divider()
                fact(value: job.dateLabel, caption: "Wanneer").padding(.leading, 14)
                Divider()
                fact(value: job.duration?.label ?? "Niet opgegeven", caption: "Duur").padding(.leading, 14)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 12)
            .overlay(alignment: .top) { Divider() }
            .overlay(alignment: .bottom) { Divider() }

            if job.status != .open, let price = JobFormat.price(job.price) {
                LabeledContent(activity.owns(job) ? "Jij betaalt" : "Jij verdient", value: price)
                    .font(.headline)
            }

            PosterSection(job: job)

            Text("Het exacte adres wordt niet openbaar getoond. Je ziet alleen de plaats.")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)

            ownerActions(job)
            reviewPrompt(job)
            similarJobs(job)
        }
        .foregroundStyle(Color.textPrimary)
        .padding(20)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hasMoreDescription(_ job: Job) -> Bool {
        job.description.trimmingCharacters(in: .whitespacesAndNewlines) != job.shortSummary
    }

    private func pills(_ job: Job) -> some View {
        let distance = JobFormat.distance(job.distanceKm)
        let items: [(String, String)] = [
            job.city.isEmpty ? nil : ("mappin", distance.map { "\(job.city) · \($0)" } ?? job.city),
            job.setting.map { ($0.icon, $0.label) },
            job.type.map { ("tag", $0.label) },
            job.subcategoryLabel.map { ("tag", $0) },
        ].compactMap { $0 }
        return FlowLayout(spacing: 8) {
            ForEach(items, id: \.1) { icon, text in
                Label(text, systemImage: icon)
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.oat.opacity(0.6), in: .capsule)
            }
        }
    }

    @ViewBuilder
    private func requirements(_ job: Job) -> some View {
        if job.toolsLabel != nil || job.wasteRemoved {
            VStack(alignment: .leading, spacing: 8) {
                if let tools = job.toolsLabel {
                    requirement(tools, icon: job.toolsIcon, positive: job.toolsProvided == true)
                }
                if job.wasteRemoved {
                    requirement("Afval wordt afgevoerd", icon: "trash.fill", positive: true)
                }
            }
        }
    }

    private func helpingBanner(_ job: Job) -> some View {
        Button { AppState.shared.openMyJobs(.helping) } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.brandGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Je hebt hulp aangeboden").font(.subheadline.weight(.semibold))
                    Text("Wacht op antwoord van de klusplaatser. Bekijk het bij Mijn klussen.")
                        .font(.footnote)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
            }
            .padding(14)
            .background(Color.sage.opacity(0.35), in: .rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opent Mijn klussen")
    }

    private func finishedQuestion(_ job: Job) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Is de klus klaar?").font(.headline)
            Text("Je helper is al meer dan een dag bezig. Rond de klus af als alles klaar is.")
                .font(.footnote)
                .foregroundStyle(Color.textSecondary)
            Button("Klus afronden") { confirmation = .finish }
                .buttonStyle(.borderedProminent)
                .tint(.brandGreen)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.sage.opacity(0.35), in: .rect(cornerRadius: 16))
    }

    @ViewBuilder
    private func ownerActions(_ job: Job) -> some View {
        let actions: [OwnerAction] = [
            JobService.canFinish(job, userId: userId) ? .finish : nil,
            JobService.canRemove(job, userId: userId) ? .remove : nil,
            JobService.canCancel(job, userId: userId) ? .cancel : nil,
        ].compactMap { $0 }
        if !actions.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Jouw klus").font(.headline)
                ForEach(actions, id: \.self) { action in
                    Button(action.title, role: action == .finish ? nil : .destructive) { confirmation = action }
                        .buttonStyle(.bordered)
                        .disabled(isWorking)
                }
            }
        }
    }

    @ViewBuilder
    private func reviewPrompt(_ job: Job) -> some View {
        if let userId, ReviewService.canReview(job, userId: userId) {
            NavigationLink {
                ReviewView(job: job)
            } label: {
                Label("Schrijf een review", systemImage: "star.bubble")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.brandGreen)
        }
    }

    @ViewBuilder
    private func similarJobs(_ job: Job) -> some View {
        let similar = Array(JobSortOrder.newest.sort(store.jobs.filter {
            $0.id != job.id && $0.type == job.type && canSee($0, userId: userId)
        }).prefix(3))
        if !similar.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Bekijk ook deze klussen").font(.headline)
                Text("Vergelijkbare klussen").font(.footnote).foregroundStyle(Color.textSecondary)
                ForEach(similar) { item in
                    NavigationLink {
                        JobDetailView(jobId: item.id, fallback: item, searchLocation: searchLocation)
                    } label: {
                        JobRow(job: item)
                    }
                    .buttonStyle(.plain)
                    Divider().overlay(Color.linen)
                }
            }
        }
    }

    private func requirement(_ text: String, icon: String, positive: Bool) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(positive ? Color.brandGreen : Color.accentOrange)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background((positive ? Color.sage : Color.accentOrange).opacity(positive ? 0.35 : 0.14), in: .capsule)
    }

    private func fact(value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(caption).font(.caption).foregroundStyle(Color.textSecondary)
            Text(value).font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func actionBar(_ job: Job) -> some View {
        HStack(spacing: 12) {
            if let price = JobFormat.price(job.price) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(activity.owns(job) ? "Jij betaalt" : "Jij verdient")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                    Text(price).font(.title3.bold())
                }
                .padding(.leading, 12)
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
            if activity.owns(job) {
                Text("Je eigen klus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
                    .padding(12)
            } else if activity.offeredIDs.contains(job.id) {
                Button("Aanbod intrekken") { isShowingWithdrawal = true }
                    .font(.headline)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 10)
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.textPrimary)
                    .confirmationDialog("Je hulpaanbod intrekken?", isPresented: $isShowingWithdrawal,
                                        titleVisibility: .visible) {
                        Button("Aanbod intrekken", role: .destructive) {
                            activity.withdrawHelp(for: job)
                            AppState.shared.show("Je hulpaanbod is ingetrokken", icon: "arrow.uturn.backward.circle.fill",
                                                 style: .info)
                        }
                    }
            } else {
                Button {
                    if AppState.shared.isSignedIn {
                        isShowingOffer = true
                    } else {
                        AppState.shared.selectedTab = .profile
                        AppState.shared.show("Log in om te reageren", icon: "person.crop.circle", style: .info)
                    }
                } label: {
                    Label("Ik wil helpen", systemImage: "hand.raised.fill")
                        .font(.headline)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.glassProminent)
                .tint(.brandGreen)
                .foregroundStyle(.white)
                .accessibilityHint(JobFormat.price(job.price).map { "Bied je hulp aan en verdien \($0)" }
                    ?? "Bied je hulp aan")
            }
        }
        .foregroundStyle(Color.textPrimary)
        .padding(10)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var isConfirming: Binding<Bool> {
        Binding { confirmation != nil } set: { if !$0 { confirmation = nil } }
    }

    private func perform(_ action: OwnerAction, on job: Job) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                switch action {
                case .finish: try await JobService.finish(job)
                case .cancel: try await JobService.cancel(job)
                case .remove: try await JobService.remove(job)
                }
                AppState.shared.show(action.done, icon: "checkmark.circle.fill")
            } catch {
                AppState.shared.show("Dat is niet gelukt. Probeer het opnieuw.", icon: "exclamationmark.triangle.fill",
                                     style: .info)
            }
        }
    }

    enum OwnerAction: Hashable {
        case finish, cancel, remove

        var title: String {
            switch self {
            case .finish: "Klus afronden"
            case .cancel: "Klus annuleren"
            case .remove: "Klus verwijderen"
            }
        }

        var question: String {
            switch self {
            case .finish: "Is de klus klaar?"
            case .cancel: "Klus annuleren?"
            case .remove: "Klus verwijderen?"
            }
        }

        var message: String {
            switch self {
            case .finish: "Daarna kunnen jij en je helper een review schrijven, tot 3 dagen na afronden."
            case .cancel: "De klus wordt afgesloten en je helper vervalt."
            case .remove: "De klus is daarna niet meer zichtbaar voor anderen."
            }
        }

        var done: String {
            switch self {
            case .finish: "De klus is afgerond"
            case .cancel: "De klus is geannuleerd"
            case .remove: "De klus is verwijderd"
            }
        }
    }
}

private struct PosterSection: View {
    let job: Job

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Geplaatst door").font(.headline)
            if AppState.shared.isSignedIn {
                signedIn
            } else {
                HStack(spacing: 12) {
                    avatar(initials: "?", url: nil)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Onbekende gebruiker").font(.headline)
                        Text("Log in om alle details over deze klus en de klusplaatser te kunnen zien.")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                Button("Inloggen") { AppState.shared.selectedTab = .profile }
                    .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 14)
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
    }

    @ViewBuilder
    private var signedIn: some View {
        if let profile = UserDirectory.shared.profile(job.requesterId) {
            NavigationLink {
                PublicProfileView(userId: job.requesterId)
            } label: {
                HStack(spacing: 12) {
                    avatar(initials: profile.initials, url: profile.photoURL)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(profile.name.isEmpty ? "Onbekende gebruiker" : profile.name).font(.headline)
                        Label(job.city.isEmpty ? profile.city : job.city, systemImage: "mappin")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                        Label(profile.ratingText, systemImage: "star.fill")
                            .font(.footnote)
                            .foregroundStyle(Color.textSecondary)
                    }
                    Spacer(minLength: 0)
                    Text("Bekijk profiel")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.brandGreen)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else {
            Text("Profiel laden…").font(.footnote).foregroundStyle(Color.textSecondary)
        }
    }

    private func avatar(initials: String, url: URL?) -> some View {
        Color.oat
            .overlay {
                if let url {
                    JobImage(url: url, maxPoints: 44) { Text(initials).font(.headline) }
                } else {
                    Text(initials).font(.headline)
                }
            }
            .foregroundStyle(Color.coffee)
            .frame(width: 44, height: 44)
            .clipShape(.circle)
            .accessibilityHidden(true)
    }
}

private struct OfferHelpView: View {
    let job: Job
    let posterFirstName: String?
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    private static let limit = 2000

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Vertel kort wie je bent en wanneer je kunt helpen.", text: $message, axis: .vertical)
                        .lineLimit(5...10)
                        .onChange(of: message) {
                            if message.count > Self.limit { message = String(message.prefix(Self.limit)) }
                        }
                } header: {
                    Text("Je bericht aan \(posterFirstName.flatMap { $0.isEmpty ? nil : $0 } ?? "de klusplaatser")")
                } footer: {
                    Text("\(message.count) / \(Self.limit)")
                }
                if let price = JobFormat.price(job.price) {
                    Section {
                        Text("Je verdient \(price) als je de klus doet.")
                    }
                }
            }
            .navigationTitle("Reageer op deze klus")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuleren") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Versturen") {
                        JobActivity.shared.offerHelp(for: job, message: message)
                        AppState.shared.show("Je helpt mee met ‘\(job.title)’", icon: "hand.thumbsup.fill",
                                             destination: .helping)
                        dismiss()
                    }
                    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .tint(.brandGreen)
    }
}

private struct PhotoGallery: View {
    let job: Job
    @State private var currentIndex = 0

    var body: some View {
        GeometryReader { geometry in
            Group {
                if job.imageURLs.isEmpty {
                    JobPhoto(url: nil, icon: job.icon, maxPoints: geometry.size.width, showsLabel: true)
                } else {
                    TabView(selection: $currentIndex) {
                        ForEach(job.imageURLs.indices, id: \.self) { index in
                            JobPhoto(url: job.imageURLs[index], icon: job.icon, maxPoints: geometry.size.width)
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                                .tag(index)
                                .accessibilityLabel("Foto \(index + 1) van \(job.imageURLs.count)")
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if job.imageURLs.count > 1 {
                    Text("\(currentIndex + 1)/\(job.imageURLs.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.45), in: .capsule)
                        .padding(16)
                }
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        rows(for: subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, point) in rows(for: subviews, width: bounds.width).points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return (points, CGSize(width: maxX, height: y + rowHeight))
    }
}
