import SwiftUI

// MARK: - Appearance

extension ColorScheme {
  /// Maps the stored Appearance setting to an override, or nil to follow the system.
  ///
  /// Shared by every window the app owns rather than restated per view: the setting
  /// is app-wide, and a window that read it differently would sit in the wrong
  /// appearance beside the others.
  public static func chat42Override(_ stored: String) -> ColorScheme? {
    switch stored {
    case "light": return .light
    case "dark": return .dark
    default: return nil
    }
  }
}
