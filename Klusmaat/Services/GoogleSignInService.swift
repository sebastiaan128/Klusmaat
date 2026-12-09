import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import UIKit

// Inloggen met Google zonder extra package: de OAuth-flow van Google (met PKCE) in een
// ASWebAuthenticationSession, daarna logt Firebase in met het id-token van Google.
// Net als op web krijgt een nieuwe gebruiker meteen een profiel in users/{uid}.
@MainActor
final class GoogleSignInService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleSignInService()

    private var session: ASWebAuthenticationSession?

    func signIn() async -> String? {
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            return "Inloggen met Google is nog niet ingesteld voor KlusMaat."
        }
        let scheme = clientID.split(separator: ".").reversed().joined(separator: ".")
        let redirectURI = "\(scheme):/oauth2redirect"
        let verifier = Self.randomString()
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            .init(name: "client_id", value: clientID),
            .init(name: "redirect_uri", value: redirectURI),
            .init(name: "response_type", value: "code"),
            .init(name: "scope", value: "openid email profile"),
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "prompt", value: "select_account"),
        ]

        do {
            let callback = try await authorize(url: components.url!, scheme: scheme)
            guard let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "code" })?.value
            else { return "Inloggen met Google is niet gelukt. Probeer opnieuw." }

            let tokens = try await exchange(code: code, verifier: verifier, clientID: clientID, redirectURI: redirectURI)
            let credential = GoogleAuthProvider.credential(withIDToken: tokens.idToken, accessToken: tokens.accessToken)
            let result = try await Auth.auth().signIn(with: credential)
            try await createProfileIfNeeded(for: result.user)
            return nil
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return nil
        } catch let error as NSError where error.code == AuthErrorCode.operationNotAllowed.rawValue {
            return "Inloggen met Google is nog niet ingeschakeld voor KlusMaat."
        } catch let error as NSError where error.code == AuthErrorCode.accountExistsWithDifferentCredential.rawValue {
            return "Gebruik de inlogmethode waarmee je je account hebt gemaakt."
        } catch {
            return "Inloggen met Google is niet gelukt. Probeer opnieuw."
        }
    }

    // Een Google-account heeft nog geen profiel: maak het aan met de naam van het Google-account.
    private func createProfileIfNeeded(for user: FirebaseAuth.User) async throws {
        let document = Firestore.firestore().collection("users").document(user.uid)
        guard try await !document.getDocument().exists else { return }
        let parts = (user.displayName ?? "").split(separator: " ", maxSplits: 1).map(String.init)
        try await document.setData([
            "first_name": parts.first ?? "",
            "last_name": parts.count > 1 ? parts[1] : "",
            "created_at": FieldValue.serverTimestamp(),
        ])
    }

    private func authorize(url: URL, scheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callback: .customScheme(scheme)) { url, error in
                if let url { continuation.resume(returning: url) }
                else { continuation.resume(throwing: error ?? URLError(.cancelled)) }
            }
            session.presentationContextProvider = self
            self.session = session
            session.start()
        }
    }

    private struct Tokens: Decodable {
        let idToken: String
        let accessToken: String
        enum CodingKeys: String, CodingKey {
            case idToken = "id_token"
            case accessToken = "access_token"
        }
    }

    private func exchange(code: String, verifier: String, clientID: String, redirectURI: String) async throws -> Tokens {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = [
            .init(name: "code", value: code), .init(name: "client_id", value: clientID),
            .init(name: "code_verifier", value: verifier), .init(name: "redirect_uri", value: redirectURI),
            .init(name: "grant_type", value: "authorization_code"),
        ]
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(Tokens.self, from: data)
    }

    private static func randomString() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded
    }

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        }
    }
}

private extension Data {
    var base64URLEncoded: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
