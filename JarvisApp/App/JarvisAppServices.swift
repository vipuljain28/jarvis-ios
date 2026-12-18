#if os(iOS) && canImport(SwiftUI)
import Foundation
import SwiftUI
import JarvisCore

/// App composition root. Native adapters are registered once and injected into the
/// coordinator; no tool is executable unless its schema and live permissions pass.
@MainActor
final class JarvisAppServices: ObservableObject {
    let notesRepository: SQLiteNotesRepository?
    let auditStore: SQLiteAuditStore?
    let eventKitExecutor: EventKitToolExecutor
    let composerExecutor: SystemComposerToolExecutor
    let toolCoordinator: ToolExecutionCoordinator?
    let modelManager = LocalModelManager()
    let initializationError: String?

    init() {
        let eventKit = EventKitToolExecutor()
        let composer = SystemComposerToolExecutor()
        eventKitExecutor = eventKit
        composerExecutor = composer

        let audit = try? Self.makeAuditStore()
        auditStore = audit

        do {
            let repository = try LocalNotesRepositoryFactory.make()
            let coordinator = try ToolExecutionCoordinator(
                executors: [
                    LocalNotesToolExecutor(repository: repository),
                    eventKit,
                    composer
                ],
                auditStore: audit
            )
            notesRepository = repository
            toolCoordinator = coordinator
            initializationError = nil
        } catch {
            notesRepository = nil
            toolCoordinator = try? ToolExecutionCoordinator(
                executors: [eventKit, composer],
                auditStore: audit
            )
            initializationError = "Local notes are unavailable. Unlock your iPhone and relaunch Jarvis. No unprotected fallback store was created."
        }
    }

    /// Notes and composer permissions are private/opt-in until the user enables them.
    /// EventKit scopes are always derived from the current operating-system authorization.
    func currentGrantedPermissions() async -> Set<String> {
        let snapshot = await eventKitExecutor.permissionSnapshot()
        var permissions = snapshot.grantedToolPermissions
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "jarvis.notesAssistantAccessEnabled"), notesRepository != nil {
            permissions.formUnion(["notes.read", "notes.write"])
        }
        if defaults.bool(forKey: "jarvis.composersAccessEnabled") {
            permissions.formUnion(["contacts.read", "email.compose"])
        }
        return permissions
    }

    func makeOrchestrator() -> AgentOrchestrator? {
        guard let toolCoordinator else { return nil }
        return AgentOrchestrator(
            inference: modelManager.inferenceEngine,
            coordinator: toolCoordinator
        )
    }

    private static func makeAuditStore() throws -> SQLiteAuditStore {
        let applicationSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let jarvisDirectory = applicationSupport.appendingPathComponent("Jarvis", isDirectory: true)
        let auditURL = jarvisDirectory.appendingPathComponent("audit.sqlite", isDirectory: false)
        return try SQLiteAuditStore(databaseURL: auditURL, capacity: 500, retentionDays: 30)
    }
}
#endif
