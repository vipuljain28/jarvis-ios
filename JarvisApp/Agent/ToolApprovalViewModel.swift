#if canImport(SwiftUI)
import Foundation
import SwiftUI
import JarvisCore

/// Validates model output and routes turns through `AgentOrchestrator` and `ToolExecutionCoordinator`.
/// No tool executes unless its schema, registered executor, and live permissions pass.
@MainActor
final class ToolApprovalViewModel: ObservableObject {
    @Published private(set) var pendingConfirmation: ToolRequest?
    @Published private(set) var approvedRequest: ToolRequest?
    @Published private(set) var pendingConfirmationReason = ""
    @Published private(set) var statusMessage = "Ready."
    @Published private(set) var lastAssistantResponse = ""
    @Published private(set) var isProcessing = false

    private let decoder = ToolRequestDecoder()
    private let policy = ToolPolicyEngine()
    private let coordinator: ToolExecutionCoordinator?
    private let permissionProvider: (@MainActor () async -> Set<String>)?
    private var grantedPermissions: Set<String>

    init(
        coordinator: ToolExecutionCoordinator? = nil,
        permissionProvider: (@MainActor () async -> Set<String>)? = nil,
        grantedPermissions: Set<String> = []
    ) {
        self.coordinator = coordinator
        self.permissionProvider = permissionProvider
        self.grantedPermissions = grantedPermissions
    }

    func updateGrantedPermissions(_ permissions: Set<String>) {
        grantedPermissions = permissions
    }

    func submitUserTurn(
        _ userMessage: String,
        orchestrator: AgentOrchestrator?,
        untrustedContext: [UntrustedContextItem] = []
    ) async {
        guard !isProcessing, pendingConfirmation == nil else {
            statusMessage = "Finish or cancel the pending action before submitting another request."
            return
        }
        guard let orchestrator else {
            statusMessage = "Tool execution coordinator is unavailable."
            return
        }

        isProcessing = true
        statusMessage = "Thinking locally…"
        let permissions = await refreshGrantedPermissions()
        let outcome = await orchestrator.processTurn(
            userMessage: userMessage,
            grantedPermissions: permissions,
            untrustedContext: untrustedContext
        )

        switch outcome {
        case .assistantReply(let reply):
            isProcessing = false
            lastAssistantResponse = reply
            statusMessage = "Responded locally."
        case .toolDispatched(let request, let executionOutcome):
            apply(executionOutcome, to: request)
        case .modelUnavailable:
            isProcessing = false
            lastAssistantResponse = ""
            statusMessage = "No local LLM loaded. Import a verified GGUF model and connect llama.cpp (JAR-020) in Models & Tools."
        case .blockedInvalidModelOutput:
            isProcessing = false
            statusMessage = "The local model returned an invalid tool request. No action was taken."
        }
    }

    func receiveModelToolOutput(_ output: String) {
        guard !isProcessing, pendingConfirmation == nil else {
            statusMessage = "Finish or cancel the pending action before submitting another request."
            return
        }
        approvedRequest = nil
        do {
            let request = try decoder.decode(output)
            guard let coordinator else {
                apply(policy.evaluate(request, grantedPermissions: grantedPermissions), to: request)
                return
            }
            isProcessing = true
            statusMessage = "Validating the requested action…"
            Task { [weak self] in
                guard let self else { return }
                let permissions = await self.refreshGrantedPermissions()
                let outcome = await coordinator.submit(
                    request,
                    grantedPermissions: permissions
                )
                self.apply(outcome, to: request)
            }
        } catch {
            statusMessage = "The local model returned an invalid tool request. No action was taken."
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            isProcessing = false
        }
    }

    func confirmPending() {
        guard let request = pendingConfirmation else { return }
        guard let coordinator else {
            let decision = policy.evaluate(
                request,
                grantedPermissions: grantedPermissions,
                confirmedRequestIDs: [request.requestID]
            )
            pendingConfirmation = nil
            apply(decision, to: request)
            return
        }

        pendingConfirmation = nil
        pendingConfirmationReason = ""
        isProcessing = true
        statusMessage = "Executing the approved action…"
        Task { [weak self] in
            guard let self else { return }
            let permissions = await self.refreshGrantedPermissions()
            let outcome = await coordinator.confirm(
                requestID: request.requestID,
                grantedPermissions: permissions
            )
            self.apply(outcome, to: request)
        }
    }

    func cancelPending() {
        let request = pendingConfirmation
        pendingConfirmation = nil
        pendingConfirmationReason = ""
        approvedRequest = nil
        isProcessing = false
        statusMessage = "Action cancelled. Nothing was executed."
        if let coordinator, let request {
            Task { _ = await coordinator.cancel(requestID: request.requestID) }
        }
    }

    /// Retained for the no-coordinator preview path. Production execution uses the coordinator.
    func consumeApprovedRequest() -> ToolRequest? {
        defer { approvedRequest = nil }
        return approvedRequest
    }

    private func refreshGrantedPermissions() async -> Set<String> {
        guard let permissionProvider else { return grantedPermissions }
        let current = await permissionProvider()
        grantedPermissions = current
        return current
    }

    private func apply(_ decision: PolicyDecision, to request: ToolRequest) {
        isProcessing = false
        switch decision {
        case .denied(let failure):
            statusMessage = "Action blocked by policy: \(failure)."
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            approvedRequest = nil
        case .requiresConfirmation(let reason):
            pendingConfirmation = request
            pendingConfirmationReason = reason
            statusMessage = "Review required before action."
        case .readyToExecute:
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            approvedRequest = request
            statusMessage = "Action validated. Native execution coordinator is not connected."
        }
    }

    private func apply(_ outcome: ToolExecutionOutcome, to request: ToolRequest) {
        isProcessing = false
        approvedRequest = nil
        switch outcome {
        case .confirmationRequired(_, let reason):
            pendingConfirmation = request
            pendingConfirmationReason = reason
            statusMessage = "Review required before action."
        case .completed(let result):
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            lastAssistantResponse = result.summary
            statusMessage = result.success ? result.summary : "Action failed: \(result.summary)"
        case .denied(let failure):
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            statusMessage = "Action blocked by policy: \(failure)."
        case .failed(let failure):
            pendingConfirmation = nil
            pendingConfirmationReason = ""
            statusMessage = "Action failed safely: \(failure)."
        case .alreadyProcessed(let state):
            statusMessage = "This request was already processed (\(state.rawValue))."
        case .requestIDCollision:
            statusMessage = "Request rejected: the request identifier was reused."
        case .unknownRequest:
            statusMessage = "The pending action could not be found."
        case .notAwaitingConfirmation:
            statusMessage = "The action is no longer awaiting confirmation."
        }
    }
}
#endif
