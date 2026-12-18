import XCTest
@testable import JarvisCore

final class ToolRequestDecoderTests: XCTestCase {
    private let decoder = ToolRequestDecoder()

    func testDecodesStrictJSONAndCreatesLocalRequestID() throws {
        let request = try decoder.decode(#"{"name":"reminder.create","arguments":{"title":"Call Craig"}}"#)
        XCTAssertEqual(request.name, "reminder.create")
        XCTAssertEqual(request.arguments["title"], .string("Call Craig"))
        XCTAssertNotEqual(request.requestID, UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
    }

    func testDecodesMarkdownFencedJSON() throws {
        let request = try decoder.decode("""
        ```json
        {"name":"notes.create","arguments":{"title":"A","body":"B"}}
        ```
        """)
        XCTAssertEqual(request.name, "notes.create")
    }

    func testRejectsProseAroundJSON() {
        XCTAssertThrowsError(try decoder.decode("Here is the action: {\"name\":\"notes.create\",\"arguments\":{}}"))
    }

    func testRejectsMalformedJSON() {
        XCTAssertThrowsError(try decoder.decode("{not-json}"))
    }

    func testRejectsOversizedPayload() {
        let oversized = "{\"name\":\"notes.create\",\"arguments\":{\"body\":\"" + String(repeating: "x", count: 33_000) + "\"}}"
        XCTAssertThrowsError(try decoder.decode(oversized)) { error in
            XCTAssertEqual(error as? ToolRequestDecodingError, .payloadTooLarge)
        }
    }

    func testRejectsModelSuppliedRequestID() {
        XCTAssertThrowsError(try decoder.decode(#"{"name":"notes.create","arguments":{},"request_id":"00000000-0000-0000-0000-000000000001"}"#))
    }
}
