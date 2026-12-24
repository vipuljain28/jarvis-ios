import XCTest
@testable import JarvisCore

final class PersistentAuditStoreTests: XCTestCase {
    func testSQLiteAuditStorePersistsBoundedRedactedEventsAcrossReopen() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("audit.sqlite")

        let store = try SQLiteAuditStore(databaseURL: databaseURL, capacity: 2, retentionDays: 30)
        let firstID = UUID()
        let secondID = UUID()
        let thirdID = UUID()

        await store.record(ToolAuditEvent(requestID: firstID, toolName: "notes.list", risk: .readOnly, outcome: .succeeded))
        await store.record(ToolAuditEvent(requestID: secondID, toolName: "notes.update", risk: .reversibleWrite, outcome: .cancelled))
        await store.record(ToolAuditEvent(requestID: thirdID, toolName: "notes.delete", risk: .destructive, outcome: .denied, failureCode: "missingPermission"))

        let reopened = try SQLiteAuditStore(databaseURL: databaseURL, capacity: 2, retentionDays: 30)
        let recent = await reopened.recent(limit: 10)
        XCTAssertEqual(recent.count, 2)
        XCTAssertEqual(recent.map(\.requestID), [thirdID, secondID])
        XCTAssertEqual(recent[0].failureCode, "missingPermission")
        XCTAssertEqual(recent[1].outcome, .cancelled)
    }

    func testSQLiteAuditStoreSupportsPruneAndPurgeAll() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let databaseURL = directory.appendingPathComponent("audit.sqlite")
        let store = try SQLiteAuditStore(databaseURL: databaseURL, capacity: 20, retentionDays: 365)

        let now = Date()
        let oldEvent = ToolAuditEvent(
            requestID: UUID(),
            toolName: "notes.list",
            risk: .readOnly,
            timestamp: now.addingTimeInterval(-7200),
            outcome: .succeeded
        )
        let newEvent = ToolAuditEvent(
            requestID: UUID(),
            toolName: "notes.create",
            risk: .reversibleWrite,
            timestamp: now,
            outcome: .succeeded
        )

        await store.record(oldEvent)
        await store.record(newEvent)

        let pruned = try await store.prune(olderThan: now.addingTimeInterval(-3600))
        XCTAssertEqual(pruned, 1)
        let afterPrune = await store.recent(limit: 10)
        XCTAssertEqual(afterPrune.map(\.requestID), [newEvent.requestID])

        try await store.purgeAll()
        let afterPurge = await store.recent(limit: 10)
        XCTAssertTrue(afterPurge.isEmpty)
    }

    func testCoordinatorPersistsAuditEventsToSQLiteAuditStore() async throws {
        let directory = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let auditURL = directory.appendingPathComponent("audit.sqlite")
        let notesURL = directory.appendingPathComponent("notes.sqlite")

        let auditStore = try SQLiteAuditStore(databaseURL: auditURL)
        let notesRepo = try SQLiteNotesRepository(databaseURL: notesURL)
        let coordinator = try ToolExecutionCoordinator(
            executors: [LocalNotesToolExecutor(repository: notesRepo)],
            auditStore: auditStore
        )

        let request = ToolRequest(name: "notes.create", arguments: [
            "title": .string("Secret Title"),
            "body": .string("Sensitive Body Content")
        ])
        _ = await coordinator.submit(request, grantedPermissions: ["notes.write"])

        let reopenedAudit = try SQLiteAuditStore(databaseURL: auditURL)
        let persisted = await reopenedAudit.recent(limit: 5)
        XCTAssertEqual(persisted.count, 1)
        XCTAssertEqual(persisted[0].requestID, request.requestID)
        XCTAssertEqual(persisted[0].toolName, "notes.create")
        XCTAssertEqual(persisted[0].outcome, .succeeded)
        XCTAssertFalse(String(describing: persisted[0]).contains("Sensitive Body Content"))
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("JarvisAuditTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
