#if os(iOS) && canImport(UIKit)
import Foundation
import UIKit
import JarvisCore

/// Opens user-confirmed external composer drafts (`JAR-060`, `JAR-061`, `JAR-062`).
/// Never sends messages silently and never reads private WhatsApp or iMessage threads.
public struct SystemComposerToolExecutor: ToolExecutor {
    public let toolNames: Set<String> = [
        "whatsapp.prepare_message",
        "messages.prepare_message",
        "email.prepare_draft"
    ]

    public init() {}

    public func execute(_ request: ToolRequest) async throws -> ToolResult {
        switch request.name {
        case "whatsapp.prepare_message":
            return await openWhatsAppComposer(request)
        case "messages.prepare_message":
            return await openMessagesComposer(request)
        case "email.prepare_draft":
            return await openMailComposer(request)
        default:
            return failure(request, "unsupported_tool", "This composer action is not supported.")
        }
    }

    private func openWhatsAppComposer(_ request: ToolRequest) async -> ToolResult {
        guard let recipient = request.trimmedString("recipient"),
              let message = request.trimmedString("message") else {
            return failure(request, "invalid_arguments", "Recipient and message are required.")
        }
        let digits = recipient.filter { $0.isNumber }
        var components = URLComponents()
        components.scheme = "whatsapp"
        components.host = "send"
        var items = [URLQueryItem(name: "text", value: message)]
        if !digits.isEmpty {
            items.insert(URLQueryItem(name: "phone", value: digits), at: 0)
        }
        components.queryItems = items
        guard let url = components.url else {
            return failure(request, "invalid_composer_url", "Could not build the WhatsApp draft link.")
        }
        let opened = await openExternalURL(url)
        return ToolResult(
            requestID: request.requestID,
            success: opened,
            summary: opened
                ? "Opened WhatsApp with your draft. Review and tap Send in WhatsApp."
                : "WhatsApp could not be opened on this device.",
            errorCode: opened ? nil : "composer_unavailable"
        )
    }

    private func openMessagesComposer(_ request: ToolRequest) async -> ToolResult {
        guard let recipient = request.trimmedString("recipient"),
              let message = request.trimmedString("message") else {
            return failure(request, "invalid_arguments", "Recipient and message are required.")
        }
        var components = URLComponents()
        components.scheme = "sms"
        components.path = recipient
        components.queryItems = [URLQueryItem(name: "body", value: message)]
        guard let url = components.url else {
            return failure(request, "invalid_composer_url", "Could not build the Messages draft link.")
        }
        let opened = await openExternalURL(url)
        return ToolResult(
            requestID: request.requestID,
            success: opened,
            summary: opened
                ? "Prepared Apple Messages draft for \(recipient). Review and tap Send in Messages."
                : "Apple Messages composer could not be opened on this device.",
            errorCode: opened ? nil : "composer_unavailable"
        )
    }

    private func openMailComposer(_ request: ToolRequest) async -> ToolResult {
        guard let to = request.trimmedString("to"),
              let subject = request.trimmedString("subject"),
              let body = request.trimmedString("body") else {
            return failure(request, "invalid_arguments", "Recipient, subject, and body are required.")
        }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = to
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        guard let url = components.url else {
            return failure(request, "invalid_composer_url", "Could not build the Mail draft link.")
        }
        let opened = await openExternalURL(url)
        return ToolResult(
            requestID: request.requestID,
            success: opened,
            summary: opened
                ? "Prepared email draft to \(to). Review and send in Mail."
                : "Apple Mail composer could not be opened on this device.",
            errorCode: opened ? nil : "composer_unavailable"
        )
    }

    @MainActor
    private func openExternalURL(_ url: URL) async -> Bool {
        guard UIApplication.shared.canOpenURL(url) else {
            return false
        }
        // Dispatch without awaiting the completion handler across iOS background transition
        // so `ToolExecutionCoordinator` and UI state never stall when switching apps.
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
        return true
    }

    private func failure(_ request: ToolRequest, _ code: String, _ message: String) -> ToolResult {
        ToolResult(requestID: request.requestID, success: false, summary: message, errorCode: code)
    }
}

private extension ToolRequest {
    func trimmedString(_ key: String) -> String? {
        guard case .string(let raw) = arguments[key] else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
#endif
