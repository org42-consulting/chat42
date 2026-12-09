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

// MARK: - Brand colors

/// The app's window background, shared by both platforms.
///
/// The macOS window paints a diagonal gradient from the base surface colour into a
/// tinted teal; the iOS screens paint the same thing behind their content, so the
/// two apps read as one product. The RGB values are the macOS ones verbatim —
/// changing one without the other would split the brand.
extension Color {
  /// The full window gradient. `.bottomLeading → .topTrailing`, exactly as the
  /// macOS detail pane draws it. `scheme` is the environment's resolved colour
  /// scheme, so an app forced to light mode still gets the light gradient.
  static func chat42WindowGradient(for scheme: ColorScheme) -> LinearGradient {
    LinearGradient(
      colors: [
        scheme == .dark ? .black : .white,
        scheme == .dark
          ? Color(red: 0.363, green: 0.426, blue: 0.439)
          : Color(red: 0.725, green: 0.851, blue: 0.878),
      ],
      startPoint: .bottomLeading,
      endPoint: .topTrailing
    )
  }
}
