import Foundation

public enum LocalModelKind: String, Codable, Equatable, Sendable {
    case llmGGUF
    case whisperKitCoreML
}

public struct LocalModelDescriptor: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let displayName: String
    public let kind: LocalModelKind
    public let fileName: String
    public let expectedSHA256: String?
    public let fileSizeBytes: UInt64
    public let estimatedRAMBytes: UInt64
    public let licenseName: String

    public init(
        id: String,
        displayName: String,
        kind: LocalModelKind,
        fileName: String,
        expectedSHA256: String?,
        fileSizeBytes: UInt64,
        estimatedRAMBytes: UInt64,
        licenseName: String
    ) {
        self.id = id
        self.displayName = displayName
        self.kind = kind
        self.fileName = fileName
        self.expectedSHA256 = expectedSHA256?.lowercased()
        self.fileSizeBytes = fileSizeBytes
        self.estimatedRAMBytes = estimatedRAMBytes
        self.licenseName = licenseName
    }
}

public enum ModelVerificationFailure: Error, Equatable, Sendable {
    case fileMissing
    case unreadableFile
    case invalidFileExtension
    case emptyFile
    case checksumFormatInvalid
    case checksumMismatch(expected: String, actual: String)
    case insufficientMemory(requiredBytes: UInt64, budgetBytes: UInt64)
}

public struct ModelVerificationOutcome: Equatable, Sendable {
    public let sha256: String
    public let byteCount: UInt64
    public let matchesExpected: Bool
}

/// Evaluates whether loading a quantized local LLM fits safely within the iPhone's
/// remaining memory budget alongside foreground audio/WhisperKit (`JAR-022`).
public struct DeviceMemoryGuardrail: Sendable {
    public let runtimeOverheadBytes: UInt64
    public let maxBudgetFraction: Double

    public init(
        runtimeOverheadBytes: UInt64 = 350 * 1_024 * 1_024,
        maxBudgetFraction: Double = 0.70
    ) {
        self.runtimeOverheadBytes = runtimeOverheadBytes
        self.maxBudgetFraction = min(max(maxBudgetFraction, 0.1), 0.9)
    }

    public func evaluateLoad(
        estimatedModelRAMBytes: UInt64,
        availableMemoryBytes: UInt64
    ) -> Result<Void, ModelVerificationFailure> {
        let required = estimatedModelRAMBytes &+ runtimeOverheadBytes
        let budget = UInt64(Double(availableMemoryBytes) * maxBudgetFraction)
        guard required <= budget else {
            return .failure(.insufficientMemory(requiredBytes: required, budgetBytes: budget))
        }
        return .success(())
    }
}

/// Streaming FIPS 180-4 SHA-256 implementation with zero platform dependencies,
/// allowing multi-gigabyte GGUF models to be verified in 64 KB chunks without high RAM peaks (`JAR-021`).
public struct StreamingSHA256: Sendable {
    private static let initialState: [UInt32] = [
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    ]

    private static let roundConstants: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]

    private var state = initialState
    private var buffer = [UInt8]()
    private var totalBytes: UInt64 = 0

    public init() {
        buffer.reserveCapacity(64)
    }

    public mutating func update<C: Collection>(_ bytes: C) where C.Element == UInt8 {
        guard !bytes.isEmpty else { return }
        totalBytes &+= UInt64(bytes.count)
        buffer.append(contentsOf: bytes)

        var offset = 0
        while buffer.count - offset >= 64 {
            compress(blockStart: offset)
            offset += 64
        }
        if offset > 0 {
            buffer.removeFirst(offset)
        }
    }

    public mutating func finalizeHex() -> String {
        let bitLength = totalBytes &* 8
        buffer.append(0x80)
        while (buffer.count % 64) != 56 {
            buffer.append(0x00)
        }
        for shift in stride(from: 56, through: 0, by: -8) {
            buffer.append(UInt8((bitLength >> shift) & 0xff))
        }
        var offset = 0
        while offset < buffer.count {
            compress(blockStart: offset)
            offset += 64
        }
        return state.map { word in
            let hex = String(word, radix: 16, uppercase: false)
            return String(repeating: "0", count: max(0, 8 - hex.count)) + hex
        }.joined()
    }

    public static func hashFile(at url: URL, chunkSize: Int = 65_536) throws -> (sha256: String, byteCount: UInt64) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ModelVerificationFailure.fileMissing
        }
        guard let stream = InputStream(url: url) else {
            throw ModelVerificationFailure.unreadableFile
        }
        stream.open()
        defer { stream.close() }

        var hasher = StreamingSHA256()
        var buffer = [UInt8](repeating: 0, count: max(1, chunkSize))
        var total: UInt64 = 0
        while true {
            let bytesRead = stream.read(&buffer, maxLength: buffer.count)
            if bytesRead < 0 {
                throw ModelVerificationFailure.unreadableFile
            }
            if bytesRead == 0 {
                break
            }
            total &+= UInt64(bytesRead)
            hasher.update(buffer[0..<bytesRead])
        }
        guard total > 0 else { throw ModelVerificationFailure.emptyFile }
        return (hasher.finalizeHex(), total)
    }

    public static func verifyGGUF(at url: URL, expectedSHA256: String?) throws -> ModelVerificationOutcome {
        guard url.pathExtension.lowercased() == "gguf" else {
            throw ModelVerificationFailure.invalidFileExtension
        }
        if let expected = expectedSHA256?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !expected.isEmpty {
            guard isValidSHA256Hex(expected) else {
                throw ModelVerificationFailure.checksumFormatInvalid
            }
            let result = try hashFile(at: url)
            guard result.sha256 == expected else {
                throw ModelVerificationFailure.checksumMismatch(expected: expected, actual: result.sha256)
            }
            return ModelVerificationOutcome(sha256: result.sha256, byteCount: result.byteCount, matchesExpected: true)
        }

        let result = try hashFile(at: url)
        return ModelVerificationOutcome(sha256: result.sha256, byteCount: result.byteCount, matchesExpected: true)
    }

    public static func isValidSHA256Hex(_ value: String) -> Bool {
        guard value.count == 64 else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            (48...57).contains(scalar.value) || (97...102).contains(scalar.value)
        }
    }

    private mutating func compress(blockStart: Int) {
        var words = [UInt32](repeating: 0, count: 64)
        for index in 0..<16 {
            let base = blockStart + index * 4
            words[index] = (UInt32(buffer[base]) << 24)
                | (UInt32(buffer[base + 1]) << 16)
                | (UInt32(buffer[base + 2]) << 8)
                | UInt32(buffer[base + 3])
        }
        for index in 16..<64 {
            let s0 = rightRotate(words[index - 15], by: 7) ^ rightRotate(words[index - 15], by: 18) ^ (words[index - 15] >> 3)
            let s1 = rightRotate(words[index - 2], by: 17) ^ rightRotate(words[index - 2], by: 19) ^ (words[index - 2] >> 10)
            words[index] = words[index - 16] &+ s0 &+ words[index - 7] &+ s1
        }

        var a = state[0], b = state[1], c = state[2], d = state[3]
        var e = state[4], f = state[5], g = state[6], h = state[7]

        for index in 0..<64 {
            let s1 = rightRotate(e, by: 6) ^ rightRotate(e, by: 11) ^ rightRotate(e, by: 25)
            let ch = (e & f) ^ ((~e) & g)
            let temp1 = h &+ s1 &+ ch &+ Self.roundConstants[index] &+ words[index]
            let s0 = rightRotate(a, by: 2) ^ rightRotate(a, by: 13) ^ rightRotate(a, by: 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let temp2 = s0 &+ maj

            h = g
            g = f
            f = e
            e = d &+ temp1
            d = c
            c = b
            b = a
            a = temp1 &+ temp2
        }

        state[0] &+= a; state[1] &+= b; state[2] &+= c; state[3] &+= d
        state[4] &+= e; state[5] &+= f; state[6] &+= g; state[7] &+= h
    }

    private func rightRotate(_ value: UInt32, by bits: UInt32) -> UInt32 {
        (value >> bits) | (value << (32 - bits))
    }
}

/// Generates a deterministic GBNF grammar for llama.cpp constrained decoding (`JAR-023`).
/// Constrains output either to an allowlisted tool request (`name` + `arguments`, never `request_id`)
/// or a plain conversational `{"reply": "..."}` envelope.
public enum ToolCallGrammarBuilder {
    public static func buildGBNF(for catalog: ToolCatalog = .initial) -> String {
        let toolAlternatives = catalog.names
            .map { "\"\\\"\($0)\\\"\"" }
            .joined(separator: " | ")

        return """
        root ::= ws (tool-call | reply-envelope) ws
        tool-call ::= "{" ws "\\"name\\"" ws ":" ws tool-name ws "," ws "\\"arguments\\"" ws ":" ws object ws "}"
        reply-envelope ::= "{" ws "\\"reply\\"" ws ":" ws string ws "}"
        tool-name ::= \(toolAlternatives)
        object ::= "{" ws (pair (ws "," ws pair)*)? ws "}"
        pair ::= string ws ":" ws value
        array ::= "[" ws (value (ws "," ws value)*)? ws "]"
        value ::= string | number | object | array | "true" | "false" | "null"
        string ::= "\\"" ([^"\\\\\\x00-\\x1f] | "\\\\" (["\\\\/bfnrt] | "u" [0-9a-fA-F]{4}))* "\\""
        number ::= ("-"? ("0" | [1-9] [0-9]*)) ("." [0-9]+)? ([eE] [+-]? [0-9]+)?
        ws ::= [ \\t\\n\\r]*
        """
    }
}
