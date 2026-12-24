import Foundation

public enum ToolRisk: String, Codable, Sendable {
    case readOnly
    case reversibleWrite
    case consequentialWrite
    case destructive
}

public enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([String: JSONValue].self) { self = .object(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    public var typeName: String {
        switch self {
        case .string: "string"
        case .number: "number"
        case .bool: "boolean"
        case .object: "object"
        case .array: "array"
        case .null: "null"
        }
    }
}

public struct ToolRequest: Codable, Equatable, Sendable, Identifiable {
    public let name: String
    public let arguments: [String: JSONValue]
    public let requestID: UUID
    public var id: UUID { requestID }

    public init(name: String, arguments: [String: JSONValue], requestID: UUID = UUID()) {
        self.name = name
        self.arguments = arguments
        self.requestID = requestID
    }

    enum CodingKeys: String, CodingKey {
        case name
        case arguments
        case requestID = "request_id"
    }
}

public struct ToolResult: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let success: Bool
    public let summary: String
    public let errorCode: String?

    public init(requestID: UUID, success: Bool, summary: String, errorCode: String? = nil) {
        self.requestID = requestID
        self.success = success
        self.summary = summary
        self.errorCode = errorCode
    }
}

public enum ToolParameterType: String, Sendable {
    case string
    case number
    case boolean
    case object
    case array
}

public struct ToolParameter: Sendable {
    public let name: String
    public let type: ToolParameterType
    public let required: Bool
    public let maxLength: Int?

    public init(name: String, type: ToolParameterType, required: Bool = true, maxLength: Int? = nil) {
        self.name = name
        self.type = type
        self.required = required
        self.maxLength = maxLength
    }
}

public struct ToolDefinition: Sendable {
    public let name: String
    public let description: String
    public let parameters: [ToolParameter]
    public let risk: ToolRisk
    public let requiresConfirmation: Bool
    public let requiredPermissions: Set<String>

    public init(
        name: String,
        description: String,
        parameters: [ToolParameter],
        risk: ToolRisk,
        requiresConfirmation: Bool = false,
        requiredPermissions: Set<String> = []
    ) {
        self.name = name
        self.description = description
        self.parameters = parameters
        self.risk = risk
        self.requiresConfirmation = requiresConfirmation
        self.requiredPermissions = requiredPermissions
    }
}
