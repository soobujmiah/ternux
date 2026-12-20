---
title: Accelerator capability qualification
description: Current evidence and qualification gates for local LLM, image generation, GPU and Hexagon HTP/QNN workloads.
lang: en
alt_url: /bn/docs/ACCELERATOR-QUALIFICATION.html
---

## Current accelerator scope

Ternux treats local compute as optional workloads layered on the rootless workstation. A package, API or local experiment is not automatically a supported accelerator path. The current status is:

| Workload | Current evidence | Support boundary |
| --- | --- | --- |
| llama.cpp CPU | Managed optional extension with user-supplied GGUF weights | CPU route is available; performance depends on model, quantization, memory and thermal conditions. |
| llama.cpp Adreno Vulkan | 35.1 tokens/s average in a 600-second sustained run; 25/25 layers offloaded on the reference device | Measured on one Redmi Turbo 4 Pro / SM8735 / Adreno 825 configuration; not a universal device guarantee. |
| Stable Diffusion CPU/Vulkan | One bounded 512×512, 10-step output recorded at 92.91 seconds; a second clean-guest run reproduced the output hash | Preview evidence only. It does not establish broad model coverage, quality or long-run stability. |
| Hexagon HTP / QNN | Local research run averaged 50.5 tokens/s across 379 batches in a 600-second soak | Research only. The public extension package lacks its broker/launcher, so managed installation is disabled. Operator coverage, numerical correctness and thermal behavior are not qualified. |

## Evidence interpretation

The sustained Vulkan result is the current measured local-inference reference. A separate cooldown run recovered to 102.8% of the baseline throughput in the controlled test. That does not imply every model or device will sustain the same rate.

The HTP result came from locally assembled research tooling. Probable thermal decline was observed under uncontrolled concurrent workloads. The managed extension is disabled because the public package does not contain the broker/launcher required for a safe managed lifecycle. The result must not be marketed as supported NPU acceleration.

The Stable Diffusion result proves that one bounded output completed in the tested environment. It is not a general image-generation compatibility statement.

## v3.1.0 qualification scope

The owner has included HTP/QNN production readiness and full Stable Diffusion hardware-acceleration qualification in v3.1.0. Qualification is required on the current reference device and the exact supported software/runtime combination. Broad qualification or support claims for additional SoCs and device families are explicitly out of scope. The reference device must still pass every in-scope correctness, lifecycle, performance, memory and thermal gate before a production-ready claim is made.

## Qualification gates

Before any accelerator path is described as supported, it must pass the relevant gates:

1. **Packaging and lifecycle:** reproducible source, immutable dependency pins, safe install/uninstall, clean recovery, and no undeclared host-side services.
2. **Numerical correctness:** tokenizer and input-conditioning checks, operator coverage, reference outputs, numerical drift limits and repeatable validation.
3. **Sustained performance:** long-running tests with batch counts, throughput distribution, memory use, temperature and cooldown records.
4. **Concurrency and thermal safety:** repeat tests with realistic competing workloads; define safe throttling and failure behavior instead of inferring it from a short run.
5. **Reference-device compatibility:** clean tests on the declared reference device, Android build, GPU driver, guest profile and exact runtime/backend versions. One Adreno result cannot qualify another GPU or HTP implementation. Broad additional-SoC qualification is not a v3.1.0 requirement.
6. **Model and asset governance:** document model provenance, license, user-supplied weight location and storage requirements. Do not bundle model weights without an explicit license review.
7. **User control:** accelerator packages remain optional, visible, removable and isolated from the base desktop.

## Current implementation priorities

- Keep the CPU and Adreno Vulkan llama.cpp routes optional and preserve the measured benchmark methodology.
- Keep Stable Diffusion labelled as a constrained preview until multiple models and longer runs are validated.
- Do not enable managed HTP installation until the missing broker/launcher is packaged and its lifecycle, correctness and thermal gates pass.
- For v3.1.0, complete the HTP/QNN broker/launcher, operator/model matrix, numerical correctness, lifecycle/cancellation, thermal/resource and fallback qualification on the reference device. Keep QNN tokenizer, CLIP conditioning and SD1.5 batch-runner tests as research evidence until those gates pass.
- For Stable Diffusion, demonstrate the actual hardware backend for each claimed model/precision combination; validate output correctness, memory budget, cancellation, sustained thermal behavior and repeatable benchmarks. CPU/Vulkan preview completion alone is not full hardware-acceleration qualification.
- Record negative results and unsupported device combinations as carefully as successful runs.

See [benchmarks](BENCHMARKS.html), [implementation status](project/IMPLEMENTATION-STATUS.html), [known limitations](project/KNOWN-LIMITATIONS.html) and the [current project direction](project/PROJECT-ROADMAP.html).
