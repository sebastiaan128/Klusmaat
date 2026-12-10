import FirebaseAuth
import SwiftUI

struct JobRow: View {
    let job: Job
    var status: String? = nil
    var highlighted = false

    private var activity: JobActivity { .shared }
    private var isOwn: Bool { activity.owns(job) }
    private var helpedByYou: Bool { job.helperId != nil && job.helperId == Auth.auth().currentUser?.uid }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            JobPhoto(url: job.imageURLs.first, icon: job.icon, maxPoints: 110, showsLabel: true)
                .frame(width: 110, height: 110)
                .clipShape(.rect(cornerRadius: 12))
                .overlay(alignment: .topLeading) { badge }

            VStack(alignment: .leading, spacing: 4) {
                Text(job.title)
                    .font(.headline)
                    .lineLimit(2)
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
        Text([JobFormat.distance(job.distanceKm).map { "\(job.city) · \($0)" } ?? job.city,
              job.subcategoryLabel ?? job.type?.shortLabel]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
            .font(.footnote)
            .foregroundStyle(Color.textSecondary)
            .lineLimit(1)
    }
}

struct JobRowSummary: View {
    let job: Job
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(job.shortSummary)
                .font(.subheadline)
                .foregroundStyle(Color.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if !job.remainingDescription.isEmpty {
                if isExpanded {
                    Text(job.remainingDescription)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Button {
                    withAnimation(.smooth(duration: 0.35)) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "Minder tonen" : "Lees meer")
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brandGreen)
                    .padding(.vertical, 4)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint(isExpanded ? "Verbergt de rest van de omschrijving" : "Toont de hele omschrijving")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 12)
        .clipped()
        .opacity(job.status == .closed ? 0.6 : 1)
    }
}

#Preview {
    JobRow(job: Job(id: "1", title: "Heg snoeien", description: "Zes meter heg.", type: .garden,
                    subcategory: "pruning", city: "Utrecht", price: 40, createdAt: .now))
        .padding()
}
