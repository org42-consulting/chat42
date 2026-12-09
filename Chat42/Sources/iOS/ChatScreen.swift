import SwiftUI

/// One conversation: the toolbar (model selection, pinned docs, comparison,
/// export, clear), the transcript, and the composer.
///
/// The transcript logic is shared with macOS — `MessageBubbleView` and its
/// friends compile into both targets — so what lives here is the iOS framing:
/// the toolbar as a proper iOS toolbar, scroll-to-bottom behaviour for touch,
/// and the file importer for attachments.
struct ChatScreen: View {
  @Environment(AppState.self) private var state
  @Environment(\.colorScheme) private var colorScheme
  let conversation: Conversation

  @State private var inputText = ""
  @State private var pendingAttachments: [AttachedFile] = []
  @State private var showClearConfirmation = false
  @State private var showPinnedDocuments = false
  /// The export is handed to a share sheet rather than a save panel: Files,
  /// Mail, and whatever else the user has, instead of one destination.
  @State private var showShareSheet = false
  @State private var pendingShareItem: Any?

  var visibleMessages: [Message] {
    conversation.messages.filter { $0.role != .system }
  }

  /// One entry per rendered row, identical in shape to the macOS transcript:
  /// comparison replies collapse into a single row drawn as columns.
  private enum TranscriptRow: Identifiable {
    case single(Message)
    case comparison(groupId: UUID, messages: [Message])

    var id: UUID {
      switch self {
      case .single(let message): return message.id
      case .comparison(let groupId, _): return groupId
      }
    }
  }

  private var transcriptRows: [TranscriptRow] {
    var rows: [TranscriptRow] = []
    let messages = visibleMessages
    var index = 0
    while index < messages.count {
      let message = messages[index]
      guard let groupId = message.comparisonGroupId else {
        rows.append(.single(message))
        index += 1
        continue
      }
      var group: [Message] = []
      while index < messages.count, messages[index].comparisonGroupId == groupId {
        group.append(messages[index])
        index += 1
      }
      rows.append(.comparison(groupId: groupId, messages: group))
    }
    return rows
  }

  var body: some View {
    // ZStack, not a `.background` modifier: inside a `NavigationStack` the
    // container paints an opaque `systemBackground` over anything placed
    // behind the content. As the content's own bottom layer the gradient is
    // unambiguously under the messages and the input bar — the iOS
    // equivalent of the macOS window's gradient showing through the detail
    // pane. Same colors as the macOS detail pane; see `Color.chat42WindowGradient`.
    ZStack {
      Color.chat42WindowGradient(for: colorScheme)
        .ignoresSafeArea()
      VStack(spacing: 0) {
        if visibleMessages.isEmpty {
          welcomeView
        } else {
          messageList
        }
        ChatInputView(
          conversation: conversation,
          inputText: $inputText,
          onSend: sendMessage,
          pendingAttachments: $pendingAttachments
        )
        .environment(state)
      }
    }
    .navigationTitle(conversation.displayTitle)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { chatToolbar }
    .confirmationDialog(
      String(localized: "chat.clear.confirm.title"),
      isPresented: $showClearConfirmation
    ) {
      Button(String(localized: "chat.clear.confirm.action"), role: .destructive) {
        state.clearConversation(conversation)
      }
      Button(String(localized: "alert.cancel"), role: .cancel) {}
    } message: {
      Text("chat.clear.confirm.message")
    }
    .sheet(isPresented: $showPinnedDocuments) {
      PinnedDocumentsSheet(conversation: conversation)
        .environment(state)
        .presentationDetents([.medium, .large])
    }
    .sheet(isPresented: $showModelSelector) {
      ModelPickerSheet()
        .environment(state)
        .environment(MLXService.shared)
    }
    .sheet(isPresented: $showComparisonPicker) {
      ComparisonSheet(conversation: conversation)
        .environment(state)
        .environment(MLXService.shared)
        .presentationDetents([.medium])
    }
    .sheet(isPresented: $showShareSheet, onDismiss: { pendingShareItem = nil }) {
      if let pendingShareItem {
        ShareSheet(items: [pendingShareItem])
      }
    }
  }

  // MARK: - Toolbar

  @State private var showModelSelector = false
  @State private var showComparisonPicker = false

  private var chatToolbar: some ToolbarContent {
    ToolbarItemGroup(placement: .topBarTrailing) {
      // Model + backend selection lives in a sheet on iOS; the bar above the
      // transcript is too narrow for the segmented control plus a model menu.
      Button {
        showModelSelector = true
      } label: {
        HStack(spacing: 4) {
          Circle()
            .fill(
              state.activeBackend == .gateway
                ? (state.gatewayReachable ? Color.green : Color.red)
                : (mlxLoaded ? Color.green : Color.secondary)
            )
            .frame(width: 7, height: 7)
          Text(currentModelLabel)
            .font(.caption)
            .lineLimit(1)
        }
      }
      .help(String(localized: "model.backend.label"))

      Button {
        showPinnedDocuments = true
      } label: {
        Image(systemName: conversation.pinnedDocuments.isEmpty ? "pin" : "pin.fill")
      }
      .help(String(localized: "chat.pinned.help"))

      Button {
        showComparisonPicker = true
      } label: {
        Image(
          systemName: conversation.compareWith == nil
            ? "rectangle.split.2x1" : "rectangle.split.2x1.fill"
        )
      }
      .help(String(localized: "chat.compare.help"))

      Menu {
        Button {
          export()
        } label: {
          Label("chat.export.help", systemImage: "square.and.arrow.up")
        }
        Button(role: .destructive) {
          showClearConfirmation = true
        } label: {
          Label("chat.clear", systemImage: "trash")
        }
      } label: {
        Image(systemName: "ellipsis")
      }
      .disabled(visibleMessages.isEmpty)
    }
  }

  private var mlxLoaded: Bool {
    MLXService.shared.loadedModelId != nil
  }

  private var currentModelLabel: String {
    switch state.activeBackend {
    case .mlx: return MLXService.shared.loadedModelId ?? String(localized: "model.mlx.select")
    case .gateway:
      return state.selectedGatewayModel?.displayName
        ?? String(localized: "model.gateway.select")
    }
  }

  // MARK: - Welcome

  private var welcomeView: some View {
    VStack(spacing: 24) {
      Spacer()
      VStack(spacing: 12) {
        BrandLogoView(size: 88)
          .accessibilityHidden(true)
        Text("sidebar.title")
          .font(.largeTitle)
          .fontWeight(.bold)
        Text("chat.welcome.subtitle")
          .font(.callout)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }

      VStack(spacing: 8) {
        Text("chat.welcome.try_asking")
          .font(.caption)
          .foregroundStyle(.tertiary)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 24)

        ForEach(starterPromptKeys, id: \.self) { key in
          let localizedPrompt = String(localized: String.LocalizationValue(key))
          Button {
            inputText = localizedPrompt
          } label: {
            HStack {
              Text(localizedPrompt)
                .font(.callout)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
              Spacer()
              Image(systemName: "arrow.up.right")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
          }
          .buttonStyle(.plain)
          .padding(.horizontal, 24)
        }
      }
      .frame(maxWidth: 520)
      Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private let starterPromptKeys = [
    "chat.starter.quantum",
    "chat.starter.python",
    "chat.starter.swift_concurrency",
    "chat.starter.swiftui",
  ]

  // MARK: - Message list

  private var messageList: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(spacing: 16) {
          ForEach(transcriptRows) { row in
            switch row {
            case .single(let message):
              MessageBubbleView(
                message: message,
                conversation: conversation,
                canRegenerate: message.id == lastAssistantMessageId
              )
              .environment(state)
              .id(message.id)
              .transition(.opacity.combined(with: .move(edge: .bottom)))

            case .comparison(let groupId, let messages):
              comparisonRow(messages)
                .id(groupId)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
          }
        }
        .padding(.vertical, 16)
        // Generous measure on iPad; the transcript is a reading surface there.
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.2), value: visibleMessages.count)
      }
      .scrollDismissesKeyboard(.interactively)
      .onAppear {
        scrollToBottom(proxy: proxy, animated: false)
      }
      .onChange(of: conversation.messages.count) {
        scrollToBottom(proxy: proxy, animated: true)
      }
      .onChange(of: conversation.messages.last?.content) {
        // Unanimated during streaming: content updates ~20 times a second and
        // animating each flush stacks into a visible stutter.
        if conversation.messages.last?.isStreaming == true {
          scrollToBottom(proxy: proxy, animated: false)
        }
      }
    }
  }

  private func comparisonRow(_ messages: [Message]) -> some View {
    // Side by side when there is room (iPad landscape), stacked otherwise —
    // two columns of prose on a phone in portrait are unreadable.
    GeometryReader { geo in
      let wide = geo.size.width >= 700
      let columns: some View = {
        ForEach(messages) { message in
          VStack(alignment: .leading, spacing: 4) {
            Text(message.modelRef?.fullLabel ?? "")
              .font(.caption2)
              .fontWeight(.medium)
              .foregroundStyle(.secondary)
              .lineLimit(1)
            MessageBubbleView(
              message: message,
              conversation: conversation,
              canRegenerate: false,
              isComparisonColumn: true
            )
            .environment(state)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }()
      Group {
        if wide {
          HStack(alignment: .top, spacing: 12) { columns }
        } else {
          VStack(alignment: .leading, spacing: 16) { columns }
        }
      }
      .padding(.horizontal, 12)
    }
    .frame(minHeight: 200)
  }

  private var lastAssistantMessageId: UUID? {
    conversation.messages.last(where: { $0.role == .assistant })?.id
  }

  private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
    guard let lastId = visibleMessages.last?.id else { return }
    if animated {
      withAnimation(.easeOut(duration: 0.2)) {
        proxy.scrollTo(lastId, anchor: .bottom)
      }
    } else {
      proxy.scrollTo(lastId, anchor: .bottom)
    }
  }

  // MARK: - Actions

  private func sendMessage() {
    let text = inputText
    let attachments = pendingAttachments
    inputText = ""
    pendingAttachments = []
    state.sendMessage(text, attachments: attachments)
  }

  private func export() {
    let markdown = state.exportMarkdown(conversation)
    let name = "\(sanitizedFilename(conversation.displayTitle)).md"
    // The share sheet is the iOS save panel: it offers Files, Mail, and
    // whatever else the user has, where a panel could only offer Files.
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    do {
      try Data(markdown.utf8).write(to: url)
      pendingShareItem = url
      showShareSheet = true
    } catch {
      state.error = error.localizedDescription
    }
  }

  private func sanitizedFilename(_ title: String) -> String {
    let cleaned = title.filter { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" }
      .trimmingCharacters(in: .whitespaces)
    return cleaned.isEmpty ? "conversation" : String(cleaned.prefix(60))
  }
}
