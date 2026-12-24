#if os(iOS) && canImport(SwiftUI)
import Foundation
import SwiftUI
import UIKit
import os
import JarvisCore

private final class MemoryObserverToken: @unchecked Sendable {
    private let token: NSObjectProtocol

    init(handler: @escaping @Sendable () -> Void) {
        token = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { _ in
            handler()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(token)
    }
}

/// Manages local GGUF and WhisperKit model directories, streaming SHA-256 verification,
/// and memory-pressure unloading (`JAR-021`, `JAR-022`). No weights are auto-downloaded.
@MainActor
final class LocalModelManager: ObservableObject {
    @Published private(set) var installedGGUFs: [LocalModelDescriptor] = []
    @Published private(set) var activeLLM: LocalModelDescriptor?
    @Published private(set) var llmStatusMessage = "No local GGUF model loaded. Import a verified Qwen GGUF model to enable on-device reasoning."
    @Published private(set) var whisperKitInstalled = false
    @Published private(set) var whisperKitStatusMessage = "Place or import a multilingual WhisperKit Core ML folder."
    @Published private(set) var isBusy = false

    private(set) var inferenceEngine: (any InferenceEngine)?
    private var memoryObserverToken: MemoryObserverToken?

    init() {
        refreshInventory()
        memoryObserverToken = MemoryObserverToken { [weak self] in
            Task { @MainActor [weak self] in
                await self?.handleMemoryWarning()
            }
        }
    }

    static var modelsRootDirectory: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Jarvis/Models", isDirectory: true)
    }

    static var llmDirectory: URL {
        modelsRootDirectory.appendingPathComponent("LLM", isDirectory: true)
    }

    static var whisperKitDirectory: URL {
        modelsRootDirectory.appendingPathComponent("WhisperKit", isDirectory: true)
    }

    func refreshInventory() {
        var isWhisperDir: ObjCBool = false
        whisperKitInstalled = FileManager.default.fileExists(
            atPath: Self.whisperKitDirectory.path,
            isDirectory: &isWhisperDir
        ) && isWhisperDir.boolValue
        whisperKitStatusMessage = whisperKitInstalled
            ? "Multilingual WhisperKit folder installed."
            : "Place or import a multilingual WhisperKit Core ML folder."

        guard let files = try? FileManager.default.contentsOfDirectory(
            at: Self.llmDirectory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            installedGGUFs = []
            return
        }

        installedGGUFs = files
            .filter { $0.pathExtension.lowercased() == "gguf" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url in
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { UInt64(max(0, $0)) } ?? 0
                return LocalModelDescriptor(
                    id: url.lastPathComponent,
                    displayName: url.deletingPathExtension().lastPathComponent,
                    kind: .llmGGUF,
                    fileName: url.lastPathComponent,
                    expectedSHA256: nil,
                    fileSizeBytes: size,
                    estimatedRAMBytes: UInt64(Double(size) * 1.25),
                    licenseName: "Verify model card license"
                )
            }
    }

    func importWhisperKitFolder(from sourceURL: URL) async {
        isBusy = true
        defer { isBusy = false }

        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if scoped { sourceURL.stopAccessingSecurityScopedResource() }
        }

        do {
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: sourceURL.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                whisperKitStatusMessage = "Select a WhisperKit model folder, not a single file."
                return
            }

            let contents = try FileManager.default.contentsOfDirectory(atPath: sourceURL.path)
            let hasCoreML = contents.contains { $0.hasSuffix(".mlmodelc") }
            guard hasCoreML else {
                whisperKitStatusMessage = "Selected folder does not contain .mlmodelc Core ML bundles."
                return
            }

            let destination = Self.whisperKitDirectory
            try FileManager.default.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            refreshInventory()
            whisperKitStatusMessage = "Imported \(sourceURL.lastPathComponent) into Application Support/Jarvis/Models/WhisperKit."
        } catch {
            whisperKitStatusMessage = "Could not import WhisperKit folder: \(error.localizedDescription)"
        }
    }

    func importGGUF(from sourceURL: URL, expectedSHA256: String? = nil) async {
        isBusy = true
        defer { isBusy = false }

        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if scoped { sourceURL.stopAccessingSecurityScopedResource() }
        }

        do {
            let outcome = try StreamingSHA256.verifyGGUF(at: sourceURL, expectedSHA256: expectedSHA256)
            try FileManager.default.createDirectory(at: Self.llmDirectory, withIntermediateDirectories: true)
            let destination = Self.llmDirectory.appendingPathComponent(sourceURL.lastPathComponent, isDirectory: false)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                ofItemAtPath: destination.path
            )
            refreshInventory()
            let shortHash = String(outcome.sha256.prefix(12))
            llmStatusMessage = "Imported \(sourceURL.lastPathComponent) (SHA-256: \(shortHash)…). Connect llama.cpp runtime to load."
        } catch let failure as ModelVerificationFailure {
            llmStatusMessage = Self.describe(failure)
        } catch {
            llmStatusMessage = "Could not import GGUF model: \(error.localizedDescription)"
        }
    }

    func loadLLM(_ descriptor: LocalModelDescriptor) async {
        let url = Self.llmDirectory.appendingPathComponent(descriptor.fileName, isDirectory: false)
        let available = UInt64(os_proc_available_memory())
        let guardrail = DeviceMemoryGuardrail()

        if available > 0,
           case .failure(let failure) = guardrail.evaluateLoad(
               estimatedModelRAMBytes: descriptor.estimatedRAMBytes,
               availableMemoryBytes: available
           ) {
            llmStatusMessage = Self.describe(failure)
            return
        }

        #if canImport(llama)
        do {
            let engine = LlamaCppInferenceEngine()
            try await engine.loadModel(from: url)
            inferenceEngine = engine
            activeLLM = descriptor
            llmStatusMessage = "Loaded \(descriptor.displayName) locally."
        } catch {
            llmStatusMessage = "Failed to load \(descriptor.displayName): \(error.localizedDescription)"
        }
        #else
        _ = url
        inferenceEngine = nil
        activeLLM = nil
        llmStatusMessage = "\(descriptor.displayName) verified on disk, but the llama.cpp XCFramework is not linked in this build yet (JAR-020)."
        #endif
    }

    func unloadLLM(reason: String = "Local model unloaded.") async {
        await inferenceEngine?.unloadModel()
        inferenceEngine = nil
        activeLLM = nil
        llmStatusMessage = reason
    }

    private func handleMemoryWarning() async {
        guard activeLLM != nil || inferenceEngine != nil else { return }
        await unloadLLM(reason: "Local LLM unloaded automatically due to iOS memory pressure.")
    }

    private static func describe(_ failure: ModelVerificationFailure) -> String {
        switch failure {
        case .fileMissing:
            return "Model file could not be found."
        case .unreadableFile:
            return "Model file could not be read."
        case .invalidFileExtension:
            return "Select a valid .gguf model file."
        case .emptyFile:
            return "The selected model file is empty."
        case .checksumFormatInvalid:
            return "Expected SHA-256 must be a 64-character hex string."
        case .checksumMismatch:
            return "Model SHA-256 checksum did not match; import aborted."
        case .insufficientMemory(let required, let budget):
            let reqMB = required / (1_024 * 1_024)
            let budgetMB = budget / (1_024 * 1_024)
            return "Blocked by memory guardrail: model requires ~\(reqMB) MB, current iOS budget is ~\(budgetMB) MB."
        }
    }
}
#endif
