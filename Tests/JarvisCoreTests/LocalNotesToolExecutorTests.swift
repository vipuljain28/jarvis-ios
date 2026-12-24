import XCTest
@testable import JarvisCore

final class LocalNotesToolExecutorTests: XCTestCase {
    func testCreateListSearchGetUpdateAndDeleteFlow() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisNotesExecutorTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let executor = LocalNotesToolExecutor(repository: repository)

        let create = ToolRequest(name: "notes.create", arguments: [
            "title": .string("Jarvis plan"),
            "body": .string("Build local notes first")
        ])
        let created = try await executor.execute(create)
        XCTAssertTrue(created.success)
        XCTAssertTrue(created.summary.contains("Jarvis plan"))

        let note = try await repository.search(query: "local notes", limit: 1).first.unwrap()
        let list = try await executor.execute(ToolRequest(name: "notes.list", arguments: [:]))
        XCTAssertTrue(list.success)
        XCTAssertTrue(list.summary.contains(note.id.uuidString))

        let search = try await executor.execute(ToolRequest(name: "notes.search", arguments: [
            "query": .string("local notes")
        ]))
        XCTAssertTrue(search.success)
        XCTAssertTrue(search.summary.contains("Build local notes first"))

        let get = try await executor.execute(ToolRequest(name: "notes.get", arguments: [
            "note_id": .string(note.id.uuidString)
        ]))
        XCTAssertTrue(get.success)
        XCTAssertTrue(get.summary.contains("Build local notes first"))

        let update = try await executor.execute(ToolRequest(name: "notes.update", arguments: [
            "note_id": .string(note.id.uuidString),
            "body": .string("Updated plan")
        ]))
        XCTAssertTrue(update.success)

        let delete = try await executor.execute(ToolRequest(name: "notes.delete", arguments: [
            "note_id": .string(note.id.uuidString)
        ]))
        XCTAssertTrue(delete.success)
    }

    func testCoordinatorRequiresConfirmationForNoteUpdateAndDelete() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisNotesCoordinatorTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let note = try await repository.create(title: "Private title", body: "Private body")
        let executor = LocalNotesToolExecutor(repository: repository)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])

        let update = ToolRequest(name: "notes.update", arguments: [
            "note_id": .string(note.id.uuidString),
            "body": .string("Revised private body")
        ])
        let submittedUpdate = await coordinator.submit(update, grantedPermissions: ["notes.write"])
        XCTAssertEqual(submittedUpdate, .confirmationRequired(
            requestID: update.requestID,
            reason: "Confirm this action before it is executed."
        ))
        let approvedUpdate = await coordinator.confirm(
            requestID: update.requestID,
            grantedPermissions: ["notes.write"]
        )
        guard case .completed(let updateResult) = approvedUpdate else {
            return XCTFail("Expected confirmed update, got \(approvedUpdate)")
        }
        XCTAssertTrue(updateResult.success)
        let revisedNote = try await repository.get(id: note.id)
        XCTAssertEqual(revisedNote.body, "Revised private body")

        let delete = ToolRequest(name: "notes.delete", arguments: [
            "note_id": .string(note.id.uuidString)
        ])
        let submittedDelete = await coordinator.submit(delete, grantedPermissions: ["notes.write"])
        XCTAssertEqual(submittedDelete, .confirmationRequired(
            requestID: delete.requestID,
            reason: "Confirm this action before it is executed."
        ))
        let approvedDelete = await coordinator.confirm(
            requestID: delete.requestID,
            grantedPermissions: ["notes.write"]
        )
        guard case .completed(let deleteResult) = approvedDelete else {
            return XCTFail("Expected confirmed delete, got \(approvedDelete)")
        }
        XCTAssertTrue(deleteResult.success)

        let audit = await coordinator.auditTrail()
        XCTAssertTrue(audit.contains(where: { $0.toolName == "notes.update" }))
        XCTAssertTrue(audit.contains(where: { $0.toolName == "notes.delete" }))
        XCTAssertFalse(audit.contains(where: { String(describing: $0).contains("Private body") }))
    }

    func testInvalidIDAndLimitFailWithoutChangingNotes() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisNotesExecutorInvalidTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let repository = try SQLiteNotesRepository(databaseURL: directory.appendingPathComponent("notes.sqlite"))
        let executor = LocalNotesToolExecutor(repository: repository)

        let invalidID = try await executor.execute(ToolRequest(name: "notes.get", arguments: [
            "note_id": .string("not-a-uuid")
        ]))
        XCTAssertFalse(invalidID.success)
        XCTAssertEqual(invalidID.errorCode, "invalid_note_id")

        let invalidLimit = try await executor.execute(ToolRequest(name: "notes.list", arguments: [
            "limit": .number(500)
        ]))
        XCTAssertFalse(invalidLimit.success)
        XCTAssertEqual(invalidLimit.errorCode, "invalid_limit")
    }
}

private extension Optional {
    func unwrap(file: StaticString = #filePath, line: UInt = #line) throws -> Wrapped {
        guard let value = self else {
            XCTFail("Expected value", file: file, line: line)
            throw NotesRepositoryError.notFound
        }
        return value
    }
}
