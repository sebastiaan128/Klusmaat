import FirebaseAuth
import SwiftUI

// Een klus in een lijst. Toont dezelfde informatie als de kaart op web (src/components/jobs/Card.jsx).
struct JobRow: View {
    let job: Job
    var status: String? = nil
    var highlighted = false

    private var activity: JobActivity { .shared }
    private var isOwn: Bool { activity.owns(job) }
    private var helpedByYou: Bool { job.helperId != nil && job.helperId == Auth.auth().currentUser?.uid }
    private var poster: PublicProfile? { UserDirectory.shared.profile(job.requesterId) }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            JobPhoto(url: job.imageURLs.first, icon: job.icon, maxPoints: 110, showsLabel: true)
                .frame(width: 110, height: 110)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(alignment: .topLeading) { badge }

            VStack(alignment: .leading, spacing: 4) {
                Text(job.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let price = JobFormat.listPrice(job, isOwn: isOwn) {
                    Text(price)
                        .font(.headline)
                        .foregroundStyle(Color.brandGreen)
                }
                if let status {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(highlighted ? Color.brandGreen : Color.textSecondary)
                } else {
                    details
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
                .frame(width: 16, height: 110)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Color.textPrimary)
        .multilineTextAlignment(.leading)
        .padding(.vertical, 14)
        .opacity(job.status == .closed ? 0.6 : 1)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opent de klusdetails")
    }

    @ViewBuilder
    private var badge: some View {
        if helpedByYou {
            tag("Door jou geholpen", color: .brandGreen)
        } else if job.status != .open {
            tag(job.status.label, color: .textSecondary)
        } else if job.isNew() {
            tag("Nieuw", color: .brandGreen)
        }
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color, in: .capsule)
            .padding(6)
    }

    @ViewBuilder
    private var details: some View {
        Group {
            Text([job.city, JobFormat.distance(job.distanceKm), job.dateLabel]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
            Text([job.typeLabel, job.subcategoryLabel, job.setting?.label, job.duration?.label]
                .compactMap { $0 }.joined(separator: " · "))
            if AppState.shared.isSignedIn, let poster, !poster.name.isEmpty {
                Text("Klus van \(poster.name)")
            }
            if let createdAt = job.createdAt {
                Text("Geplaatst op \(JobFormat.mediumDate(createdAt))")
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.textSecondary)
        .fixedSize(horizontal: false, vertical: true)

        if let tools = job.toolsLabel {
            Label(tools, systemImage: job.toolsIcon)
                .font(.footnote.weight(.medium))
                .foregroundStyle(job.toolsProvided == true ? Color.brandGreen : Color.accentOrange)
        }
    }
}

#Preview {
    JobRow(job: Job(id: "1", title: "Heg snoeien", description: "Zes meter heg.", type: .garden,
                    subcategory: "pruning", city: "Utrecht", price: 40, createdAt: .now))
        .padding()
}
