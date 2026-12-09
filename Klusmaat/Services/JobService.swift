import FirebaseFirestore
import FirebaseStorage
import Foundation
import Observation

// Alles wat een nieuwe klus nodig heeft. Wordt opgeslagen met dezelfde velden als web.
struct JobDraft {
    var title = ""
    var type: JobType?
    var subcategory: String?
    var setting: JobSetting?
    var summary = ""
    var description = ""
    var preferredDate: Date?
    var duration: JobDuration?
    var toolsProvided = false
    var wasteRemoved = false
    var price: Double = 0
    var place: Place?
    var photos: [Data] = []
}

enum JobService {
    static let maxPhotos = 5

    // Leest een klus uit Firestore, net als normalizeJob() op web.
    static func job(id: String, data: [String: Any]) -> Job {
        func date(_ key: String) -> Date? { (data[key] as? Timestamp)?.dateValue() }
        let images: [String] = switch data["image_url"] {
        case let list as [String]: list
        case let text as String where !text.isEmpty: [text]
        default: []
        }
        return Job(
            id: id,
            title: data["title"] as? String ?? "",
            description: data["description"] as? String ?? "",
            summary: data["summary"] as? String ?? "",
            type: (data["category"] as? String).flatMap(JobType.init(rawValue:)),
            subcategory: data["sub_category"] as? String,
            setting: (data["setting"] as? String).flatMap(JobSetting.init(rawValue:)),
            city: data["city"] as? String ?? "",
            latitude: (data["latitude"] as? NSNumber)?.doubleValue,
            longitude: (data["longitude"] as? NSNumber)?.doubleValue,
            price: (data["price"] as? NSNumber)?.doubleValue ?? 0,
            imageURLs: images.compactMap(URL.init(string:)),
            status: JobStatus(firestore: data["status"] as? String),
            requesterId: data["requester_id"] as? String ?? "",
            helperId: data["helper_id"] as? String,
            createdAt: date("created_at") ?? date("createdAt"),
            updatedAt: date("updated_at"),
            startedAt: date("started_at"),
            closedAt: date("closed_at"),
            closedReason: data["closed_reason"] as? String,
            preferredDate: date("preferred_date"),
            duration: (data["duration"] as? String).flatMap(JobDuration.init(rawValue:)),
            toolsProvided: data["tools_provided"] as? Bool,
            wasteRemoved: data["waste_removed"] as? Bool ?? false
        )
    }

    // Oude klussen verwijzen naar een plaatje op de website ("…/assets/hamer-CDgn1wSC.png") dat niet
    // meer bestaat. Net als op web tonen we dan het meegeleverde plaatje ("hamer").
    static func bannerName(for url: URL) -> String? {
        let name = url.lastPathComponent.split(separator: "-").first.map(String.init) ?? ""
        let banners = ["betaald", "blad", "fiets", "hamer", "kraan", "kwast", "spanning"]
        return url.path.contains("/assets/") && banners.contains(name) ? name : nil
    }

    static func create(_ draft: JobDraft, uid: String) async throws -> String {
        guard let type = draft.type, let place = draft.place else { throw JobError.incomplete }
        let db = Firestore.firestore()
        let document = db.collection("jobs").document()
        let photos = draft.photos.prefix(maxPhotos).map { _ in
            Storage.storage().reference().child("job-photos/\(uid)/\(document.documentID)/\(UUID().uuidString).jpg")
        }

        do {
            var urls: [String] = []
            for (photo, data) in zip(photos, draft.photos) {
                let metadata = StorageMetadata()
                metadata.contentType = "image/jpeg"
                _ = try await photo.putDataAsync(data, metadata: metadata)
                urls.append(try await photo.downloadURL().absoluteString)
            }

            var fields: [String: Any] = [
                "image_url": urls,
                "requester_id": uid,
                "helper_id": NSNull(),
                "title": draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                "category": type.rawValue,
                "sub_category": draft.subcategory ?? NSNull(),
                "setting": draft.setting?.rawValue ?? NSNull(),
                "description": draft.description.trimmingCharacters(in: .whitespacesAndNewlines),
                "city": place.name,
                "latitude": place.latitude,
                "longitude": place.longitude,
                "status": "open",
                "created_at": FieldValue.serverTimestamp(),
                "price": draft.price,
                "tools_provided": draft.toolsProvided,
                "waste_removed": draft.wasteRemoved,
            ]
            let summary = draft.summary.trimmingCharacters(in: .whitespacesAndNewlines)
            if !summary.isEmpty { fields["summary"] = summary }
            if let date = draft.preferredDate { fields["preferred_date"] = Timestamp(date: date) }
            if let duration = draft.duration { fields["duration"] = duration.rawValue }

            try await document.setData(fields)
            return document.documentID
        } catch {
            for photo in photos { try? await photo.delete() }
            throw error
        }
    }

    // Statuswijzigingen door de klusplaatser, gelijk aan src/firebase/jobActions.js op web.
    static func finish(_ job: Job) async throws {
        try await Firestore.firestore().collection("jobs").document(job.id).updateData([
            "status": "closed", "closed_at": FieldValue.serverTimestamp(),
        ])
    }

    static func cancel(_ job: Job) async throws {
        try await Firestore.firestore().collection("jobs").document(job.id).updateData([
            "status": "closed", "helper_id": NSNull(), "closed_reason": "cancelled",
        ])
    }

    static func remove(_ job: Job) async throws {
        try await Firestore.firestore().collection("jobs").document(job.id).updateData([
            "status": "closed", "helper_id": NSNull(),
        ])
    }

    static func canFinish(_ job: Job, userId: String?) -> Bool {
        job.requesterId == userId && job.status == .reserved
    }

    static func canCancel(_ job: Job, userId: String?) -> Bool {
        job.requesterId == userId && (job.status == .open || job.status == .reserved)
    }

    static func canRemove(_ job: Job, userId: String?) -> Bool {
        job.requesterId == userId && job.status == .open
    }

    // Na een dag "Bezig" vragen we of de klus klaar is, net als shouldAskIfFinished() op web.
    static func shouldAskIfFinished(_ job: Job, now: Date = .now) -> Bool {
        guard job.status == .reserved, let startedAt = job.startedAt else { return false }
        return now.timeIntervalSince(startedAt) > 24 * 60 * 60
    }

    enum JobError: LocalizedError {
        case incomplete
        var errorDescription: String? { "Vul alle verplichte velden in." }
    }
}

// Houdt de klussen uit Firestore bij, net als listenToJobs() op web: alle open klussen,
// plus jouw eigen klussen die Bezig of Afgerond zijn.
@MainActor
@Observable
final class JobStore {
    static let shared = JobStore()

    private(set) var jobs: [Job] = []
    private(set) var isLoading = true
    private(set) var errorMessage: String?

    @ObservationIgnored private var listeners: [ListenerRegistration] = []
    @ObservationIgnored private var open: [Job] = []
    @ObservationIgnored private var posted: [Job] = []
    @ObservationIgnored private var helped: [Job] = []
    @ObservationIgnored private var userId: String?
    @ObservationIgnored private var hasStarted = false

    func start(userId: String?) {
        guard !hasStarted || userId != self.userId else { return }
        hasStarted = true
        self.userId = userId
        listeners.forEach { $0.remove() }
        posted = []
        helped = []

        let jobs = Firestore.firestore().collection("jobs")
        listeners = [
            jobs.whereField("status", isEqualTo: "open").addSnapshotListener { [weak self] snapshot, error in
                self?.receive(snapshot, error) { self?.open = $0 }
            },
        ]
        guard let userId else { return }
        for field in ["requester_id", "helper_id"] {
            listeners.append(jobs.whereField(field, isEqualTo: userId)
                .whereField("status", in: ["reserved", "closed"])
                .addSnapshotListener { [weak self] snapshot, error in
                    self?.receive(snapshot, error) {
                        if field == "requester_id" { self?.posted = $0 } else { self?.helped = $0 }
                    }
                })
        }
    }

    func job(id: String) -> Job? { jobs.first { $0.id == id } }

    private func receive(_ snapshot: QuerySnapshot?, _ error: Error?, store: ([Job]) -> Void) {
        isLoading = false
        if error != nil {
            errorMessage = "De klussen konden niet worden geladen. Controleer je verbinding."
            return
        }
        errorMessage = nil
        store(snapshot?.documents.map { JobService.job(id: $0.documentID, data: $0.data()) } ?? [])
        var all = open
        for job in posted + helped where !all.contains(where: { $0.id == job.id }) { all.append(job) }
        jobs = all
    }
}
