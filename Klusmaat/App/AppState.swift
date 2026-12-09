import FirebaseAuth
import FirebaseFirestore
import Foundation
import Observation

enum MyJobsSection: String, CaseIterable, Identifiable {
    case posted = "Geplaatst"
    case helping = "Ik help"
    case saved = "Bewaard"
    var id: Self { self }
}

struct Toast: Identifiable, Equatable {
    enum Style { case success, info }

    let id = UUID()
    let message: String
    var icon = "checkmark.circle.fill"
    var style = Style.success
    var destination: MyJobsSection?
}

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    var selectedTab: AppTab = .search
    var myJobsSection = MyJobsSection.posted
    var toast: Toast?
    var isShowingPost = false
    var isTabBarHidden = false
    var isSignedIn = false
    // Tijdens het registreren blijft het registratiescherm staan tot ook het profiel is opgeslagen.
    var isRegistering = false {
        didSet { if !isRegistering { updateSignedIn() } }
    }

    // Profiel van wie is ingelogd, bv. voor de profielfoto rechtsboven.
    var profile = ProfileDetails()

    private var authListener: AuthStateDidChangeListenerHandle?
    private var profileListener: ListenerRegistration?

    func startListeningToAuth() {
        guard authListener == nil else { return }
        isSignedIn = Auth.auth().currentUser != nil
        authListener = Auth.auth().addStateDidChangeListener { _, user in
            self.updateSignedIn()
            self.listenToProfile()
            JobStore.shared.start(userId: user?.uid)
        }
        listenToProfile()
        JobStore.shared.start(userId: Auth.auth().currentUser?.uid)
    }

    private func listenToProfile() {
        profileListener?.remove()
        profileListener = nil
        guard let uid = Auth.auth().currentUser?.uid else {
            profile = ProfileDetails()
            return
        }
        profileListener = ProfileService().listenToProfile(uid: uid) { loaded, _ in
            self.profile = loaded
        }
    }

    private func updateSignedIn() {
        let signedIn = Auth.auth().currentUser != nil
        guard !isRegistering, signedIn != isSignedIn else { return }
        isSignedIn = signedIn
        selectedTab = .search
    }

    func show(_ message: String, icon: String = "checkmark.circle.fill",
              style: Toast.Style = .success, destination: MyJobsSection? = nil) {
        toast = Toast(message: message, icon: icon, style: style, destination: destination)
    }

    func openMyJobs(_ section: MyJobsSection) {
        myJobsSection = section
        selectedTab = .overview
    }
}
