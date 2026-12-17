import FirebaseFirestore
import Foundation
import Testing
import UIKit
@testable import Klusmaat

private let now = Date(timeIntervalSince1970: 1_765_184_400)
private let utrecht = Place(name: "Utrecht", latitude: 52.0907, longitude: 5.1214)

private func job(_ id: String, _ title: String, type: JobType = .garden, sub: String? = nil, price: Double = 0,
                 latitude: Double? = 52.0907, longitude: Double? = 5.1214, status: JobStatus = .open,
                 created: TimeInterval = -3600, duration: JobDuration? = nil, tools: Bool? = nil,
                 preferred: Date? = nil, requester: String = "anna", helper: String? = nil) -> Job {
    Job(id: id, title: title, description: "\(title). Meer uitleg.", type: type, subcategory: sub, city: "Utrecht",
        latitude: latitude, longitude: longitude, price: price, status: status, requesterId: requester,
        helperId: helper, createdAt: now.addingTimeInterval(created), preferredDate: preferred,
        duration: duration, toolsProvided: tools)
}

private let jobs = [
    job("1", "Heg snoeien", sub: "pruning", price: 40, duration: .halfDay, tools: true),
    job("2", "Kast monteren", type: .home, sub: "assembly", price: 35, latitude: 52.3676, longitude: 4.9041,
        created: -3 * 86_400),
    job("3", "Boodschappen doen", type: .care, sub: "groceries", price: 0, created: -2 * 86_400),
    job("4", "Ramen wassen", type: .cleaning, price: 12.5, status: .closed, requester: "jij", helper: "bram"),
]

@MainActor
struct PhotoTests {
    private func cameraPhoto() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let landscape = UIGraphicsImageRenderer(size: CGSize(width: 4032, height: 3024), format: format).image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4032, height: 3024))
        }
        return UIImage(cgImage: landscape.cgImage!, scale: 1, orientation: .right)
    }

    @Test func cameraPhotoStaysPortraitAndShrinks() throws {
        let data = try #require(PostJobView.compressed(cameraPhoto()))
        let image = try #require(UIImage(data: data))
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        #expect(pixels.height == 1600)
        #expect(pixels.width == 1200)
        #expect(data.count < 5 * 1024 * 1024)
    }
}

struct JobFormatTests {
    @Test func pricesMatchWeb() {
        #expect(JobFormat.price(0) == nil)
        #expect(JobFormat.price(40) == "€ 40")
        #expect(JobFormat.price(12.5) == "€ 12,50")
        #expect(JobFormat.listPrice(jobs[0], isOwn: false) == "Verdien € 40")
        #expect(JobFormat.listPrice(jobs[0], isOwn: true) == "€ 40")
        #expect(JobFormat.listPrice(jobs[2], isOwn: false) == nil)
    }

    @Test func distancesMatchWeb() {
        #expect(JobFormat.distance(nil) == nil)
        #expect(JobFormat.distance(0.6) == "600 m")
        #expect(JobFormat.distance(1.24) == "1,2 km")
    }

    @Test func fullNameIncludesPrefix() {
        #expect(JobFormat.fullName(first: "Jan", prefix: "van der", last: "Berg") == "Jan van der Berg")
        #expect(JobFormat.fullName(first: "Sanne", prefix: "", last: "Vries") == "Sanne Vries")
    }

    @Test func newMeansPostedTodayInDutchTime() {
        #expect(jobs[0].isNew(now: now))
        #expect(!jobs[1].isNew(now: now))
    }
}

struct FirestoreMappingTests {
    @Test func readsWebSchema() {
        let read = JobService.job(id: "x", data: [
            "title": "Heg snoeien", "description": "Zes meter.", "category": "garden", "sub_category": "pruning",
            "setting": "outside", "city": "Utrecht", "latitude": 52.09, "longitude": 5.12, "price": 25,
            "image_url": "https://example.com/a.jpg", "status": "done", "requester_id": "anna",
            "created_at": Timestamp(date: now), "summary": "Kort", "duration": "fullDay", "tools_provided": false,
            "waste_removed": true,
        ])
        #expect(read.type == .garden && read.subcategoryLabel == "Snoeien" && read.setting == .outside)
        #expect(read.status == .closed)
        #expect(read.imageURLs.count == 1)
        #expect(read.price == 25 && read.summary == "Kort" && read.duration == .fullDay)
        #expect(read.toolsLabel == "Eigen gereedschap mee" && read.wasteRemoved)
    }

    @Test func oldJobsWithoutNewFieldsStillWork() {
        let read = JobService.job(id: "y", data: ["title": "Oud", "description": "Oude klus.", "category": "home",
                                                   "image_url": ["https://a/1.jpg", "https://a/2.jpg"]])
        #expect(read.status == .open && read.toolsLabel == nil && read.duration == nil && read.imageURLs.count == 2)
        #expect(read.shortSummary == "Oude klus")
    }

    @Test func oldPlaceholderImagesUseBundledBanner() {
        #expect(JobService.bannerName(for: URL(string: "https://klusmaat-3f614.web.app/assets/hamer-CDgn1wSC.png")!) == "hamer")
        #expect(JobService.bannerName(for: URL(string: "https://firebasestorage.googleapis.com/x/hamer.jpg")!) == nil)
    }
}

struct JobFilterTests {
    private func located(_ jobs: [Job]) -> [Job] {
        jobs.map { var job = $0; job.distanceKm = utrecht.distanceKm(toLatitude: job.latitude, longitude: job.longitude); return job }
    }

    @Test func combinesFiltersLikeWeb() {
        let all = located(jobs)
        func ids(_ filters: JobFilters) -> [String] {
            all.filter { filters.matches($0, hasLocation: true, now: now) }.map(\.id)
        }
        #expect(ids(JobFilters(type: .garden)) == ["1"])
        #expect(ids(JobFilters(subcategories: ["assembly"], radiusKm: nil)) == ["2"])
        #expect(ids(JobFilters(radiusKm: 10)) == ["1", "3", "4"])
        #expect(ids(JobFilters(radiusKm: nil, minPrice: 30)) == ["1", "2"])
        #expect(ids(JobFilters(maxPrice: 0)) == ["3"])
        #expect(ids(JobFilters(durations: [.halfDay], toolsProvided: true)) == ["1"])
        #expect(ids(JobFilters(onlyNew: true)) == ["1", "4"])
        #expect(ids(JobFilters(statuses: [.closed])) == ["4"])
    }

    @Test func sortsLikeWebWithClosedLast() {
        let all = located(jobs)
        #expect(JobSortOrder.newest.sort(all).map(\.id) == ["1", "3", "2", "4"])
        #expect(JobSortOrder.oldest.sort(all).map(\.id) == ["2", "3", "1", "4"])
        #expect(JobSortOrder.highestPay.sort(all).map(\.id) == ["1", "2", "3", "4"])
        #expect(JobSortOrder.lowestPay.sort(all).map(\.id) == ["3", "2", "1", "4"])
        #expect(JobSortOrder.titleAscending.sort(all).map(\.id) == ["3", "1", "2", "4"])
        #expect(JobSortOrder.nearest.sort(all).last?.id == "4")
    }

    @Test func onlyParticipantsSeeClosedJobs() {
        #expect(canSee(jobs[0], userId: nil))
        #expect(!canSee(jobs[3], userId: nil))
        #expect(canSee(jobs[3], userId: "jij") && canSee(jobs[3], userId: "bram"))
        #expect(!canSee(jobs[3], userId: "iemand"))
    }
}

struct JobSearchTests {
    @MainActor
    @Test func searchesTextAndDistance() async {
        let search = JobSearch(jobs: jobs, userId: nil, lookUp: { _ in utrecht })
        #expect(search.results.count == 3)
        search.query = "  SNOEIEN "
        #expect(search.results.map(\.id) == ["1"])
        search.query = "boodschappen"
        #expect(search.results.map(\.id) == ["3"])
        search.query = ""
        search.filters.place = "Utrecht"
        await search.waitForPlace()
        #expect(search.location?.name == "Utrecht")
        #expect(search.results.map(\.id) == ["1", "3"])
        #expect(search.count(type: .home) == 0)
    }

    @MainActor
    @Test func unknownPlaceDoesNotFilterOnDistance() async {
        let search = JobSearch(jobs: jobs, userId: nil, lookUp: { _ in nil })
        search.filters.place = "Nergenshuizen"
        await search.waitForPlace()
        #expect(search.location == nil && search.locationMessage != nil)
        #expect(search.results.count == 3)
    }
}

struct ReviewTests {
    private func review(_ id: String, job: String, rating: Double, daysAgo: Double) -> Review {
        Review(id: id, data: ["job_id": job, "rating": rating,
                              "created_at": Timestamp(date: now.addingTimeInterval(-daysAgo * 86_400))])
    }

    @Test func reviewsAreHiddenForThreeDaysUnlessAnswered() {
        let fresh = review("a", job: "j1", rating: 5, daysAgo: 1)
        #expect(!fresh.isVisible(reviewsByReviewee: [], now: now))
        #expect(fresh.isVisible(reviewsByReviewee: [review("b", job: "j1", rating: 4, daysAgo: 0)], now: now))
        #expect(review("c", job: "j2", rating: 3, daysAgo: 4).isVisible(reviewsByReviewee: [], now: now))
    }

    @Test func averageRoundsToHalfStars() {
        #expect(Review.average([]) == 0)
        #expect(Review.average([review("a", job: "1", rating: 5, daysAgo: 5), review("b", job: "2", rating: 4, daysAgo: 5),
                                review("c", job: "3", rating: 4, daysAgo: 5)]) == 4.5)
    }

    @Test func reviewPeriodIsThreeDays() {
        var closed = jobs[3]
        closed.closedAt = now.addingTimeInterval(-2 * 86_400)
        #expect(ReviewService.canReview(closed, userId: "jij", now: now))
        #expect(!ReviewService.canReview(closed, userId: "iemand", now: now))
        closed.closedAt = now.addingTimeInterval(-4 * 86_400)
        #expect(!ReviewService.canReview(closed, userId: "jij", now: now))
        #expect(ReviewService.countWords("  een  twee\ndrie ") == 3)
    }
}

struct PlaceTests {
    @Test func distanceBetweenUtrechtAndAmsterdam() {
        let km = utrecht.distanceKm(toLatitude: 52.3676, longitude: 4.9041) ?? 0
        #expect(km > 33 && km < 36)
        #expect(PlaceService.isPostcode("3701 AB") && PlaceService.isPostcode("3701") && !PlaceService.isPostcode("Utrecht"))
    }
}

struct JobActivityTests {
    @MainActor
    @Test func offersAndSavesSurviveReload() {
        let defaults = MemoryDefaults()
        let activity = JobActivity(defaults: defaults)
        activity.offerHelp(for: jobs[0], message: " Ik kan zaterdag ")
        #expect(JobActivity(defaults: defaults).offers["1"] == "Ik kan zaterdag")
        activity.withdrawHelp(for: jobs[0])
        #expect(JobActivity(defaults: defaults).offers.isEmpty)
        activity.toggleSaved(jobs[1])
        #expect(JobActivity(defaults: defaults).savedJobs(in: jobs).map(\.id) == ["2"])
    }
}

private final class MemoryDefaults: UserDefaults, @unchecked Sendable {
    private var values: [String: Any] = [:]
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
    override func dictionary(forKey key: String) -> [String: Any]? { values[key] as? [String: Any] }
    override func set(_ value: Any?, forKey key: String) { values[key] = value }
}
