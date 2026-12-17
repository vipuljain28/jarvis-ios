#if os(iOS) && canImport(SwiftUI)
import SwiftUI
import JarvisCore

struct AssistantView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var services: JarvisAppServices
    @ObservedObject private var modelManager: LocalModelManager
    @StateObject private var microphone = ForegroundAudioCapture()
    @StateObject private var speechRecognition = SpeechRecognitionController()
    @StateObject private var speechOutput = AppleSpeechOutput()
    @StateObject private var approval: ToolApprovalViewModel

    @State private var draft = ""
    @AppStorage("jarvis.notesAssistantAccessEnabled") private var assistantNotesAccessEnabled = false
    @AppStorage("jarvis.composersAccessEnabled") private var composersAccessEnabled = false
    @AppStorage("jarvis.autoEndpointingEnabled") private var autoEndpointingEnabled = true
    @AppStorage("jarvis.ttsEnabled") private var ttsEnabled = true
    @AppStorage("jarvis.speechLanguage") private var speechLanguageRaw = SpeechLanguageOption.englishIndia.rawValue

    init(services: JarvisAppServices) {
        _services = ObservedObject(wrappedValue: services)
        _modelManager = ObservedObject(wrappedValue: services.modelManager)
        _approval = StateObject(wrappedValue: ToolApprovalViewModel(
            coordinator: services.toolCoordinator,
            permissionProvider: { await services.currentGrantedPermissions() }
        ))
    }

    private var activeSessionLabel: String {
        if speechOutput.isSpeaking { return "Speaking" }
        if approval.isProcessing || speechRecognition.isTranscribing { return "Processing" }
        if microphone.phase == .listening { return "Listening" }
        if microphone.phase == .interrupted { return "Interrupted" }
        if microphone.phase == .failed { return "Attention" }
        return speechRecognition.isReady || modelManager.activeLLM != nil ? "Ready" : "Setup"
    }

    private var activeIndicatorColor: Color {
        if speechOutput.isSpeaking { return .blue }
        if approval.isProcessing || speechRecognition.isTranscribing { return .yellow }
        if microphone.phase == .listening { return .red }
        return speechRecognition.isReady || modelManager.activeLLM != nil ? .green : .orange
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("JARVIS")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .tracking(3)
                    Text("Personal on-device assistant")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Circle()
                    .fill(activeIndicatorColor)
                    .frame(width: 8, height: 8)
                Text(activeSessionLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Toggle("Auto VAD", isOn: $autoEndpointingEnabled)
                    .font(.caption)
                    .toggleStyle(.switch)
                Spacer()
                Toggle("Speak", isOn: $ttsEnabled)
                    .font(.caption)
                    .toggleStyle(.switch)
                Picker("Voice", selection: $speechLanguageRaw) {
                    ForEach(SpeechLanguageOption.allCases) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }
                .labelsHidden()
                .font(.caption)
            }

            Spacer()

            Image(systemName: speechOutput.isSpeaking ? "speaker.wave.2.fill" : "waveform")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.tint)
                .padding(24)
                .background(Circle().fill(.tint.opacity(0.10)))

            Text(microphone.phase == .listening ? "Listening in the foreground" : (modelManager.activeLLM != nil ? "Ready on-device" : "Voice & tool safety ready"))
                .font(.title3.weight(.semibold))
            Text(microphone.phase == .listening
                 ? (autoEndpointingEnabled
                    ? "Listening with VAD endpointing. Pause briefly after speaking, or tap Stop."
                    : "Listening in the foreground. Tap Stop to transcribe this utterance locally.")
                 : "Speech, notes, and EventKit actions run on this iPhone. Audio is never uploaded.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            if !speechRecognition.transcript.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("You")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(speechRecognition.transcript)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                }
                .frame(maxHeight: 100)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Recognized speech")
            }

            if !approval.lastAssistantResponse.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Jarvis")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(approval.lastAssistantResponse)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                }
                .frame(maxHeight: 110)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Assistant response")
            }

            Spacer()

            HStack(spacing: 10) {
                TextField(
                    modelManager.activeLLM != nil ? "Ask Jarvis locally…" : "Import GGUF + llama.cpp in Models & Tools",
                    text: $draft,
                    axis: .vertical
                )
                .textFieldStyle(.roundedBorder)
                .disabled(modelManager.activeLLM == nil || approval.isProcessing)

                if modelManager.activeLLM != nil {
                    Button {
                        let prompt = draft
                        draft = ""
                        Task { await submitTurn(prompt) }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                            .frame(width: 44, height: 44)
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || approval.isProcessing)
                    .accessibilityLabel("Send request")
                }

                Button(action: toggleMicrophone) {
                    Image(systemName: microphone.phase == .listening ? "stop.fill" : "mic.fill")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                }
                .buttonStyle(.borderedProminent)
                .disabled(microphone.phase == .requestingPermission || (!speechRecognition.isReady && microphone.phase != .listening))
                .accessibilityLabel(microphone.phase == .listening ? "Stop microphone" : "Start foreground microphone")
            }

            VStack(spacing: 4) {
                Text(microphone.statusMessage)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(speechRecognition.statusMessage)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(services.initializationError ?? approval.statusMessage)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .task {
            await refreshPermissions()
            await speechRecognition.prepare()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                microphone.stop(message: "Microphone stopped because Jarvis is no longer active in the foreground.")
                speechRecognition.cancel()
                speechOutput.stop()
            }
        }
        .onDisappear {
            microphone.stop()
            speechRecognition.cancel()
            speechOutput.stop()
        }
        .onChange(of: assistantNotesAccessEnabled) { _, _ in
            Task { await refreshPermissions() }
        }
        .onChange(of: composersAccessEnabled) { _, _ in
            Task { await refreshPermissions() }
        }
        .onChange(of: modelManager.whisperKitInstalled) { _, installed in
            if installed {
                Task { await speechRecognition.prepare() }
            }
        }
        .onChange(of: approval.lastAssistantResponse) { _, newResponse in
            guard ttsEnabled, !newResponse.isEmpty else { return }
            speechOutput.speak(newResponse, language: speechLanguageRaw)
        }
        .sheet(item: Binding(
            get: { approval.pendingConfirmation },
            set: { newValue in
                if newValue == nil && approval.pendingConfirmation != nil {
                    approval.cancelPending()
                }
            }
        )) { request in
            ToolConfirmationView(
                request: request,
                reason: approval.pendingConfirmationReason,
                onConfirm: { approval.confirmPending() },
                onCancel: { approval.cancelPending() }
            )
        }
        .preferredColorScheme(.dark)
    }

    private func toggleMicrophone() {
        if microphone.phase == .listening {
            microphone.stop()
        } else {
            guard speechRecognition.isReady else { return }
            speechOutput.stop()
            Task {
                await microphone.start { stream in
                    speechRecognition.consume(stream, autoEndpointing: autoEndpointingEnabled) { transcript in
                        await submitTurn(transcript)
                    }
                }
            }
        }
    }

    private func submitTurn(_ text: String) async {
        await approval.submitUserTurn(text, orchestrator: services.makeOrchestrator())
    }

    private func refreshPermissions() async {
        let permissions = await services.currentGrantedPermissions()
        approval.updateGrantedPermissions(permissions)
    }
}
#endif
