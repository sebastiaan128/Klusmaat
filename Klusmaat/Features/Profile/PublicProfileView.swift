import SwiftUI

// Profiel van een andere gebruiker, met sterren, reviews en open klussen.
struct PublicProfileView: View {
    let userId: String
    private let directory = UserDirectory.shared

    var body: some View {
        Group {
            if let profile = directory.profile(userId) {
                List {
                    Section {
                        VStack(spacing: 8) {
                            Color.oat
                                .overlay {
                                    if let url = profile.photoURL {
                                        JobImage(url: url, maxPoints: 88) { Text(profile.initials) }
                                    } else {
                                        Text(profile.initials)
                                    }
                                }
                                .font(.title.bold())
                                .foregroundStyle(Color.coffee)
                                .frame(width: 88, height: 88)
                                .clipShape(.circle)
                            Text(profile.name.isEmpty ? "Onbekende gebruiker" : profile.name).font(.title2.bold())
                            if !profile.username.isEmpty {
                                Text("@\(profile.username)").foregroundStyle(Color.textSecondary)
                            }
                            Text([profile.city.isEmpty ? "Woonplaats niet ingevuld" : profile.city,
                                  profile.memberSince.map { "Lid sinds \($0.formatted(.dateTime.month(.wide).year().locale(JobFormat.locale)))" }]
                                .compactMap { $0 }.joined(separator: " · "))
                                .font(.subheadline)
                                .foregroundStyle(Color.textSecondary)
                            Label(profile.ratingText, systemImage: "star.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                    }

                    if !profile.about.isEmpty {
                        Section("Over mij") { Text(profile.about) }
                    }

                    Section("Reviews") {
                        if profile.reviews.isEmpty {
                            Text("Geen reviews beschikbaar").foregroundStyle(Color.textSecondary)
                        }
                        ForEach(profile.reviews) { review in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(review.reviewerName ?? "Onbekende gebruiker").font(.headline)
                                    Spacer()
                                    Label(review.rating.formatted(.number.locale(JobFormat.locale)), systemImage: "star.fill")
                                        .font(.subheadline)
                                }
                                Text(review.reviewerRole == "requester" ? "Als klusser" : "Als klusplaatser")
                                    .font(.caption)
                                    .foregroundStyle(Color.textSecondary)
                                if !review.text.isEmpty { Text(review.text) }
                                if let date = review.createdAt {
                                    Text(JobFormat.longDate(date)).font(.caption).foregroundStyle(Color.textSecondary)
                                }
                            }
                        }
                    }

                    let jobs = JobStore.shared.jobs.filter { $0.requesterId == userId && $0.status == .open }
                    if !jobs.isEmpty {
                        Section("Open klussen") {
                            ForEach(jobs) { job in
                                NavigationLink {
                                    JobDetailView(jobId: job.id, fallback: job)
                                } label: {
                                    JobRow(job: job)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .refreshable { await directory.reload(userId) }
            } else if AppState.shared.isSignedIn {
                ProgressView("Profiel laden…")
            } else {
                ContentUnavailableView("Profiel niet beschikbaar", systemImage: "person.crop.circle.badge.questionmark",
                                       description: Text("Log in om profielen te bekijken."))
            }
        }
        .background(Color.paper)
        .navigationTitle("Profiel")
        .navigationBarTitleDisplayMode(.inline)
    }
}
