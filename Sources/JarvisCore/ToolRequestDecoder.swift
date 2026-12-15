import Foundation

public enum ToolRequestDecodingError: Error, Equatable {
    case emptyPayload
    case payloadTooLarge
    case invalidJSON
}

private struct ModelToolCallPayload: Decodable {
    let name: String
    let arguments: [String: JSONValue]
}

public struct ToolRequestDecoder {
    public static let maximumPayloadBytes = 32_000

    public init() {}

    /// Accepts one JSON object containing only `name` and `arguments`.
    /// The request ID is generated locally so the model cannot forge a confirmation token.
    /// Markdown fences are stripped, but prose and extra top-level fields are rejected.
    public func decode(_ modelOutput: String) throws -> ToolRequest {
        let (data, object) = try Self.parseSingleJSONObject(modelOutput)
        guard Set(object.keys) == Set(["name", "arguments"]) else {
            throw ToolRequestDecodingError.invalidJSON
        }
        do {
            let payload = try JSONDecoder().decode(ModelToolCallPayload.self, from: data)
            return ToolRequest(name: payload.name, arguments: payload.arguments)
        } catch {
            throw ToolRequestDecodingError.invalidJSON
        }
    }

    static func parseSingleJSONObject(_ modelOutput: String) throws -> (Data, [String: Any]) {
        let trimmed = modelOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ToolRequestDecodingError.emptyPayload }

        let jsonText: String
        if trimmed.hasPrefix("```") {
            let lines = trimmed.components(separatedBy: .newlines)
            guard lines.count >= 3, lines.last?.trimmingCharacters(in: .whitespacesAndNewlines) == "```" else {
                throw ToolRequestDecodingError.invalidJSON
            }
            jsonText = lines.dropFirst().dropLast().joined(separator: "\n")
                .replacingOccurrences(of: "^json\\s*", with: "", options: .regularExpression)
        } else {
            jsonText = trimmed
        }

        guard let data = jsonText.data(using: .utf8) else {
            throw ToolRequestDecodingError.invalidJSON
        }
        guard data.count <= maximumPayloadBytes else {
            throw ToolRequestDecodingError.payloadTooLarge
        }

        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ToolRequestDecodingError.invalidJSON
        }
        return (data, object)
    }
}
