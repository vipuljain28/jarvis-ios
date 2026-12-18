import XCTest
@testable import JarvisCore

private actor ExecutionRecorder {
    private(set) var requests: [ToolRequest] = []

    func append(_ request: ToolRequest) {
        requests.append(request)
    }

    func count() -> Int { requests.count }
}

private struct RecordingExecutor: ToolExecutor {
    let toolNames: Set<String>
    let recorder: ExecutionRecorder
    var resultRequestID: UUID? = nil
    var shouldFail = false

    func execute(_ request: ToolRequest) async throws -> ToolResult {
        await recorder.append(request)
        if shouldFail { throw TestExecutorError.expectedFailure }
        return ToolResult(
            requestID: resultRequestID ?? request.requestID,
            success: true,
            summary: "Executed in test adapter"
        )
    }
}

private enum TestExecutorError: Error {
    case expectedFailure
}

final class ToolExecutionCoordinatorTests: XCTestCase {
    private func reminderRequest(id: UUID = UUID()) -> ToolRequest {
        ToolRequest(name: "reminder.create", arguments: [
            "title": .string("Call Craig"),
            "due_iso8601": .string("2026-11-13T10:00:00+05:30")
        ], requestID: id)
    }

    private func notesRequest(id: UUID = UUID()) -> ToolRequest {
        ToolRequest(name: "notes.create", arguments: [
            "title": .string("Shopping"),
            "body": .string("Milk and bread")
        ], requestID: id)
    }

    func testConfirmationHoldsRequestUntilApprovedAndExecutesOnce() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["reminder.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = reminderRequest()

        let submitted = await coordinator.submit(request, grantedPermissions: ["reminders.write"])
        XCTAssertEqual(submitted, .confirmationRequired(
            requestID: request.requestID,
            reason: "Confirm this action before it is executed."
        ))
        let callsBeforeApproval = await recorder.count()
        XCTAssertEqual(callsBeforeApproval, 0)

        let confirmed = await coordinator.confirm(
            requestID: request.requestID,
            grantedPermissions: ["reminders.write"]
        )
        guard case .completed(let result) = confirmed else {
            return XCTFail("Expected successful execution, got \(confirmed)")
        }
        XCTAssertTrue(result.success)
        let callsAfterApproval = await recorder.count()
        XCTAssertEqual(callsAfterApproval, 1)

        let replay = await coordinator.confirm(
            requestID: request.requestID,
            grantedPermissions: ["reminders.write"]
        )
        XCTAssertEqual(replay, .alreadyProcessed(.succeeded))
        let callsAfterReplay = await recorder.count()
        XCTAssertEqual(callsAfterReplay, 1)
    }

    func testPermissionRevocationBeforeConfirmationBlocksExecution() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["reminder.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = reminderRequest()

        _ = await coordinator.submit(request, grantedPermissions: ["reminders.write"])
        let result = await coordinator.confirm(requestID: request.requestID, grantedPermissions: [])

        XCTAssertEqual(result, .denied(.missingPermission("reminders.write")))
        let callCount = await recorder.count()
        let state = await coordinator.state(for: request.requestID)
        XCTAssertEqual(callCount, 0)
        XCTAssertEqual(state, .denied)
    }

    func testCancellationPreventsExecution() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["reminder.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = reminderRequest()

        _ = await coordinator.submit(request, grantedPermissions: ["reminders.write"])
        let firstCancel = await coordinator.cancel(requestID: request.requestID)
        let secondCancel = await coordinator.cancel(requestID: request.requestID)
        let callCount = await recorder.count()
        let state = await coordinator.state(for: request.requestID)
        XCTAssertTrue(firstCancel)
        XCTAssertFalse(secondCancel)
        XCTAssertEqual(callCount, 0)
        XCTAssertEqual(state, .cancelled)
    }

    func testDuplicateRequestIDWithDifferentArgumentsIsRejected() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["reminder.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let id = UUID()
        let original = reminderRequest(id: id)
        let forged = ToolRequest(name: "reminder.create", arguments: [
            "title": .string("Delete everything")
        ], requestID: id)

        _ = await coordinator.submit(original, grantedPermissions: ["reminders.write"])
        let forgedResult = await coordinator.submit(forged, grantedPermissions: ["reminders.write"])
        let callCount = await recorder.count()
        XCTAssertEqual(forgedResult, .requestIDCollision)
        XCTAssertEqual(callCount, 0)
    }

    func testNonConfirmationToolExecutesImmediatelyAfterPolicyValidation() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["notes.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = notesRequest()

        let result = await coordinator.submit(request, grantedPermissions: ["notes.write"])
        guard case .completed(let toolResult) = result else {
            return XCTFail("Expected execution, got \(result)")
        }
        XCTAssertTrue(toolResult.success)
        let callCount = await recorder.count()
        let state = await coordinator.state(for: request.requestID)
        XCTAssertEqual(callCount, 1)
        XCTAssertEqual(state, .succeeded)
    }

    func testMissingExecutorFailsClosedAndIsAudited() async throws {
        let coordinator = try ToolExecutionCoordinator(executors: [])
        let request = notesRequest()

        let result = await coordinator.submit(request, grantedPermissions: ["notes.write"])
        XCTAssertEqual(result, .failed(.executorUnavailable))
        let state = await coordinator.state(for: request.requestID)
        XCTAssertEqual(state, .failed)
        let audit = await coordinator.auditTrail()
        XCTAssertEqual(audit.first?.outcome, .failed)
        XCTAssertEqual(audit.first?.failureCode, "executor_unavailable")
    }

    func testMismatchedExecutorResultIDFailsClosed() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(
            toolNames: ["notes.create"],
            recorder: recorder,
            resultRequestID: UUID()
        )
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = notesRequest()

        let result = await coordinator.submit(request, grantedPermissions: ["notes.write"])
        let state = await coordinator.state(for: request.requestID)
        XCTAssertEqual(result, .failed(.executorReturnedMismatchedRequestID))
        XCTAssertEqual(state, .failed)
    }

    func testAuditTrailOmitsArgumentsAndIsBounded() async throws {
        let recorder = ExecutionRecorder()
        let executor = RecordingExecutor(toolNames: ["notes.create"], recorder: recorder)
        let coordinator = try ToolExecutionCoordinator(executors: [executor], auditCapacity: 2)

        _ = await coordinator.submit(notesRequest(), grantedPermissions: ["notes.write"])
        _ = await coordinator.submit(notesRequest(), grantedPermissions: ["notes.write"])
        _ = await coordinator.submit(notesRequest(), grantedPermissions: ["notes.write"])

        let audit = await coordinator.auditTrail(limit: 10)
        XCTAssertEqual(audit.count, 2)
        XCTAssertTrue(audit.allSatisfy { $0.toolName == "notes.create" })
        // The audit type intentionally has no arguments/body field.
        XCTAssertEqual(audit.first?.outcome, .succeeded)
    }

    func testDuplicateExecutorRegistrationIsRejected() async {
        let first = RecordingExecutor(toolNames: ["notes.create"], recorder: ExecutionRecorder())
        let second = RecordingExecutor(toolNames: ["notes.create"], recorder: ExecutionRecorder())

        XCTAssertThrowsError(try ToolExecutionCoordinator(executors: [first, second])) { error in
            XCTAssertEqual(error as? ToolExecutorRegistryError, .duplicateHandler("notes.create"))
        }
    }
}

private actor ExecutionGate {
    private var hasStarted = false
    private var startWaiters: [CheckedContinuation<Void, Never>] = []
    private var releaseContinuation: CheckedContinuation<Void, Never>?

    func pause() async {
        hasStarted = true
        startWaiters.forEach { $0.resume() }
        startWaiters.removeAll()
        await withCheckedContinuation { continuation in
            releaseContinuation = continuation
        }
    }

    func waitUntilStarted() async {
        guard !hasStarted else { return }
        await withCheckedContinuation { continuation in
            startWaiters.append(continuation)
        }
    }

    func release() {
        releaseContinuation?.resume()
        releaseContinuation = nil
    }
}

private struct GatedExecutor: ToolExecutor {
    let toolNames: Set<String>
    let gate: ExecutionGate

    func execute(_ request: ToolRequest) async throws -> ToolResult {
        await gate.pause()
        return ToolResult(requestID: request.requestID, success: true, summary: "Released")
    }
}

extension ToolExecutionCoordinatorTests {
    func testConcurrentReplayWhileExecutorIsRunningDoesNotExecuteTwice() async throws {
        let gate = ExecutionGate()
        let executor = GatedExecutor(toolNames: ["notes.create"], gate: gate)
        let coordinator = try ToolExecutionCoordinator(executors: [executor])
        let request = notesRequest()

        let firstTask = Task {
            await coordinator.submit(request, grantedPermissions: ["notes.write"])
        }
        await gate.waitUntilStarted()

        let replay = await coordinator.submit(request, grantedPermissions: ["notes.write"])
        XCTAssertEqual(replay, .alreadyProcessed(.executing))

        await gate.release()
        let firstResult = await firstTask.value
        guard case .completed(let result) = firstResult else {
            return XCTFail("Expected the first execution to complete")
        }
        XCTAssertTrue(result.success)
        let finalState = await coordinator.state(for: request.requestID)
        XCTAssertEqual(finalState, .succeeded)
    }
}
