import FirebaseAuth
import Foundation

final class AuthService {
  func registerUser(_ profile: ProfileDetails, email: String, password: String, completion: @escaping (String?) -> Void) {
    let profileService = ProfileService()

    profileService.isUsernameTaken(profile.username) { isTaken in
      guard let isTaken else {
        completion("Controleer je internetverbinding en probeer het opnieuw.")
        return
      }
      if isTaken {
        completion("Deze gebruikersnaam is al bezet.")
        return
      }

      Auth.auth().createUser(withEmail: email, password: password) { result, error in
        guard let user = result?.user else {
          completion(error.map { Self.registrationMessage(for: $0) })
          return
        }
        profileService.createProfile(profile, uid: user.uid) { error in
          guard let error else {
            completion(nil)
            return
          }
          // Profiel opslaan mislukt: verwijder het account weer, zodat je opnieuw kunt registreren.
          user.delete { _ in completion(error) }
        }
      }
    }
  }

  func signIn(email: String, password: String, completion: @escaping (String?) -> Void) {
    Auth.auth().signIn(withEmail: email, password: password) { _, error in
      completion(error.map { Self.loginMessage(for: $0) })
    }
  }

  func signOut() -> String? {
    do {
      try Auth.auth().signOut()
      return nil
    } catch {
      return "Uitloggen is niet gelukt. Probeer het opnieuw."
    }
  }

  func sendPasswordReset(email: String, completion: @escaping (String?) -> Void) {
    Auth.auth().sendPasswordReset(withEmail: email) { error in
      completion(error.map { Self.passwordResetMessage(for: $0) })
    }
  }

  private static func passwordResetMessage(for error: Error) -> String {
    switch AuthErrorCode(rawValue: (error as NSError).code) {
    case .invalidEmail:
      "Vul een geldig e-mailadres in."
    case .tooManyRequests:
      "Te veel verzoeken. Probeer het later opnieuw."
    case .networkError:
      "Controleer je internetverbinding en probeer het opnieuw."
    default:
      "Er ging iets mis. Probeer het later opnieuw."
    }
  }

  private static func loginMessage(for error: Error) -> String {
    switch AuthErrorCode(rawValue: (error as NSError).code) {
    case .invalidCredential, .wrongPassword, .userNotFound:
      "Het e-mailadres of wachtwoord is niet juist"
    case .tooManyRequests:
      "Te veel verzoeken. Probeer het later opnieuw"
    case .networkError:
      "Controleer je internetverbinding en probeer het opnieuw."
    default:
      "Er ging iets mis. Probeer het later opnieuw"
    }
  }

  private static func registrationMessage(for error: Error) -> String {
    switch AuthErrorCode(rawValue: (error as NSError).code) {
    case .emailAlreadyInUse:
      "E-mailadres is al in gebruik."
    case .invalidEmail:
      "Vul een geldig e-mailadres in."
    case .weakPassword:
      "Gebruik minimaal 6 tekens."
    case .networkError:
      "Controleer je internetverbinding en probeer het opnieuw."
    case .tooManyRequests:
      "Te veel verzoeken. Probeer het later opnieuw."
    default:
      "Er ging iets mis. Probeer het later opnieuw."
    }
  }
}
