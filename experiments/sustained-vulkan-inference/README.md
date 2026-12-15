# 10-Minute Sustained Vulkan Inference & Thermal Performance

**Date:** 2026-12-15 (Asia/Dhaka) · **Device:** Redmi Turbo 4 Pro (25053RT47C) · **Status:** Measured, one device, one session.

This is a single real-device run. It is not a statistically powered study, not a
multi-device qualification, and not a claim about other models, builds, or ambient
conditions. Read `environment.md` for full dated environment detail and
`summary.json` for the complete machine-readable result set.

## What was tested

A continuous 10-minute (600 s) Vulkan-backed inference workload using the
existing on-device `qwen2.5-0.5b-instruct-q4_0.gguf` model, to see whether
sustained generation throughput degrades and whether any degradation is
thermally caused.

## Execution architecture

- **Agent layer (Native Android Termux):** Claude Code 2.1.220 ran natively
  under `/data/data/com.termux/files/home`, coordinated the whole experiment,
  and sampled Android host-level telemetry (battery, thermal zones, CPU
  frequency/utilization, RAM) once every ~30 s via the native shell and
  Termux:API.
- **Inference layer (Ternux Debian 13 PRoot guest):** all model loading,
  Vulkan GPU offload, and the sustained generation loop ran inside the
  existing Ternux-managed Debian 13 (trixie) guest, in `/root`.
- **Known host-side issue:** `tx extension install llama-vulkan` (the
  automatic Route A installer) failed with `Workload registry is missing
  beside the extension manager: /home/sbj/workload-registry.sh` — this
  checkout's installed `ternux` CLI references a path from a different
  installation's home directory, not this device's home
  (`/data/data/com.termux/files/home`). Route B (manual, checksum-verified
  install direct from the GitHub release) was used instead and worked
  cleanly. This is a packaging/wiring issue in the current checkout, not a
  missing release artifact; it should be fixed or re-verified separately.

## Release artifact

| Field | Value |
|---|---|
| Repository | https://github.com/soobujmiah/ternux |
| Release tag | `ternux-llama-vulkan-linux-arm64-b11582` |
| Asset | `ternux-llama-vulkan-linux-arm64-b11582.tar.gz` |
| Published SHA-256 | `bf5e80362620c52e43837949953c00aee6d80be5d87fc45f44911d8624cc3871` |
| Checksum result | **Verified** (`sha256sum -c` → `OK`) before extraction |
| Install method | Route B (manual), per `guides/llama-vulkan-extension.md` |
| Install path | `/root/.local/opt/ternux-extensions/llama-vulkan-b11582` |
| llama.cpp version | `0.6.0-dev` (build 1, commit `af50f2f248b475d9760f8e67503d01c0f194f5f4`) |
| Required libs present | `libgomp1 14.2.0-19`, `libssl3t64 3.5.10-1~deb13u1`, `libvulkan1 1.4.309.0-1` (all pre-installed, glibc 2.41) |

## Model

| Field | Value |
|---|---|
| File | `/sdcard/Llms/qwen2.5-0.5b-instruct-q4_0.gguf` (existing, not re-downloaded) |
| Size | 428,730,208 bytes |
| SHA-256 | `7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed` |
| Architecture | `qwen2`, 24 transformer layers, embedding 896, 14 heads / 2 KV heads |
| Quantization | `Q4_0` (169 tensors Q4_0, 1 tensor Q8_0, 121 f32) |
| Context (trained) | 32,768 tokens |
| Tokenizer | `gpt2` BPE |
| Chat template | ChatML (`<|im_start|>` / `<|im_end|>`) |

## Vulkan GPU offload verification

Verbose (`--verbosity 4`) load logs confirm genuine GPU execution, not a
CPU fallback:

```
llama_prepare_model_devices: using device Vulkan0 (Adreno (TM) 825) (unknown id) - 3004 MiB free
load_tensors: offloading output layer to GPU
load_tensors: offloading 23 repeating layers to GPU
load_tensors: offloaded 25/25 layers to GPU
```

Post-run memory breakdown: `Vulkan0 (Adreno (TM) 825): 8425 total = 2201 free + (781 used: 330 model + 384 context + 67 compute) + 5441 unaccounted (other GPU clients)`.
All 25/25 layers (24 repeating + output) were on GPU; zero layers remained on CPU.

## Baseline (3 runs)

Config: `llama-cli -dev Vulkan0 -ngl 99 -c 4096 -n 100 --temp 0 --seed 1234 --single-turn`,
fixed prompt (see `environment.md`). Pre-run condition: battery 35.4°C, 90%,
discharging/unplugged.

| Run | Generation (tok/s) |
|---|---:|
| 1 | 34.6 |
| 2 | 35.8 |
| 3 | 35.7 |
| **Median** | **35.7** |

## 10-minute sustained test

A `llama-server` instance was started once (`-dev Vulkan0 -ngl 99 -c 4096 -b 512
-ub 512 --parallel 1`) and kept the model resident in GPU memory for the full
window — no reloads. A driver loop sent back-to-back `/completion` requests
(same fixed prompt, `n_predict=64`, `temperature=0`, `seed=1234`,
`cache_prompt=true`) for exactly 600 s of monotonic wall time, logging every
batch. Native-side telemetry was sampled independently every ~30 s and
correlated by UTC timestamp.

**276 batches, 17,664 tokens generated, 0 failed requests (all HTTP 200).**

| Metric | Value |
|---|---:|
| First batch | 35.43 tok/s |
| Final batch | 35.75 tok/s |
| First-minute average | 33.49 tok/s |
| First-5-minute average | 34.62 tok/s |
| Last-5-minute average | 35.59 tok/s |
| Overall average | 35.11 tok/s |
| Overall median | 35.49 tok/s |
| Min / Max | 30.75 / 37.00 tok/s |
| Std. deviation | 1.42 tok/s |
| Degradation vs. baseline median | **+1.64%** (i.e. 1.64% slower) |
| Degradation vs. first-minute average | **−4.84%** (i.e. got faster) |
| Final batch vs. baseline median | **−0.14%** (effectively unchanged) |

Full per-30s timeline (nearest logged batch / nearest telemetry sample to each mark):

| Elapsed | Gen tok/s | Battery °C | GPU-zone avg °C |
|---|---:|---:|---:|
| 0:00 | 35.4 | 36.3 | 46.3 |
| 0:30 | 32.7 | 36.3 | 56.0 |
| 1:00 | 32.7 | 36.3 | 55.9 |
| 1:30 | 35.5 | 36.3 | 52.8 |
| 2:00 | 32.1 | 36.3 | 57.7 |
| 2:30 | 32.6 | 36.3 | 53.0 |
| 3:00 | 35.5 | 37.9 | 56.8 |
| 3:30 | 36.6 | 37.9 | 61.2 |
| 4:00 | 35.9 | 37.9 | 55.0 |
| 4:30 | 35.9 | 37.9 | 59.1 |
| 5:00 | 36.3 | 37.9 | 63.1 |
| 5:30 | 36.9 | 37.9 | 63.5 |
| 6:00 | 36.4 | 37.9 | 63.5 |
| 6:30 | 36.8 | 37.9 | 60.6 |
| 7:00 | 34.8 | 37.9 | 63.5 |
| 7:30 | 35.6 | 37.9 | 57.3 |
| 8:00 | 34.6 | 37.9 | 58.3 |
| 8:30 | 35.3 | 38.2 | 55.6 |
| 9:00 | 34.0 | 38.2 | 57.7 |
| 9:30 | 35.4 | 38.2 | 59.0 |
| 10:00 | 35.8 | 38.2 | 58.1 |

Full raw data: `results.csv` (per-batch, 2-second native sampling interval —
batches completed faster than 30 s each, so the table above is a 30 s-spaced
excerpt of denser raw data, not downsampled telemetry) and `thermal.csv`
(native host telemetry, ~31 s actual interval — `date`/`sleep` overhead on a
shared Android host made the interval slightly longer than the requested 30 s;
documented here rather than silently treated as exact).

Charts: `charts/generation-speed.png`, `charts/temperature-timeline.png`,
`charts/performance-degradation.png`, `charts/recovery-comparison.png`.

### Reading the shape of the data

The first ~22–81 s of the run contains one genuinely **sustained** slowdown:
24 consecutive batches (~59 s) averaging 32.2 tok/s (min 30.75), clearly
below the 35.7 tok/s baseline. This is the first measurable decline
(onset ~22 s) and the first *sustained* decline (3+ consecutive
sub-threshold batches from ~22 s). It is not a 1–2 batch blip — it is the
single longest and deepest trough in the entire run. After it ends at ~81 s,
throughput returns to 35–37 tok/s and stays there, with only shorter,
shallower dips recurring later (5–17 s each, at roughly 120 s, 150 s, 185 s,
220 s, and 255 s — see `results.csv` for exact batch-level values). No dip
after the first one exceeds 17 s or 7 consecutive batches.

Because this first dip happens in the first 90 seconds, while GPU thermal
zones were still only ~46→58°C (well below the eventual 64.5°C peak reached
later, around 300–400s), it does not line up with the run's hottest period
and is more consistent with a one-time warm-up cost (e.g. Vulkan/Turnip
shader-pipeline compilation or cache population on the first sustained burst
of requests against a freshly-started `llama-server`) than with thermal
throttling. **This warm-up explanation is weaker than originally written
here**: the operator has since disclosed that the Android native YouTube
app, Chrome, and a floating Termux:X11 GUI window were concurrently in use
throughout this entire experiment, not an isolated benchmark session. This
was not independently measured or controlled for in real time, so background
video decode/compositing and browser CPU activity are at least as plausible
a cause of this transient as a one-time driver warm-up — the two were not,
and could not be, distinguished with the evidence collected here. GPU
frequency telemetry was also not accessible to verify either explanation
directly.

Excluding that first 59 s transient, the remaining ~540 s of the run shows
only normal batch-to-batch variability, and the last-5-minute average
(35.59 tok/s) is higher, not lower, than the first-5-minute average
(34.62 tok/s) specifically because the first 5 minutes still includes this
transient. No interval of 3+ consecutive batches after ~81 s shows a
monotonic downward trend correlated with rising temperature.

## Thermal observations

| | Start | Peak | End (600s) | +30s post-stop |
|---|---:|---:|---:|---:|
| Battery temperature | 36.3°C | 38.2°C | 38.2°C | 38.2°C |
| GPU thermal-zone average (gpu-0..5) | 46.3°C | 64.5°C | 58.1°C | 45.9°C (already falling) |

GPU thermal zones rose roughly 18°C over the window and began falling
immediately once the sustained workload ended — consistent with GPU-bound
compute heat, not a slow-moving skin/battery mass.

**Sensor availability (native Android host, no root):**

| Sensor | Available? | Source |
|---|---|---|
| Battery temperature | Yes | `termux-battery-status` (Termux:API) |
| GPU thermal zones (`gpu-0`…`gpu-5`) | Yes | `/sys/class/thermal/thermal_zone{24-29}/temp`, millidegree C |
| CPU thermal zones (per-core-cluster) | Yes | `/sys/class/thermal/thermal_zone*/type` matching `cpu-*` |
| CPU frequency (per core) | Yes | `/sys/devices/system/cpu/cpuN/cpufreq/scaling_cur_freq` |
| CPU utilization | Yes (aggregate only) | `top -bn1` summary line; `/proc/stat` itself is permission-denied on this Android 16 build |
| GPU frequency / utilization (Adreno/kgsl) | **No** | `/sys/class/kgsl/kgsl-3d0/*` → Permission denied, no root |
| Android thermal-severity API | **No** | `dumpsys` is not on the Termux PATH / not accessible without root |

Because GPU frequency and the Android thermal-severity indicator were not
accessible, throttling could not be confirmed or ruled out from a direct
frequency/severity signal — the classification below rests on throughput
behavior plus the thermal-zone and battery evidence that was available.

## Thermal recovery

After the 10-minute test, the server was stopped and the device was left to
cool under the same conditions (unplugged, discharging) for 300 s, sampled
every ~30 s (`cooldown_telemetry.csv`).

| | Immediately after test | After 300s cooldown |
|---|---:|---:|
| GPU thermal-zone average | 58.1°C (last in-test sample) | 42.3°C |
| Battery temperature | 38.2°C | 35.9°C |

GPU zones returned close to the 46.3°C starting point (42.3°C — slightly
*below* the pre-test reading, consistent with normal measurement noise plus a
few extra minutes of ambient cooling). The same baseline workload was then
re-run 3 times:

| Run | Generation (tok/s) |
|---|---:|
| 1 | 36.7 |
| 2 | 36.4 |
| 3 | 36.7 |
| **Median** | **36.7** |

Recovered performance was **102.8% of the original baseline median** — full
recovery, with no residual degradation.

## Throttling classification: No measurable thermal throttling

**Evidence:**
- The run does contain one real, sustained slowdown: ~22–81 s, 24 consecutive
  batches averaging 32.2 tok/s. This happened early, while GPU thermal zones
  were still well below their eventual peak (~46→58°C at this point vs. a
  64.5°C peak reached ~300–400 s later), so it does not correlate with the
  run's hottest period. A one-time GPU/driver warm-up cost is one plausible
  explanation, but concurrent background app activity (disclosed by the
  operator — see "Reading the shape of the data" above) is an equally
  plausible, undistinguished alternative; this was not directly confirmed
  either way.
- Outside that first ~59 s window, throughput stayed within normal
  batch-to-batch variability (σ = 1.42 tok/s) for the remaining ~540 s, with
  no monotonic decline correlated with the ~18°C GPU-zone temperature rise
  that continued after the dip ended.
- The final 5-minute average throughput was *higher* than the first 5-minute
  average, including the transient.
- Post-cooldown recovery performance (102.8% of baseline) shows no lasting
  effect from the sustained run.
- No GPU frequency telemetry or Android thermal-severity indicator was
  accessible on this non-root device to directly confirm a frequency cap, so
  this is not labeled "confirmed" or "probable" throttling in either
  direction — it is a throughput-based absence of measurable throttling
  during this specific 10-minute, ~0.5B-parameter-model workload.
- This does not rule out throttling under a longer window, a larger model, a
  hotter starting state, or a plugged-in/charging condition, which were not
  tested here.

## Historical reference (not re-measured)

An earlier, differently-scoped experiment (2026-11-07, recorded in
[`guides/device-benchmark-evidence.md`](../../guides/device-benchmark-evidence.md))
reported median generation speeds of 8.0 tok/s (CPU), 24.8 tok/s (Vulkan), and
46.2 tok/s (experimental Hexagon HTP) for a similarly-named Qwen2.5 0.5B
model/build. Those figures are historical reference only and were **not**
reproduced in this experiment. This experiment's own measured Vulkan baseline
(35.7 tok/s median) differs from that 24.8 tok/s historical figure —
plausibly due to a different qualifying llama.cpp build/commit, a different
exact model file, or different device/thermal starting conditions — and the
two numbers must not be conflated as the same measurement repeated.

## Limitations

- Single device, single session, no statistical replication beyond 3 baseline
  / 3 recovery runs and one 10-minute sustained run.
- GPU frequency/utilization and the Android thermal-severity API were not
  accessible without root; thermal-zone and battery evidence substitute for
  them.
- `/proc/stat`-based CPU utilization was unavailable; only the `top` aggregate
  summary line was used.
- The sustained workload used one fixed prompt and `n_predict=64` per batch
  with prompt-prefix caching (`cache_prompt=true`); this measures
  generation-heavy throughput specifically, not mixed prompt-processing load.
- The host-side `tx extension install` automatic path is currently broken in
  this checkout (see "Execution architecture" above) and was not fixed as
  part of this experiment — only worked around via the documented manual
  route.
- **Background app activity was not controlled or logged.** The operator
  reports that the Android native YouTube app, Chrome, and a floating
  Termux:X11 GUI window were in concurrent use throughout this entire
  experiment (baseline, sustained, and recovery), rather than an isolated
  benchmark session. This is a self-reported condition, not something this
  experiment independently measured or ruled out, and it is an active,
  unresolved confound for the ~22–81 s transient discussed above — see
  "Reading the shape of the data."

## Reproducing this experiment

1. Confirm the Ternux Debian guest is installed and the exact model file
   exists at `/sdcard/Llms/qwen2.5-0.5b-instruct-q4_0.gguf` (or substitute
   your own path/model and note the change).
2. Install the `llama-vulkan` extension via Route B in
   [`guides/llama-vulkan-extension.md`](../../guides/llama-vulkan-extension.md),
   verifying the published SHA-256 before extracting.
3. Run 3 baseline `llama-cli` generations with the fixed prompt and
   `-dev Vulkan0 -ngl 99 -c 4096 -n 100 --temp 0 --seed 1234 --single-turn`.
4. Start `llama-server` once with `--parallel 1` and the same model/device
   flags; drive repeated `/completion` requests against it for exactly 600 s
   of wall time, logging each response's `timings` block.
5. In parallel, from native Termux, sample `termux-battery-status` and the
   `gpu-0`..`gpu-5` thermal zones every ~30 s.
6. Stop the server, cool for 5 minutes sampling the same sensors, then re-run
   step 3 and compare.
