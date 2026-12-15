import Foundation
import CSQLite

/// Storage boundary for redacted tool execution audit events (`JAR-045`).
/// Implementations must never persist tool arguments, message bodies, note content, or credentials.
public protocol AuditEventStoring: Sendable {
    func record(_ event: ToolAuditEvent) async
    func recent(limit: Int) async -> [ToolAuditEvent]
    func purgeAll() async throws
    @discardableResult
    func prune(olderThan cutoff: Date) async throws -> Int
}

public enum AuditStoreError: Error, Equatable, Sendable {
    case storageUnavailable
    case protectionUnavailable
}

public actor InMemoryAuditStore: AuditEventStoring {
    private let capacity: Int
    private var events: [ToolAuditEvent] = []

    public init(capacity: Int = 200) {
        self.capacity = max(1, capacity)
    }

    public func record(_ event: ToolAuditEvent) async {
        events.append(event)
        if events.count > capacity {
            events.removeFirst(events.count - capacity)
        }
    }

    public func recent(limit: Int) async -> [ToolAuditEvent] {
        Array(events.suffix(max(0, limit)).reversed())
    }

    public func purgeAll() async throws {
        events.removeAll()
    }

    public func prune(olderThan cutoff: Date) async throws -> Int {
        let initialCount = events.count
        events.removeAll { $0.timestamp < cutoff }
        return initialCount - events.count
    }
}

private final class AuditSQLiteConnection: @unchecked Sendable {
    let handle: OpaquePointer

    init(handle: OpaquePointer) {
        self.handle = handle
    }

    deinit {
        sqlite3_close(handle)
    }
}

/// Persistent SQLite audit trail with iOS `NSFileProtectionComplete`, DELETE journaling,
/// bounded retention, and explicit purge/prune controls (`JAR-045`).
public actor SQLiteAuditStore: AuditEventStoring {
    private let connection: AuditSQLiteConnection
    private let capacity: Int
    private let retentionSeconds: TimeInterval

    public init(
        databaseURL: URL,
        capacity: Int = 500,
        retentionDays: Int = 30
    ) throws {
        self.capacity = max(1, capacity)
        self.retentionSeconds = TimeInterval(max(1, retentionDays) * 24 * 60 * 60)

        let schema = """
            CREATE TABLE IF NOT EXISTS audit_events (
                seq INTEGER PRIMARY KEY AUTOINCREMENT,
                id TEXT NOT NULL UNIQUE,
                request_id TEXT NOT NULL,
                tool_name TEXT NOT NULL,
                risk TEXT,
                timestamp REAL NOT NULL,
                outcome TEXT NOT NULL,
                failure_code TEXT
            );
            CREATE INDEX IF NOT EXISTS idx_audit_events_timestamp
                ON audit_events(timestamp DESC, seq DESC);
            """

        do {
            let handle = try SQLiteStoreSupport.openDatabase(at: databaseURL, schemaSQL: schema)
            self.connection = AuditSQLiteConnection(handle: handle)
        } catch let error as NotesRepositoryError {
            switch error {
            case .protectionUnavailable:
                throw AuditStoreError.protectionUnavailable
            default:
                throw AuditStoreError.storageUnavailable
            }
        }
    }

    public func record(_ event: ToolAuditEvent) async {
        do {
            let statement = try SQLiteStoreSupport.prepare(
                """
                INSERT INTO audit_events (id, request_id, tool_name, risk, timestamp, outcome, failure_code)
                VALUES (?, ?, ?, ?, ?, ?, ?);
                """,
                on: connection.handle
            )
            defer { sqlite3_finalize(statement) }
            try SQLiteStoreSupport.bind(event.id.uuidString, at: 1, to: statement)
            try SQLiteStoreSupport.bind(event.requestID.uuidString, at: 2, to: statement)
            try SQLiteStoreSupport.bind(event.toolName, at: 3, to: statement)
            try SQLiteStoreSupport.bindOptional(event.risk?.rawValue, at: 4, to: statement)
            try SQLiteStoreSupport.bind(event.timestamp.timeIntervalSince1970, at: 5, to: statement)
            try SQLiteStoreSupport.bind(event.outcome.rawValue, at: 6, to: statement)
            try SQLiteStoreSupport.bindOptional(event.failureCode, at: 7, to: statement)
            try SQLiteStoreSupport.stepDone(statement)

            try enforceRetentionAndCapacity(referenceDate: event.timestamp)
        } catch {
            // Audit persistence failure must not crash coordinator execution.
        }
    }

    public func recent(limit: Int = 50) async -> [ToolAuditEvent] {
        let clampedLimit = max(0, min(limit, capacity))
        guard clampedLimit > 0 else { return [] }

        do {
            let statement = try SQLiteStoreSupport.prepare(
                """
                SELECT id, request_id, tool_name, risk, timestamp, outcome, failure_code
                FROM audit_events
                ORDER BY seq DESC
                LIMIT ?;
                """,
                on: connection.handle
            )
            defer { sqlite3_finalize(statement) }
            try SQLiteStoreSupport.bind(Int64(clampedLimit), at: 1, to: statement)

            var results: [ToolAuditEvent] = []
            while sqlite3_step(statement) == SQLITE_ROW {
                if let event = decodeRow(statement) {
                    results.append(event)
                }
            }
            return results
        } catch {
            return []
        }
    }

    public func purgeAll() async throws {
        do {
            try SQLiteStoreSupport.execute("DELETE FROM audit_events;", on: connection.handle)
        } catch {
            throw AuditStoreError.storageUnavailable
        }
    }

    @discardableResult
    public func prune(olderThan cutoff: Date) async throws -> Int {
        try pruneSync(olderThan: cutoff)
    }

    @discardableResult
    private func pruneSync(olderThan cutoff: Date) throws -> Int {
        do {
            let statement = try SQLiteStoreSupport.prepare(
                "DELETE FROM audit_events WHERE timestamp < ?;",
                on: connection.handle
            )
            defer { sqlite3_finalize(statement) }
            try SQLiteStoreSupport.bind(cutoff.timeIntervalSince1970, at: 1, to: statement)
            try SQLiteStoreSupport.stepDone(statement)
            return Int(sqlite3_changes(connection.handle))
        } catch {
            throw AuditStoreError.storageUnavailable
        }
    }

    private func enforceRetentionAndCapacity(referenceDate: Date) throws {
        let cutoff = referenceDate.addingTimeInterval(-retentionSeconds)
        _ = try pruneSync(olderThan: cutoff)

        let trimStatement = try SQLiteStoreSupport.prepare(
            """
            DELETE FROM audit_events
            WHERE seq NOT IN (
                SELECT seq FROM audit_events ORDER BY seq DESC LIMIT ?
            );
            """,
            on: connection.handle
        )
        defer { sqlite3_finalize(trimStatement) }
        try SQLiteStoreSupport.bind(Int64(capacity), at: 1, to: trimStatement)
        try SQLiteStoreSupport.stepDone(trimStatement)
    }

    private func decodeRow(_ statement: OpaquePointer) -> ToolAuditEvent? {
        guard
            let id = UUID(uuidString: SQLiteStoreSupport.columnString(statement, 0)),
            let requestID = UUID(uuidString: SQLiteStoreSupport.columnString(statement, 1)),
            let outcome = ToolAuditOutcome(rawValue: SQLiteStoreSupport.columnString(statement, 5))
        else {
            return nil
        }
        let toolName = SQLiteStoreSupport.columnString(statement, 2)
        let risk = SQLiteStoreSupport.columnOptionalString(statement, 3).flatMap(ToolRisk.init(rawValue:))
        let timestamp = Date(timeIntervalSince1970: sqlite3_column_double(statement, 4))
        let failureCode = SQLiteStoreSupport.columnOptionalString(statement, 6)

        return ToolAuditEvent(
            id: id,
            requestID: requestID,
            toolName: toolName,
            risk: risk,
            timestamp: timestamp,
            outcome: outcome,
            failureCode: failureCode
        )
    }
}
