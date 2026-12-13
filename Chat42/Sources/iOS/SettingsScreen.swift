import SwiftUI
import PhotosUI

/// Settings for iOS: General, Presets, Gateway, Appearance.
///
/// The MLX pane is deliberately absent. `MLXService` links the MLX libraries,
/// which the iOS target does not — on-device inference is a Mac story for now
/// (an iPhone can still reach a Mac's models through a gateway). Every other
/// pane is the same configuration the macOS Settings window offers, reflowed
/// into iOS forms.
struct SettingsScreen: View {
  @Environment(AppState.self) private var state
  @Environment(\.dismiss) private var dismiss

  @State private var systemPrompt: String = ""
  @State private var temperature: Double = 0.7
  @State private var contextTokenLimit: Int = AppState.defaultContextTokenLimit
  @State private var selectedTab: SettingsTab = .general

  // Gateway
  @State private var gatewayURL: String = ""
  @State private var gatewayAPIKey: String = ""
  @State private var showAPIKey: Bool = false
  @State private var isTestingGateway: Bool = false
  /// Local copy of the default-model choice, applied together with the rest
  /// of the pane by `apply()`. Empty string means "no default" — a Picker
  /// needs a concrete tag, and `Optional<String>.none` is not one.
  @State private var defaultGatewayModelID: String = ""

  // Toast
  @State private var toastMessage: String = ""
  @State private var toastSuccess: Bool = true
  @State private var showToast: Bool = false

  enum SettingsTab: String, CaseIterable, Identifiable {
    case general, presets, gateway, appearance

    var id: Self { self }

    var label: String {
      switch self {
      case .general: return String(localized: "settings.tab.general")
      case .presets: return String(localized: "settings.tab.presets")
      case .gateway: return String(localized: "settings.tab.gateway")
      case .appearance: return String(localized: "settings.tab.appearance")
      }
    }

    var icon: String {
      switch self {
      case .general: return "gearshape"
      case .presets: return "text.badge.star"
      case .gateway: return "globe"
      case .appearance: return "paintpalette"
      }
    }
  }

  var body: some View {
    NavigationStack {
      Form {
        Picker("Settings section", selection: $selectedTab) {
          ForEach(SettingsTab.allCases) { tab in
            Label(tab.label, systemImage: tab.icon).tag(tab)
          }
        }
        .pickerStyle(.segmented)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)

        switch selectedTab {
        case .general: generalSection
        case .presets: PresetSettingsView().environment(state)
        case .gateway: gatewaySection
        case .appearance: appearanceSection
        }
      }
      .formStyle(.grouped)
      .navigationTitle(Text("sidebar.settings"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("settings.done") {
            apply()
            dismiss()
          }
        }
      }
      .overlay(alignment: .bottom) {
        if showToast {
          HStack(spacing: 8) {
            Image(systemName: toastSuccess ? "checkmark.circle.fill" : "xmark.circle.fill")
              .foregroundStyle(toastSuccess ? .green : .red)
            Text(toastMessage)
              .font(.callout)
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
          .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
          .shadow(radius: 4)
          .padding(.bottom, 16)
          .transition(.move(edge: .bottom).combined(with: .opacity))
          .accessibilityElement(children: .combine)
        }
      }
      .animation(.easeInOut(duration: 0.25), value: showToast)
      .onAppear { loadFromState() }
      .task { gatewayAPIKey = await Self.storedAPIKey() }
    }
  }

  private func loadFromState() {
    systemPrompt = state.systemPrompt
    temperature = state.temperature
    contextTokenLimit = state.contextTokenLimit
    gatewayURL = state.gatewayBaseURL
    defaultGatewayModelID = state.defaultGatewayModelID ?? ""
  }

  private static func storedAPIKey() async -> String {
    await Task.detached(priority: .utility) {
      KeychainHelper.load(forKey: "gatewayAPIKey") ?? ""
    }.value
  }

  // MARK: - General

  private static let contextChoices = [2048, 4096, 8192, 16384, 32768, 65536, 131_072]

  private var generalSection: some View {
    Section(String(localized: "settings.general.section.conversation")) {
      VStack(alignment: .leading, spacing: 4) {
        Text("settings.general.system_prompt.label")
          .font(.callout)
        TextEditor(text: $systemPrompt)
          .font(.callout)
          .frame(minHeight: 80)
          .scrollContentBackground(.hidden)
          .padding(6)
          .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
          .accessibilityLabel(Text("settings.general.system_prompt.label"))
        Text("settings.general.system_prompt.hint")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      VStack(alignment: .leading, spacing: 2) {
        HStack {
          Text("settings.general.temperature.label")
          Spacer()
          Text(String(format: "%.2f", temperature))
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        Slider(value: $temperature, in: 0...2, step: 0.05)
          .accessibilityLabel(Text("settings.general.temperature.label"))
        Text("settings.general.temperature.hint")
          .font(.caption)
          .foregroundStyle(.secondary)
      }

      VStack(alignment: .leading, spacing: 2) {
        Picker("settings.general.context.label", selection: $contextTokenLimit) {
          ForEach(Self.contextChoices, id: \.self) { limit in
            Text(verbatim: "\(limit / 1024)K").tag(limit)
          }
        }
        .pickerStyle(.menu)
        .accessibilityLabel(Text("settings.general.context.label"))
        Text("settings.general.context.hint")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
  }

  // MARK: - Gateway

  /// Two sections: the connection settings, and — once the gateway has listed
  /// models — the default-model picker.
  @ViewBuilder
  private var gatewaySection: some View {
    Section(String(localized: "settings.gateway.section.connection")) {
      TextField(
        String(localized: "settings.gateway.base_url"),
        text: $gatewayURL
      )
      .textInputAutocapitalization(.never)
      .keyboardType(.URL)
      .autocorrectionDisabled()
      .accessibilityLabel(Text("settings.gateway.base_url"))

      HStack {
        Group {
          if showAPIKey {
            TextField(
              String(localized: "settings.gateway.api_key.placeholder"), text: $gatewayAPIKey)
          } else {
            SecureField(
              String(localized: "settings.gateway.api_key.placeholder"), text: $gatewayAPIKey)
          }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .accessibilityLabel(Text("settings.gateway.api_key"))

        Button {
          showAPIKey.toggle()
        } label: {
          Image(systemName: showAPIKey ? "eye.slash" : "eye")
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
          Text(
            showAPIKey
              ? "settings.gateway.api_key.hide" : "settings.gateway.api_key.show")
        )
      }

      Text("settings.gateway.api_key.hint")
        .font(.caption)
        .foregroundStyle(.secondary)

      HStack {
        Text("settings.gateway.price.label")
          .font(.callout)
        Spacer()
        // `AppState` is injected, not owned, so its fields are reached through
        // an explicit binding rather than `$state`.
        TextField(
          "0", value: Binding(
            get: { state.gatewayPricePerMillion },
            set: { state.gatewayPricePerMillion = $0 }
          ),
          format: .number
        )
        .keyboardType(.decimalPad)
        .frame(width: 80)
        .multilineTextAlignment(.trailing)
        .accessibilityLabel(Text("settings.gateway.price.label"))
      }
      Text("settings.gateway.price.hint")
        .font(.caption)
        .foregroundStyle(.secondary)

      HStack {
        HStack(spacing: 5) {
          Circle()
            .fill(state.gatewayReachable ? Color.green : Color.secondary.opacity(0.4))
            .frame(width: 7, height: 7)
          Text(
            state.gatewayReachable
              ? String(localized: "settings.gateway.status.connected")
              : String(localized: "settings.gateway.status.disconnected")
          )
          .font(.callout)
          .foregroundStyle(state.gatewayReachable ? .green : .secondary)
        }
        .accessibilityElement(children: .combine)

        Spacer()

        Button {
          isTestingGateway = true
          Task {
            await state.applyGatewaySettings(baseURL: gatewayURL, apiKey: gatewayAPIKey)
            isTestingGateway = false
            presentToast(
              success: state.gatewayReachable,
              message: state.gatewayReachable
                ? String(localized: "settings.gateway.status.connected")
                : String(localized: "settings.gateway.status.disconnected")
            )
          }
        } label: {
          HStack(spacing: 4) {
            if isTestingGateway {
              ProgressView()
                .scaleEffect(0.65)
                .frame(width: 12, height: 12)
            }
            Text("settings.gateway.test_connection")
          }
        }
        .buttonStyle(.bordered)
        .disabled(isTestingGateway || gatewayURL.isEmpty)
      }
    }

    // The default-model picker only exists once the gateway has listed models
    // to choose from; without one there is nothing to preselect.
    if !state.gatewayModels.isEmpty {
      Section(String(localized: "settings.gateway.section.default")) {
        Picker(
          String(localized: "settings.gateway.default.label"),
          selection: $defaultGatewayModelID
        ) {
          Text("settings.gateway.default.none").tag("")
          ForEach(state.gatewayModels, id: \.id) { model in
            Text(model.displayName).tag(model.id)
          }
        }

        Text("settings.gateway.default.hint")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
    }
  }

  // MARK: - Appearance

  @AppStorage("colorScheme") private var colorSchemeRaw: String = "system"

  private var appearanceSection: some View {
    Section(String(localized: "settings.appearance.section")) {
      Picker(
        String(localized: "settings.appearance.color_scheme"), selection: $colorSchemeRaw
      ) {
        Text("settings.appearance.system").tag("system")
        Text("settings.appearance.light").tag("light")
        Text("settings.appearance.dark").tag("dark")
      }
      .pickerStyle(.inline)
      .labelsHidden()
    }
  }

  // MARK: - Toast

  private func presentToast(success: Bool, message: String) {
    toastSuccess = success
    toastMessage = message
    showToast = true
    Task {
      try? await Task.sleep(for: .milliseconds(2500))
      showToast = false
    }
  }

  // MARK: - Apply

  private func apply() {
    state.systemPrompt = systemPrompt
    state.temperature = temperature
    state.contextTokenLimit = contextTokenLimit
    // Empty tag means "none"; `set(nil)` removes the key so a cleared default
    // does not come back on the next launch.
    state.defaultGatewayModelID = defaultGatewayModelID.isEmpty ? nil : defaultGatewayModelID
    Task {
      await state.applySettings()
      // Applied unconditionally: skipping this when the field is empty made it
      // impossible to clear a configured gateway.
      await state.applyGatewaySettings(baseURL: gatewayURL, apiKey: gatewayAPIKey)
    }
  }
}
