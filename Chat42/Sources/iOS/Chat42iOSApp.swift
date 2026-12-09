import SwiftUI

/// The iOS app's entry point.
///
/// One window, one scene: on iPhone the app *is* the chat. On iPad a
/// `NavigationSplitView` puts the conversation list beside the transcript, the
/// same shape the macOS app uses; on iPhone the same view collapses to a stack
/// automatically, which is exactly the behaviour UIKit's trait system is for.
@main
struct Chat42iOSApp: App {
  @State private var appState = AppState()
  private let mlxService = MLXService.shared

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(appState)
        .environment(mlxService)
        .environment(\.platform, IOSPlatform.shared)
        .task { await start() }
    }
  }

  @MainActor
  private func start() async {
    // The keychain read raises a prompt if the ACL does not match the binary;
    // after the first frame, the user can answer it with the app in view.
    await appState.loadGatewayCredentials()
    await mlxService.autoLoadIfEnabled()
  }
}
