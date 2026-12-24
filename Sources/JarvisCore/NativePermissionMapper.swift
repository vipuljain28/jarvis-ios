import Foundation

/// Platform-neutral representation of EventKit authorization states.
/// The iOS adapter maps EKAuthorizationStatus into this enum.
public enum NativeAuthorizationStatus: String, Equatable, Sendable {
    case notDetermined
    case fullAccess
    case writeOnly
    case legacyAuthorized
    case denied
    case restricted
    case unknown
}

public struct NativePermissionSnapshot: Equatable, Sendable {
    public let calendarEvents: NativeAuthorizationStatus
    public let reminders: NativeAuthorizationStatus

    public init(
        calendarEvents: NativeAuthorizationStatus,
        reminders: NativeAuthorizationStatus
    ) {
        self.calendarEvents = calendarEvents
        self.reminders = reminders
    }

    /// Permission names consumed by `ToolCatalog.initial` and `ToolPolicyEngine`.
    /// Calendar write-only access never grants read access. Reminders require full
    /// access for both reading and direct CRUD operations on modern iOS.
    public var grantedToolPermissions: Set<String> {
        var permissions = Set<String>()

        switch calendarEvents {
        case .fullAccess, .legacyAuthorized:
            permissions.insert("calendar.read")
            permissions.insert("calendar.write")
        case .writeOnly:
            permissions.insert("calendar.write")
        case .notDetermined, .denied, .restricted, .unknown:
            break
        }

        switch reminders {
        case .fullAccess, .legacyAuthorized:
            permissions.insert("reminders.read")
            permissions.insert("reminders.write")
        case .notDetermined, .writeOnly, .denied, .restricted, .unknown:
            break
        }

        return permissions
    }
}
