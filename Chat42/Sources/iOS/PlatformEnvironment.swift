import SwiftUI

/// Injects the platform implementation into the environment so shared code
/// (`ChatInputView`, bubbles, settings) reaches the pasteboard and file pickers
/// without knowing which app it is compiled into.
private struct PlatformKey: EnvironmentKey {
  static let defaultValue: Platform = {
    #if canImport(AppKit)
      MacPlatform.shared
    #elseif canImport(UIKit)
      IOSPlatform.shared
    #endif
  }()
}

extension EnvironmentValues {
  var platform: Platform {
    get { self[PlatformKey.self] }
    set { self[PlatformKey.self] = newValue }
  }
}
