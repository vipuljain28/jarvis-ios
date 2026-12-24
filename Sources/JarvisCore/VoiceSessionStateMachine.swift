import Foundation

/// Explicit foreground voice-session lifecycle. This type contains no audio APIs,
/// so transitions can be tested on Linux and reused by the iOS presentation layer.
public enum VoiceSessionPhase: String, Sendable, Equatable {
    case idle
    case requestingPermission
    case listening
    case processing
    case speaking
    case interrupted
    case failed
}

public enum VoiceSessionEvent: Sendable, Equatable {
    case startRequested
    case permissionGranted
    case permissionDenied
    case audioCaptureFailed
    case utteranceEnded
    case responseStarted
    case responseFinished
    case stopRequested
    case appResignedActive
    case audioInterruptionBegan
    case audioInterruptionEnded
}

/// Fail-closed transition model for a single foreground voice session.
/// Audio interruption end deliberately returns to idle; the user must restart
/// listening rather than the app silently reopening the microphone.
public struct VoiceSessionStateMachine: Sendable, Equatable {
    public private(set) var phase: VoiceSessionPhase = .idle

    public init() {}

    @discardableResult
    public mutating func apply(_ event: VoiceSessionEvent) -> Bool {
        let next: VoiceSessionPhase?

        switch (phase, event) {
        case (.idle, .startRequested), (.failed, .startRequested), (.interrupted, .startRequested):
            next = .requestingPermission
        case (.requestingPermission, .permissionGranted):
            next = .listening
        case (.requestingPermission, .permissionDenied),
             (.requestingPermission, .audioCaptureFailed),
             (.listening, .audioCaptureFailed):
            next = .failed
        case (.listening, .utteranceEnded):
            next = .processing
        case (.processing, .responseStarted):
            next = .speaking
        case (.speaking, .responseFinished):
            next = .listening
        case (.listening, .audioInterruptionBegan),
             (.processing, .audioInterruptionBegan),
             (.speaking, .audioInterruptionBegan):
            next = .interrupted
        case (.interrupted, .audioInterruptionEnded):
            next = .idle
        case (_, .stopRequested), (_, .appResignedActive):
            next = .idle
        default:
            next = nil
        }

        guard let next, next != phase else { return false }
        phase = next
        return true
    }
}
