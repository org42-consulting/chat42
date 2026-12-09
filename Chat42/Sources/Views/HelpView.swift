import AppKit
import SwiftUI

/// Opens and reuses the Help window.
///
/// AppKit rather than a SwiftUI `Window` scene, which is what this started as. A
/// `Window` declared in the `App` body is created at launch whether or not anyone
/// asked for it: closing it and quitting, with no saved application state on disk,
/// still brought it back on the next launch. Help that shows up uninvited every time
/// you open the app is worse than no Help window. `defaultLaunchBehavior(.suppressed)`
/// fixes that, and is macOS 15; this app targets 14.
///
/// Held as a singleton with the window retained, so reopening from the menu brings
/// back the one that exists — including the topic you were reading — rather than
/// stacking up copies.
@MainActor
final class HelpWindowPresenter {
  static let shared = HelpWindowPresenter()

  /// Autosave name for the window frame. Matches the id the scene-based version
  /// used, so a frame the user already dragged into place survives the change.
  static let frameAutosaveName = "chat42.help"

  private var window: NSWindow?

  private init() {}

  func show() {
    if let window {
      window.makeKeyAndOrderFront(nil)
      return
    }

    let controller = NSHostingController(rootView: HelpView())
    let window = NSWindow(contentViewController: controller)
    window.title = String(localized: "help.window.title")
    window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
    window.setContentSize(NSSize(width: 840, height: 600))
    window.contentMinSize = NSSize(width: 720, height: 470)
    // Closing must not deallocate it, since the menu item reopens this instance.
    window.isReleasedWhenClosed = false
    window.center()
    // After `center()`, so a saved frame wins and an unsaved one lands centred.
    window.setFrameAutosaveName(Self.frameAutosaveName)
    self.window = window
    window.makeKeyAndOrderFront(nil)
  }
}

/// The Help window: one topic per aspect of the app, listed down the left.
///
/// The content is declared as data rather than assembled view by view. Fourteen
/// topics of hand-built stacks would be fourteen places to get the type scale and
/// the spacing subtly different, and every string here has to exist in both
/// languages — a flat list of blocks keeps the keys as literals in one place, where
/// `scripts/check-localization.sh` can see them.
struct HelpView: View {
  @State private var selectedTopicId: String = HelpTopic.all[0].id

  // The Appearance setting is app-wide, so a Help window that followed the system
  // instead would be a light panel beside a dark chat.
  @AppStorage("colorScheme") private var colorSchemeRaw: String = "system"

  private var topic: HelpTopic {
    HelpTopic.all.first { $0.id == selectedTopicId } ?? HelpTopic.all[0]
  }

  var body: some View {
    NavigationSplitView {
      // Bound selection rather than a tap gesture, for the same reason as Settings:
      // without it the list highlights nothing and the arrow keys do not move
      // between topics.
      List(HelpTopic.all, selection: $selectedTopicId) { topic in
        Label(topic.title, systemImage: topic.icon)
          .tag(topic.id)
      }
      .navigationSplitViewColumnWidth(min: 180, ideal: 205)
    } detail: {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          Text(topic.title)
            .font(.title2)
            .fontWeight(.semibold)

          ForEach(Array(topic.blocks.enumerated()), id: \.offset) { pair in
            blockView(pair.element)
          }
        }
        .padding(28)
        // Capped measure, then left-aligned in whatever width is left: prose set
        // across a wide window is hard to read back to the next line.
        .frame(maxWidth: 640, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      // Re-created per topic, so picking a new one starts at the top rather than
      // wherever the previous topic happened to be scrolled to.
      .id(selectedTopicId)
    }
    .frame(minWidth: 720, minHeight: 470)
    .preferredColorScheme(.chat42Override(colorSchemeRaw))
  }

  // MARK: - Blocks

  @ViewBuilder
  private func blockView(_ block: HelpBlock) -> some View {
    switch block {
    case .lead(let key):
      paragraph(key, font: .body)

    case .section(let titleKey, let bodyKey):
      VStack(alignment: .leading, spacing: 6) {
        Text(helpMarkdown(titleKey))
          .font(.headline)
        if let bodyKey {
          paragraph(bodyKey, font: .callout)
        }
      }

    case .terms(let terms):
      VStack(alignment: .leading, spacing: 14) {
        ForEach(terms) { term in
          VStack(alignment: .leading, spacing: 3) {
            Text(helpMarkdown(term.termKey))
              .font(.callout)
              .fontWeight(.medium)
            paragraph(term.detailKey, font: .callout)
          }
        }
      }

    case .shortcuts(let rows):
      VStack(alignment: .leading, spacing: 8) {
        ForEach(rows) { row in
          HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(verbatim: row.keys)
              .font(.system(.callout, design: .monospaced))
              .frame(width: 110, alignment: .leading)
            paragraph(row.detailKey, font: .callout)
          }
          // The keys and what they do are one fact, not two.
          .accessibilityElement(children: .combine)
        }
      }

    case .paths(let rows):
      VStack(alignment: .leading, spacing: 12) {
        ForEach(rows) { row in
          VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: row.path)
              .font(.system(.caption, design: .monospaced))
              .textSelection(.enabled)
              .fixedSize(horizontal: false, vertical: true)
            paragraph(row.detailKey, font: .callout)
          }
          .accessibilityElement(children: .combine)
        }
      }

    case .note(let key):
      HStack(alignment: .top, spacing: 8) {
        Image(systemName: "info.circle")
          .font(.callout)
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
        paragraph(key, font: .callout)
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }
  }

  /// Body prose. `fixedSize` vertically because a `Text` in a `VStack` inside a
  /// `ScrollView` is otherwise free to truncate itself to one line.
  private func paragraph(_ key: String, font: Font) -> some View {
    Text(helpMarkdown(key))
      .font(font)
      .foregroundStyle(.secondary)
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}
