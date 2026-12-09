import Foundation

enum MessageRole: String, Codable, Hashable {
  case user
  case assistant
  case system
}

@Observable
final class Message: Identifiable, Hashable {
  let id: UUID
  var role: MessageRole
  var content: String
  var isStreaming: Bool
  let timestamp: Date
  var attachments: [MessageAttachment]
  /// Locally generated failure text, not a real model turn. Shown in the transcript
  /// but excluded from the context sent on later turns.
  var isError: Bool

  /// Text extracted from this turn's attachments (plain-text and PDF contents).
  ///
  /// Kept off `content` so the bubble still shows only what the user typed, but
  /// replayed on every later turn. Without it, a follow-up question about an
  /// attached document reaches the model with the document missing — the file was
  /// only ever visible on the turn it was attached.
  var contextText: String

  /// Data URIs for images attached to this turn.
  ///
  /// In-memory only: unlike `contextText` these are never persisted, keeping the
  /// rule that user-attached image bytes do not reach disk. The practical effect is
  /// that image follow-ups work for the rest of the session but not across a
  /// relaunch, where the chips remain and the pixels are gone.
  var imageDataURIs: [String]

  /// Which model produced this reply. Recorded per message rather than per
  /// conversation, because comparison and "retry with a different model" both put
  /// answers from different models in the same transcript.
  var modelRef: ModelRef?

  /// Assistant replies sharing a group id answered the same question on different
  /// models, and are rendered as columns side by side.
  var comparisonGroupId: UUID?

  init(
    id: UUID = UUID(), role: MessageRole, content: String, isStreaming: Bool = false,
    timestamp: Date = .now, attachments: [MessageAttachment] = [], isError: Bool = false,
    contextText: String = "", imageDataURIs: [String] = [],
    modelRef: ModelRef? = nil, comparisonGroupId: UUID? = nil
  ) {
    self.id = id
    self.role = role
    self.content = content
    self.isStreaming = isStreaming
    self.timestamp = timestamp
    self.attachments = attachments
    self.isError = isError
    self.contextText = contextText
    self.imageDataURIs = imageDataURIs
    self.modelRef = modelRef
    self.comparisonGroupId = comparisonGroupId
  }

  /// `content` split into prose and code blocks, with prose pre-rendered.
  ///
  /// Memoised on the message rather than recomputed in `body`: a streaming reply
  /// re-evaluates the bubble on every flush, and re-parsing the whole string each
  /// time made rendering cost grow with the square of the reply length.
  @ObservationIgnored private var segmentCache: (source: String, value: [MessageSegment])?
  @ObservationIgnored private var splitCache: (source: String, value: ReasoningSplit)?

  /// `content` split into the model's reasoning and its answer. Memoised for the
  /// same reason as `segments`.
  var reasoningSplit: ReasoningSplit {
    let source = content
    if let cache = splitCache, cache.source == source { return cache.value }
    let parsed = ReasoningSplit.parse(source)
    splitCache = (source, parsed)
    return parsed
  }

  /// The reply without its reasoning: what is shown as the answer, copied,
  /// exported and replayed to the model. Other roles are returned as typed.
  var answer: String {
    role == .assistant ? reasoningSplit.answer : content
  }

  /// The model's reasoning for this reply, if it shared any.
  var reasoning: String? {
    role == .assistant ? reasoningSplit.reasoning : nil
  }

  /// The reply is streaming and the model is still reasoning, not yet answering.
  var isThinking: Bool {
    role == .assistant && isStreaming && reasoningSplit.isThinking
  }

  var segments: [MessageSegment] {
    let source = answer
    if let cache = segmentCache, cache.source == source { return cache.value }
    let parsed = MessageSegment.parse(source)
    segmentCache = (source, parsed)
    return parsed
  }

  /// What this message contributes to the model's context: the typed text with any
  /// attachment text prepended.
  ///
  /// A reply's reasoning is left out: models are trained to see only earlier
  /// answers, and replaying the reasoning would spend context on text the model
  /// itself discards.
  var contextContent: String {
    let typed = answer
    guard !contextText.isEmpty else { return typed }
    guard !typed.isEmpty else { return contextText }
    return "\(contextText)\n\n\(typed)"
  }

  static func == (lhs: Message, rhs: Message) -> Bool { lhs.id == rhs.id }
  func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// A reply split into the model's reasoning and its answer.
///
/// Reasoning travels inside `content` between `<think>` and `</think>`: local MLX
/// models write it that way themselves, and `GatewayService` wraps the separate
/// `reasoning_content` stream of OpenAI-compatible gateways in the same tags. One
/// representation means one parser, and conversations persist with no new field.
struct ReasoningSplit: Equatable {
  static let openTag = "<think>"
  static let closeTag = "</think>"

  var reasoning: String?
  var answer: String
  /// The opening tag has arrived and the closing one has not: still reasoning.
  var isThinking: Bool

  static func parse(_ content: String) -> ReasoningSplit {
    let leading = content.drop { $0.isWhitespace }
    if leading.hasPrefix(openTag) {
      let body = leading.dropFirst(openTag.count)
      guard let end = body.range(of: closeTag) else {
        return ReasoningSplit(reasoning: cleaned(body), answer: "", isThinking: true)
      }
      return ReasoningSplit(
        reasoning: cleaned(body[..<end.lowerBound]),
        answer: String(body[end.upperBound...].drop { $0.isWhitespace }),
        isThinking: false)
    }
    // Some chat templates (Qwen among them) open the block in the prompt, so the
    // reply starts mid-reasoning and only the closing tag ever arrives.
    if let end = content.range(of: closeTag) {
      return ReasoningSplit(
        reasoning: cleaned(content[..<end.lowerBound]),
        answer: String(content[end.upperBound...].drop { $0.isWhitespace }),
        isThinking: false)
    }
    return ReasoningSplit(reasoning: nil, answer: content, isThinking: false)
  }

  private static func cleaned(_ text: Substring) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }
}

struct ChatMessage: Sendable {
  let role: MessageRole
  let content: String
  let images: [String]?  // data URI strings, e.g. "data:image/jpeg;base64,..."

  init(role: MessageRole, content: String, images: [String]? = nil) {
    self.role = role
    self.content = content
    self.images = images
  }
}

// MARK: - Codable support for persistence
struct MessageDTO: Codable {
  let id: UUID
  let role: MessageRole
  let content: String
  let timestamp: Date
  let attachments: [MessageAttachment]
  let isError: Bool
  let contextText: String
  let modelRef: ModelRef?
  let comparisonGroupId: UUID?

  init(message: Message) {
    id = message.id
    role = message.role
    content = message.content
    timestamp = message.timestamp
    attachments = message.attachments
    isError = message.isError
    contextText = message.contextText
    modelRef = message.modelRef
    comparisonGroupId = message.comparisonGroupId
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id)
    role = try c.decode(MessageRole.self, forKey: .role)
    content = try c.decode(String.self, forKey: .content)
    timestamp = try c.decode(Date.self, forKey: .timestamp)
    attachments = (try? c.decode([MessageAttachment].self, forKey: .attachments)) ?? []
    isError = (try? c.decode(Bool.self, forKey: .isError)) ?? false
    // Absent in conversations written before attachment text was replayed.
    contextText = (try? c.decode(String.self, forKey: .contextText)) ?? ""
    modelRef = try? c.decode(ModelRef.self, forKey: .modelRef)
    comparisonGroupId = try? c.decode(UUID.self, forKey: .comparisonGroupId)
  }

  enum CodingKeys: String, CodingKey {
    case id, role, content, timestamp, attachments, isError, contextText
    case modelRef, comparisonGroupId
  }

  func toMessage() -> Message {
    Message(
      id: id, role: role, content: content, timestamp: timestamp, attachments: attachments,
      isError: isError, contextText: contextText,
      modelRef: modelRef, comparisonGroupId: comparisonGroupId)
  }
}
