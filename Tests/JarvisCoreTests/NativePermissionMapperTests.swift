import XCTest
@testable import JarvisCore

final class NativePermissionMapperTests: XCTestCase {
    func testCalendarFullAccessGrantsReadAndWrite() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .fullAccess,
            reminders: .notDetermined
        )
        XCTAssertEqual(snapshot.grantedToolPermissions, ["calendar.read", "calendar.write"])
    }

    func testCalendarWriteOnlyDoesNotGrantRead() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .writeOnly,
            reminders: .notDetermined
        )
        XCTAssertEqual(snapshot.grantedToolPermissions, ["calendar.write"])
    }

    func testReminderFullAccessGrantsReadAndWrite() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .notDetermined,
            reminders: .fullAccess
        )
        XCTAssertEqual(snapshot.grantedToolPermissions, ["reminders.read", "reminders.write"])
    }

    func testDeniedAndRestrictedStatusesGrantNothing() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .denied,
            reminders: .restricted
        )
        XCTAssertTrue(snapshot.grantedToolPermissions.isEmpty)
    }

    func testLegacyAuthorizedStatusMapsToReadAndWriteForOlderIOSFallback() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .legacyAuthorized,
            reminders: .legacyAuthorized
        )
        XCTAssertEqual(snapshot.grantedToolPermissions, [
            "calendar.read", "calendar.write", "reminders.read", "reminders.write"
        ])
    }

    func testReminderWriteOnlyDoesNotGrantAccess() {
        let snapshot = NativePermissionSnapshot(
            calendarEvents: .notDetermined,
            reminders: .writeOnly
        )
        XCTAssertTrue(snapshot.grantedToolPermissions.isEmpty)
    }
}
