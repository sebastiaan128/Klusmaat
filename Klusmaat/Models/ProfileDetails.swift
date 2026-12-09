import FirebaseFirestore
import Foundation

// Het profiel in users/{uid}. De veldnamen zijn dezelfde als in de web-app
// (snake_case), zodat iOS en web hetzelfde document lezen en schrijven.
struct ProfileDetails: Equatable {
    var username = ""
    var firstName = ""
    var lastNamePrefix = ""
    var lastName = ""
    var city = ""
    var about = ""
    var photoURL: String?
    var memberSince = Date.now

    init(username: String = "", firstName: String = "", lastNamePrefix: String = "", lastName: String = "",
         city: String = "", about: String = "") {
        self.username = username
        self.firstName = firstName
        self.lastNamePrefix = lastNamePrefix
        self.lastName = lastName
        self.city = city
        self.about = about
    }

    // Leest een document uit Firestore. Ontbreekt een veld (bijvoorbeeld bij een
    // account dat via de web-app is gemaakt), dan blijft het leeg.
    init(data: [String: Any]) {
        username = data["username"] as? String ?? ""
        firstName = data["first_name"] as? String ?? ""
        lastNamePrefix = data["last_name_prefix"] as? String ?? ""
        lastName = data["last_name"] as? String ?? ""
        city = data["city"] as? String ?? ""
        about = data["about"] as? String ?? ""
        photoURL = data["photo_url"] as? String
        memberSince = (data["created_at"] as? Timestamp)?.dateValue() ?? .now
    }

    // De velden die je zelf op de bewerkpagina kunt aanpassen.
    var editableFields: [String: Any] {
        var fields: [String: Any] = [
            "first_name": firstName,
            "last_name_prefix": lastNamePrefix,
            "last_name": lastName,
            "city": city,
            "about": about,
        ]
        if let photoURL { fields["photo_url"] = photoURL }
        return fields
    }

    // Alles wat bij het registreren wordt opgeslagen.
    var newAccountFields: [String: Any] {
        var fields = editableFields
        fields["username"] = username
        fields["created_at"] = FieldValue.serverTimestamp()
        return fields
    }

    var name: String {
        JobFormat.fullName(first: firstName, prefix: lastNamePrefix, last: lastName)
    }

    var initials: String {
        let letters = [firstName.first, lastName.first].compactMap { $0 }
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    static let example = ProfileDetails(
        username: "sanne",
        firstName: "Sanne",
        lastName: "de Vries",
        city: "Utrecht",
        about: "Handig met verf en gereedschap en ik vind het leuk om buren te helpen. Vooral in het weekend beschikbaar."
    )
}

// Cijfers op de profielpagina. Die staan niet in het profiel zelf (dan kun je ze
// aanpassen), maar worden berekend uit jobs en reviews.
struct ProfileStats {
    var jobsPosted = 0
    var timesHelped = 0
    var reviewCount = 0
    var rating = 0.0
}
