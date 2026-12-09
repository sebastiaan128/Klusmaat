import FirebaseFirestore
import Foundation
import Observation

struct Review: Identifiable, Hashable {
    let id: String
    let jobId: String
    let reviewerId: String
    let revieweeId: String
    let reviewerRole: String
    let rating: Double
    let text: String
    let createdAt: Date?
    var reviewerName: String?

    init(id: String, data: [String: Any]) {
        self.id = id
        jobId = data["job_id"] as? String ?? ""
        reviewerId = data["reviewer_id"] as? String ?? ""
        revieweeId = data["reviewee_id"] as? String ?? ""
        reviewerRole = data["reviewer_role"] as? String ?? ""
        rating = (data["rating"] as? NSNumber)?.doubleValue ?? 0
        text = data["text"] as? String ?? ""
        createdAt = (data["created_at"] as? Timestamp)?.dateValue()
    }

    // Een review is pas zichtbaar na 3 dagen, of eerder als de ander er ook een heeft geschreven.
    // Zo kan niemand een review terugschrijven als reactie. Gelijk aan isReviewVisible() op web.
    func isVisible(reviewsByReviewee: [Review], now: Date = .now) -> Bool {
        let isOldEnough = createdAt.map { now.timeIntervalSince($0) > 3 * 24 * 60 * 60 } ?? false
        return isOldEnough || reviewsByReviewee.contains { $0.jobId == jobId }
    }

    // Gemiddelde, afgerond op halve sterren, net als getAverageRating() op web.
    static func average(_ reviews: [Review]) -> Double {
        guard !reviews.isEmpty else { return 0 }
        let total = reviews.reduce(0) { $0 + $1.rating }
        return ((total / Double(reviews.count)) * 2).rounded() / 2
    }
}

// Wat iedereen (ingelogd) van een andere gebruiker mag zien.
struct PublicProfile: Identifiable, Hashable {
    let id: String
    var firstName = ""
    var lastNamePrefix = ""
    var lastName = ""
    var username = ""
    var city = ""
    var about = ""
    var photoURL: URL?
    var memberSince: Date?
    var reviews: [Review] = []

    var name: String { JobFormat.fullName(first: firstName, prefix: lastNamePrefix, last: lastName) }
    var rating: Double { Review.average(reviews) }
    var reviewCount: Int { reviews.count }

    var initials: String {
        let letters = [firstName.first, lastName.first].compactMap { $0 }
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var ratingText: String {
        reviewCount == 0 ? "Nog geen reviews"
            : "\(rating.formatted(.number.locale(JobFormat.locale).precision(.fractionLength(1)))) · \(reviewCount) \(reviewCount == 1 ? "review" : "reviews")"
    }
}

// Haalt profielen van andere gebruikers op en onthoudt ze. Alleen voor wie is ingelogd,
// want users en reviews zijn alleen leesbaar met een account.
@MainActor
@Observable
final class UserDirectory {
    static let shared = UserDirectory()

    private(set) var profiles: [String: PublicProfile] = [:]
    @ObservationIgnored private var loading: Set<String> = []

    func profile(_ userId: String?) -> PublicProfile? {
        guard let userId, !userId.isEmpty else { return nil }
        if profiles[userId] == nil, !loading.contains(userId), AppState.shared.isSignedIn {
            loading.insert(userId)
            Task { await load(userId) }
        }
        return profiles[userId]
    }

    func reload(_ userId: String) async {
        loading.insert(userId)
        await load(userId)
    }

    private func load(_ userId: String) async {
        defer { loading.remove(userId) }
        let db = Firestore.firestore()
        guard let snapshot = try? await db.collection("users").document(userId).getDocument(),
              let data = snapshot.data()
        else { return }

        let about = try? await db.collection("reviews").whereField("reviewee_id", isEqualTo: userId).getDocuments()
        let byUser = try? await db.collection("reviews").whereField("reviewer_id", isEqualTo: userId).getDocuments()
        let written = byUser?.documents.map { Review(id: $0.documentID, data: $0.data()) } ?? []
        var visible = (about?.documents.map { Review(id: $0.documentID, data: $0.data()) } ?? [])
            .filter { $0.isVisible(reviewsByReviewee: written) }
            .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        for index in visible.indices {
            let reviewer = try? await db.collection("users").document(visible[index].reviewerId).getDocument()
            visible[index].reviewerName = reviewer?.data().map {
                JobFormat.fullName(first: $0["first_name"] as? String ?? "",
                                   prefix: $0["last_name_prefix"] as? String ?? "",
                                   last: $0["last_name"] as? String ?? "")
            }
        }

        profiles[userId] = PublicProfile(
            id: userId,
            firstName: data["first_name"] as? String ?? "",
            lastNamePrefix: data["last_name_prefix"] as? String ?? "",
            lastName: data["last_name"] as? String ?? "",
            username: data["username"] as? String ?? "",
            city: data["city"] as? String ?? "",
            about: data["about"] as? String ?? "",
            photoURL: (data["photo_url"] as? String).flatMap(URL.init(string:)),
            memberSince: (data["created_at"] as? Timestamp)?.dateValue(),
            reviews: visible
        )
    }
}
