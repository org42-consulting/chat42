import Foundation
#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#endif
import SwiftUI

/// The app's own icon, shown on the two empty states.
///
/// Reads the *installed* icon rather than shipping a second copy of the
/// artwork, so the empty state can never drift from the icon in the Dock (macOS)
/// or on the Home Screen (iOS).
///
/// On macOS the lookup is `NSImage(named: NSImage.applicationIconName)`. On iOS
/// the app icon is not addressable through `UIImage(named:)` — it lives in the
/// compiled asset catalog under a name the public API does not promise — so the
/// largest slot the `AppIcon.appiconset` ships (1024pt) is committed beside the
/// transcript artwork as its own imageset. Both come out of
/// `design/AppIcon/generate.py`, so they are regenerated together and cannot
/// drift.
struct BrandLogoView: View {
  /// Rendered edge length. The icon is square.
  var size: CGFloat = 128

  var body: some View {
    #if canImport(AppKit)
      if let icon = NSImage(named: NSImage.applicationIconName) {
        Image(nsImage: icon)
          .resizable()
          .interpolation(.high)
          .scaledToFit()
          .frame(width: size, height: size)
          // The icon's own background is a pale teal, and it sits on the window's
          // pale teal gradient — close enough that the squircle edge all but
          // disappears and the crimson bubble does the work alone. A soft shadow
          // lifts it off the panel. Scaled with `size` so both empty states get
          // the same weight of shadow rather than the same pixel radius.
          .shadow(color: .black.opacity(0.20), radius: size * 0.09, y: size * 0.03)
      }
    #elseif canImport(UIKit)
      Image("AppIconArtwork")
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: size * 0.08, y: size * 0.03)
    #endif
  }
}
