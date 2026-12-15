import Foundation

public enum PolicyFailure: Error, Equatable, Sendable {
    case unknownTool(String)
    case missingPermission(String)
    case missingArgument(String)
    case unexpectedArgument(String)
    case wrongType(argument: String, expected: String, actual: String)
    case valueTooLong(argument: String, maximum: Int)
}

public enum PolicyDecision: Equatable, Sendable {
    case denied(PolicyFailure)
    case requiresConfirmation(reason: String)
    case readyToExecute
}

/// Validates an LLM-proposed tool request. This component never executes tools.
public struct ToolPolicyEngine: Sendable {
    private let catalog: ToolCatalog

    public init(catalog: ToolCatalog = .initial) {
        self.catalog = catalog
    }

    public func evaluate(
        _ request: ToolRequest,
        grantedPermissions: Set<String>,
        confirmedRequestIDs: Set<UUID> = []
    ) -> PolicyDecision {
        guard let definition = catalog.definition(named: request.name) else {
            return .denied(.unknownTool(request.name))
        }

        for permission in definition.requiredPermissions.sorted() where !grantedPermissions.contains(permission) {
            return .denied(.missingPermission(permission))
        }

        let parameterMap = Dictionary(uniqueKeysWithValues: definition.parameters.map { ($0.name, $0) })
        for suppliedName in request.arguments.keys.sorted() where parameterMap[suppliedName] == nil {
            return .denied(.unexpectedArgument(suppliedName))
        }

        for parameter in definition.parameters {
            guard let value = request.arguments[parameter.name] else {
                if parameter.required { return .denied(.missingArgument(parameter.name)) }
                continue
            }

            guard matches(value, parameter.type) else {
                return .denied(.wrongType(
                    argument: parameter.name,
                    expected: parameter.type.rawValue,
                    actual: value.typeName
                ))
            }

            if let maximum = parameter.maxLength,
               case .string(let stringValue) = value,
               stringValue.count > maximum {
                return .denied(.valueTooLong(argument: parameter.name, maximum: maximum))
            }
        }

        let confirmationRequired = definition.requiresConfirmation
            || definition.risk == .consequentialWrite
            || definition.risk == .destructive

        if confirmationRequired && !confirmedRequestIDs.contains(request.requestID) {
            return .requiresConfirmation(reason: "Confirm this action before it is executed.")
        }

        return .readyToExecute
    }

    private func matches(_ value: JSONValue, _ type: ToolParameterType) -> Bool {
        switch (value, type) {
        case (.string, .string), (.number, .number), (.bool, .boolean),
             (.object, .object), (.array, .array): true
        default: false
        }
    }
}
