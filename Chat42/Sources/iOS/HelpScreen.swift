import SwiftUI

/// The Help screen: the same topic tree the macOS Help window renders, laid out
/// for a phone — a searchable topic list, then one topic per push.
///
/// The content itself (`HelpTopic.all`, `HelpBlock`) is single-sourced in
/// `Chat42/Sources/Shared/HelpContent.swift`; only the renderers differ, which
/// is the point: a new topic appears on both platforms at once.
struct HelpScreen: View {
  var body: some View {
    List {
      ForEach(HelpTopic.all) { topic in
        NavigationLink(value: topic.id) {
          Label(topic.title, systemImage: topic.icon)
        }
      }
    }
    .navigationTitle(Text("help.window.title"))
    .navigationBarTitleDisplayMode(.inline)
    .navigationDestination(for: String.self) { id in
      if let topic = HelpTopic.all.first(where: { $0.id == id }) {
        HelpTopicScreen(topic: topic)
      }
    }
  }
}

/// One help topic, rendered block by block.
private struct HelpTopicScreen: View {
  let topic: HelpTopic

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        ForEach(Array(topic.blocks.enumerated()), id: \.offset) { pair in
          blockView(pair.element)
        }
      }
      .padding(20)
      // Capped measure, then left-aligned: prose set across a wide iPad is hard
      // to read back to the next line.
      .frame(maxWidth: 640, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .navigationTitle(Text(topic.title))
    .navigationBarTitleDisplayMode(.inline)
  }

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

  private func paragraph(_ key: String, font: Font) -> some View {
    Text(helpMarkdown(key))
      .font(font)
      .foregroundStyle(.secondary)
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}
