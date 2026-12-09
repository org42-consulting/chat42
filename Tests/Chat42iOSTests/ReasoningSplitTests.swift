import XCTest

@testable import Chat42

final class ReasoningSplitTests: XCTestCase {

  func testPlainReplyHasNoReasoning() {
    let split = ReasoningSplit.parse("Hello there.")
    XCTAssertEqual(split, ReasoningSplit(reasoning: nil, answer: "Hello there.", isThinking: false))
  }

  func testClosedBlockIsSplitFromTheAnswer() {
    let split = ReasoningSplit.parse("<think>\nThe user greets me.\n</think>\n\nHello!")
    XCTAssertEqual(split.reasoning, "The user greets me.")
    XCTAssertEqual(split.answer, "Hello!")
    XCTAssertFalse(split.isThinking)
  }

  /// While streaming, the closing tag has not arrived yet.
  func testOpenBlockIsStillThinking() {
    let split = ReasoningSplit.parse("<think>Weighing the options")
    XCTAssertEqual(split.reasoning, "Weighing the options")
    XCTAssertEqual(split.answer, "")
    XCTAssertTrue(split.isThinking)
  }

  func testJustOpenedBlockIsThinkingWithoutText() {
    let split = ReasoningSplit.parse("<think>")
    XCTAssertNil(split.reasoning)
    XCTAssertTrue(split.isThinking)
  }

  /// Qwen-style templates open the block in the prompt; only the closing tag arrives.
  func testClosingTagAloneSplitsToo() {
    let split = ReasoningSplit.parse("Short check.\n</think>\nThe answer is 4.")
    XCTAssertEqual(split.reasoning, "Short check.")
    XCTAssertEqual(split.answer, "The answer is 4.")
  }

  func testEmptyReasoningBlockIsDropped() {
    let split = ReasoningSplit.parse("<think>\n\n</think>\n\nDone.")
    XCTAssertNil(split.reasoning)
    XCTAssertEqual(split.answer, "Done.")
  }

  /// A tag later in the text is content, e.g. code that mentions it.
  func testOpeningTagInsideTheAnswerIsLeftAlone() {
    let split = ReasoningSplit.parse("Use `<think>` tags like this.")
    XCTAssertNil(split.reasoning)
    XCTAssertEqual(split.answer, "Use `<think>` tags like this.")
  }

  func testReasoningIsNotReplayedToTheModel() {
    let reply = Message(role: .assistant, content: "<think>secret</think>\n\nVisible")
    XCTAssertEqual(reply.answer, "Visible")
    XCTAssertEqual(reply.contextContent, "Visible")

    let context = ContextBuilder.build(
      from: [Message(role: .user, content: "Hi"), reply],
      excluding: nil,
      tokenLimit: 10_000)
    XCTAssertEqual(context.map(\.content), ["Hi", "Visible"])
  }

  /// A cancelled reply that only got as far as reasoning has no answer to replay.
  func testReasoningOnlyReplyIsLeftOutOfTheContext() {
    let reply = Message(role: .assistant, content: "<think>half a thought")
    let context = ContextBuilder.build(
      from: [Message(role: .user, content: "Hi"), reply],
      excluding: nil,
      tokenLimit: 10_000)
    XCTAssertEqual(context.map(\.content), ["Hi"])
  }

  func testUserTextIsNeverSplit() {
    let message = Message(role: .user, content: "<think>not reasoning</think> question")
    XCTAssertEqual(message.answer, "<think>not reasoning</think> question")
    XCTAssertNil(message.reasoning)
  }

  func testThinkingOnlyWhileStreaming() {
    let reply = Message(role: .assistant, content: "<think>still going", isStreaming: true)
    XCTAssertTrue(reply.isThinking)
    reply.isStreaming = false
    XCTAssertFalse(reply.isThinking)
  }

  /// Gateways stream reasoning in its own field; a provider sending it as an
  /// object must not cost the chunk's content.
  func testDeltaDecodesReasoningUnderEitherName() throws {
    func delta(_ json: String) throws -> GatewayChatChunk.Choice.Delta? {
      try JSONDecoder().decode(GatewayChatChunk.self, from: Data(json.utf8)).choices.first?.delta
    }
    XCTAssertEqual(
      try delta(#"{"choices":[{"delta":{"reasoning_content":"hmm"}}]}"#)?.reasoning, "hmm")
    XCTAssertEqual(try delta(#"{"choices":[{"delta":{"reasoning":"hmm"}}]}"#)?.reasoning, "hmm")
    let odd = try delta(#"{"choices":[{"delta":{"content":"Hi","reasoning":{"x":1}}}]}"#)
    XCTAssertEqual(odd?.content, "Hi")
    XCTAssertNil(odd?.reasoning)
  }
}
