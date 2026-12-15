import Foundation
import CSQLite

/// Shared SQLite file-protection, connection, and parameter-binding helpers used by
/// `SQLiteNotesRepository` and `SQLiteAuditStore`.
enum SQLiteStoreSupport {
    static let sqliteTransient: sqlite3_destructor_type = unsafeBitCast(
        -1,
        to: sqlite3_destructor_type.self
    )

    static func ensureProtectedDirectory(at directoryURL: URL) throws {
        do {
            try FileManager.default.createDirectory(
                at: directoryURL,
                withIntermediateDirectories: true
            )
            try applyCompleteProtection(to: directoryURL)
        } catch let error as NotesRepositoryError {
            throw error
        } catch {
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func openDatabase(at databaseURL: URL, schemaSQL: String) throws -> OpaquePointer {
        try ensureProtectedDirectory(at: databaseURL.deletingLastPathComponent())

        var handle: OpaquePointer?
        let openResult = databaseURL.path.withCString { path in
            sqlite3_open_v2(
                path,
                &handle,
                SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX,
                nil
            )
        }
        guard openResult == SQLITE_OK, let handle else {
            if let handle { sqlite3_close(handle) }
            throw NotesRepositoryError.storageUnavailable
        }

        sqlite3_busy_timeout(handle, 3_000)

        do {
            try execute("PRAGMA journal_mode=DELETE;", on: handle)
            try execute("PRAGMA synchronous=FULL;", on: handle)
            try execute("PRAGMA foreign_keys=ON;", on: handle)
            try execute("PRAGMA temp_store=MEMORY;", on: handle)
            try execute(schemaSQL, on: handle)
            try applyCompleteProtection(to: databaseURL)
            return handle
        } catch {
            sqlite3_close(handle)
            if error as? NotesRepositoryError == .protectionUnavailable {
                throw NotesRepositoryError.protectionUnavailable
            }
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func applyCompleteProtection(to url: URL) throws {
        #if os(iOS)
        do {
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.complete],
                ofItemAtPath: url.path
            )
        } catch {
            throw NotesRepositoryError.protectionUnavailable
        }
        #endif
    }

    static func execute(_ sql: String, on database: OpaquePointer) throws {
        var errorMessage: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(database, sql, nil, nil, &errorMessage)
        defer { sqlite3_free(errorMessage) }
        guard result == SQLITE_OK else { throw NotesRepositoryError.storageUnavailable }
    }

    static func prepare(_ sql: String, on database: OpaquePointer) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(database, sql, -1, &statement, nil)
        guard result == SQLITE_OK, let statement else {
            if let statement { sqlite3_finalize(statement) }
            throw NotesRepositoryError.storageUnavailable
        }
        return statement
    }

    static func bind(_ value: String, at index: Int32, to statement: OpaquePointer) throws {
        let byteCount = Int32(value.utf8.count)
        let result = value.withCString { pointer in
            sqlite3_bind_text(statement, index, pointer, byteCount, sqliteTransient)
        }
        guard result == SQLITE_OK else { throw NotesRepositoryError.storageUnavailable }
    }

    static func bindOptional(_ value: String?, at index: Int32, to statement: OpaquePointer) throws {
        if let value {
            try bind(value, at: index, to: statement)
        } else if sqlite3_bind_null(statement, index) != SQLITE_OK {
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func bind(_ value: Double, at index: Int32, to statement: OpaquePointer) throws {
        guard sqlite3_bind_double(statement, index, value) == SQLITE_OK else {
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func bind(_ value: Int64, at index: Int32, to statement: OpaquePointer) throws {
        guard sqlite3_bind_int64(statement, index, value) == SQLITE_OK else {
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func stepDone(_ statement: OpaquePointer) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw NotesRepositoryError.storageUnavailable
        }
    }

    static func columnString(_ statement: OpaquePointer, _ index: Int32) -> String {
        guard let pointer = sqlite3_column_text(statement, index) else { return "" }
        let count = Int(sqlite3_column_bytes(statement, index))
        return String(decoding: UnsafeBufferPointer(start: pointer, count: count), as: UTF8.self)
    }

    static func columnOptionalString(_ statement: OpaquePointer, _ index: Int32) -> String? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return columnString(statement, index)
    }
}
