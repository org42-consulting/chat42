import SwiftUI

/// The conversation list: search at the top, rows below, "new chat" in the bar.
///
/// Behaviour mirrors `SidebarView` (search across the whole transcript,
/// recency-ordered rows, swipe to delete, context menu to rename or delete) in
/// the idiom iOS expects: `.searchable` instead of a custom field, swipe
/// actions instead of right-click, and a NavigationLink push on iPhone.
struct ConversationListScreen: View {
  @Environment(AppState.self) private var state
  @Environment(\.horizontalSizeClass) private var sizeClass
  @Environment(\.colorScheme) private var colorScheme
  @State private var searchText = ""
  @State private var renamingConversation: Conversation?
  @State private var renameText = ""
  @State private var showSettings = false
  @State private var showHelp = false

  var filteredConversations: [Conversation] {
    let ordered = state.conversationsByRecency
    guard !searchText.isEmpty else { return ordered }
    return ordered.filter { $0.matches(searchText) }
  }

  var body: some View {
    // ZStack, not a `.background` modifier: the NavigationStack and the List
    // inside it each draw their own opaque `systemBackground`, and
    // `.scrollContentBackground(.hidden)` only makes the List's layer clear —
    // it does not let a sibling *behind* the List show through (every
    // behind-the-List attempt here rendered white; a probe with the gradient
    // as the body's topmost layer rendered it fine). So the gradient rides as
    // the ZStack's bottom layer, and the List goes transparent on top of it.
    // Same colors as the macOS window — see `Color.chat42WindowGradient`.
    ZStack {
      Color.chat42WindowGradient(for: colorScheme)
        .ignoresSafeArea()
      if state.conversations.isEmpty {
        emptyState
      } else {
        list
      }
    }
    .navigationTitle(Text("sidebar.title"))
    .searchable(
      text: $searchText,
      placement: .navigationBarDrawer(displayMode: .always),
      prompt: Text("sidebar.search.placeholder")
    )
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        // Settings and Help live on the root toolbar, for both idioms: on
        // iPhone the list *is* the root screen, and on iPad it survives the
        // split view's column just fine.
        Button {
          showHelp = true
        } label: {
          Image(systemName: "questionmark.circle")
        }
        .accessibilityLabel(Text("help.menu.item"))

        Button {
          showSettings = true
        } label: {
          Image(systemName: "gearshape")
        }
        .accessibilityLabel(Text("sidebar.settings"))

        Button {
          state.newConversation()
        } label: {
          Image(systemName: "square.and.pencil")
        }
        .accessibilityLabel(Text("sidebar.new_chat.help"))
      }
    }
    .sheet(isPresented: $showSettings) {
      SettingsScreen()
        .environment(state)
    }
    .sheet(isPresented: $showHelp) {
      NavigationStack { HelpScreen() }
    }
    .confirmationDialog(
      renamingConversation?.displayTitle ?? "",
      isPresented: Binding(
        get: { renamingConversation != nil },
        set: { if !$0 { renamingConversation = nil } }
      ),
      titleVisibility: .visible
    ) {
      TextField("sidebar.rename.placeholder", text: $renameText)
      Button("alert.ok") {
        if let conversation = renamingConversation {
          state.renameConversation(conversation, title: renameText)
        }
        renamingConversation = nil
      }
      Button("alert.cancel", role: .cancel) { renamingConversation = nil }
    }
  }

  // MARK: - List

  private var list: some View {
    List {
      ForEach(filteredConversations) { conversation in
        row(conversation)
      }
      .onDelete { offsets in
        state.deleteConversations(at: offsets, in: filteredConversations)
      }
    }
    // Plain, not insetGrouped: the grouped style paints its own section cards
    // in `systemGroupedBackground`, which would cover the window gradient the
    // whole point of this style is to show. Plain rows over the transparent
    // list background let the macOS-identical gradient read through, the same
    // way the macOS sidebar's rows sit over its translucent panel.
    .listStyle(.plain)
    // Only the List's own scroll-content layer goes clear; the ZStack's
    // gradient below shows through. It must be applied to the List itself —
    // on an outer view it also dims whatever sits beneath the List.
    .scrollContentBackground(.hidden)
  }

  @ViewBuilder
  private func row(_ conversation: Conversation) -> some View {
    // On iPad the detail pane is beside the list, so tapping selects.
    // On iPhone the row navigates, because there is no beside.
    if sizeClass == .regular {
      Button {
        state.selectedConversationId = conversation.id
      } label: {
        label(conversation)
      }
      .buttonStyle(.plain)
      .listRowBackground(
        state.selectedConversationId == conversation.id
          ? Color.accentColor.opacity(0.18) : Color.clear
      )
      .swipeActions(edge: .trailing) {
        Button(role: .destructive) {
          state.deleteConversation(conversation)
        } label: {
          Label("sidebar.context.delete", systemImage: "trash")
        }
      }
      .contextMenu {
        Button("sidebar.context.rename") {
          renameText = conversation.displayTitle
          renamingConversation = conversation
        }
        Button(role: .destructive) {
          state.deleteConversation(conversation)
        } label: {
          Label("sidebar.context.delete", systemImage: "trash")
        }
      }
    } else {
      NavigationLink(value: conversation.id) {
        label(conversation)
      }
      .swipeActions(edge: .trailing) {
        Button(role: .destructive) {
          state.deleteConversation(conversation)
        } label: {
          Label("sidebar.context.delete", systemImage: "trash")
        }
      }
      .contextMenu {
        Button("sidebar.context.rename") {
          renameText = conversation.displayTitle
          renamingConversation = conversation
        }
        Button(role: .destructive) {
          state.deleteConversation(conversation)
        } label: {
          Label("sidebar.context.delete", systemImage: "trash")
        }
      }
    }
  }

  private func label(_ conversation: Conversation) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(conversation.displayTitle)
        .font(.body)
        .fontWeight(.medium)
        .lineLimit(1)
      HStack(spacing: 4) {
        Image(systemName: conversation.backend.systemImage)
          .font(.caption2)
          .foregroundStyle(.tertiary)
          .accessibilityHidden(true)
        Text(conversation.modelName.isEmpty ? "—" : conversation.modelName)
          .font(.caption)
          .foregroundStyle(.secondary)
          .lineLimit(1)
        if let preset = state.preset(id: conversation.presetId) {
          Text(preset.displayName)
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Color.primary.opacity(0.07), in: Capsule())
            .lineLimit(1)
        }
        if !conversation.pinnedDocuments.isEmpty {
          Label("\(conversation.pinnedDocuments.count)", systemImage: "paperclip")
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .labelStyle(.titleAndIcon)
        }
      }
      // When the hit was in the body rather than the title, show where.
      if !searchText.isEmpty,
        !conversation.displayTitle.localizedCaseInsensitiveContains(searchText),
        let snippet = conversation.snippet(matching: searchText)
      {
        Text(snippet)
          .font(.caption2)
          .foregroundStyle(.tertiary)
          .lineLimit(2)
      }
    }
    .padding(.vertical, 2)
  }

  // MARK: - Empty state

  private var emptyState: some View {
    VStack(spacing: 12) {
      Spacer()
      Image(systemName: "bubble.left.and.bubble.right")
        .font(.system(size: 36))
        .foregroundStyle(.tertiary)
      Text("sidebar.empty.title")
        .font(.callout)
        .foregroundStyle(.secondary)
      Button {
        state.newConversation()
      } label: {
        Text("sidebar.empty.button")
      }
      .buttonStyle(.bordered)
      Spacer()
    }
    .frame(maxWidth: .infinity)
  }
}
