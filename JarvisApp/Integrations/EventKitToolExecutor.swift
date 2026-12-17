#if os(iOS) && canImport(EventKit)
import EventKit
import Foundation
import JarvisCore

/// Native iOS 17+ EventKit adapter. Keep this file in the iOS app target, not JarvisCore,
/// so the policy engine remains portable and unit-testable on non-Apple platforms.
public actor EventKitToolExecutor: ToolExecutor {
    public nonisolated let toolNames: Set<String> = [
        "calendar.list_events",
        "calendar.create_event",
        "reminder.create",
        "reminder.list",
        "reminder.complete"
    ]

    private let store = EKEventStore()
    private let maximumListWindow: TimeInterval = 31 * 24 * 60 * 60

    public init() {}

    /// Re-read OS authorization each time. The coordinator must also receive the
    /// current snapshot when submitting/confirming the request.
    public func permissionSnapshot() -> NativePermissionSnapshot {
        NativePermissionSnapshot(
            calendarEvents: Self.map(EKEventStore.authorizationStatus(for: .event)),
            reminders: Self.map(EKEventStore.authorizationStatus(for: .reminder))
        )
    }

    public func requestCalendarFullAccess() async throws {
        guard #available(iOS 17.0, *) else { throw EventKitAdapterError.unsupportedOS }
        _ = try await store.requestFullAccessToEvents()
    }

    public func requestReminderFullAccess() async throws {
        guard #available(iOS 17.0, *) else { throw EventKitAdapterError.unsupportedOS }
        _ = try await store.requestFullAccessToReminders()
    }

    public func execute(_ request: ToolRequest) async throws -> ToolResult {
        switch request.name {
        case "calendar.list_events":
            return listEvents(request)
        case "calendar.create_event":
            return createEvent(request)
        case "reminder.create":
            return createReminder(request)
        case "reminder.list":
            return await listReminders(request)
        case "reminder.complete":
            return completeReminder(request)
        default:
            return failure(request, "unsupported_tool", "This iOS action is not supported.")
        }
    }

    private func listEvents(_ request: ToolRequest) -> ToolResult {
        guard permissionSnapshot().grantedToolPermissions.contains("calendar.read") else {
            return failure(request, "calendar_read_not_authorized", "Calendar full access is required to read events.")
        }
        guard
            let startText = request.string("start_iso8601"),
            let endText = request.string("end_iso8601"),
            let start = Self.parseISO8601(startText),
            let end = Self.parseISO8601(endText),
            start < end,
            end.timeIntervalSince(start) <= maximumListWindow
        else {
            return failure(request, "invalid_date_range", "Provide a valid ISO-8601 date range no longer than 31 days.")
        }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = store.events(matching: predicate).sorted { $0.startDate < $1.startDate }
        let formatter = ISO8601DateFormatter()
        let lines = events.prefix(100).map { event in
            "\(formatter.string(from: event.startDate)) — \(event.title ?? "Untitled")"
        }
        let summary = lines.isEmpty ? "No calendar events found in that range." : lines.joined(separator: "\n")
        return ToolResult(requestID: request.requestID, success: true, summary: summary)
    }

    private func createEvent(_ request: ToolRequest) -> ToolResult {
        guard permissionSnapshot().grantedToolPermissions.contains("calendar.write") else {
            return failure(request, "calendar_write_not_authorized", "Calendar write access is required.")
        }
        guard
            let title = request.string("title")?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty,
            let startText = request.string("start_iso8601"),
            let endText = request.string("end_iso8601"),
            let start = Self.parseISO8601(startText),
            let end = Self.parseISO8601(endText),
            start < end
        else {
            return failure(request, "invalid_event", "A title and valid start/end ISO-8601 timestamps are required.")
        }
        guard let calendar = store.defaultCalendarForNewEvents else {
            return failure(request, "calendar_unavailable", "No writable default calendar is available.")
        }

        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = end
        event.calendar = calendar
        event.notes = request.string("notes")
        do {
            try store.save(event, span: .thisEvent, commit: true)
            return ToolResult(requestID: request.requestID, success: true, summary: "Calendar event created.")
        } catch {
            return failure(request, "event_save_failed", "Calendar could not save the event.")
        }
    }

    private func createReminder(_ request: ToolRequest) -> ToolResult {
        guard permissionSnapshot().grantedToolPermissions.contains("reminders.write") else {
            return failure(request, "reminders_not_authorized", "Full Reminders access is required.")
        }
        guard let title = request.string("title")?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            return failure(request, "invalid_reminder", "A non-empty reminder title is required.")
        }
        let dueDate: Date?
        if let dueText = request.string("due_iso8601") {
            guard let parsed = Self.parseISO8601(dueText) else {
                return failure(request, "invalid_due_date", "The reminder due date must be a valid ISO-8601 timestamp with a time zone.")
            }
            dueDate = parsed
        } else {
            dueDate = nil
        }
        guard let calendar = store.defaultCalendarForNewReminders() else {
            return failure(request, "reminder_list_unavailable", "No writable default reminder list is available.")
        }

        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.calendar = calendar
        if let dueDate {
            var components = Calendar(identifier: .gregorian).dateComponents(in: TimeZone.current, from: dueDate)
            components.timeZone = TimeZone.current
            reminder.dueDateComponents = components
        }
        do {
            try store.save(reminder, commit: true)
            return ToolResult(requestID: request.requestID, success: true, summary: "Reminder created.")
        } catch {
            return failure(request, "reminder_save_failed", "Reminders could not save the item.")
        }
    }

    private struct ReminderSummary: Sendable {
        let identifier: String
        let title: String
        let isCompleted: Bool
    }

    private func listReminders(_ request: ToolRequest) async -> ToolResult {
        guard permissionSnapshot().grantedToolPermissions.contains("reminders.read") else {
            return failure(request, "reminders_read_not_authorized", "Full Reminders access is required.")
        }

        let includeCompleted = request.bool("include_completed") ?? false
        let rawLimit = request.int("limit") ?? 25
        let limit = min(max(rawLimit, 1), 100)
        let predicate = includeCompleted
            ? store.predicateForReminders(in: nil)
            : store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)

        let items: [ReminderSummary] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { reminders in
                let mapped = (reminders ?? []).prefix(limit).map { reminder in
                    ReminderSummary(
                        identifier: reminder.calendarItemIdentifier,
                        title: reminder.title ?? "Untitled reminder",
                        isCompleted: reminder.isCompleted
                    )
                }
                continuation.resume(returning: mapped)
            }
        }

        if items.isEmpty {
            return ToolResult(requestID: request.requestID, success: true, summary: "No reminders found.")
        }
        let lines = items.map { item in
            let mark = item.isCompleted ? "[x]" : "[ ]"
            return "\(mark) \(item.title) (ID: \(item.identifier))"
        }
        return ToolResult(requestID: request.requestID, success: true, summary: lines.joined(separator: "\n"))
    }

    private func completeReminder(_ request: ToolRequest) -> ToolResult {
        guard permissionSnapshot().grantedToolPermissions.contains("reminders.write") else {
            return failure(request, "reminders_not_authorized", "Full Reminders access is required.")
        }
        guard let identifier = request.string("reminder_id")?.trimmingCharacters(in: .whitespacesAndNewlines),
              !identifier.isEmpty else {
            return failure(request, "invalid_reminder_id", "A valid reminder ID is required.")
        }
        guard let reminder = store.calendarItem(withIdentifier: identifier) as? EKReminder else {
            return failure(request, "reminder_not_found", "That reminder could not be found.")
        }
        reminder.isCompleted = true
        reminder.completionDate = Date()
        do {
            try store.save(reminder, commit: true)
            return ToolResult(requestID: request.requestID, success: true, summary: "Reminder marked completed.")
        } catch {
            return failure(request, "reminder_save_failed", "Reminders could not update the item.")
        }
    }

    private func failure(_ request: ToolRequest, _ code: String, _ message: String) -> ToolResult {
        ToolResult(requestID: request.requestID, success: false, summary: message, errorCode: code)
    }

    /// ISO-8601 timestamp must contain an explicit UTC marker or numeric offset.
    private static func parseISO8601(_ value: String) -> Date? {
        guard value.contains("T"),
              value.range(of: #"(Z|[+-][0-9]{2}:[0-9]{2})$"#, options: .regularExpression) != nil else {
            return nil
        }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) { return date }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: value)
    }

    private static func map(_ status: EKAuthorizationStatus) -> NativeAuthorizationStatus {
        switch status {
        case .fullAccess: .fullAccess
        case .writeOnly: .writeOnly
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .restricted: .restricted
        case .authorized: .legacyAuthorized
        @unknown default: .unknown
        }
    }
}

private extension ToolRequest {
    func string(_ key: String) -> String? {
        guard case .string(let value) = arguments[key] else { return nil }
        return value
    }

    func bool(_ key: String) -> Bool? {
        guard case .bool(let value) = arguments[key] else { return nil }
        return value
    }

    func int(_ key: String) -> Int? {
        guard case .number(let value) = arguments[key],
              value.isFinite,
              value.rounded(.towardZero) == value else { return nil }
        return Int(value)
    }
}

public enum EventKitAdapterError: Error {
    case unsupportedOS
}
#endif
