import FirebaseAuth
import Foundation
import Observation

// Wat je zelf met klussen doet: bewaren en hulp aanbieden. Dit staat (net als op web) alleen
// op dit toestel, want Firestore heeft nog geen collectie voor reacties (conversations staat dicht).
@MainActor
@Observable
final class JobActivity {
    static let shared = JobActivity()

    private let defaults: UserDefaults
    private(set) var savedIDs: Set<String>
    // Klus-id -> het bericht dat je bij je hulpaanbod hebt geschreven.
    private(set) var offers: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        savedIDs = Set(defaults.stringArray(forKey: "jobs.saved") ?? [])
        offers = defaults.dictionary(forKey: "jobs.offers") as? [String: String]
            ?? Dictionary(uniqueKeysWithValues: (defaults.stringArray(forKey: "jobs.offered") ?? []).map { ($0, "") })
    }

    var offeredIDs: Set<String> { Set(offers.keys) }

    private var userId: String? { Auth.auth().currentUser?.uid }

    func owns(_ job: Job) -> Bool { job.requesterId == userId && userId != nil }

    func myJobs(in jobs: [Job]) -> [Job] {
        guard let userId else { return [] }
        return JobSortOrder.newest.sort(jobs.filter { $0.requesterId == userId })
    }

    // Klussen waar je hulp hebt aangeboden of waar je als helper bent gekozen.
    func helpingJobs(in jobs: [Job]) -> [Job] {
        JobSortOrder.newest.sort(jobs.filter { offers[$0.id] != nil || ($0.helperId != nil && $0.helperId == userId) })
    }

    func savedJobs(in jobs: [Job]) -> [Job] {
        JobSortOrder.newest.sort(jobs.filter { savedIDs.contains($0.id) })
    }

    func toggleSaved(_ job: Job) {
        if savedIDs.contains(job.id) { savedIDs.remove(job.id) } else { savedIDs.insert(job.id) }
        defaults.set(savedIDs.sorted(), forKey: "jobs.saved")
    }

    func offerHelp(for job: Job, message: String) {
        guard !owns(job) else { return }
        offers[job.id] = message.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(offers, forKey: "jobs.offers")
    }

    func withdrawHelp(for job: Job) {
        offers[job.id] = nil
        defaults.set(offers, forKey: "jobs.offers")
    }
}
