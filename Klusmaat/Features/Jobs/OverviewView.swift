import FirebaseAuth
import SwiftUI

// Mijn klussen: wat je hebt geplaatst, waar je helpt en wat je hebt bewaard.
struct OverviewView: View {
    private let activity = JobActivity.shared
    private let store = JobStore.shared
    @Bindable private var state = AppState.shared

    private var section: MyJobsSection { state.myJobsSection }

    private var jobs: [Job] {
        switch section {
        case .posted: activity.myJobs(in: store.jobs)
        case .helping: activity.helpingJobs(in: store.jobs)
        case .saved: activity.savedJobs(in: store.jobs)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mijn klussen", selection: $state.myJobsSection) {
                    ForEach(MyJobsSection.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 4)

                if !state.isSignedIn && section != .saved {
                    ContentUnavailableView {
                        Label("Log in om je klussen te zien", systemImage: "person.crop.circle")
                    } description: {
                        Text("Met een account plaats je klussen en reageer je op klussen in je buurt.")
                    } actions: {
                        Button("Inloggen") { state.selectedTab = .profile }
                            .buttonStyle(.borderedProminent)
                            .tint(.brandGreen)
                    }
                    .frame(maxHeight: .infinity)
                } else if jobs.isEmpty {
                    empty.frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(jobs) { job in
                                NavigationLink { JobDetailView(jobId: job.id, fallback: job) } label: {
                                    JobRow(job: job, status: status(for: job), highlighted: section == .helping)
                                }
                                .buttonStyle(.plain)
                                Divider().overlay(Color.linen)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .background(Color.paper)
            .toastArea()
            .navigationTitle("Mijn klussen")
            .tint(.brandGreen)
        }
    }

    private var empty: some View {
        ContentUnavailableView {
            switch section {
            case .posted: Label("Nog geen klussen geplaatst", systemImage: "list.bullet.clipboard")
            case .helping: Label("Je helpt nog niet mee", systemImage: "hand.raised")
            case .saved: Label("Nog niets bewaard", systemImage: "heart")
            }
        } description: {
            switch section {
            case .posted: Text("Klussen die je plaatst, zie je hier terug.")
            case .helping: Text("Bied je hulp aan bij een klus in je buurt. Je vindt je aanbod hier terug.")
            case .saved: Text("Tik op het hartje bij een klus om hem hier te bewaren.")
            }
        } actions: {
            if section == .posted {
                Button("Plaats een klus") { state.isShowingPost = true }
                    .buttonStyle(.borderedProminent)
                    .tint(.brandGreen)
            }
        }
    }

    private func status(for job: Job) -> String {
        switch section {
        case .posted, .saved:
            return job.status.label
        case .helping:
            if job.helperId == Auth.auth().currentUser?.uid {
                return job.status == .closed ? "Afgerond · door jou geholpen" : "● Je bent gekozen als helper"
            }
            return job.status == .open ? "● Wacht op antwoord van de klusplaatser" : "Niet meer beschikbaar"
        }
    }
}

#Preview { OverviewView() }
