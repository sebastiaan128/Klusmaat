import FirebaseCore
import SwiftUI

@main
struct KlusmaatApp: App {

  init() {
    FirebaseApp.configure()
    AppState.shared.startListeningToAuth()
  }

  var body: some Scene {
    WindowGroup {
      RootView()
    }
  }
}
