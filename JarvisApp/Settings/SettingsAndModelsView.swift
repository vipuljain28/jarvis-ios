#if os(iOS) && canImport(SwiftUI)
import SwiftUI
import UniformTypeIdentifiers
import JarvisCore

struct SettingsAndModelsView: View {
    @ObservedObject var services: JarvisAppServices
    @ObservedObject private var modelManager: LocalModelManager

    @State private var showingGGUFImporter = false
    @State private var showingWhisperKitImporter = false
    @State private var expectedSHA256 = ""
    @State private var calendarStatus: NativeAuthorizationStatus = .notDetermined
    @State private var remindersStatus: NativeAuthorizationStatus = .notDetermined
    @State private var permissionNotice: String?
    @State private var auditEvents: [ToolAuditEvent] = []
    @State private var showingPurgeConfirm = false

    @AppStorage("jarvis.notesAssistantAccessEnabled") private var notesAccessEnabled = false
    @AppStorage("jarvis.composersAccessEnabled") private var composersAccessEnabled = false

    init(services: JarvisAppServices) {
        _services = ObservedObject(wrappedValue: services)
        _modelManager = ObservedObject(wrappedValue: services.modelManager)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Local Speech (WhisperKit)") {
                    LabeledContent("Model Directory") {
                        Text(modelManager.whisperKitInstalled ? "Installed" : "Not Installed")
                            .foregroundStyle(modelManager.whisperKitInstalled ? .green : .orange)
                    }
                    Text(modelManager.whisperKitStatusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Import WhisperKit Model Folder") {
                        showingWhisperKitImporter = true
                    }
                    .disabled(modelManager.isBusy)
                    Button("Recheck WhisperKit Folder") {
                        modelManager.refreshInventory()
                    }
                }

                Section("Local LLM (GGUF / llama.cpp)") {
                    TextField("Optional expected SHA-256 (64 hex chars)", text: $expectedSHA256)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.caption.monospaced())

                    Button("Import .gguf Model File") {
                        showingGGUFImporter = true
                    }
                    .disabled(modelManager.isBusy)

                    if modelManager.installedGGUFs.isEmpty {
                        Text("No GGUF models imported yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(modelManager.installedGGUFs) { descriptor in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(descriptor.displayName)
                                        .font(.subheadline.weight(.medium))
                                    Text("\(ByteCountFormatter.string(fromByteCount: Int64(descriptor.fileSizeBytes), countStyle: .file))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if modelManager.activeLLM?.id == descriptor.id {
                                    Button("Unload") {
                                        Task { await modelManager.unloadLLM() }
                                    }
                                    .buttonStyle(.bordered)
                                } else {
                                    Button("Load") {
                                        Task { await modelManager.loadLLM(descriptor) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }
                    }

                    Text(modelManager.llmStatusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Apple EventKit Permissions") {
                    LabeledContent("Calendar") {
                        Text(calendarStatus.rawValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Button("Request Calendar Full Access") {
                        Task { await requestCalendarAccess() }
                    }

                    LabeledContent("Reminders") {
                        Text(remindersStatus.rawValue)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Button("Request Reminders Full Access") {
                        Task { await requestRemindersAccess() }
                    }

                    if let permissionNotice {
                        Text(permissionNotice)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Assistant Tool Access (Opt-In)") {
                    Toggle("Allow Notes tools (notes.read / notes.write)", isOn: $notesAccessEnabled)
                    Toggle("Allow WhatsApp / Messages / Mail draft composers", isOn: $composersAccessEnabled)
                    Text("Draft composers open the target app pre-filled after confirmation; Jarvis never silently sends messages.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Redacted Audit Trail") {
                    if auditEvents.isEmpty {
                        Text("No tool execution events recorded.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(auditEvents) { event in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(event.toolName)
                                        .font(.subheadline.monospaced())
                                    Spacer()
                                    Text(event.outcome.rawValue)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(event.outcome == .succeeded ? .green : .orange)
                                }
                                Text(event.timestamp.formatted(date: .abbreviated, time: .standard))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                if let code = event.failureCode {
                                    Text("Code: \(code)")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Button("Purge Audit Log", role: .destructive) {
                            showingPurgeConfirm = true
                        }
                    }
                }
            }
            .navigationTitle("Models & Tools")
            .task { await reloadState() }
            .refreshable { await reloadState() }
            .fileImporter(
                isPresented: $showingWhisperKitImporter,
                allowedContentTypes: [.folder],
                allowsMultipleSelection: false
            ) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                Task {
                    await modelManager.importWhisperKitFolder(from: url)
                }
            }
            .fileImporter(
                isPresented: $showingGGUFImporter,
                allowedContentTypes: [UTType(filenameExtension: "gguf") ?? .data],
                allowsMultipleSelection: false
            ) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                let hash = expectedSHA256.trimmingCharacters(in: .whitespacesAndNewlines)
                Task {
                    await modelManager.importGGUF(from: url, expectedSHA256: hash.isEmpty ? nil : hash)
                }
            }
            .confirmationDialog(
                "Purge all local audit events?",
                isPresented: $showingPurgeConfirm,
                titleVisibility: .visible
            ) {
                Button("Purge Audit Log", role: .destructive) {
                    Task { await purgeAudit() }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func reloadState() async {
        modelManager.refreshInventory()
        let snapshot = await services.eventKitExecutor.permissionSnapshot()
        calendarStatus = snapshot.calendarEvents
        remindersStatus = snapshot.reminders
        if let coordinator = services.toolCoordinator {
            auditEvents = await coordinator.auditTrail(limit: 50)
        }
    }

    private func requestCalendarAccess() async {
        do {
            try await services.eventKitExecutor.requestCalendarFullAccess()
            await reloadState()
            permissionNotice = "Calendar status updated: \(calendarStatus.rawValue)"
        } catch {
            permissionNotice = "Calendar permission request failed: \(error.localizedDescription)"
        }
    }

    private func requestRemindersAccess() async {
        do {
            try await services.eventKitExecutor.requestReminderFullAccess()
            await reloadState()
            permissionNotice = "Reminders status updated: \(remindersStatus.rawValue)"
        } catch {
            permissionNotice = "Reminders permission request failed: \(error.localizedDescription)"
        }
    }

    private func purgeAudit() async {
        guard let coordinator = services.toolCoordinator else { return }
        try? await coordinator.purgeAuditTrail()
        auditEvents = await coordinator.auditTrail(limit: 50)
    }
}
#endif
