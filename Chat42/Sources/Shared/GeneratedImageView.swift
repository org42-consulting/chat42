import Foundation
#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#endif
import SwiftUI

/// The platform's image type, boxed so the load helper below reads once.
#if canImport(AppKit)
  typealias Chat42Image = NSImage
  private func chat42MakeImage(_ data: Data) -> NSImage? { NSImage(data: data) }
#elseif canImport(UIKit)
  typealias Chat42Image = UIImage
  private func chat42MakeImage(_ data: Data) -> UIImage? { UIImage(data: data) }
#endif

/// Renders a model-generated image from `ImageStore`, with save and copy actions.
struct GeneratedImageView: View {
  let attachment: MessageAttachment
  @State private var isCopied = false
  /// Loaded once per appearance. As a computed property this re-read and re-decoded
  /// the PNG on every body evaluation — including on every token of a later reply
  /// streaming into the same conversation.
  @State private var image: Chat42Image?
  @State private var didAttemptLoad = false

  var body: some View {
    Group {
      if let image {
        loaded(image)
      } else if didAttemptLoad {
        // The file is gone — the conversation was cleared, or the store was pruned.
        Label(String(localized: "image.missing"), systemImage: "photo.badge.exclamationmark")
          .font(.caption)
          .foregroundStyle(.secondary)
      } else {
        ProgressView()
          .controlSize(.small)
          .frame(width: 120, height: 120)
      }
    }
    .task(id: attachment.storedFilename) {
      await load()
    }
  }

  #if canImport(AppKit)
    private func loaded(_ image: NSImage) -> some View {
      imageBody {
        Image(nsImage: image)
          .resizable()
          .scaledToFit()
      }
    }
  #elseif canImport(UIKit)
    private func loaded(_ image: UIImage) -> some View {
      imageBody {
        Image(uiImage: image)
          .resizable()
          .scaledToFit()
      }
    }
  #endif

  private func imageBody(@ViewBuilder _ picture: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      picture()
        .frame(maxWidth: 360, maxHeight: 360)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
          RoundedRectangle(cornerRadius: 12)
            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .accessibilityLabel(Text(attachment.name))

      HStack(spacing: 12) {
        Button(action: save) {
          Label(String(localized: "image.save"), systemImage: "square.and.arrow.down")
        }
        .help(String(localized: "image.save"))
        .accessibilityLabel(Text("image.save"))

        Button {
          copyImage()
        } label: {
          Label(
            isCopied ? String(localized: "image.copied") : String(localized: "image.copy"),
            systemImage: isCopied ? "checkmark" : "doc.on.doc")
        }
        .help(String(localized: "image.copy"))
        .accessibilityLabel(Text("image.copy"))
      }
      .buttonStyle(.plain)
      .font(.caption)
      .foregroundStyle(isCopied ? Color.green : Color.secondary)
    }
  }

  /// Reads the file off the main actor, then wraps it here.
  ///
  /// Only the read crosses the boundary: `Data` is Sendable and the platform
  /// image type is not, so building the image on the far side would be sending
  /// a non-Sendable value back to the main actor. That costs nothing in
  /// practice — both frameworks decode lazily at draw time, so the disk read is
  /// the part worth moving off-main.
  private func load() async {
    guard let filename = attachment.storedFilename else {
      didAttemptLoad = true
      return
    }
    let data: Data? = await Task.detached(priority: .userInitiated) {
      ImageStore.load(filename)
    }.value
    if let data {
      image = chat42MakeImage(data)
    }
    didAttemptLoad = true
  }

  private func save() {
    #if canImport(AppKit)
      guard let filename = attachment.storedFilename else { return }
      let panel = NSSavePanel()
      panel.allowedContentTypes = [.png]
      panel.nameFieldStringValue = attachment.name
      panel.begin { response in
        guard response == .OK, let destination = panel.url else { return }
        DispatchQueue.main.async {
          guard let data = ImageStore.load(filename) else { return }
          try? data.write(to: destination)
        }
      }
    #elseif canImport(UIKit)
      // The share sheet is the iOS save panel: Files, Mail, and whatever else
      // the user has, where a panel could only offer Files.
      guard let filename = attachment.storedFilename,
        let data = ImageStore.load(filename)
      else { return }
      let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(attachment.name)
      try? data.write(to: url)
      let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
      if let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene }).first,
        let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
      {
        var presenter: UIViewController = root
        while let presented = presenter.presentedViewController { presenter = presented }
        if let popover = activity.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(
            x: presenter.view.bounds.midX, y: presenter.view.bounds.midY,
            width: 1, height: 1)
          popover.permittedArrowDirections = []
        }
        presenter.present(activity, animated: true)
      }
    #endif
  }

  private func copyImage() {
    #if canImport(AppKit)
      NSPasteboard.general.clearContents()
      if let image {
        NSPasteboard.general.writeObjects([image])
      }
    #elseif canImport(UIKit)
      if let image {
        UIPasteboard.general.image = image
      }
    #endif
    isCopied = true
    Task {
      try? await Task.sleep(for: .milliseconds(1500))
      isCopied = false
    }
  }
}
