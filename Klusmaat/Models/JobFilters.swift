import Foundation

// Sorteren, gelijk aan SORT_OPTIONS op web.
enum JobSortOrder: String, CaseIterable, Identifiable {
    case newest = "Nieuwste eerst"
    case oldest = "Oudste eerst"
    case nearest = "Dichtstbij"
    case titleAscending = "Titel A-Z"
    case titleDescending = "Titel Z-A"
    case highestPay = "Hoogste vergoeding"
    case lowestPay = "Laagste vergoeding"

    var id: Self { self }

    // Afgeronde klussen altijd onderaan, net als sortJobs() op web.
    func sort(_ jobs: [Job]) -> [Job] {
        let sorted = jobs.sorted { lhs, rhs in
            switch self {
            case .newest: (lhs.createdAt ?? .distantPast) > (rhs.createdAt ?? .distantPast)
            case .oldest: (lhs.createdAt ?? .distantPast) < (rhs.createdAt ?? .distantPast)
            case .nearest: (lhs.distanceKm ?? .infinity) < (rhs.distanceKm ?? .infinity)
            case .titleAscending: lhs.title.compare(rhs.title, locale: JobFormat.locale) == .orderedAscending
            case .titleDescending: lhs.title.compare(rhs.title, locale: JobFormat.locale) == .orderedDescending
            case .highestPay: lhs.price > rhs.price
            case .lowestPay: lhs.price < rhs.price
            }
        }
        return sorted.filter { $0.status != .closed } + sorted.filter { $0.status == .closed }
    }
}

struct JobFilters: Equatable {
    var type: JobType?
    var subcategories: Set<String> = []
    var setting: JobSetting?
    // Postcode of plaats, net als op web. Wordt via PDOK omgezet naar een locatie.
    var place = ""
    var radiusKm: Int? = 10
    var minPrice: Double?
    var maxPrice: Double?
    var timing: JobTiming?
    var durations: Set<JobDuration> = []
    var toolsProvided = false
    var wasteRemoved = false
    var onlyNew = false
    var statuses: Set<JobStatus> = []

    static let radii: [Int?] = [1, 2, 5, 10, 25, 50, nil]

    static func radiusLabel(_ km: Int?) -> String {
        guard let km else { return "Maakt niet uit" }
        return km == 1 ? "1 km of minder" : "\(km) km"
    }

    var title: String { type?.label ?? "Alle soorten" }

    var locationLabel: String {
        let place = place.trimmingCharacters(in: .whitespaces)
        let radius = radiusKm.map { "\($0) km" } ?? "overal"
        return "\(place.isEmpty ? "Jouw buurt" : place) · \(radius)"
    }

    var refinementCount: Int {
        [setting != nil, minPrice != nil, maxPrice != nil, timing != nil, toolsProvided, wasteRemoved, onlyNew]
            .filter { $0 }.count + durations.count + subcategories.count + statuses.count
    }

    func withoutRefinements() -> JobFilters {
        JobFilters(type: type, place: place, radiusKm: radiusKm)
    }

    // hasLocation: alleen op afstand filteren als er een locatie bekend is, net als op web.
    func matches(_ job: Job, hasLocation: Bool, now: Date = .now) -> Bool {
        (type == nil || job.type == type)
            && (subcategories.isEmpty || job.subcategory.map(subcategories.contains) == true)
            && (setting == nil || job.setting == setting)
            && job.price >= (minPrice ?? 0)
            && job.price <= (maxPrice ?? .infinity)
            && (!hasLocation || radiusKm == nil || (job.distanceKm.map { $0 <= Double(radiusKm!) } ?? false))
            && (timing.map { job.timing(now: now) == $0 } ?? true)
            && (durations.isEmpty || job.duration.map(durations.contains) == true)
            && (!toolsProvided || job.toolsProvided == true)
            && (!wasteRemoved || job.wasteRemoved)
            && (!onlyNew || job.isNew(now: now))
            && (statuses.isEmpty || statuses.contains(job.status))
    }
}

// Wie welke klus mag zien, gelijk aan canSeeJob() op web.
func canSee(_ job: Job, userId: String?) -> Bool {
    if job.status == .open { return true }
    guard let userId else { return false }
    return job.requesterId == userId || job.helperId == userId
}

func jobsLabel(_ count: Int) -> String {
    count == 1 ? "1 klus" : "\(count) klussen"
}
