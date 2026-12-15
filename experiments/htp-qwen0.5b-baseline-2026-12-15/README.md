# Experimental Hexagon HTP baseline & 10-minute sustained test — Qwen2.5 0.5B-named Q4_0 (2026-12-15)

**Status:** Measured, one device: 3 baseline runs, one 10-minute sustained
run, a cooldown, and 3 recovery runs. Experimental NPU path — not qualified
for correctness beyond this exact model/config. Companion result to
[`experiments/sustained-vulkan-inference/`](../sustained-vulkan-inference/README.md),
run back-to-back on the same device the same day. Unlike that Vulkan report,
the sustained run here shows a real, probable-thermal degradation pattern —
see "Reading the shape of this run" below — and both this entry and the
Vulkan one share an important disclosed confound (concurrent background app
usage) that was not controlled for; see "What this does not establish."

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

## 10-minute sustained test (added after the initial baseline)

Following the same methodology as the Vulkan sustained report: `htp-server-run`
(a server-mode launcher wrapping `llama-server` through the same broker) was
started once, kept the model resident on HTP0 for the full window, and a
driver loop sent back-to-back `/completion` requests (same fixed prompt,
`n_predict=64`, `cache_prompt=true`) for exactly 600 s. Native telemetry
(battery + the Hexagon `nsphvx-0/1` and `nsphmx-0/1` thermal zones) was
sampled independently every ~31 s.

**379 batches, 24,256 tokens generated, 0 failed requests.** The broker ended
cleanly (`exit_status=0`, `closeSession=[0, 0]`).

| Metric | Value |
|---|---:|
| First batch | 54.21 tok/s |
| Final batch | 48.73 tok/s |
| First-minute average | 55.44 tok/s |
| First-5-minute average | 52.01 tok/s |
| Last-5-minute average | 48.93 tok/s |
| Overall average | 50.53 tok/s |
| Overall median | 49.84 tok/s |
| Min / Max | 40.44 / 56.70 tok/s |
| Std. deviation | 2.79 tok/s |
| Degradation vs. baseline median | +1.51% |
| Degradation vs. first-minute average | **+8.87%** (i.e. got slower) |

Timeline (nearest batch / nearest telemetry sample to each 30 s mark):

| Elapsed | Gen tok/s | Battery °C | HVX avg °C | HMX avg °C |
|---|---:|---:|---:|---:|
| 0:00 | 54.2 | 37.1 | 51.5 | 48.3 |
| 0:30 | 56.5 | 37.1 | 68.7 | 60.8 |
| 1:00 | 55.6 | 38.1 | 70.1 | 61.8 |
| 1:30 | 53.6 | 38.1 | 65.4 | 60.8 |
| 2:00 | 52.3 | 38.7 | 65.6 | 61.4 |
| 2:30 | 53.2 | 38.7 | 72.7 | 65.0 |
| 3:00 | 49.8 | 38.7 | 68.7 | 62.6 |
| 3:30 | 48.9 | 40.0 | 69.1 | 61.4 |
| 4:00 | 48.8 | 40.1 | 64.2 | 62.6 |
| 4:30 | 48.2 | 40.1 | 63.6 | 60.0 |
| 5:00 | 50.3 | 40.1 | 67.8 | 62.0 |
| 5:30 | 49.2 | 40.1 | 62.4 | 59.8 |
| 6:00 | 50.0 | 40.1 | 62.4 | 59.8 |
| 6:30 | 47.8 | 41.4 | 67.0 | 61.4 |
| 7:00 | 50.0 | 41.4 | 69.3 | 63.2 |
| 7:30 | 49.9 | 41.4 | 67.2 | 61.8 |
| 8:00 | 50.7 | 41.4 | 62.2 | 59.2 |
| 8:30 | 49.0 | 41.1 | 73.1 | 66.4 |
| 9:00 | 48.3 | 41.1 | 65.0 | 61.6 |
| 9:30 | 46.2 | 41.1 | 72.3 | 64.6 |
| 10:00 | 48.7 | 41.1 | 64.8 | 59.2 |

Full raw data: `sustained_results.csv`, `sustained_thermal.csv`. Charts:
`charts/generation-speed.png`, `charts/temperature-timeline.png`,
`charts/performance-degradation.png`, `charts/recovery-comparison.png`.

### Reading the shape of this run — unlike the Vulkan result

This is **not** the same "no measurable throttling" pattern found in the
Vulkan sustained test. The generation-speed chart shows two distinct
step-down transitions rather than a flat line with brief recoveries:
throughput starts at 54-56 tok/s, drifts down to ~53 tok/s over the first
~165 s, then drops sharply to a ~48-50 tok/s plateau that holds for most of
the remaining window, with a further partial step down toward 45-49 tok/s in
the final ~2 minutes. The last-5-minute average (48.93 tok/s) is genuinely
lower than the first-5-minute average (52.01 tok/s) — about 6% slower, and
degradation vs. the first-minute average is +8.87% (slower), the opposite
direction from the Vulkan result.

The Hexagon `nsphvx`/`nsphmx` thermal zones support a thermal explanation:
they jump from ~50°C to ~65-70°C within the first 30 seconds (much faster
and higher than the Vulkan test's GPU-zone rise) and continue fluctuating
in the 60-73°C range for the rest of the run, with peaks around 155 s and
500-565 s that roughly precede the two throughput step-downs. One isolated
batch dropped to 40.44 tok/s at ~225 s with no truncation or cache-miss
(prompt_tokens=1, predicted_tokens=64, HTTP 200) — treated as within normal
single-batch noise on this plateau, not a separate incident.

**This pattern is classified as probable thermal throttling, not confirmed**,
and critically, **it is not isolated from a disclosed confound**: the
operator reports that the Android native YouTube app, Chrome, and a floating
Termux:X11 GUI window were in concurrent use throughout this test (and the
companion baseline/Vulkan tests), rather than an isolated benchmark session.
This was not independently measured, logged in real time, or controlled for.
Background video decode/compositing and browser activity compete for the
same CPU cores and memory bandwidth the HTP broker and llama.cpp host-side
code depend on, so some or all of the observed slowdown could reflect
resource contention rather than (or in addition to) thermal throttling of
the Hexagon DSP itself. No HTP0 frequency/governor telemetry was accessible
to distinguish these causes, and the Android thermal-severity API remained
inaccessible without root, same as in the Vulkan test.

## Thermal recovery

After the sustained test, the device cooled for 300 s under the same
conditions (unplugged, discharging), sampled every ~31 s
(`cooldown_telemetry.csv`):

| | Immediately after test | After 300s cooldown |
|---|---:|---:|
| Hexagon HVX average | 64.8°C (last in-test sample) | ~49.5°C |
| Hexagon HMX average | 59.2°C (last in-test sample) | ~46.7-56.1°C (noisy near baseline) |
| Battery temperature | 41.1°C | 36.2°C |

Three repeat baseline runs (same config as the original baseline) then
measured **50.1, 51.4, 51.9 tok/s (median 51.4)** — **100.2% of the original
baseline median (51.3 tok/s)**, i.e. full recovery with no residual
degradation. Full recovery after cooldown is consistent with a
thermally-reversible mechanism, but does not by itself rule out the
background-app-contention explanation above, since that confound was also
not controlled for during the recovery runs.

## What this does not establish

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
- **Single device, single session** — 3 baseline runs, one 10-minute
  sustained run, one cooldown, 3 recovery runs — not a statistically
  powered study.
- **Background app activity was not controlled or logged.** The operator
  reports that the Android native YouTube app, Chrome, and a floating
  Termux:X11 GUI window were in concurrent use on this device throughout
  this entire entry (baseline, sustained, and recovery runs) and the
  companion Vulkan sustained test, rather than an isolated benchmark
  session. This is a self-reported condition, not something independently
  measured or ruled out in real time, and it is a live, unresolved
  confound for the sustained-test degradation discussed above — see
  "Reading the shape of this run" for why it cannot be separated from a
  thermal explanation with the evidence collected here.

## Telemetry snapshot (native Termux, after the 3 baseline runs)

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
