# ADR-002: Local model runtime

- Status: Proposed; device benchmark required
- Date: 2026-11-11

## Context
The user requires all AI reasoning on-device and has a zero-cost initial budget. The exact iPhone model, available memory and free storage are not yet confirmed.

## Decision
Use llama.cpp with Metal acceleration and GGUF weights. Evaluate Qwen3.5-0.8B as the first memory-constrained candidate and Qwen3.5-2B as the quality candidate. Retain Qwen2.5 1.5B only as a fallback if the Qwen3.5 GGUF/runtime/template combination is not usable. Do not freeze a model or quantization until it passes the device benchmark and English/Hindi/Hinglish tool-call evaluation.

## Required benchmark gates
- Peak resident memory including app, runtime, model and KV cache.
- Cold load and warm response latency.
- Tokens per second and thermal throttling during a 15-minute session.
- Tool-call exactness, invalid JSON rate and refusal/clarification behaviour.
- English, Hindi and Hinglish recognition/intent accuracy after local STT.
- Offline inference after model assets are downloaded.

## Consequences
- No paid inference API or network dependency for reasoning.
- Small models may be weak at complex planning; deterministic tools, narrow schemas and clarification behaviour are mandatory.
- Model weights are downloaded separately, hash-verified and not committed to Git.
- Model-family support in llama.cpp does not guarantee every GGUF quantization or chat template works; test the exact artifact.
