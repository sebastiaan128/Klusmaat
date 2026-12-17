import FirebaseAuth
import SwiftUI

struct JobRow: View {
    let job: Job
    var status: String? = nil
    var highlighted = false
    var localPhoto: UIImage? = nil

    private var activity: JobActivity { .shared }
    private var isOwn: Bool { activity.owns(job) }
    private var helpedByYou: Bool { job.helperId != nil && job.helperId == Auth.auth().currentUser?.uid }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            photo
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
    private var photo: some View {
        if let localPhoto {
            Image(uiImage: localPhoto).resizable().scaledToFill()
        } else {
            JobPhoto(url: job.imageURLs.first, icon: job.icon, maxPoints: 110, showsLabel: true)
        }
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

#Preview {
    JobRow(job: Job(id: "1", title: "Heg snoeien", description: "Zes meter heg.", type: .garden,
                    subcategory: "pruning", city: "Utrecht", price: 40, createdAt: .now))
        .padding()
}
