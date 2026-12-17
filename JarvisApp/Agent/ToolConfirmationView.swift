#if os(iOS) && canImport(SwiftUI)
import SwiftUI
import JarvisCore

struct ToolConfirmationView: View {
    let request: ToolRequest
    let reason: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Label("Review action", systemImage: "hand.raised.fill")
                    .font(.headline)

                Text(request.name)
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
                    .textSelection(.enabled)

                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Review every value before continuing. Approving only authorizes the validated request; the native adapter must still execute it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                List {
                    ForEach(request.arguments.keys.sorted(), id: \.self) { key in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(key)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(display(request.arguments[key] ?? .null))
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.insetGrouped)

                HStack {
                    Button("Cancel", role: .cancel, action: onCancel)
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    Button("Approve", action: onConfirm)
                        .buttonStyle(.borderedProminent)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding()
            .navigationTitle("Confirm tool")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func display(_ value: JSONValue) -> String {
        switch value {
        case .string(let value): return value
        case .number(let value): return String(value)
        case .bool(let value): return value ? "true" : "false"
        case .object, .array:
            if let data = try? JSONEncoder().encode(value),
               let text = String(data: data, encoding: .utf8) { return text }
            return "[structured value]"
        case .null: return "null"
        }
    }
}

#endif
