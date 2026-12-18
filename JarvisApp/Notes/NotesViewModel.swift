#if os(iOS) && canImport(SwiftUI)
import Foundation
import SwiftUI
import JarvisCore

@MainActor
final class NotesViewModel: ObservableObject {
    @Published private(set) var notes: [LocalNote] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let repository: any NotesRepository
    private var currentSearch = ""
    private var loadGeneration = 0

    init(repository: any NotesRepository) {
        self.repository = repository
    }

    func load(search: String = "") async {
        currentSearch = search
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        defer {
            if generation == loadGeneration { isLoading = false }
        }

        do {
            let normalized = search.trimmingCharacters(in: .whitespacesAndNewlines)
            let result: [LocalNote]
            if normalized.isEmpty {
                result = try await repository.list(limit: 50)
            } else {
                result = try await repository.search(query: normalized, limit: 50)
            }
            guard generation == loadGeneration else { return }
            notes = result
            errorMessage = nil
        } catch {
            guard generation == loadGeneration else { return }
            errorMessage = Self.userMessage(for: error)
        }
    }

    /// Returns nil on success or a safe user-facing error. No note content is logged.
    func save(title: String, body: String, id: UUID?) async -> String? {
        do {
            if let id {
                _ = try await repository.update(id: id, title: title, body: body)
            } else {
                _ = try await repository.create(title: title, body: body)
            }
            await load(search: currentSearch)
            return nil
        } catch {
            return Self.userMessage(for: error)
        }
    }

    func delete(id: UUID) async {
        do {
            try await repository.delete(id: id)
            await load(search: currentSearch)
        } catch {
            errorMessage = Self.userMessage(for: error)
        }
    }

    func clearError() {
        errorMessage = nil
    }

    private static func userMessage(for error: Error) -> String {
        guard let error = error as? NotesRepositoryError else {
            return "The local notes store could not complete that operation."
        }
        switch error {
        case .invalidTitle: return "Enter a note title."
        case .titleTooLong: return "The note title is too long."
        case .bodyTooLong: return "The note body is too long."
        case .invalidQuery: return "Enter a shorter search query."
        case .invalidLimit: return "The requested number of notes is invalid."
        case .noChanges: return "Make at least one change before saving."
        case .notFound: return "That note no longer exists. Refresh the list and try again."
        case .storageUnavailable, .corruptStore, .protectionUnavailable:
            return "The protected local notes store is unavailable. Unlock the iPhone and try again."
        }
    }
}
#endif
