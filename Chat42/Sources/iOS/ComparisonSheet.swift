import SwiftUI

/// Picks the second model for a comparison, or turns it off.
///
/// Mirrors the macOS toolbar's comparison `Menu`: the same list — every model
/// that could answer right now, image models excluded because a picture is not
/// a comparable reply — presented where a phone can actually tap it.
struct ComparisonSheet: View {
  @Environment(AppState.self) private var state
  @Environment(\.dismiss) private var dismiss
  let conversation: Conversation

  var body: some View {
    NavigationStack {
      List {
        Button {
          state.setComparison(nil, in: conversation)
          dismiss()
        } label: {
          label(
            title: String(localized: "chat.compare.off"),
            selected: conversation.compareWith == nil)
        }

        ForEach(state.availableModels) { ref in
          Button {
            state.setComparison(ref, in: conversation)
            dismiss()
          } label: {
            label(title: ref.fullLabel, selected: conversation.compareWith == ref)
          }
        }
      }
      .navigationTitle(Text(String(localized: "chat.compare.help")))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("alert.ok") { dismiss() }
        }
      }
    }
  }

  @ViewBuilder
  private func label(title: String, selected: Bool) -> some View {
    HStack {
      Text(title)
        .font(.callout)
      Spacer()
      if selected {
        Image(systemName: "checkmark")
          .font(.caption)
          .foregroundStyle(Color.accentColor)
      }
    }
  }
}
