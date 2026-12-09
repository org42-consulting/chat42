import Foundation

// Extracted from `HelpView.swift` so both the macOS Help window and the iOS Help
// screen render the same topic tree. Only the renderers are per-platform; the
// content — which topics exist, in what order, with which keys — is single-sourced
// here, and `HelpContentTests` guards its shape.

// MARK: - Localization

/// Resolves one help string.
///
/// A function rather than a `Text("literal.key")` at each use site: the blocks hold
/// keys as data, so the lookup has to happen where the block is rendered.
func helpString(_ key: String) -> String {
  String(localized: String.LocalizationValue(key))
}

/// Help prose carries inline markdown — emphasis, and `code` spans for the commands
/// and paths it mentions. Rendered through the same parser the transcript uses, so
/// there is one answer in the app for what markdown means.
func helpMarkdown(_ key: String) -> AttributedString {
  MessageSegment.attributed(helpString(key))
}

// MARK: - Content model

/// One topic in the Help window.
struct HelpTopic: Identifiable {
  /// Identity in the list. Also the stem the topic's keys are named after, though
  /// `titleKey` still spells its key out — an interpolated key is invisible to the
  /// localization check.
  let id: String
  let icon: String
  let titleKey: String
  let blocks: [HelpBlock]

  var title: String { helpString(titleKey) }
}

/// One renderable piece of a topic.
enum HelpBlock {
  /// Opening paragraph.
  case lead(String)
  /// A subheading, with an optional paragraph under it.
  case section(String, String?)
  /// Rows naming a control or a concept, and saying what it does.
  case terms([HelpTerm])
  /// Key equivalents. The keys themselves are verbatim — ⌘N is not translated.
  case shortcuts([HelpShortcut])
  /// Where something is kept. Paths are verbatim.
  case paths([HelpPath])
  /// An aside worth not missing.
  case note(String)
}

struct HelpTerm: Identifiable {
  /// A term's key is unique within the window, so it doubles as identity.
  var id: String { termKey }
  let termKey: String
  let detailKey: String

  init(_ termKey: String, _ detailKey: String) {
    self.termKey = termKey
    self.detailKey = detailKey
  }
}

struct HelpShortcut: Identifiable {
  var id: String { keys }
  let keys: String
  let detailKey: String

  init(_ keys: String, _ detailKey: String) {
    self.keys = keys
    self.detailKey = detailKey
  }
}

struct HelpPath: Identifiable {
  var id: String { path }
  let path: String
  let detailKey: String

  init(_ path: String, _ detailKey: String) {
    self.path = path
    self.detailKey = detailKey
  }
}

// MARK: - Content

extension HelpTopic {
  /// Every topic, in the order the list shows them: what you need first at the top,
  /// reference material at the bottom.
  static let all: [HelpTopic] = [
    HelpTopic(
      id: "start", icon: "sparkles", titleKey: "help.start.title",
      blocks: [
        .lead("help.start.lead"),
        .section("help.start.first.title", "help.start.first.body"),
        .terms([
          HelpTerm("help.start.step1", "help.start.step1.detail"),
          HelpTerm("help.start.step2", "help.start.step2.detail"),
          HelpTerm("help.start.step3", "help.start.step3.detail"),
          HelpTerm("help.start.step4", "help.start.step4.detail"),
        ]),
        .note("help.start.note"),
      ]),

    HelpTopic(
      id: "backends", icon: "cpu", titleKey: "help.backends.title",
      blocks: [
        .lead("help.backends.lead"),
        .terms([
          HelpTerm("help.backends.mlx", "help.backends.mlx.detail"),
          HelpTerm("help.backends.gateway", "help.backends.gateway.detail"),
        ]),
        .note("help.backends.note"),
      ]),

    HelpTopic(
      id: "conversations", icon: "bubble.left.and.bubble.right",
      titleKey: "help.conv.title",
      blocks: [
        .lead("help.conv.lead"),
        .terms([
          HelpTerm("help.conv.new", "help.conv.new.detail"),
          HelpTerm("help.conv.titles", "help.conv.titles.detail"),
          HelpTerm("help.conv.search", "help.conv.search.detail"),
          HelpTerm("help.conv.switch", "help.conv.switch.detail"),
          HelpTerm("help.conv.clear", "help.conv.clear.detail"),
          HelpTerm("help.conv.delete", "help.conv.delete.detail"),
          HelpTerm("help.conv.export", "help.conv.export.detail"),
        ]),
        .note("help.conv.note"),
      ]),

    HelpTopic(
      id: "messages", icon: "text.bubble", titleKey: "help.msg.title",
      blocks: [
        .lead("help.msg.lead"),
        .terms([
          HelpTerm("help.msg.stop", "help.msg.stop.detail"),
          HelpTerm("help.msg.code", "help.msg.code.detail"),
          HelpTerm("help.msg.copy", "help.msg.copy.detail"),
          HelpTerm("help.msg.edit", "help.msg.edit.detail"),
          HelpTerm("help.msg.regenerate", "help.msg.regenerate.detail"),
          HelpTerm("help.msg.retry", "help.msg.retry.detail"),
          HelpTerm("help.msg.delete", "help.msg.delete.detail"),
          HelpTerm("help.msg.images", "help.msg.images.detail"),
        ]),
      ]),

    HelpTopic(
      id: "attachments", icon: "paperclip", titleKey: "help.att.title",
      blocks: [
        .lead("help.att.lead"),
        .terms([
          HelpTerm("help.att.types", "help.att.types.detail"),
          HelpTerm("help.att.limits", "help.att.limits.detail"),
          HelpTerm("help.att.pdf", "help.att.pdf.detail"),
          HelpTerm("help.att.followup", "help.att.followup.detail"),
          HelpTerm("help.att.vision", "help.att.vision.detail"),
        ]),
        .note("help.att.note"),
      ]),

    HelpTopic(
      id: "pinned", icon: "pin", titleKey: "help.pin.title",
      blocks: [
        .lead("help.pin.lead"),
        .terms([
          HelpTerm("help.pin.what", "help.pin.what.detail"),
          HelpTerm("help.pin.add", "help.pin.add.detail"),
          HelpTerm("help.pin.cost", "help.pin.cost.detail"),
          HelpTerm("help.pin.remove", "help.pin.remove.detail"),
        ]),
        .note("help.pin.note"),
      ]),

    HelpTopic(
      id: "compare", icon: "rectangle.split.2x1", titleKey: "help.cmp.title",
      blocks: [
        .lead("help.cmp.lead"),
        .terms([
          HelpTerm("help.cmp.same", "help.cmp.same.detail"),
          HelpTerm("help.cmp.parallel", "help.cmp.parallel.detail"),
          HelpTerm("help.cmp.scope", "help.cmp.scope.detail"),
          HelpTerm("help.cmp.offered", "help.cmp.offered.detail"),
        ]),
      ]),

    HelpTopic(
      id: "presets", icon: "text.badge.star", titleKey: "help.preset.title",
      blocks: [
        .lead("help.preset.lead"),
        .terms([
          HelpTerm("help.preset.start", "help.preset.start.detail"),
          HelpTerm("help.preset.manage", "help.preset.manage.detail"),
          HelpTerm("help.preset.current", "help.preset.current.detail"),
          HelpTerm("help.preset.starters", "help.preset.starters.detail"),
        ]),
      ]),

    HelpTopic(
      id: "quick", icon: "bolt", titleKey: "help.quick.title",
      blocks: [
        .lead("help.quick.lead"),
        .terms([
          HelpTerm("help.quick.menubar", "help.quick.menubar.detail"),
          HelpTerm("help.quick.hotkey", "help.quick.hotkey.detail"),
          HelpTerm("help.quick.service", "help.quick.service.detail"),
        ]),
        .note("help.quick.note"),
      ]),

    HelpTopic(
      id: "context", icon: "speedometer", titleKey: "help.ctx.title",
      blocks: [
        .lead("help.ctx.lead"),
        .terms([
          HelpTerm("help.ctx.trim", "help.ctx.trim.detail"),
          HelpTerm("help.ctx.estimate", "help.ctx.estimate.detail"),
          HelpTerm("help.ctx.cost", "help.ctx.cost.detail"),
        ]),
      ]),

    HelpTopic(
      id: "settings", icon: "gearshape", titleKey: "help.set.title",
      blocks: [
        .lead("help.set.lead"),
        .terms([
          HelpTerm("help.set.general", "help.set.general.detail"),
          HelpTerm("help.set.presets", "help.set.presets.detail"),
          HelpTerm("help.set.gateway", "help.set.gateway.detail"),
          HelpTerm("help.set.mlx", "help.set.mlx.detail"),
          HelpTerm("help.set.appearance", "help.set.appearance.detail"),
        ]),
        .note("help.set.note"),
      ]),

    HelpTopic(
      id: "shortcuts", icon: "keyboard", titleKey: "help.sc.title",
      blocks: [
        .lead("help.sc.lead"),
        .shortcuts([
          HelpShortcut("⌘N", "help.sc.new"),
          HelpShortcut("⌘E", "help.sc.export"),
          HelpShortcut("⌘F", "help.sc.find"),
          HelpShortcut("⌘R", "help.sc.regen"),
          HelpShortcut("⇧⌘R", "help.sc.refresh"),
          HelpShortcut("⌘1 – ⌘9", "help.sc.jump"),
          HelpShortcut("⌥⌘↓ ⌥⌘↑", "help.sc.cycle"),
          HelpShortcut("↩", "help.sc.send"),
          HelpShortcut("⇧↩", "help.sc.newline"),
          HelpShortcut("⌘,", "help.sc.settings"),
          HelpShortcut("⌘?", "help.sc.help"),
          HelpShortcut("⌃⌥Space", "help.sc.hotkey"),
          HelpShortcut("⌘Q", "help.sc.quit"),
        ]),
      ]),

    HelpTopic(
      id: "privacy", icon: "lock.shield", titleKey: "help.priv.title",
      blocks: [
        .lead("help.priv.lead"),
        .section("help.priv.where", nil),
        .paths([
          HelpPath(
            "~/Library/Application Support/Chat42/conversations.json",
            "help.priv.path.conversations"),
          HelpPath(
            "~/Library/Application Support/Chat42/GeneratedImages/",
            "help.priv.path.images"),
          HelpPath(
            "~/Library/Application Support/Chat42/MLXModels/",
            "help.priv.path.models"),
        ]),
        .terms([
          HelpTerm("help.priv.keychain", "help.priv.keychain.detail"),
          HelpTerm("help.priv.attachments", "help.priv.attachments.detail"),
          HelpTerm("help.priv.local", "help.priv.local.detail"),
          HelpTerm("help.priv.remote", "help.priv.remote.detail"),
        ]),
      ]),

    HelpTopic(
      id: "trouble", icon: "wrench.and.screwdriver", titleKey: "help.tr.title",
      blocks: [
        .lead("help.tr.lead"),
        .terms([
          HelpTerm("help.tr.no_models", "help.tr.no_models.detail"),
          HelpTerm("help.tr.mlx_intel", "help.tr.mlx_intel.detail"),
          HelpTerm("help.tr.mlx_load", "help.tr.mlx_load.detail"),
          HelpTerm("help.tr.gateway_auth", "help.tr.gateway_auth.detail"),
          HelpTerm("help.tr.temperature", "help.tr.temperature.detail"),
          HelpTerm("help.tr.forgotten", "help.tr.forgotten.detail"),
          HelpTerm("help.tr.gatekeeper", "help.tr.gatekeeper.detail"),
        ]),
      ]),
  ]
}
