import SwiftUI

/// The model's reasoning above its answer, folded away the way ChatGPT shows it.
///
/// Open while the model is still thinking, so a reasoning model shows progress
/// instead of a silent bubble for the first half minute. It folds itself once the
/// answer starts, and the user can reopen it; once they toggle it, their choice
/// sticks.
struct ReasoningView: View {
  let text: String
  let isThinking: Bool

  @State private var userExpanded: Bool?

  private var isExpanded: Binding<Bool> {
    Binding(
      get: { userExpanded ?? isThinking },
      set: { userExpanded = $0 }
    )
  }

  var body: some View {
    DisclosureGroup(isExpanded: isExpanded) {
      if !text.isEmpty {
        Text(text)
          .font(.callout)
          .foregroundStyle(.secondary)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.leading, 8)
          .overlay(alignment: .leading) {
            Rectangle()
              .fill(Color.secondary.opacity(0.3))
              .frame(width: 2)
          }
          .padding(.top, 4)
      }
    } label: {
      Label(
        isThinking
          ? String(localized: "message.reasoning.active")
          : String(localized: "message.reasoning.done"),
        systemImage: "brain"
      )
      .font(.caption)
      .foregroundStyle(.secondary)
    }
    .help(String(localized: "message.reasoning.help"))
  }
}
