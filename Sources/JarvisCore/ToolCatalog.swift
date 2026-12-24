import Foundation

public struct ToolCatalog: Sendable {
    private let definitionsByName: [String: ToolDefinition]

    public init(definitions: [ToolDefinition]) {
        self.definitionsByName = Dictionary(
            definitions.map { ($0.name, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    public func definition(named name: String) -> ToolDefinition? {
        definitionsByName[name]
    }

    public var names: [String] {
        definitionsByName.keys.sorted()
    }

    /// Narrow initial catalogue. These tools prepare or read data; they do not silently send messages.
    public static let initial = ToolCatalog(definitions: [
        ToolDefinition(
            name: "calendar.list_events",
            description: "List the user's calendar events within an explicit date range.",
            parameters: [
                ToolParameter(name: "start_iso8601", type: .string, maxLength: 40),
                ToolParameter(name: "end_iso8601", type: .string, maxLength: 40)
            ],
            risk: .readOnly,
            requiredPermissions: ["calendar.read"]
        ),
        ToolDefinition(
            name: "calendar.create_event",
            description: "Create a calendar event after user confirmation.",
            parameters: [
                ToolParameter(name: "title", type: .string, maxLength: 160),
                ToolParameter(name: "start_iso8601", type: .string, maxLength: 40),
                ToolParameter(name: "end_iso8601", type: .string, maxLength: 40),
                ToolParameter(name: "notes", type: .string, required: false, maxLength: 2000)
            ],
            risk: .consequentialWrite,
            requiresConfirmation: true,
            requiredPermissions: ["calendar.write"]
        ),
        ToolDefinition(
            name: "reminder.create",
            description: "Create a reminder after user confirmation.",
            parameters: [
                ToolParameter(name: "title", type: .string, maxLength: 160),
                ToolParameter(name: "due_iso8601", type: .string, required: false, maxLength: 40)
            ],
            risk: .reversibleWrite,
            requiresConfirmation: true,
            requiredPermissions: ["reminders.write"]
        ),
        ToolDefinition(
            name: "reminder.list",
            description: "List reminders from Apple Reminders without returning sensitive system metadata.",
            parameters: [
                ToolParameter(name: "include_completed", type: .boolean, required: false),
                ToolParameter(name: "limit", type: .number, required: false)
            ],
            risk: .readOnly,
            requiredPermissions: ["reminders.read"]
        ),
        ToolDefinition(
            name: "reminder.complete",
            description: "Mark an Apple Reminder completed after user confirmation.",
            parameters: [
                ToolParameter(name: "reminder_id", type: .string, maxLength: 128)
            ],
            risk: .reversibleWrite,
            requiresConfirmation: true,
            requiredPermissions: ["reminders.write"]
        ),
        ToolDefinition(
            name: "notes.create",
            description: "Create a note in Jarvis local notes.",
            parameters: [
                ToolParameter(name: "title", type: .string, maxLength: 160),
                ToolParameter(name: "body", type: .string, maxLength: 12000)
            ],
            risk: .reversibleWrite,
            requiredPermissions: ["notes.write"]
        ),
        ToolDefinition(
            name: "notes.list",
            description: "List recent Jarvis local notes without returning their full bodies.",
            parameters: [
                ToolParameter(name: "limit", type: .number, required: false)
            ],
            risk: .readOnly,
            requiredPermissions: ["notes.read"]
        ),
        ToolDefinition(
            name: "notes.search",
            description: "Search Jarvis local note titles and bodies.",
            parameters: [
                ToolParameter(name: "query", type: .string, maxLength: 160),
                ToolParameter(name: "limit", type: .number, required: false)
            ],
            risk: .readOnly,
            requiredPermissions: ["notes.read"]
        ),
        ToolDefinition(
            name: "notes.get",
            description: "Read one Jarvis local note by its note ID.",
            parameters: [
                ToolParameter(name: "note_id", type: .string, maxLength: 36)
            ],
            risk: .readOnly,
            requiredPermissions: ["notes.read"]
        ),
        ToolDefinition(
            name: "notes.update",
            description: "Update a Jarvis local note after user confirmation.",
            parameters: [
                ToolParameter(name: "note_id", type: .string, maxLength: 36),
                ToolParameter(name: "title", type: .string, required: false, maxLength: 160),
                ToolParameter(name: "body", type: .string, required: false, maxLength: 12000)
            ],
            risk: .reversibleWrite,
            requiresConfirmation: true,
            requiredPermissions: ["notes.write"]
        ),
        ToolDefinition(
            name: "notes.delete",
            description: "Delete a Jarvis local note after explicit user confirmation.",
            parameters: [
                ToolParameter(name: "note_id", type: .string, maxLength: 36)
            ],
            risk: .destructive,
            requiresConfirmation: true,
            requiredPermissions: ["notes.write"]
        ),
        ToolDefinition(
            name: "whatsapp.prepare_message",
            description: "Prepare a WhatsApp message and request the system to open the composer; the user sends it.",
            parameters: [
                ToolParameter(name: "recipient", type: .string, maxLength: 120),
                ToolParameter(name: "message", type: .string, maxLength: 4000)
            ],
            risk: .consequentialWrite,
            requiresConfirmation: true,
            requiredPermissions: ["contacts.read"]
        ),
        ToolDefinition(
            name: "messages.prepare_message",
            description: "Prepare an Apple Messages/SMS draft; the user reviews and sends it.",
            parameters: [
                ToolParameter(name: "recipient", type: .string, maxLength: 120),
                ToolParameter(name: "message", type: .string, maxLength: 4000)
            ],
            risk: .consequentialWrite,
            requiresConfirmation: true,
            requiredPermissions: ["contacts.read"]
        ),
        ToolDefinition(
            name: "email.prepare_draft",
            description: "Prepare an email draft for user review; does not send it.",
            parameters: [
                ToolParameter(name: "to", type: .string, maxLength: 320),
                ToolParameter(name: "subject", type: .string, maxLength: 200),
                ToolParameter(name: "body", type: .string, maxLength: 12000)
            ],
            risk: .consequentialWrite,
            requiresConfirmation: true,
            requiredPermissions: ["email.compose"]
        )
    ])
}
