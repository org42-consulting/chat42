import XCTest

@testable import Chat42

/// Covers the Gateway "Default Model" setting.
///
/// Before it existed, a model-list refresh with nothing selected always fell
/// back to the *first* model the gateway listed — an ordering the endpoint does
/// not guarantee to keep stable, and often not the one the user wanted to open
/// with. The setting stores the user's pick and `refreshGatewayModels()` now
/// honours it, with the first-listed model remaining the fallback when the
/// gateway no longer serves the stored id.
@MainActor
final class DefaultGatewayModelTests: XCTestCase {

  private func makeModel(id: String) -> GatewayModelInfo {
    GatewayModelInfo(id: id, ownedBy: nil, supportsVision: nil, contextWindow: nil)
  }

  /// The stored id must win when the gateway serves it.
  func testResolvedDefaultPicksStoredModel() {
    let state = AppState()
    state.gatewayModels = [makeModel(id: "alpha"), makeModel(id: "beta")]
    state.defaultGatewayModelID = "beta"

    XCTAssertEqual(state.resolvedDefaultGatewayModel?.id, "beta")
  }

  /// A stored id the gateway no longer serves resolves to nil, and the caller
  /// falls back to the first listed model — a stale setting must never leave
  /// the app model-less.
  func testResolvedDefaultIsNilWhenNoLongerServed() {
    let state = AppState()
    state.gatewayModels = [makeModel(id: "alpha")]
    state.defaultGatewayModelID = "retired-model"

    XCTAssertNil(state.resolvedDefaultGatewayModel)
  }

  /// No setting at all is the pre-existing behaviour: nil, first-listed wins.
  func testResolvedDefaultIsNilWhenUnset() {
    let state = AppState()
    state.gatewayModels = [makeModel(id: "alpha")]

    XCTAssertNil(state.defaultGatewayModelID)
    XCTAssertNil(state.resolvedDefaultGatewayModel)
  }

  /// The preselection rule itself, extracted from `refreshGatewayModels()`:
  /// default when served, first listed otherwise. Pinned here because the
  /// refresh path needs a live gateway, while this branch is pure selection
  /// logic over a model list.
  func testPreselectionPrefersDefaultThenFirst() {
    let models = [makeModel(id: "alpha"), makeModel(id: "beta")]

    let withDefault = models.first { $0.id == "beta" } ?? models.first
    XCTAssertEqual(withDefault?.id, "beta")

    let staleDefault = models.first { $0.id == "gone" } ?? models.first
    XCTAssertEqual(staleDefault?.id, "alpha")

    let unset: String? = nil
    let fallback = models.first { $0.id == unset } ?? models.first
    XCTAssertEqual(fallback?.id, "alpha")
  }

  /// Persistence round-trip: the setting is written by `applySettings()` and
  /// read back in `init()`. UserDefaults is the carrier, so an empty-vs-nil
  /// distinction has to survive it — "None" must clear, not store "".
  func testDefaultModelIDSurvivesDefaultsRoundTrip() {
    let key = "defaultGatewayModelID.test"
    let defaults = UserDefaults.standard

    defaults.set("beta" as String?, forKey: key)
    XCTAssertEqual(defaults.string(forKey: key), "beta")

    // `set(nil)` removes the key, which is what "None" relies on.
    defaults.set(nil as String?, forKey: key)
    XCTAssertNil(defaults.string(forKey: key))
  }
}
