import Foundation
import Observation

// Zoeken op Zoeken: vrije tekst, filters, sortering en afstand tot de gekozen plaats of postcode.
@MainActor
@Observable
final class JobSearch {
    var query = "" { didSet { if query != oldValue { update() } } }
    var filters = JobFilters() {
        didSet {
            if filters.place != oldValue.place { resolvePlace() }
            if filters != oldValue { update() }
        }
    }
    var sortOrder = JobSortOrder.newest { didSet { if sortOrder != oldValue { update() } } }
    private(set) var location: Place?
    private(set) var locationMessage: String?
    private(set) var results: [Job] = []

    @ObservationIgnored private var jobs: [Job] = []
    @ObservationIgnored private var userId: String?
    @ObservationIgnored private var placeTask: Task<Void, Never>?
    @ObservationIgnored private let lookUp: (String) async throws -> Place?

    init(jobs: [Job] = [], userId: String? = nil,
         lookUp: @escaping (String) async throws -> Place? = PlaceService.lookUp) {
        self.lookUp = lookUp
        self.userId = userId
        self.jobs = jobs
        update()
    }

    func setJobs(_ jobs: [Job], userId: String?) {
        self.jobs = jobs
        self.userId = userId
        update()
    }

    // Alle klussen met afstand, voor het tellen in de filters.
    var visibleJobs: [Job] {
        jobs.filter { canSee($0, userId: userId) }.map(withDistance)
    }

    func count(for filters: JobFilters) -> Int {
        visibleJobs.filter { matches($0, filters) }.count
    }

    func count(type: JobType?) -> Int {
        var filters = filters
        filters.type = type
        filters.subcategories = []
        return count(for: filters)
    }

    // Zoeken in titel, samenvatting, omschrijving, soort, subsoort en plaats.
    static func matches(_ job: Job, text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return true }
        let haystack = [job.title, job.summary, job.description, job.typeLabel, job.subcategoryLabel ?? "", job.city]
            .joined(separator: " ")
        return haystack.localizedStandardContains(text)
    }

    private func matches(_ job: Job, _ filters: JobFilters) -> Bool {
        filters.matches(job, hasLocation: location != nil) && Self.matches(job, text: query)
    }

    private func withDistance(_ job: Job) -> Job {
        var job = job
        job.distanceKm = location?.distanceKm(toLatitude: job.latitude, longitude: job.longitude)
        return job
    }

    private func update() {
        results = sortOrder.sort(visibleJobs.filter { matches($0, filters) })
    }

    private func resolvePlace() {
        placeTask?.cancel()
        let place = filters.place.trimmingCharacters(in: .whitespaces)
        guard !place.isEmpty else {
            location = nil
            locationMessage = nil
            update()
            return
        }
        placeTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            do {
                let found = try await lookUp(place)
                guard !Task.isCancelled else { return }
                location = found
                locationMessage = found == nil
                    ? "Deze plaats of postcode is niet gevonden. Er wordt niet op afstand gefilterd." : nil
            } catch {
                location = nil
                locationMessage = "De locatie kon niet worden opgezocht. Er wordt niet op afstand gefilterd."
            }
            update()
        }
    }

    // Voor tests: wacht tot de plaats is opgezocht.
    func waitForPlace() async { await placeTask?.value }
}
