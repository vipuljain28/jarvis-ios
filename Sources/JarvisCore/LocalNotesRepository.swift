import Foundation
import CSQLite

public struct LocalNote: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let title: String
    public let body: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: UUID, title: String, body: String, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public enum NotesRepositoryError: Error, Equatable, Sendable {
    case invalidTitle
    case titleTooLong
    case bodyTooLong
    case invalidQuery
    case invalidLimit
    case noChanges
    case notFound
    case storageUnavailable
    case corruptStore
    case protectionUnavailable
}

public protocol NotesRepository: Sendable {
    func create(title: String, body: String) async throws -> LocalNote
    func list(limit: Int) async throws -> [LocalNote]
    func search(query: String, limit: Int) async throws -> [LocalNote]
    func get(id: UUID) async throws -> LocalNote
    func update(id: UUID, title: String?, body: String?) async throws -> LocalNote
    func delete(id: UUID) async throws
}

/// Owns the SQLite handle. Access is confined to `SQLiteNotesRepository`'s actor.
private final class SQLiteConnection: @unchecked Sendable {
    let handle: OpaquePointer

    init(handle: OpaquePointer) {
        self.handle = handle
    }

    deinit {
        sqlite3_close(handle)
    }
}

/// A small SQLite-backed store for assistant-owned notes.
/// On iOS the database directory and database file use complete file protection.
public actor SQLiteNotesRepository: NotesRepository {
    private let databaseURL: URL
    private let now: @Sendable () -> Date
    private let connection: SQLiteConnection

    public init(
        databaseURL: URL,
        now: @escaping @Sendable () -> Date = { Date() }
    ) throws {
        self.databaseURL = databaseURL
        self.now = now

        let schema = """
            CREATE TABLE IF NOT EXISTS notes (
                id TEXT PRIMARY KEY NOT NULL,
                title TEXT NOT NULL CHECK(length(trim(title)) > 0),
                body TEXT NOT NULL,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_notes_updated_at
                ON notes(updated_at DESC, id ASC);
            """
        let handle = try SQLiteStoreSupport.openDatabase(at: databaseURL, schemaSQL: schema)
        self.connection = SQLiteConnection(handle: handle)
    }

    public func create(title: String, body: String) async throws -> LocalNote {
        let normalizedTitle = try Self.validateTitle(title)
        try Self.validateBody(body)
        let timestamp = now()
        let note = LocalNote(
            id: UUID(),
            title: normalizedTitle,
            body: body,
            createdAt: timestamp,
            updatedAt: timestamp
        )

        let statement = try prepare(
            "INSERT INTO notes (id, title, body, created_at, updated_at) VALUES (?, ?, ?, ?, ?);"
        )
        defer { sqlite3_finalize(statement) }
        try bind(note.id.uuidString, at: 1, to: statement)
        try bind(note.title, at: 2, to: statement)
        try bind(note.body, at: 3, to: statement)
        try bind(note.createdAt.timeIntervalSince1970, at: 4, to: statement)
        try bind(note.updatedAt.timeIntervalSince1970, at: 5, to: statement)
        try stepDone(statement)
        return note
    }

    public func list(limit: Int = 20) async throws -> [LocalNote] {
        let statement = try prepare(
            "SELECT id, title, body, created_at, updated_at FROM notes ORDER BY updated_at DESC, id ASC LIMIT ?;"
        )
        defer { sqlite3_finalize(statement) }
        try bind(Int64(Self.normalizedLimit(limit)), at: 1, to: statement)
        return try readRows(statement)
    }

    public func search(query: String, limit: Int = 20) async throws -> [LocalNote] {
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedQuery.isEmpty else { throw NotesRepositoryError.invalidQuery }
        guard normalizedQuery.count <= 160 else { throw NotesRepositoryError.invalidQuery }

        let statement = try prepare(
            """
            SELECT id, title, body, created_at, updated_at
            FROM notes
            WHERE title LIKE ? ESCAPE '\\' OR body LIKE ? ESCAPE '\\'
            ORDER BY updated_at DESC, id ASC
            LIMIT ?;
            """
        )
        defer { sqlite3_finalize(statement) }
        let pattern = "%\(Self.escapeLikeWildcards(normalizedQuery))%"
        try bind(pattern, at: 1, to: statement)
        try bind(pattern, at: 2, to: statement)
        try bind(Int64(Self.normalizedLimit(limit)), at: 3, to: statement)
        return try readRows(statement)
    }

    public func get(id: UUID) async throws -> LocalNote {
        let statement = try prepare(
            "SELECT id, title, body, created_at, updated_at FROM notes WHERE id = ? LIMIT 1;"
        )
        defer { sqlite3_finalize(statement) }
        try bind(id.uuidString, at: 1, to: statement)
        let result = sqlite3_step(statement)
        if result == SQLITE_DONE { throw NotesRepositoryError.notFound }
        guard result == SQLITE_ROW else { throw NotesRepositoryError.corruptStore }
        return try decodeRow(statement)
    }

    public func update(id: UUID, title: String?, body: String?) async throws -> LocalNote {
        guard title != nil || body != nil else { throw NotesRepositoryError.noChanges }
        let existing = try await get(id: id)
        let normalizedTitle = try title.map(Self.validateTitle) ?? existing.title
        let updatedBody = body ?? existing.body
        try Self.validateBody(updatedBody)
        let updated = LocalNote(
            id: existing.id,
            title: normalizedTitle,
            body: updatedBody,
            createdAt: existing.createdAt,
            updatedAt: now()
        )

        let statement = try prepare(
            "UPDATE notes SET title = ?, body = ?, updated_at = ? WHERE id = ?;"
        )
        defer { sqlite3_finalize(statement) }
        try bind(updated.title, at: 1, to: statement)
        try bind(updated.body, at: 2, to: statement)
        try bind(updated.updatedAt.timeIntervalSince1970, at: 3, to: statement)
        try bind(updated.id.uuidString, at: 4, to: statement)
        try stepDone(statement)
        guard sqlite3_changes(connection.handle) == 1 else { throw NotesRepositoryError.notFound }
        return updated
    }

    public func delete(id: UUID) async throws {
        let statement = try prepare("DELETE FROM notes WHERE id = ?;")
        defer { sqlite3_finalize(statement) }
        try bind(id.uuidString, at: 1, to: statement)
        try stepDone(statement)
        guard sqlite3_changes(connection.handle) == 1 else { throw NotesRepositoryError.notFound }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        try SQLiteStoreSupport.prepare(sql, on: connection.handle)
    }

    private func bind(_ value: String, at index: Int32, to statement: OpaquePointer) throws {
        try SQLiteStoreSupport.bind(value, at: index, to: statement)
    }

    private func bind(_ value: Double, at index: Int32, to statement: OpaquePointer) throws {
        try SQLiteStoreSupport.bind(value, at: index, to: statement)
    }

    private func bind(_ value: Int64, at index: Int32, to statement: OpaquePointer) throws {
        try SQLiteStoreSupport.bind(value, at: index, to: statement)
    }

    private func stepDone(_ statement: OpaquePointer) throws {
        try SQLiteStoreSupport.stepDone(statement)
    }

    private func readRows(_ statement: OpaquePointer) throws -> [LocalNote] {
        var notes: [LocalNote] = []
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE { return notes }
            guard result == SQLITE_ROW else { throw NotesRepositoryError.corruptStore }
            notes.append(try decodeRow(statement))
        }
    }

    private func decodeRow(_ statement: OpaquePointer) throws -> LocalNote {
        guard let id = UUID(uuidString: SQLiteStoreSupport.columnString(statement, 0)) else {
            throw NotesRepositoryError.corruptStore
        }
        return LocalNote(
            id: id,
            title: SQLiteStoreSupport.columnString(statement, 1),
            body: SQLiteStoreSupport.columnString(statement, 2),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 3)),
            updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 4))
        )
    }

    private static func validateTitle(_ title: String) throws -> String {
        let normalized = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { throw NotesRepositoryError.invalidTitle }
        guard normalized.count <= 160 else { throw NotesRepositoryError.titleTooLong }
        return normalized
    }

    private static func validateBody(_ body: String) throws {
        guard body.count <= 12_000 else { throw NotesRepositoryError.bodyTooLong }
    }

    private static func normalizedLimit(_ limit: Int) -> Int {
        min(max(limit, 1), 100)
    }

    private static func escapeLikeWildcards(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
