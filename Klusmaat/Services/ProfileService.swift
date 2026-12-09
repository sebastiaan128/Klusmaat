import FirebaseFirestore
import FirebaseStorage
import Foundation

final class ProfileService {
  private let db = Firestore.firestore()
  private static let errorMessage = "Er ging iets mis. Probeer het later opnieuw."

  func isUsernameTaken(_ username: String, completion: @escaping (Bool?) -> Void) {
    db.collection("usernames").document(username).getDocument { snapshot, error in
      completion(error == nil ? snapshot?.exists == true : nil)
    }
  }

  func createProfile(_ profile: ProfileDetails, uid: String, completion: @escaping (String?) -> Void) {
    let batch = db.batch()
    batch.setData(profile.newAccountFields, forDocument: db.collection("users").document(uid))
    batch.setData(["uid": uid], forDocument: db.collection("usernames").document(profile.username))
    batch.commit { error in
      completion(error == nil ? nil : Self.errorMessage)
    }
  }

  // Schrijft alleen de bewerkbare velden weg, zodat de rest van het document blijft staan.
  func saveProfile(_ profile: ProfileDetails, uid: String, completion: @escaping (String?) -> Void) {
    db.collection("users").document(uid).setData(profile.editableFields, merge: true) { error in
      completion(error == nil ? nil : Self.errorMessage)
    }
  }

  // Uploadt de foto en geeft de link terug. De link komt pas in het profiel als je op Opslaan drukt.
  func uploadPhoto(_ imageData: Data, uid: String, completion: @escaping (String?, String?) -> Void) {
    let photo = Storage.storage().reference().child("profile-photos/\(uid)/\(UUID().uuidString).jpg")
    let metadata = StorageMetadata()
    metadata.contentType = "image/jpeg"

    photo.putData(imageData, metadata: metadata) { _, error in
      if error != nil {
        completion(nil, "De foto kon niet worden geüpload. Probeer het opnieuw.")
        return
      }
      photo.downloadURL { url, _ in
        completion(url?.absoluteString, url == nil ? Self.errorMessage : nil)
      }
    }
  }

  // Geeft het profiel bij elke wijziging door. Bij een fout komt er een foutmelding mee.
  func listenToProfile(uid: String, onChange: @escaping (ProfileDetails, String?) -> Void) -> ListenerRegistration {
    db.collection("users").document(uid).addSnapshotListener { snapshot, error in
      let profile = ProfileDetails(data: snapshot?.data() ?? [:])
      onChange(profile, error == nil ? nil : "Je profiel kon niet worden geladen.")
    }
  }

  // Telt klussen en reviews in de database, in plaats van tellers die iemand zelf kan aanpassen.
  func loadStats(uid: String) async -> ProfileStats {
    var stats = ProfileStats()
    let jobs = db.collection("jobs")

    let posted = try? await jobs.whereField("requester_id", isEqualTo: uid)
      .count.getAggregation(source: .server)
    stats.jobsPosted = posted?.count.intValue ?? 0

    let helped = try? await jobs.whereField("helper_id", isEqualTo: uid)
      .whereField("status", isEqualTo: "closed")
      .count.getAggregation(source: .server)
    stats.timesHelped = helped?.count.intValue ?? 0

    // Dezelfde regel als web: een review telt pas na 3 dagen, of eerder als je er zelf een terug hebt
    // geschreven. Het gemiddelde wordt afgerond op halve sterren.
    let about = try? await db.collection("reviews").whereField("reviewee_id", isEqualTo: uid).getDocuments()
    let byUser = try? await db.collection("reviews").whereField("reviewer_id", isEqualTo: uid).getDocuments()
    let written = byUser?.documents.map { Review(id: $0.documentID, data: $0.data()) } ?? []
    let visible = (about?.documents.map { Review(id: $0.documentID, data: $0.data()) } ?? [])
      .filter { $0.isVisible(reviewsByReviewee: written) }
    stats.reviewCount = visible.count
    stats.rating = Review.average(visible)
    return stats
  }
}
