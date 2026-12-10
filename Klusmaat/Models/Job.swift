import Foundation

enum JobType: String, CaseIterable, Identifiable, Codable {
    case garden, home, moving, cleaning, tech, care, other

    var id: Self { self }

    var label: String {
        switch self {
        case .garden: "Tuin en buiten"
        case .home: "In en om het huis"
        case .moving: "Verhuizen en sjouwen"
        case .cleaning: "Schoonmaken"
        case .tech: "Techniek"
        case .care: "Hulp en zorg"
        case .other: "Overig"
        }
    }

    var shortLabel: String {
        switch self {
        case .garden: "Tuin"
        case .home: "In huis"
        case .moving: "Verhuizen"
        case .cleaning: "Schoonmaken"
        case .tech: "Techniek"
        case .care: "Hulp en zorg"
        case .other: "Overig"
        }
    }

    var icon: String {
        switch self {
        case .garden: "leaf"
        case .home: "house"
        case .moving: "shippingbox"
        case .cleaning: "bubbles.and.sparkles"
        case .tech: "wrench.and.screwdriver"
        case .care: "heart"
        case .other: "ellipsis.circle"
        }
    }

    var subcategories: [JobSubcategory] {
        switch self {
        case .garden: [
            .init("mowing", "Maaien"), .init("pruning", "Snoeien"), .init("weeding", "Onkruid wieden"),
            .init("treeFelling", "Bomen kappen"), .init("fence", "Schutting"), .init("paving", "Bestrating"),
            .init("gutter", "Dakgoot"), .init("leaves", "Bladeren ruimen"),
        ]
        case .home: [
            .init("painting", "Schilderen"), .init("assembly", "Monteren"), .init("hanging", "Ophangen"),
            .init("plumbing", "Loodgieterswerk"), .init("electrical", "Elektra"),
            .init("smallRepair", "Kleine reparatie"), .init("flooring", "Vloeren"),
            .init("wallpapering", "Behangen"),
        ]
        case .moving: [
            .init("relocation", "Verhuizen"), .init("furnitureMoving", "Meubels verplaatsen"),
            .init("pickup", "Ophalen"), .init("dropOff", "Wegbrengen"),
            .init("atticBasement", "Zolder of kelder"), .init("bulkyWaste", "Grofvuil"),
        ]
        case .cleaning: [
            .init("windows", "Ramen wassen"), .init("houseCleaning", "Huis schoonmaken"),
            .init("tidying", "Opruimen"), .init("shedClearing", "Schuur leeghalen"),
            .init("carWash", "Auto wassen"), .init("postRenovation", "Na verbouwing"),
        ]
        case .tech: [
            .init("computer", "Computer"), .init("wifi", "Wifi en internet"), .init("tvAudio", "Tv en audio"),
            .init("phoneTablet", "Telefoon of tablet"), .init("bicycle", "Fiets"),
            .init("deviceSetup", "Apparaat aansluiten"),
        ]
        case .care: [
            .init("groceries", "Boodschappen"), .init("dogWalking", "Hond uitlaten"),
            .init("petCare", "Dieren verzorgen"), .init("babysitting", "Oppassen"),
            .init("companionship", "Gezelschap"), .init("transport", "Vervoer"),
        ]
        case .other: []
        }
    }

    static func subcategory(_ value: String?) -> (type: JobType, sub: JobSubcategory)? {
        guard let value else { return nil }
        for type in allCases {
            if let sub = type.subcategories.first(where: { $0.value == value }) { return (type, sub) }
        }
        return nil
    }
}

struct JobSubcategory: Hashable, Identifiable {
    let value: String
    let label: String
    var id: String { value }

    init(_ value: String, _ label: String) {
        self.value = value
        self.label = label
    }
}

enum JobSetting: String, CaseIterable, Identifiable, Codable {
    case inside, outside, both

    var id: Self { self }

    var label: String {
        switch self {
        case .inside: "Binnen"
        case .outside: "Buiten"
        case .both: "Allebei"
        }
    }

    var icon: String { self == .outside ? "tree" : "house" }
}

enum JobStatus: String, CaseIterable, Identifiable, Codable {
    case open, reserved, closed

    var id: Self { self }

    var label: String {
        switch self {
        case .open: "Hulp nodig"
        case .reserved: "Bezig"
        case .closed: "Afgerond"
        }
    }

    var explanation: String {
        switch self {
        case .open: "De klusplaatser staat open voor hulp."
        case .reserved: "De klusplaatser heeft een helper gekozen."
        case .closed: "Deze klus is afgerond, verlopen en/of geannuleerd en is alleen nog zichtbaar voor de klusser en voor de klusplaatser."
        }
    }

    init(firestore value: String?) {
        switch value {
        case "reserved": self = .reserved
        case "closed", "done", "unavailable": self = .closed
        default: self = .open
        }
    }
}

enum JobDuration: String, CaseIterable, Identifiable, Codable {
    case short, halfDay, fullDay

    var id: Self { self }

    var label: String {
        switch self {
        case .short: "Korter dan 2 uur"
        case .halfDay: "Halve dag"
        case .fullDay: "Hele dag of langer"
        }
    }
}

enum JobTiming: String, CaseIterable, Identifiable {
    case thisWeek = "Deze week"
    case weekend = "In het weekend"
    case flexible = "Datum flexibel"

    var id: Self { self }
}

struct Job: Identifiable, Hashable {
    let id: String
    var title: String
    var description: String
    var summary = ""
    var type: JobType?
    var subcategory: String?
    var setting: JobSetting?
    var city = ""
    var latitude: Double?
    var longitude: Double?
    var price: Double = 0
    var imageURLs: [URL] = []
    var status = JobStatus.open
    var requesterId = ""
    var helperId: String?
    var createdAt: Date?
    var updatedAt: Date?
    var startedAt: Date?
    var closedAt: Date?
    var closedReason: String?
    var preferredDate: Date?
    var duration: JobDuration?
    var toolsProvided: Bool?
    var wasteRemoved = false

    var distanceKm: Double?

    var typeLabel: String { type?.label ?? "Klussen" }
    var subcategoryLabel: String? { JobType.subcategory(subcategory)?.sub.label }
    var icon: String { type?.icon ?? "hammer" }

    var shortSummary: String {
        if !summary.isEmpty { return summary }
        let firstSentence = description.split(whereSeparator: { ".!?".contains($0) }).first.map(String.init)
        return (firstSentence ?? description).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var remainingDescription: String {
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix(shortSummary) else { return text }
        return String(text.dropFirst(shortSummary.count).drop(while: { ".!? \n".contains($0) }))
    }

    func isNew(now: Date = .now) -> Bool {
        guard let createdAt else { return false }
        return JobFormat.calendar.isDate(createdAt, inSameDayAs: now)
    }

    func timing(now: Date = .now) -> JobTiming {
        guard let preferredDate else { return .flexible }
        let calendar = JobFormat.calendar
        if calendar.isDateInWeekend(preferredDate) { return .weekend }
        return calendar.isDate(preferredDate, equalTo: now, toGranularity: .weekOfYear) ? .thisWeek : .flexible
    }

    var dateLabel: String { preferredDate.map(JobFormat.shortDate) ?? JobTiming.flexible.rawValue }

    var toolsLabel: String? {
        guard let toolsProvided else { return nil }
        return toolsProvided ? "Gereedschap aanwezig" : "Eigen gereedschap mee"
    }

    var toolsIcon: String { toolsProvided == true ? "checkmark.seal.fill" : "bag.fill" }
}
