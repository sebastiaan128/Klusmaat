import Foundation

struct ProfileDetails: Codable, Equatable {
    var username: String
    var firstName: String
    var lastName: String
    var email: String
    var city: String
    var about: String
    var memberSince: Date
    var rating: Double
    var reviewCount: Int
    var jobsPosted: Int
    var timesHelped: Int
    var photoURL: String?

    init(username: String = "", firstName: String = "", lastName: String = "", email: String = "",
         city: String = "", about: String = "", memberSince: Date = .now) {
        self.username = username
        self.firstName = firstName
        self.lastName = lastName
        self.email = email
        self.city = city
        self.about = about
        self.memberSince = memberSince
        rating = 0
        reviewCount = 0
        jobsPosted = 0
        timesHelped = 0
    }

    var name: String {
        "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
    }

    var initials: String {
        let letters = [firstName.first, lastName.first].compactMap { $0 }
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    static let example = ProfileDetails(
        username: "sanne",
        firstName: "Sanne",
        lastName: "de Vries",
        email: "sanne@voorbeeld.nl",
        city: "Utrecht",
        about: "Handig met verf en gereedschap en ik vind het leuk om buren te helpen. Vooral in het weekend beschikbaar."
    )
}
