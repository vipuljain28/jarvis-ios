# ADR-008: Upstream runtime integration strategy

- Status: Accepted for implementation spike
- Date: 2026-11-11

## Context
The original draft referenced an older WhisperKit repository path and a generic llama.cpp wrapper. Current upstreams provide a maintained Argmax Swift package for WhisperKit and an official llama.cpp iOS SwiftUI example plus XCFramework build path.

## Decision
- Speech recognition: use the `WhisperKit` product from `https://github.com/argmaxinc/argmax-oss-swift` via Swift Package Manager. Pin a reviewed release/tag in the Xcode project. Current upstream documentation lists macOS 14+ and Xcode 16+ prerequisites.
- LLM runtime: use `ggml-org/llama.cpp`, study `examples/llama.swiftui`, and build/integrate its iOS XCFramework from a reviewed tag. Do not rely on an unpinned `master` binary or commit the built framework/model weights into this source repository.
- Model candidates: benchmark Qwen3.5-0.8B and Qwen3.5-2B GGUF quantizations first; retain Qwen2.5 1.5B only as a compatibility fallback if the newer model/runtime combination fails. Final choice is device-measured, not assumed.
- TTS: keep AVSpeechSynthesizer as the zero-cost baseline; evaluate local TTSKit only if voice quality or language coverage is insufficient.

## Consequences
- Mac/Xcode access is required to resolve Apple-only package dependencies and build the app.
- Upstream tags, checksums, model licences and GGUF conversion compatibility must be recorded before release.
- Qwen model support in llama.cpp must be verified against the exact chosen GGUF build; model-family support does not guarantee every quantization or feature works.
