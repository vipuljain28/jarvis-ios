import XCTest
@testable import JarvisCore

final class ToolPolicyEngineTests: XCTestCase {
    private let engine = ToolPolicyEngine()

    func testReadOnlyToolIsReadyWhenPermissionGranted() {
        let request = ToolRequest(name: "calendar.list_events", arguments: [
            "start_iso8601": .string("2026-11-12T00:00:00+05:30"),
            "end_iso8601": .string("2026-11-13T00:00:00+05:30")
        ])

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["calendar.read"]),
            .readyToExecute
        )
    }

    func testMissingPermissionIsDenied() {
        let request = ToolRequest(name: "calendar.list_events", arguments: [
            "start_iso8601": .string("2026-11-12T00:00:00+05:30"),
            "end_iso8601": .string("2026-11-13T00:00:00+05:30")
        ])

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: []),
            .denied(.missingPermission("calendar.read"))
        )
    }

    func testUnknownToolIsDenied() {
        let request = ToolRequest(name: "shell.execute", arguments: ["command": .string("id")])
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: []),
            .denied(.unknownTool("shell.execute"))
        )
    }

    func testUnexpectedArgumentIsDenied() {
        let request = ToolRequest(name: "notes.create", arguments: [
            "title": .string("Shopping"),
            "body": .string("Milk"),
            "sql": .string("DROP TABLE users")
        ])

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.write"]),
            .denied(.unexpectedArgument("sql"))
        )
    }

    func testWriteRequiresConfirmationForSameRequestID() {
        let requestID = UUID()
        let request = ToolRequest(name: "calendar.create_event", arguments: [
            "title": .string("Review"),
            "start_iso8601": .string("2026-11-12T10:00:00+05:30"),
            "end_iso8601": .string("2026-11-12T10:30:00+05:30")
        ], requestID: requestID)

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["calendar.write"]),
            .requiresConfirmation(reason: "Confirm this action before it is executed.")
        )
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["calendar.write"], confirmedRequestIDs: [requestID]),
            .readyToExecute
        )
    }

    func testNotesReadRequiresReadPermission() {
        let request = ToolRequest(name: "notes.list", arguments: [:])
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: []),
            .denied(.missingPermission("notes.read"))
        )
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.read"]),
            .readyToExecute
        )
    }

    func testNotesDeleteRequiresOneShotConfirmation() {
        let requestID = UUID()
        let request = ToolRequest(name: "notes.delete", arguments: [
            "note_id": .string(UUID().uuidString)
        ], requestID: requestID)
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.write"]),
            .requiresConfirmation(reason: "Confirm this action before it is executed.")
        )
        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.write"], confirmedRequestIDs: [requestID]),
            .readyToExecute
        )
    }

    func testConfirmationDoesNotBypassPermissionRevocation() {
        let requestID = UUID()
        let request = ToolRequest(name: "calendar.create_event", arguments: [
            "title": .string("Review"),
            "start_iso8601": .string("2026-11-12T10:00:00+05:30"),
            "end_iso8601": .string("2026-11-12T10:30:00+05:30")
        ], requestID: requestID)

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: [], confirmedRequestIDs: [requestID]),
            .denied(.missingPermission("calendar.write"))
        )
    }

    func testWrongTypeIsDenied() {
        let request = ToolRequest(name: "notes.create", arguments: [
            "title": .number(42),
            "body": .string("body")
        ])

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.write"]),
            .denied(.wrongType(argument: "title", expected: "string", actual: "number"))
        )
    }

    func testOversizedStringIsDenied() {
        let request = ToolRequest(name: "notes.create", arguments: [
            "title": .string("Title"),
            "body": .string(String(repeating: "x", count: 12_001))
        ])

        XCTAssertEqual(
            engine.evaluate(request, grantedPermissions: ["notes.write"]),
            .denied(.valueTooLong(argument: "body", maximum: 12_000))
        )
    }

    func testReminderListAndCompletePermissionsAndConfirmation() {
        let listReq = ToolRequest(name: "reminder.list", arguments: ["include_completed": .bool(false)])
        XCTAssertEqual(engine.evaluate(listReq, grantedPermissions: []), .denied(.missingPermission("reminders.read")))
        XCTAssertEqual(engine.evaluate(listReq, grantedPermissions: ["reminders.read"]), .readyToExecute)

        let completeID = UUID()
        let completeReq = ToolRequest(
            name: "reminder.complete",
            arguments: ["reminder_id": .string("ABC-123")],
            requestID: completeID
        )
        XCTAssertEqual(
            engine.evaluate(completeReq, grantedPermissions: ["reminders.write"]),
            .requiresConfirmation(reason: "Confirm this action before it is executed.")
        )
        XCTAssertEqual(
            engine.evaluate(completeReq, grantedPermissions: ["reminders.write"], confirmedRequestIDs: [completeID]),
            .readyToExecute
        )
    }
}
