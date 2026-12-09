import Foundation
#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import PhotosUI
  import UIKit
#endif
import SwiftUI
import UniformTypeIdentifiers

struct ChatInputView: View {
  @Environment(AppState.self) private var state
  @Environment(MLXService.self) private var mlxService
  let conversation: Conversation
  @Binding var inputText: String
  var onSend: () -> Void

  @Binding var pendingAttachments: [AttachedFile]
  @State private var isDragOver: Bool = false

  @State private var isFocused: Bool = false
  @State private var textEditorHeight: CGFloat = 36

  var canSend: Bool {
    (!inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !pendingAttachments.isEmpty)
      && !conversation.isSending
  }

  var body: some View {
    VStack(spacing: 0) {
      Divider()

      if !pendingAttachments.isEmpty {
        AttachmentRowView(attachments: $pendingAttachments)
          .padding(.horizontal, 16)
          .padding(.top, 10)
      }

      HStack(alignment: .bottom, spacing: 10) {
        attachButton
        inputField
        sendButton
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)

      HStack(spacing: 10) {
        Text("input.hint")
          .font(.caption2)
          .foregroundStyle(.tertiary)
        Spacer()
        contextMeter
        if let label = selectedModelLabel {
          Text(label)
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
      }
      .padding(.horizontal, 18)
      .padding(.bottom, 6)
    }
      .background(.ultraThinMaterial)
      .overlay(
        RoundedRectangle(cornerRadius: 8)
          .stroke(Color.accentColor.opacity(isDragOver ? 0.6 : 0), lineWidth: 2)
          .padding(2)
      )
      #if canImport(AppKit)
        .onDrop(of: [UTType.fileURL], isTargeted: $isDragOver) { providers in
          for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
              guard let url, url.isFileURL else { return }
              DispatchQueue.main.async { addAttachment(from: url) }
            }
          }
          return !providers.isEmpty
        }
      #endif
      .onAppear { isFocused = true }
  }

  // `@ViewBuilder` because the body is a sequence of statements that begin with
  // `let`: without it the computed property is an opaque single-expression type
  // and the compiler cannot infer one.
  @ViewBuilder
  private var contextMeter: some View {
    let usage = state.contextUsage(for: conversation)
    let fraction = usage.limit > 0 ? min(Double(usage.used) / Double(usage.limit), 1) : 0

    HStack(spacing: 5) {
      Capsule()
        .fill(Color.primary.opacity(0.12))
        .frame(width: 40, height: 4)
        .overlay(alignment: .leading) {
          Capsule()
            .fill(usage.isTrimming ? Color.orange : Color.accentColor.opacity(0.7))
            .frame(width: 40 * fraction, height: 4)
        }
        .accessibilityHidden(true)

      Text(compactTokens(usage.used) + " / " + compactTokens(usage.limit))
        .font(.caption2)
        .monospacedDigit()
        .foregroundStyle(usage.isTrimming ? Color.orange : Color.secondary.opacity(0.7))

      if let cost = state.estimatedCost(for: conversation) {
        Text(verbatim: "~\(cost)")
          .font(.caption2)
          .monospacedDigit()
          .foregroundStyle(.tertiary)
          .help(String(localized: "chat.cost.help"))
      }
    }
    .help(
      usage.isTrimming
        ? String(localized: "chat.context.trimming")
        : String(localized: "chat.context.help")
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      Text(String(format: String(localized: "chat.context.usage"), usage.used, usage.limit)))
  }

  private func compactTokens(_ count: Int) -> String {
    count >= 1000 ? "\(count / 1000)K" : "\(count)"
  }

  // MARK: - Input field

  private var inputField: some View {
    ZStack(alignment: .topLeading) {
      GrowingTextView(
        text: $inputText,
        height: $textEditorHeight,
        isFocused: $isFocused,
        maxHeight: 160,
        onCommit: { if canSend { onSend() } }
      )
      .frame(height: textEditorHeight)

      if inputText.isEmpty {
        Text("input.placeholder")
          .font(.body)
          .foregroundStyle(.tertiary)
          .padding(.leading, 11)
          .padding(.top, 8)
          .allowsHitTesting(false)
      }
    }
    .background(Color.inputBackground)
    .clipShape(RoundedRectangle(cornerRadius: 12))
    .overlay(
      RoundedRectangle(cornerRadius: 12)
        .strokeBorder(
          isFocused ? Color.accentColor.opacity(0.5) : Color.primary.opacity(0.12),
          lineWidth: 1
        )
    )
  }

  private var attachButton: some View {
    Button(action: openFilePicker) {
      Image(systemName: "paperclip")
        .font(.callout)
        .foregroundStyle(.secondary)
        .frame(width: 28, height: 28)
    }
    .buttonStyle(.plain)
    .help(String(localized: "input.attach.help"))
    .accessibilityLabel(Text("input.attach.help"))
    #if canImport(UIKit)
      .fileImporter(
        isPresented: $showFileImporter,
        allowedContentTypes: [.text, .pdf, .image],
        allowsMultipleSelection: true
      ) { result in
        if let urls = try? result.get() {
          for url in urls { addAttachment(from: url) }
        }
      }
      .photosPicker(
        isPresented: $showPhotosPicker,
        selection: $photoSelection,
        maxSelectionCount: 6,
        matching: .images
      )
      .onChange(of: photoSelection) {
        Task { await loadPickedPhotos() }
      }
    #endif
  }

  #if canImport(UIKit)
    @State private var showFileImporter = false
    @State private var showPhotosPicker = false
    @State private var photoSelection: [PhotosPickerItem] = []

    /// iOS has no drop-and-pick hybrid: the paperclip offers both routes,
    /// because "attach a photo" on a phone means the photo library, not Files.
    private func openFilePicker() {
      showFileImporter = true
    }

    @MainActor
    private func loadPickedPhotos() async {
      for item in photoSelection {
        guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
        let file = AttachedFile(
          url: URL(fileURLWithPath: "/tmp/photo.jpg"), name: "photo.jpg", type: .image,
          data: data, mimeType: "image/jpeg")
        pendingAttachments.append(file)
      }
      photoSelection = []
    }

    private func addAttachment(from url: URL) {
      do {
        // Security-scoped: a picked URL is only readable for the duration of
        // the import unless it is opened here.
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        let file = try AttachmentProcessor.makeAttachedFile(url: url)
        pendingAttachments.append(file)
      } catch {
        state.error = error.localizedDescription
      }
    }
  #else
    private func openFilePicker() {
      let panel = NSOpenPanel()
      panel.canChooseFiles = true
      panel.canChooseDirectories = false
      panel.allowsMultipleSelection = true
      panel.allowedContentTypes = [.text, .pdf, .image]
      panel.begin { response in
        guard response == .OK else { return }
        DispatchQueue.main.async {
          for url in panel.urls {
            addAttachment(from: url)
          }
        }
      }
    }

    private func addAttachment(from url: URL) {
      do {
        let file = try AttachmentProcessor.makeAttachedFile(url: url)
        pendingAttachments.append(file)
      } catch AttachmentProcessingError.unsupportedType {
        // Silently ignore unsupported types dropped onto the input area.
      } catch {
        let alert = NSAlert()
        alert.messageText = String(localized: "input.attach.failed")
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
      }
    }
  #endif

  // MARK: - Send button

  private var sendButton: some View {
    Button {
      if conversation.isSending {
        state.stopStreaming(in: conversation)
      } else {
        onSend()
      }
    } label: {
      ZStack {
        Circle()
          .fill(
            conversation.isSending
              ? Color.red.opacity(0.85)
              : (canSend ? Color.accentColor : Color.primary.opacity(0.12))
          )
          .frame(width: 36, height: 36)
        Image(systemName: conversation.isSending ? "stop.fill" : "arrow.up")
          .font(.callout)
          .fontWeight(.semibold)
          .foregroundStyle(conversation.isSending || canSend ? .white : Color.secondary)
      }
    }
    .buttonStyle(.plain)
    .keyboardShortcut(.return, modifiers: [])
    .disabled(!canSend && !conversation.isSending)
    .help(
      conversation.isSending
        ? String(localized: "input.stop.help")
        : String(localized: "input.send.help")
    )
    .accessibilityLabel(
      Text(conversation.isSending ? "input.stop.help" : "input.send.help")
    )
    .animation(.easeInOut(duration: 0.15), value: conversation.isSending)
    .animation(.easeInOut(duration: 0.15), value: canSend)
  }

  private var selectedModelLabel: String? {
    switch state.activeBackend {
    case .mlx:
      return mlxService.loadedModelId.map { "MLX · \($0.components(separatedBy: "/").last ?? $0)" }
    case .gateway: return state.selectedGatewayModel.map { "Gateway · \($0.displayName)" }
    }
  }
}

// MARK: - Growing text view

/// One growing multi-line input, per platform.
///
/// macOS wraps an `NSTextView` so Return sends and Shift-Return inserts a newline
/// exactly as the app has always behaved. iOS uses `TextField(axis: .vertical)`,
/// which grows on its own and keeps the keyboard's own return key.
#if canImport(AppKit)

  struct GrowingTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    @Binding var isFocused: Bool
    let maxHeight: CGFloat
    let onCommit: () -> Void

    private static let inset = NSSize(width: 6, height: 8)

    func makeNSView(context: Context) -> NSScrollView {
      let scrollView = NSScrollView()
      scrollView.hasVerticalScroller = false
      scrollView.hasHorizontalScroller = false
      scrollView.drawsBackground = false
      scrollView.borderType = .noBorder

      let tv = FocusAwareTextView()
      tv.delegate = context.coordinator
      tv.isRichText = false
      tv.allowsUndo = true
      tv.font = .preferredFont(forTextStyle: .body, options: [:])
      tv.drawsBackground = false
      tv.isVerticallyResizable = true
      tv.isHorizontallyResizable = false
      tv.autoresizingMask = [.width]
      tv.textContainer?.widthTracksTextView = true
      tv.textContainerInset = Self.inset
      tv.onFocusChange = { focused in
        DispatchQueue.main.async { context.coordinator.parent.isFocused = focused }
      }

      scrollView.documentView = tv
      DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
      return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
      guard let tv = scrollView.documentView as? NSTextView else { return }
      if tv.string != text {
        let sel = tv.selectedRanges
        tv.string = text
        tv.selectedRanges = sel
      }
      recalcHeight(tv)
    }

    func recalcHeight(_ tv: NSTextView) {
      guard let lm = tv.layoutManager, let tc = tv.textContainer else { return }
      lm.ensureLayout(for: tc)
      let used = lm.usedRect(for: tc).height
      let newH = min(max(36, used + Self.inset.height * 2), maxHeight)
      if abs(newH - height) > 0.5 {
        DispatchQueue.main.async { self.height = newH }
      }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextViewDelegate {
      var parent: GrowingTextView
      init(_ parent: GrowingTextView) { self.parent = parent }

      func textDidChange(_ notification: Notification) {
        guard let tv = notification.object as? NSTextView else { return }
        parent.text = tv.string
        parent.recalcHeight(tv)
      }

      func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
          if NSEvent.modifierFlags.contains(.shift) {
            textView.insertNewlineIgnoringFieldEditor(nil)
            return true
          }
          parent.onCommit()
          return true
        }
        return false
      }
    }
  }

  private final class FocusAwareTextView: NSTextView {
    var onFocusChange: ((Bool) -> Void)?

    override func becomeFirstResponder() -> Bool {
      let result = super.becomeFirstResponder()
      if result { onFocusChange?(true) }
      return result
    }

    override func resignFirstResponder() -> Bool {
      let result = super.resignFirstResponder()
      if result { onFocusChange?(false) }
      return result
    }
  }

#elseif canImport(UIKit)

  /// iOS: `axis: .vertical` grows with content. The height binding is kept so
  /// the composer's layout code is shared; iOS just reports what it settled on.
  ///
  /// A `FocusState` rather than the `isFocused` binding the macOS wrapper
  /// consumes: `TextField.focused(_:)` wants exactly that type, and the
  /// composer's `isFocused` drives only the border highlight, which the
  /// `@FocusState` below mirrors back into it.
  struct GrowingTextView: View {
    @Binding var text: String
    @Binding var height: CGFloat
    @Binding var isFocused: Bool
    let maxHeight: CGFloat
    let onCommit: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
      TextField("input.placeholder", text: $text, axis: .vertical)
        .lineLimit(1...8)
        .focused($focused)
        .onSubmit { if focused { onCommit() } }
        .onAppear { focused = true }
        .onChange(of: focused) { _, now in isFocused = now }
    }
  }

#endif

