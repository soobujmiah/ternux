# Experimental Hexagon HTP baseline — Qwen2.5 0.5B-named Q4_0 (2026-12-15)

**Status:** Measured, one device, 3 short runs. Experimental NPU path — not
qualified for correctness beyond this exact model/config. Companion result to
[`experiments/sustained-vulkan-inference/`](../sustained-vulkan-inference/README.md),
run back-to-back on the same device the same day; not a sustained/thermal
test.

**Model-size caveat:** this GGUF's filename and `general.name` say
`qwen2.5-0.5b-instruct`, but llama.cpp's own runtime load reports `model type
= 1B` and `model params = 630.17 M` (confirmed independently in this run's
own verbose logs, matching the existing caveat at
`guides/device-benchmark-evidence.md:899-903`). Until that discrepancy is
explained against the upstream model source, treat every tok/s figure below
as a result for this exact file, not a verified 0.5B-class comparison.

## Why this exists

The sustained-Vulkan report's historical-reference section cites a 46.2 tok/s
HTP median from an earlier (2026-11-07) session. This entry is a fresh,
independently re-run HTP measurement on the same device, same model, and the
same fixed prompt used in the Vulkan baseline, so the two numbers are directly
comparable rather than one being historical and the other current.

## What was blocked, and how it was resolved

`tx extension install llama-htp-experimental` refuses to install on this
device: *"The current public prerelease lacks the broker/launcher files
required by the Ternux manager; install is disabled until a compatible
artifact is published."* Checking confirms why: the public release archive
(`ternux-llama-htp-sm8735-b11582.tar.gz`, SHA-256
`dffcf83fa969f3ccfad238217b4ca7f3d47040e5e5b2fa834ebd3f123d144ea5`, matching
`lib/workload-registry.sh`'s pinned value) ships only plain llama.cpp
binaries and the Hexagon backend libraries — not the `htp-run` launcher, the
Binder broker (`tools/llama-htp/htp-broker.py`), or its FastRPC-open shim
(`tools/llama-htp/broker_open.c`), which exist in this repository checkout
but are not yet bundled into a published artifact.

Direct device checks confirm the broker is necessary, not optional: this
process cannot `stat` `/dev/fastrpc-cdsp` (`Permission denied`, unprivileged
app UID), but `/dev/binder` is readable. The broker calls the already-exposed
`vendor.qti.hardware.dsp.IDspService` Binder service to obtain an
authorized CDSP file descriptor, hands it to the child process via an
inherited fd (`TERNUX_HTP_BROKER_FD`), and an `LD_PRELOAD` shim
(`broker_open.c`) intercepts `open()`/`open64()` of `/dev/fastrpc-cdsp*` to
return that descriptor instead of attempting the (always-denied) direct
open. No `/dev` permission was changed, no root was used, and no Qualcomm
vendor library/firmware was modified — only Debian's own `libgbinder1`,
`libglibutil1`, `libfastrpc1`, and `libfastrpc-dev` packages (from
`trixie-backports main contrib`) plus the repo's own existing broker source.

Assembled locally in the Debian guest from this checkout:

```text
~/.local/opt/ternux-extensions/llama-htp-experimental/
  bin/{llama-cli,llama-bench,htp-run}      # llama-cli/llama-bench from the downloaded archive; htp-run from tools/llama-htp/
  lib/*.so                                  # from the downloaded archive (incl. libggml-hexagon.so, libggml-htp-v73.so)
  lib/libternux-htp-broker.so                # compiled from tools/llama-htp/broker_open.c (gcc -shared -fPIC)
  libexec/htp-broker.py                       # from tools/llama-htp/
```

## Known-answer check

```
"$HOME/.local/opt/ternux-extensions/llama-htp-experimental/bin/htp-run" \
  -m /sdcard/Llms/qwen2.5-0.5b-instruct-q4_0.gguf \
  -p 'What is 2 + 2? Reply with only the number.' -n 8 --temp 0 --seed 1234 --single-turn
```

Result: `4`. Broker log: `service_lookup status=0 service_found=True`,
`broker_device_fd descriptor_received=True device_path=/dev/fastrpc-cdsp`,
`brokered_child exit_status=0`, `closeSession transport_status=0
reply_int32_prefix=[0, 0]` — a clean session end on every run, including the
three baseline runs below.

## Baseline (3 runs, same prompt/config as the Vulkan baseline)

Config: `htp-run -m qwen2.5-0.5b-instruct-q4_0.gguf -c 4096 -n 100 --temp 0
--seed 1234 --single-turn` (the launcher forces `-dev HTP0 -ngl 99 -fa off`
and `GGML_HEXAGON_MM_SELECT=1`, the known-answer-safe HVX-only configuration
documented in `guides/llama-htp-experimental.md`). Same fixed prompt as the
Vulkan baseline ("Explain in detail how mechanical clocks evolved into
atomic clocks...").

| Run | Prompt (tok/s) | Generation (tok/s) |
|---|---:|---:|
| 1 | 147.1 | 51.9 |
| 2 | 148.8 | 50.1 |
| 3 | 146.5 | 51.3 |
| **Median** | **147.1** | **51.3** |

Verbose logs confirm `device 0: HTP0 (phys=0, virt=0, domain=cdsp:3)` and
`load_tensors: offloaded 25/25 layers to HTP0` on every run — genuine NPU
execution, not a CPU/GPU fallback mislabeled as HTP. All three runs produced
**byte-identical, coherent generated text** (deterministic, temp 0/seed 1234)
discussing pendulum clocks and quartz technology — not truncated, not `inf`,
not repeated garbage tokens.

## Comparison with this device's same-day Vulkan baseline

| Backend | Median generation (tok/s) | Source |
|---|---:|---|
| Vulkan (Adreno 825) | 35.7 | `experiments/sustained-vulkan-inference/README.md` |
| Hexagon HTP0 (experimental) | 51.3 | this entry |

HTP measured **~44% faster** than Vulkan for this exact model/quantization/
prompt on this device today, consistent in direction with the 2026-11-07
historical reference (HTP 46.2 vs. Vulkan 24.8 tok/s), though the absolute
numbers differ from that older session (different qualifying build/run, not
a contradiction — see the Vulkan report's own "historical reference" section
for why these numbers should not be treated as repeats of each other).

## What this does not establish

- **No sustained/thermal test.** This is a short-run baseline only, matching
  the Vulkan baseline's methodology, not the 10-minute sustained workload.
  HTP thermal/throttling behavior is unqualified by this entry.
- **No broad correctness qualification.** `guides/llama-htp-experimental.md`
  documents real, unresolved numerical failures (`inf` results under HMX
  matmul, 7 failing `FLASH_ATTN_EXT` cases even with HVX selected) for other
  operators/configs. This entry only exercises the one documented
  known-answer-safe configuration for one small model and one short prompt.
- **Not a qualified Ternux extension install.** The public
  `llama-htp-experimental` release remains disabled by Ternux's own
  installer pending a published broker/launcher artifact; this run used a
  locally-assembled package built directly from this checkout's source, not
  the artifact a normal user would get from `tx extension install`.
- **Single device, single session**, 3 short runs — not a statistically
  powered study.
- **Background app activity was not controlled or logged.** The operator
  reports that the Android native YouTube app, Chrome, and a floating
  Termux:X11 GUI window were in concurrent use on this device during both
  this run and the companion Vulkan sustained test, rather than an isolated
  benchmark session. This is a self-reported condition, not something this
  entry independently measured or ruled out. These three short runs are
  fast enough (~1-2 s each) that transient contention is less likely to
  dominate the median, but it was not checked, and it should be treated as
  an open confound rather than assumed negligible.

## Telemetry snapshot (native Termux, after the 3 runs)

| | Value |
|---|---|
| Battery temperature | 39.1°C (unplugged/discharging, 71%) |
| GPU thermal-zone avg (gpu-0..2 sampled) | ~50.7°C |
| `nsphvx-0` / `nsphvx-1` (Hexagon vector DSP) | 57.4°C / 58.2°C |
| `nsphmx-0` / `nsphmx-1` (Hexagon matrix DSP) | 53.5°C / 53.5°C |

This is the first time in this session's evidence that Hexagon-specific
(`nsphvx`/`nsphmx`) thermal zones were sampled — they were not part of the
Vulkan-only sustained report, since Vulkan inference does not drive the
Hexagon DSP. Battery percentage (71%) is lower than at the start of the
Vulkan experiment (90%) simply due to elapsed session time across both
experiments, not this run's power draw specifically.
