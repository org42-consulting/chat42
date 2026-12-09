import Foundation

#if canImport(AppKit)
  import AppKit
  import UniformTypeIdentifiers
#elseif canImport(UIKit)
  import UIKit
  import UniformTypeIdentifiers
#endif

/// Platform seams for the small set of AppKit/UIKit APIs the shared code touches.
///
/// `Chat42/Sources/Core` compiles unmodified into both the macOS and iOS targets.
/// Everything that differs between the two — the pasteboard, image types, file
/// pickers, save panels — is reached through a `Platform` protocol instead, with
/// one concrete implementation per platform in `Chat42/Sources` (macOS) and
/// `Chat42/Sources/iOS`. That keeps the transcript logic, the gateway service,
/// and `AppState` single-sourced: a bug fixed in the send pipeline is fixed for
/// both apps.
///
/// Views stay per-platform. A SwiftUI control that looks identical in source
/// (`Picker`, `Menu`, `Form`) renders differently on each platform and often
/// *needs* to be different — a macOS `Settings` scene has no iOS equivalent —
/// so sharing those views would buy conditional compilation at every line and
/// save nothing.
protocol Platform: Sendable {
  var pasteboard: Pasteboarding { get }
  var documents: DocumentProviding { get }
  var images: ImageProviding { get }
  /// Replaces the macOS `NSApp.activate(...)` + "bring window forward" pair used
  /// by Quick ask's "Open in Chat42". No-op on iOS, where opening *is* that.
  func bringAppForward()
}

protocol Pasteboarding: Sendable {
  func setString(_ string: String)
  func setImage(_ data: Data)
}

protocol ImageProviding {
  /// Decodes image bytes for display. `Sendable` boxes so the load can happen
  /// off the main actor and still cross back.
  func makeImage(data: Data) -> Any?
}

protocol DocumentProviding: Sendable {
  /// Presents an open panel (macOS) or documents/photo picker (iOS) and calls
  /// `onURLs` on the main actor with what the user chose.
  @MainActor
  func pickFiles(
    contentTypes: [String],
    allowsMultipleSelection: Bool,
    onURLs: @escaping @MainActor ([URL]) -> Void
  )

  /// Presents a save panel (macOS) or share sheet (iOS) for `data`.
  @MainActor
  func save(data: Data, suggestedName: String, contentType: String)
}

#if canImport(AppKit)
  /// macOS implementation. Pasteboard, save/open panels and the "activate the
  /// app" behaviour, all in AppKit.
  enum MacPlatform: Platform {
    case shared

    var pasteboard: Pasteboarding { MacPasteboard() }
    var documents: DocumentProviding { MacDocuments() }
    var images: ImageProviding { MacImages() }

    func bringAppForward() {
      NSApp.activate(ignoringOtherApps: true)
      NSApp.windows.first { $0.isVisible && $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
    }
  }

  struct MacPasteboard: Pasteboarding {
    func setString(_ string: String) {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(string, forType: .string)
    }

    func setImage(_ data: Data) {
      NSPasteboard.general.clearContents()
      if let image = NSImage(data: data) {
        NSPasteboard.general.writeObjects([image])
      }
    }
  }

  struct MacImages: ImageProviding {
    func makeImage(data: Data) -> Any? { NSImage(data: data) }
  }

  @MainActor
  struct MacDocuments: DocumentProviding {
    func pickFiles(
      contentTypes: [String],
      allowsMultipleSelection: Bool,
      onURLs: @escaping @MainActor ([URL]) -> Void
    ) {
      let panel = NSOpenPanel()
      panel.canChooseFiles = true
      panel.canChooseDirectories = false
      panel.allowsMultipleSelection = allowsMultipleSelection
      panel.allowedContentTypes = contentTypes.compactMap {
        UTType(filenameExtension: $0)
      }
      panel.begin { response in
        guard response == .OK else { return }
        Task { @MainActor in onURLs(panel.urls) }
      }
    }

    func save(data: Data, suggestedName: String, contentType: String) {
      let panel = NSSavePanel()
      panel.nameFieldStringValue = suggestedName
      if let type = UTType(filenameExtension: contentType) {
        panel.allowedContentTypes = [type]
      }
      panel.begin { response in
        guard response == .OK, let url = panel.url else { return }
        Task { @MainActor in
          try? data.write(to: url)
        }
      }
    }
  }
#elseif canImport(UIKit)
  /// iOS implementation.
  enum IOSPlatform: Platform {
    case shared

    var pasteboard: Pasteboarding { UIPasteboardProxy() }
    var documents: DocumentProviding { IOSDocuments() }
    var images: ImageProviding { IOSImages() }

    func bringAppForward() {
      // Opening the conversation already *is* coming forward on iOS.
    }
  }

  /// The main-actor bridge to `UIPasteboard`. UIKit asks for the main thread,
  /// and every call site here is a tap handler, so hopping through the main
  /// actor is free.
  struct UIPasteboardProxy: Pasteboarding {
    func setString(_ string: String) {
      Task { @MainActor in UIPasteboard.general.string = string }
    }

    func setImage(_ data: Data) {
      Task { @MainActor in UIPasteboard.general.image = UIImage(data: data) }
    }
  }

  struct IOSImages: ImageProviding {
    func makeImage(data: Data) -> Any? { UIImage(data: data) }
  }

  @MainActor
  struct IOSDocuments: DocumentProviding {
    func pickFiles(
      contentTypes: [String],
      allowsMultipleSelection: Bool,
      onURLs: @escaping @MainActor ([URL]) -> Void
    ) {
      // iOS hands us no AppKit panel; the composer's paperclip goes through
      // `fileImporter`/`photosPicker` views instead, which are presented per
      // call site. This path exists for completeness (and is used by the
      // pinned-documents sheet on iPad, where a popover cannot hold the pickers).
      var config = URLComponents()
      config.query = ""
      let types: [UTType] = contentTypes.compactMap { UTType(filenameExtension: $0) }
      guard !types.isEmpty else { return }
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: types)
      picker.allowsMultipleSelection = allowsMultipleSelection
      DocumentsPickerCoordinator.onURLs = onURLs
      DocumentsPickerCoordinator.present(picker)
    }

    func save(data: Data, suggestedName: String, contentType: String) {
      guard let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(suggestedName) as URL?
      else { return }
      do {
        try data.write(to: url)
      } catch {
        return
      }
      let activity = UIActivityViewController(
        activityItems: [url], applicationActivities: nil)
      DocumentsPickerCoordinator.present(activity)
    }
  }

  /// Holds the one presented picker and forwards its result. A tiny object
  /// because `UIDocumentPickerViewController` is a UIKit class that must be
  /// retained by something while on screen.
  @MainActor
  final class DocumentsPickerCoordinator: NSObject, UIDocumentPickerDelegate {
    @MainActor static var onURLs: (@MainActor ([URL]) -> Void)?
    private static var retained: UIViewController?

    static func present(_ controller: UIViewController) {
      guard let root = topViewController() else { return }
      retained = controller
      if let picker = controller as? UIDocumentPickerViewController {
        picker.delegate = retainedPickerDelegate
      }
      root.present(controller, animated: true)
    }

    /// Retained because UIKit asks for a delegate without retaining it, and the
    /// picker only calls back while it is on screen.
    private static let retainedPickerDelegate = DocumentsPickerCoordinator()

    nonisolated func documentPicker(
      _ controller: UIDocumentPickerViewController,
      didPickDocumentsAt urls: [URL]
    ) {
      Task { @MainActor in
        DocumentsPickerCoordinator.retained?.dismiss(animated: true)
        DocumentsPickerCoordinator.retained = nil
        DocumentsPickerCoordinator.onURLs?(urls)
      }
    }

    nonisolated func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
      Task { @MainActor in
        DocumentsPickerCoordinator.retained?.dismiss(animated: true)
        DocumentsPickerCoordinator.retained = nil
      }
    }

    private static func topViewController() -> UIViewController? {
      guard let scene = UIApplication.shared.connectedScenes
        .compactMap({ ($0 as? UIWindowScene) }).first
      else { return nil }
      var top = scene.windows.first { $0.isKeyWindow }?.rootViewController
      while let presented = top?.presentedViewController {
        top = presented
      }
      return top
    }
  }
#endif
