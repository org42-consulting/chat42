import SwiftUI
import UniformTypeIdentifiers

/// Manages the documents kept in a conversation's context for every turn,
/// as an iOS sheet.
///
/// The macOS twin is `PinnedDocumentsView`, a popover; the content and the
/// actions are identical, the framing is a sheet with a file importer, because
/// a popover cannot present one.
struct PinnedDocumentsSheet: View {
  @Environment(AppState.self) private var state
  @Environment(\.dismiss) private var dismiss
  let conversation: Conversation

  @State private var errorMessage: String?
  @State private var showFileImporter = false

  var body: some View {
    NavigationStack {
      VStack(alignment: .leading, spacing: 10) {
        List {
          Section {
            Text("chat.pinned.description")
              .font(.caption)
              .foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          if conversation.pinnedDocuments.isEmpty {
            Section {
              Text("chat.pinned.empty")
                .font(.callout)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12)
            }
          } else {
            Section {
              ForEach(conversation.pinnedDocuments) { document in
                HStack(spacing: 8) {
                  Image(systemName: "doc.text")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                  VStack(alignment: .leading, spacing: 1) {
                    Text(document.name)
                      .font(.callout)
                      .lineLimit(1)
                      .truncationMode(.middle)
                    Text(
                      "\(document.formattedSize) · \(ContextBuilder.estimatedTokens(document.text)) \(String(localized: "chat.pinned.tokens"))"
                    )
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                  }
                  Spacer()
                  Button {
                    state.unpinDocument(document, from: conversation)
                  } label: {
                    Image(systemName: "xmark.circle.fill")
                      .foregroundStyle(.secondary)
                  }
                  .buttonStyle(.plain)
                  .help(String(localized: "chat.pinned.remove"))
                  .accessibilityLabel(
                    Text(
                      String(
                        format: String(localized: "chat.pinned.remove.a11y"),
                        document.name)))
                }
                .padding(.vertical, 3)
              }
            }
          }

          if let errorMessage {
            Section {
              Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .listStyle(.insetGrouped)

        // Pinned text is charged against the same budget as history, so a large
        // file quietly leaves less room for the conversation itself.
        let usage = state.contextUsage(for: conversation)
        HStack {
          Button {
            showFileImporter = true
          } label: {
            Label(String(localized: "chat.pinned.add"), systemImage: "plus")
          }
          .buttonStyle(.bordered)
          Spacer()
          Text(
            String(
              format: String(localized: "chat.context.usage"),
              usage.used, usage.limit)
          )
          .font(.caption2)
          .foregroundStyle(usage.isTrimming ? .orange : .secondary)
          .monospacedDigit()
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
      }
      .navigationTitle(Text("chat.pinned.title"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("alert.ok") { dismiss() }
        }
      }
      .fileImporter(
        isPresented: $showFileImporter,
        allowedContentTypes: [.text, .pdf],
        allowsMultipleSelection: true
      ) { result in
        // Images are excluded on purpose: pinning stores extracted text, and
        // an image has none to keep in context.
        guard let urls = try? result.get() else { return }
        errorMessage = nil
        for url in urls {
          do {
            // Security-scoped: a picked URL is only readable for the duration
            // of the import unless it is opened here.
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
            let file = try AttachmentProcessor.makeAttachedFile(url: url)
            try state.pinDocument(file, to: conversation)
          } catch {
            errorMessage = error.localizedDescription
          }
        }
      }
    }
  }
}
