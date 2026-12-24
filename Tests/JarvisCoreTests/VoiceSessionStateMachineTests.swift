import XCTest
@testable import JarvisCore

final class VoiceSessionStateMachineTests: XCTestCase {
    func testStartRequiresPermissionBeforeListening() {
        var machine = VoiceSessionStateMachine()

        XCTAssertTrue(machine.apply(.startRequested))
        XCTAssertEqual(machine.phase, .requestingPermission)
        XCTAssertFalse(machine.apply(.utteranceEnded))
        XCTAssertEqual(machine.phase, .requestingPermission)

        XCTAssertTrue(machine.apply(.permissionGranted))
        XCTAssertEqual(machine.phase, .listening)
    }

    func testDeniedPermissionFailsClosedAndCanBeRetried() {
        var machine = VoiceSessionStateMachine()
        XCTAssertTrue(machine.apply(.startRequested))
        XCTAssertTrue(machine.apply(.permissionDenied))
        XCTAssertEqual(machine.phase, .failed)
        XCTAssertTrue(machine.apply(.startRequested))
        XCTAssertEqual(machine.phase, .requestingPermission)
    }

    func testConversationTransitionsReturnToListeningAfterSpeech() {
        var machine = listeningMachine()

        XCTAssertTrue(machine.apply(.utteranceEnded))
        XCTAssertEqual(machine.phase, .processing)
        XCTAssertTrue(machine.apply(.responseStarted))
        XCTAssertEqual(machine.phase, .speaking)
        XCTAssertTrue(machine.apply(.responseFinished))
        XCTAssertEqual(machine.phase, .listening)
    }

    func testInterruptionRequiresExplicitUserRestart() {
        var machine = listeningMachine()

        XCTAssertTrue(machine.apply(.audioInterruptionBegan))
        XCTAssertEqual(machine.phase, .interrupted)
        XCTAssertTrue(machine.apply(.audioInterruptionEnded))
        XCTAssertEqual(machine.phase, .idle)
        XCTAssertFalse(machine.apply(.permissionGranted))
        XCTAssertTrue(machine.apply(.startRequested))
        XCTAssertEqual(machine.phase, .requestingPermission)
    }

    func testBackgroundingStopsEveryActivePhase() {
        var machine = listeningMachine()
        XCTAssertTrue(machine.apply(.appResignedActive))
        XCTAssertEqual(machine.phase, .idle)

        XCTAssertTrue(machine.apply(.startRequested))
        XCTAssertTrue(machine.apply(.permissionGranted))
        XCTAssertTrue(machine.apply(.utteranceEnded))
        XCTAssertEqual(machine.phase, .processing)
        XCTAssertTrue(machine.apply(.appResignedActive))
        XCTAssertEqual(machine.phase, .idle)
    }

    func testInvalidEventsAreIgnored() {
        var machine = VoiceSessionStateMachine()

        XCTAssertFalse(machine.apply(.permissionGranted))
        XCTAssertFalse(machine.apply(.responseFinished))
        XCTAssertEqual(machine.phase, .idle)
    }

    private func listeningMachine() -> VoiceSessionStateMachine {
        var machine = VoiceSessionStateMachine()
        _ = machine.apply(.startRequested)
        _ = machine.apply(.permissionGranted)
        return machine
    }
}
