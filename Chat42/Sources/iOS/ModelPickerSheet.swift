import SwiftUI

/// The model and backend picker, as an iOS sheet.
///
/// The macOS app keeps this in the chat toolbar (a segmented control plus a
/// model menu). On a phone that is too much for a toolbar, so the toolbar
/// button opens this sheet instead: backend at the top, then the models of
/// whichever backend is active. Comparison and "retry with" pickers reuse the
/// same list shape through `availableModels`.
struct ModelPickerSheet: View {
  @Environment(AppState.self) private var state
  @Environment(MLXService.self) private var mlxService
  @Environment(\.dismiss) private var dismiss

  /// When set, the sheet chooses a comparison partner rather than the active
  /// model, and "No comparison" clears it.
  var comparisonFor: Conversation?

  var body: some View {
    NavigationStack {
      List {
        Section(String(localized: "model.backend.label")) {
          ForEach(AIBackend.allCases, id: \.self) { backend in
            Button {
              state.activeBackend = backend
            } label: {
              label(
                title: backend.rawValue,
                selected: state.activeBackend == backend,
                systemImage: backend.systemImage)
            }
          }
        }

        Section(modelsSectionTitle) {
          switch state.activeBackend {
          case .gateway:
            if state.gatewayModels.isEmpty {
              Text(
                state.gatewayReachable
                  ? String(localized: "model.gateway.no_models")
                  : String(localized: "model.gateway.not_connected")
              )
              .foregroundStyle(.secondary)
              .font(.callout)
            } else {
              // Image models go to a different endpoint, so they are listed
              // apart rather than mixed in with models that return text.
              let chatModels = state.gatewayModels.filter { !$0.isImageGeneration }
              let imageModels = state.gatewayModels.filter(\.isImageGeneration)
              ForEach(chatModels) { model in
                Button {
                  state.selectedGatewayModel = model
                  dismiss()
                } label: {
                  label(
                    title: model.displayName,
                    subtitle: model.ownedBy,
                    selected: model.id == state.selectedGatewayModel?.id)
                }
              }
              if !imageModels.isEmpty {
                Section(String(localized: "model.gateway.section.images")) {
                  ForEach(imageModels) { model in
                    Button {
                      state.selectedGatewayModel = model
                      dismiss()
                    } label: {
                      label(title: model.displayName, selected: model.id == state.selectedGatewayModel?.id)
                    }
                  }
                }
              }
            }
          case .mlx:
            ForEach(MLXModelInfo.bundled) { model in
              Button {
                state.selectedMLXModel = model
                Task {
                  do {
                    try await mlxService.loadModel(repoId: model.repoId)
                  } catch {
                    state.error = error.localizedDescription
                  }
                }
                dismiss()
              } label: {
                label(
                  title: model.name,
                  subtitle: model.description,
                  selected: model.repoId == mlxService.loadedModelId)
              }
            }
          }
        }
      }
      .navigationTitle(Text(String(localized: "model.backend.label")))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("alert.ok") { dismiss() }
        }
        if state.activeBackend == .gateway {
          ToolbarItem(placement: .topBarLeading) {
            Button {
              Task { await state.refreshGatewayModels() }
            } label: {
              Image(systemName: "arrow.clockwise")
                .rotationEffect(state.isLoadingGatewayModels ? .degrees(360) : .zero)
            }
            .disabled(state.isLoadingGatewayModels)
          }
        }
      }
    }
  }

  private var modelsSectionTitle: String {
    comparisonFor == nil
      ? String(localized: "model.gateway.section.chat")
      : String(localized: "chat.compare.help")
  }

  @ViewBuilder
  private func label(
    title: String, subtitle: String? = nil, selected: Bool,
    systemImage: String? = nil
  ) -> some View {
    HStack {
      if let systemImage {
        Image(systemName: systemImage)
          .frame(width: 22)
          .foregroundStyle(.secondary)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.callout)
        if let subtitle, !subtitle.isEmpty {
          Text(subtitle)
            .font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      Spacer()
      if selected {
        Image(systemName: "checkmark")
          .font(.caption)
          .foregroundStyle(Color.accentColor)
      }
    }
  }
}
