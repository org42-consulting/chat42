import SwiftUI

/// Root layout, per idiom.
///
/// iPad (regular width): a `NavigationSplitView` — conversations on the left,
/// transcript on the right, settings and help as sheets. The same arrangement
/// the macOS app uses, because it is the right one when there is room for it.
///
/// iPhone (compact width): a `NavigationStack`. The conversation list is the
/// root; a chat pushes over it. Settings and help are full-screen covers,
/// offered from the list's own toolbar.
struct RootView: View {
  @Environment(AppState.self) private var state
  @Environment(\.horizontalSizeClass) private var sizeClass
  @AppStorage("colorScheme") private var colorSchemeRaw: String = "system"

  var body: some View {
    Group {
      if sizeClass == .regular {
        iPadLayout
      } else {
        iPhoneLayout
      }
    }
    // Painted by each screen as the bottom layer of its own content: a
    // `NavigationStack` draws an opaque `systemBackground` over anything
    // merely *behind* it, so a root-level gradient never reaches the eye.
    .preferredColorScheme(.chat42Override(colorSchemeRaw))
    .task {
      // Without this the Gateway backend shows "Offline" with an empty model
      // list on every launch until Settings is opened or refresh is pressed.
      if !state.gatewayBaseURL.isEmpty {
        await state.refreshGatewayModels()
      }
    }
    .alert(
      "alert.error.title",
      isPresented: Binding(
        get: { state.error != nil },
        set: { if !$0 { state.error = nil } }
      )
    ) {
      Button("alert.ok") { state.error = nil }
    } message: {
      Text(state.error ?? "")
    }
  }

  // MARK: - iPad

  @ViewBuilder
  private var iPadLayout: some View {
    NavigationSplitView {
      ConversationListScreen()
        .navigationSplitViewColumnWidth(min: 260, ideal: 300)
    } detail: {
      if let conversation = state.selectedConversation {
        ChatScreen(conversation: conversation)
          .id(conversation.id)
      } else {
        EmptyChatScreen()
      }
    }
  }

  // MARK: - iPhone

  @ViewBuilder
  private var iPhoneLayout: some View {
    NavigationStack {
      ConversationListScreen()
        .navigationDestination(for: UUID.self) { id in
          if let conversation = state.conversations.first(where: { $0.id == id }) {
            ChatScreen(conversation: conversation)
              .id(conversation.id)
          }
        }
    }
  }
}

/// Shown in the iPad detail pane when nothing is selected.
private struct EmptyChatScreen: View {
  @Environment(AppState.self) private var state

  var body: some View {
    VStack(spacing: 16) {
      BrandLogoView()

      Text("chat.no_selection")
        .font(.callout)
        .foregroundStyle(.secondary)

      Button {
        state.newConversation()
      } label: {
        Text("chat.new")
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
