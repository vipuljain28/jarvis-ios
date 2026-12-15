import Foundation

public protocol ToolExecutor: Sendable {
    /// Exact allowlisted tool names handled by this adapter.
    var toolNames: Set<String> { get }
    func execute(_ request: ToolRequest) async throws -> ToolResult
}

public enum ToolExecutorRegistryError: Error, Equatable, Sendable {
    case duplicateHandler(String)
}

public enum ToolExecutionState: String, Equatable, Sendable {
    case awaitingConfirmation
    case executing
    case succeeded
    case failed
    case denied
    case cancelled
}

public enum ToolExecutionFailure: Error, Equatable, Sendable {
    case executorUnavailable
    case executorReturnedMismatchedRequestID
    case executorThrew
}

public enum ToolExecutionOutcome: Equatable, Sendable {
    case confirmationRequired(requestID: UUID, reason: String)
    case completed(ToolResult)
    case denied(PolicyFailure)
    case failed(ToolExecutionFailure)
    case alreadyProcessed(ToolExecutionState)
    case requestIDCollision
    case unknownRequest
    case notAwaitingConfirmation
}

public enum ToolAuditOutcome: String, Equatable, Sendable {
    case confirmationRequired
    case cancelled
    case denied
    case succeeded
    case failed
}

/// Deliberately excludes tool arguments, message bodies, note content, and secrets.
public struct ToolAuditEvent: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let requestID: UUID
    public let toolName: String
    public let risk: ToolRisk?
    public let timestamp: Date
    public let outcome: ToolAuditOutcome
    public let failureCode: String?

    public init(
        id: UUID = UUID(),
        requestID: UUID,
        toolName: String,
        risk: ToolRisk?,
        timestamp: Date = Date(),
        outcome: ToolAuditOutcome,
        failureCode: String? = nil
    ) {
        self.id = id
        self.requestID = requestID
        self.toolName = toolName
        self.risk = risk
        self.timestamp = timestamp
        self.outcome = outcome
        self.failureCode = failureCode
    }
}

/// Serializes tool execution, rechecks authorization at approval time, prevents
/// request replay, and writes redacted audit events to an injected `AuditEventStoring`.
public actor ToolExecutionCoordinator {
    private struct Entry: Sendable {
        let request: ToolRequest
        var state: ToolExecutionState
    }

    private let policy: ToolPolicyEngine
    private let executorsByName: [String: any ToolExecutor]
    private let auditStore: any AuditEventStoring
    private var entries: [UUID: Entry] = [:]

    public init(
        policy: ToolPolicyEngine = ToolPolicyEngine(),
        executors: [any ToolExecutor],
        auditCapacity: Int = 200,
        auditStore: (any AuditEventStoring)? = nil
    ) throws {
        var registry: [String: any ToolExecutor] = [:]
        for executor in executors {
            for name in executor.toolNames.sorted() {
                guard registry[name] == nil else {
                    throw ToolExecutorRegistryError.duplicateHandler(name)
                }
                registry[name] = executor
            }
        }
        self.policy = policy
        self.executorsByName = registry
        self.auditStore = auditStore ?? InMemoryAuditStore(capacity: auditCapacity)
    }

    /// Read-only and non-confirmation tools can execute immediately after policy validation.
    /// A confirmation-required request is retained exactly as submitted and is not executed.
    public func submit(
        _ request: ToolRequest,
        grantedPermissions: Set<String>
    ) async -> ToolExecutionOutcome {
        if let existing = entries[request.requestID] {
            return existing.request == request
                ? .alreadyProcessed(existing.state)
                : .requestIDCollision
        }

        switch policy.evaluate(request, grantedPermissions: grantedPermissions) {
        case .denied(let failure):
            entries[request.requestID] = Entry(request: request, state: .denied)
            await record(request, outcome: .denied, failureCode: String(describing: failure))
            return .denied(failure)

        case .requiresConfirmation(let reason):
            entries[request.requestID] = Entry(request: request, state: .awaitingConfirmation)
            await record(request, outcome: .confirmationRequired)
            return .confirmationRequired(requestID: request.requestID, reason: reason)

        case .readyToExecute:
            entries[request.requestID] = Entry(request: request, state: .executing)
            return await executeValidated(request)
        }
    }

    /// Approval is one-shot and revalidates current OS/provider permissions.
    public func confirm(
        requestID: UUID,
        grantedPermissions: Set<String>
    ) async -> ToolExecutionOutcome {
        guard var entry = entries[requestID] else { return .unknownRequest }
        guard entry.state == .awaitingConfirmation else {
            return .alreadyProcessed(entry.state)
        }

        switch policy.evaluate(
            entry.request,
            grantedPermissions: grantedPermissions,
            confirmedRequestIDs: [requestID]
        ) {
        case .denied(let failure):
            entry.state = .denied
            entries[requestID] = entry
            await record(entry.request, outcome: .denied, failureCode: String(describing: failure))
            return .denied(failure)

        case .requiresConfirmation:
            return .notAwaitingConfirmation

        case .readyToExecute:
            // Mark executing before awaiting the adapter so actor reentrancy cannot replay it.
            entry.state = .executing
            entries[requestID] = entry
            return await executeValidated(entry.request)
        }
    }

    @discardableResult
    public func cancel(requestID: UUID) async -> Bool {
        guard var entry = entries[requestID], entry.state == .awaitingConfirmation else {
            return false
        }
        entry.state = .cancelled
        entries[requestID] = entry
        await record(entry.request, outcome: .cancelled)
        return true
    }

    public func state(for requestID: UUID) -> ToolExecutionState? {
        entries[requestID]?.state
    }

    /// Returns newest events first. Event payloads never include arguments or content.
    public func auditTrail(limit: Int = 50) async -> [ToolAuditEvent] {
        await auditStore.recent(limit: limit)
    }

    public func purgeAuditTrail() async throws {
        try await auditStore.purgeAll()
    }

    @discardableResult
    public func pruneAuditTrail(olderThan cutoff: Date) async throws -> Int {
        try await auditStore.prune(olderThan: cutoff)
    }

    private func executeValidated(_ request: ToolRequest) async -> ToolExecutionOutcome {
        guard let executor = executorsByName[request.name] else {
            entries[request.requestID]?.state = .failed
            await record(request, outcome: .failed, failureCode: "executor_unavailable")
            return .failed(.executorUnavailable)
        }

        do {
            let result = try await executor.execute(request)
            guard result.requestID == request.requestID else {
                entries[request.requestID]?.state = .failed
                await record(request, outcome: .failed, failureCode: "result_request_id_mismatch")
                return .failed(.executorReturnedMismatchedRequestID)
            }

            if result.success {
                entries[request.requestID]?.state = .succeeded
                await record(request, outcome: .succeeded)
            } else {
                entries[request.requestID]?.state = .failed
                await record(request, outcome: .failed, failureCode: result.errorCode ?? "tool_reported_failure")
            }
            return .completed(result)
        } catch {
            // Do not retry automatically: an adapter may have performed a side effect before throwing.
            entries[request.requestID]?.state = .failed
            await record(request, outcome: .failed, failureCode: "executor_threw")
            return .failed(.executorThrew)
        }
    }

    private func record(
        _ request: ToolRequest,
        outcome: ToolAuditOutcome,
        failureCode: String? = nil
    ) async {
        let risk = ToolCatalog.initial.definition(named: request.name)?.risk
        await auditStore.record(ToolAuditEvent(
            requestID: request.requestID,
            toolName: request.name,
            risk: risk,
            outcome: outcome,
            failureCode: failureCode
        ))
    }
}
