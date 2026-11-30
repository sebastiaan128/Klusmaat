import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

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
    do {
      try batch.setData(from: profile, forDocument: db.collection("users").document(uid))
    } catch {
      completion(Self.errorMessage)
      return
    }
    batch.setData(["uid": uid], forDocument: db.collection("usernames").document(profile.username))
    batch.commit { error in
      completion(error == nil ? nil : Self.errorMessage)
    }
  }

  func saveProfile(_ profile: ProfileDetails, uid: String, completion: @escaping (String?) -> Void) {
    do {
      try db.collection("users").document(uid).setData(from: profile, merge: true) { error in
        completion(error == nil ? nil : Self.errorMessage)
      }
    } catch {
      completion(Self.errorMessage)
    }
  }

  // Telt 1 op bij een teller in het profiel, bijvoorbeeld "jobsPosted" of "timesHelped".
  func addToCounter(_ field: String, amount: Int = 1) {
    guard let uid = Auth.auth().currentUser?.uid else { return }
    db.collection("users").document(uid).setData([field: FieldValue.increment(Int64(amount))], merge: true)
  }

  func uploadPhoto(_ imageData: Data, uid: String, completion: @escaping (String?, String?) -> Void) {
    let photo = Storage.storage().reference().child("profile-photos/\(uid)/photo.jpg")
    let metadata = StorageMetadata()
    metadata.contentType = "image/jpeg"

    photo.putData(imageData, metadata: metadata) { _, error in
      if error != nil {
        completion(nil, "De foto kon niet worden geüpload. Probeer het opnieuw.")
        return
      }
      photo.downloadURL { url, _ in
        guard let url else {
          completion(nil, Self.errorMessage)
          return
        }
        self.db.collection("users").document(uid).setData(["photoURL": url.absoluteString], merge: true) { error in
          completion(error == nil ? url.absoluteString : nil, error == nil ? nil : Self.errorMessage)
        }
      }
    }
  }

  func listenToProfile(uid: String, onChange: @escaping (ProfileDetails?) -> Void) -> ListenerRegistration {
    db.collection("users").document(uid).addSnapshotListener { snapshot, _ in
      guard let snapshot else { return }
      onChange(try? snapshot.data(as: ProfileDetails.self))
    }
  }
}
