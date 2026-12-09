import SwiftUI
import UIKit

/// A `UIActivityViewController` wrapped for SwiftUI presentation, with an
/// iPad-anchored popover.
struct ShareSheet: UIViewControllerRepresentable {
  let items: [Any]

  func makeUIViewController(context: Context) -> UIActivityViewController {
    UIActivityViewController(activityItems: items, applicationActivities: nil)
  }

  func updateUIViewController(
    _ controller: UIActivityViewController, context: Context
  ) {}
}
