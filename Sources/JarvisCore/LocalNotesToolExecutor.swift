import Foundation

/// Routes only the six explicitly allowlisted notes tools to the local repository.
/// Note bodies are returned only for `notes.get`; audit events never receive note content.
public struct LocalNotesToolExecutor: ToolExecutor {
    private let repository: any NotesRepository

    public let toolNames: Set<String> = [
        "notes.create",
        "notes.list",
        "notes.search",
        "notes.get",
        "notes.update",
        "notes.delete"
    ]

    public init(repository: any NotesRepository) {
        self.repository = repository
    }

    public func execute(_ request: ToolRequest) async throws -> ToolResult {
        do {
            switch request.name {
            case "notes.create":
                guard let title = request.string("title"),
                      let body = request.string("body") else {
                    return failure(request, "invalid_arguments", "The note request is incomplete.")
                }
                let note = try await repository.create(title: title, body: body)
                return ToolResult(
                    requestID: request.requestID,
                    success: true,
                    summary: "Created note ‘\(note.title)’ (ID: \(note.id.uuidString))."
                )

            case "notes.list":
                let limit = try request.limit(default: 10)
                let notes = try await repository.list(limit: limit)
                let summary = notes.isEmpty
                    ? "No local notes were found."
                    : notes.map { "\($0.id.uuidString) | \($0.title)" }.joined(separator: "\n")
                return ToolResult(requestID: request.requestID, success: true, summary: summary)

            case "notes.search":
                guard let query = request.string("query") else {
                    return failure(request, "invalid_arguments", "A search query is required.")
                }
                let limit = try request.limit(default: 10)
                let notes = try await repository.search(query: query, limit: limit)
                let summary = notes.isEmpty
                    ? "No matching local notes were found."
                    : notes.map { note in
                        let snippet = String(note.body.prefix(180))
                        return "\(note.id.uuidString) | \(note.title)\n\(snippet)"
                    }.joined(separator: "\n---\n")
                return ToolResult(requestID: request.requestID, success: true, summary: summary)

            case "notes.get":
                guard let id = request.noteID else {
                    return failure(request, "invalid_note_id", "The note ID is invalid.")
                }
                let note = try await repository.get(id: id)
                return ToolResult(
                    requestID: request.requestID,
                    success: true,
                    summary: "\(note.title)\nID: \(note.id.uuidString)\n\n\(note.body)"
                )

            case "notes.update":
                guard let id = request.noteID else {
                    return failure(request, "invalid_note_id", "The note ID is invalid.")
                }
                let title = request.string("title")
                let body = request.string("body")
                guard title != nil || body != nil else {
                    return failure(request, "no_changes", "No note changes were supplied.")
                }
                let note = try await repository.update(id: id, title: title, body: body)
                return ToolResult(
                    requestID: request.requestID,
                    success: true,
                    summary: "Updated note ‘\(note.title)’ (ID: \(note.id.uuidString))."
                )

            case "notes.delete":
                guard let id = request.noteID else {
                    return failure(request, "invalid_note_id", "The note ID is invalid.")
                }
                try await repository.delete(id: id)
                return ToolResult(requestID: request.requestID, success: true, summary: "Deleted the local note.")

            default:
                return failure(request, "unsupported_tool", "This notes adapter does not handle that tool.")
            }
        } catch let error as NotesRepositoryError {
            return failure(request, errorCode(for: error), message(for: error))
        } catch {
            return failure(request, "notes_storage_error", "The local notes operation could not be completed.")
        }
    }

    private func failure(_ request: ToolRequest, _ code: String, _ message: String) -> ToolResult {
        ToolResult(requestID: request.requestID, success: false, summary: message, errorCode: code)
    }

    private func errorCode(for error: NotesRepositoryError) -> String {
        switch error {
        case .invalidTitle: "invalid_title"
        case .titleTooLong: "title_too_long"
        case .bodyTooLong: "body_too_long"
        case .invalidQuery: "invalid_query"
        case .invalidLimit: "invalid_limit"
        case .noChanges: "no_changes"
        case .notFound: "note_not_found"
        case .storageUnavailable: "notes_storage_unavailable"
        case .corruptStore: "notes_store_corrupt"
        case .protectionUnavailable: "notes_protection_unavailable"
        }
    }

    private func message(for error: NotesRepositoryError) -> String {
        switch error {
        case .invalidTitle: "A note title is required."
        case .titleTooLong: "The note title is too long."
        case .bodyTooLong: "The note body is too long."
        case .invalidQuery: "The search query is invalid."
        case .invalidLimit: "The requested result limit is invalid."
        case .noChanges: "No note changes were supplied."
        case .notFound: "The requested local note was not found."
        case .storageUnavailable: "The local notes store is unavailable."
        case .corruptStore: "The local notes store could not be read safely."
        case .protectionUnavailable: "The local notes store could not be protected by iOS data protection."
        }
    }
}

private extension ToolRequest {
    func string(_ key: String) -> String? {
        guard case .string(let value) = arguments[key] else { return nil }
        return value
    }

    var noteID: UUID? {
        guard let value = string("note_id") else { return nil }
        return UUID(uuidString: value)
    }

    func limit(default defaultValue: Int) throws -> Int {
        guard let value = arguments["limit"] else { return defaultValue }
        guard case .number(let number) = value,
              number.isFinite,
              number.rounded(.towardZero) == number,
              number >= 1,
              number <= 50 else {
            throw NotesRepositoryError.invalidLimit
        }
        return Int(number)
    }
}
