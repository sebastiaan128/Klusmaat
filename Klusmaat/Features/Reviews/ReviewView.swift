import FirebaseAuth
import FirebaseFirestore
import SwiftUI

// Reviews schrijven, gelijk aan src/firebase/reviews.js op web.
enum ReviewService {
    static let maxWords = 100
    static let reviewDays = 3.0

    static func role(in job: Job, userId: String) -> String? {
        if job.requesterId == userId { return "requester" }
        if job.helperId == userId { return "helper" }
        return nil
    }

    static func isPeriodOver(_ closedAt: Date?, now: Date = .now) -> Bool {
        guard let closedAt else { return false }
        return now > closedAt.addingTimeInterval(reviewDays * 24 * 60 * 60)
    }

    // Alleen bij een afgeronde klus met een helper, binnen 3 dagen na afronden.
    static func canReview(_ job: Job, userId: String, now: Date = .now) -> Bool {
        role(in: job, userId: userId) != nil && job.status == .closed && job.helperId != nil
            && job.closedAt != nil && !isPeriodOver(job.closedAt, now: now)
    }

    static func countWords(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    static func hasWritten(jobId: String, role: String) async -> Bool {
        let snapshot = try? await Firestore.firestore().collection("reviews").document("\(jobId)_\(role)").getDocument()
        return snapshot?.exists == true
    }

    static func submit(job: Job, role: String, reviewerId: String, first: Double, second: Double, text: String) async throws {
        let revieweeId = role == "requester" ? (job.helperId ?? "") : job.requesterId
        try await Firestore.firestore().collection("reviews").document("\(job.id)_\(role)").setData([
            "job_id": job.id,
            "reviewer_id": reviewerId,
            "reviewee_id": revieweeId,
            "reviewer_role": role,
            "first_score": first,
            "second_score": second,
            "rating": (first + second) / 2,
            "text": text.trimmingCharacters(in: .whitespacesAndNewlines),
            "created_at": FieldValue.serverTimestamp(),
        ])
    }

    static func questions(for role: String) -> [String] {
        role == "requester"
            ? ["Ben je tevreden met de hulp die je ontving?", "Kwam de klusser gemaakte afspraken na?"]
            : ["Wat vond je van de klusafspraak?", "Kwam de klusplaatser gemaakte afspraken na?"]
    }
}

struct ReviewView: View {
    let job: Job
    @Environment(\.dismiss) private var dismiss
    @State private var first: Double = 0
    @State private var second: Double = 0
    @State private var text = ""
    @State private var isSending = false
    @State private var alreadyWritten = false
    @State private var errorMessage: String?

    private var userId: String { AppState.shared.isSignedIn ? (Auth.auth().currentUser?.uid ?? "") : "" }
    private var role: String? { ReviewService.role(in: job, userId: userId) }
    private var wordCount: Int { ReviewService.countWords(text) }
    private var average: Double { first > 0 && second > 0 ? (((first + second) / 2) * 2).rounded() / 2 : 0 }
    private var canSend: Bool { first > 0 && second > 0 && wordCount <= ReviewService.maxWords && !isSending }

    private var otherName: String {
        let otherId = role == "requester" ? job.helperId : job.requesterId
        return UserDirectory.shared.profile(otherId)?.firstName ?? (role == "requester" ? "de klusser" : "de klusplaatser")
    }

    var body: some View {
        Form {
            if let message = blockedMessage {
                Section { Text(message) }
            } else if let role {
                Section {
                    Text("Hoe ging ‘\(job.title)’ met \(otherName)?")
                }
                let questions = ReviewService.questions(for: role)
                Section(questions[0]) { StarPicker(score: $first) }
                Section(questions[1]) { StarPicker(score: $second) }
                Section {
                    Text(average > 0
                         ? "Gemiddeld \(average.formatted(.number.locale(JobFormat.locale))) van 5 sterren"
                         : "Beantwoord beide vragen om je gemiddelde te zien")
                        .foregroundStyle(Color.textSecondary)
                }
                Section {
                    TextField("Opmerking (optioneel)", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                } footer: {
                    Text("\(wordCount) / \(ReviewService.maxWords) woorden")
                        .foregroundStyle(wordCount > ReviewService.maxWords ? .red : Color.textSecondary)
                }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(.red) }
                }
                Section {
                    Button(isSending ? "Versturen…" : "Versturen", action: send)
                        .disabled(!canSend)
                }
            }
        }
        .navigationTitle("Schrijf een review")
        .navigationBarTitleDisplayMode(.inline)
        .tint(.brandGreen)
        .task {
            if let role { alreadyWritten = await ReviewService.hasWritten(jobId: job.id, role: role) }
        }
    }

    // Dezelfde meldingen als op de reviewpagina van web.
    private var blockedMessage: String? {
        if role == nil { return "Je kunt voor deze klus geen review schrijven." }
        if job.status != .closed { return "Deze klus is nog niet afgerond." }
        if alreadyWritten { return "Je hebt voor deze klus al een review geschreven." }
        if ReviewService.isPeriodOver(job.closedAt) {
            return "Reviewtermijn verlopen. Je kunt voor deze klus geen review meer schrijven."
        }
        return nil
    }

    private func send() {
        guard let role else { return }
        isSending = true
        errorMessage = nil
        Task {
            defer { isSending = false }
            do {
                try await ReviewService.submit(job: job, role: role, reviewerId: userId,
                                               first: first, second: second, text: text)
                AppState.shared.show("Je review is verstuurd", icon: "star.fill")
                dismiss()
            } catch {
                errorMessage = "Versturen is niet gelukt. Probeer het opnieuw."
            }
        }
    }
}

// Sterren kiezen in halve stappen: tik nog een keer op dezelfde ster voor een halve.
private struct StarPicker: View {
    @Binding var score: Double

    var body: some View {
        HStack(spacing: 10) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    let value = Double(star)
                    score = score == value ? value - 0.5 : value
                } label: {
                    Image(systemName: score >= Double(star) ? "star.fill"
                          : score >= Double(star) - 0.5 ? "star.leadinghalf.filled" : "star")
                        .font(.title2)
                        .foregroundStyle(Color.accentOrange)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .accessibilityElement()
        .accessibilityLabel("Sterren")
        .accessibilityValue(score == 0 ? "Nog geen sterren gekozen" : "\(score.formatted()) van 5")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: score = min(5, score + 0.5)
            case .decrement: score = max(0.5, score - 0.5)
            @unknown default: break
            }
        }
    }
}
