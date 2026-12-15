# Environment — 10-Minute Sustained Vulkan Inference (2026-12-15)

## Device

| Field | Value |
|---|---|
| Marketing name | Redmi Turbo 4 Pro |
| Model | `25053RT47C` |
| Manufacturer | Xiaomi |
| SoC | Qualcomm Snapdragon 8s Gen 4 |
| GPU | Qualcomm Adreno 825 (Mesa Turnip driver) |
| RAM | 11 GiB total (`tx info --json`); ~2.9 GiB available at experiment start |
| Android | 16 (SDK 36) |
| Architecture | aarch64 |
| Storage free | ~55 GB |

## Host software (Native Termux)

| Field | Value |
|---|---|
| Termux version | `0.119.0-beta.3` |
| Ternux CLI | `v3.1.0` (`https://github.com/soobujmiah/ternux`, local checkout at `~/ternux`) |
| proot-distro | installed, Debian container present |
| Vulkan (host-level, zink) | ready — `Adreno (Adreno825)`, renderer `zink Vulkan 1.4 (Adreno (TM) 825 (MESA_TURNIP))` |
| Claude Code | 2.1.220, native Termux, session id `f287bcad-...` |

**Known issue encountered:** invoking `ternux`/`tx` directly (its own shebang,
`#!/usr/bin/env bash`) failed with `/usr/bin/env: bad interpreter: No such
file or directory`. Root cause: Claude Code's own `LD_PRELOAD`
(`.../claude/versions/2.1.220.termux-syscall-shim.so`) replaced Termux's own
`libtermux-exec` preload, which is what normally rewrites `/usr/bin/*`
shebang paths to Termux's real prefix. Workaround used throughout this
experiment: invoke the script explicitly via `bash
/data/data/com.termux/files/usr/bin/ternux ...` instead of relying on the
shebang. This is an environment interaction, not a Ternux defect.

## Guest (Ternux-managed Debian 13 PRoot)

| Field | Value |
|---|---|
| OS | Debian GNU/Linux 13 (trixie) |
| Kernel (as seen in guest) | `6.17.0-PRoot-Distro` (PRoot-rewritten `uname`) |
| glibc | 2.41 |
| Workspace | `/root` |
| Model storage access | `/sdcard` bind-mounted from `/storage/emulated/0` (rw, relatime) — same filesystem Native Termux sees at `/sdcard` |
| `llama-vulkan` extension | manually installed (Route B) to `/root/.local/opt/ternux-extensions/llama-vulkan-b11582`, SHA-256 verified |
| Dependencies | `libgomp1 14.2.0-19`, `libssl3t64 3.5.10-1~deb13u1`, `libvulkan1 1.4.309.0-1` — all already present |
| `curl` | installed during this session (`apt-get install curl ca-certificates`) — was not present on a fresh guest |
| `python3-matplotlib` | installed during this session, used only for chart generation, not part of the inference path |

**Process model note:** each `ternux distro exec debian -- ...` invocation
runs in its own PRoot session that is torn down (`--kill-on-exit`) when the
command returns, so a `&`-backgrounded process inside one `exec` call does
not survive past that call. The sustained 10-minute workload was therefore
run as a single long-lived foreground command for the full 600 s window
(server start + request loop + server stop all in one `exec` invocation),
rather than as a detached background service.

## Model file

`/sdcard/Llms/qwen2.5-0.5b-instruct-q4_0.gguf` — pre-existing on the device's
shared storage (`Llms` directory), not downloaded for this experiment.
Full GGUF key-value metadata (26 keys) and tensor layout are in the
`llama_model_loader` log excerpt below (also visible in `baseline_runs.log`):

```
general.architecture      = qwen2
general.name              = qwen2.5-0.5b-instruct
general.size_label        = 630M
qwen2.block_count         = 24
qwen2.context_length      = 32768
qwen2.embedding_length    = 896
qwen2.feed_forward_length = 4864
qwen2.attention.head_count    = 14
qwen2.attention.head_count_kv = 2
qwen2.rope.freq_base      = 1000000.0
general.file_type         = 2   (Q4_0)
tokenizer.ggml.model      = gpt2
tokenizer.chat_template   = ChatML
type f32: 121 tensors, type q4_0: 169 tensors, type q8_0: 1 tensor
```

## Charging / environmental conditions

| | Value |
|---|---|
| Charging status (throughout) | Unplugged / Discharging (unchanged start to end) |
| Battery level | 90% → 85% (baseline) → 84% (post-cooldown) |
| Screen state | Not explicitly controlled; Termux background session |
| Ambient cooling | Passive only — no fan, no artificial cooling, no privileged frequency pinning |

## Vulkan/GPU offload log excerpt (verbose, `--verbosity 4`)

```
common_params_fit_impl: projected to use 781 MiB of device memory vs. 3004 MiB of free device memory
llama_prepare_model_devices: using device Vulkan0 (Adreno (TM) 825) (unknown id) - 3004 MiB free
print_info: n_layer = 24
load_tensors: offloading output layer to GPU
load_tensors: offloading 23 repeating layers to GPU
load_tensors: offloaded 25/25 layers to GPU
load_tensors: Vulkan0 model buffer size = 330.17 MiB
load_tensors: Vulkan_Host model buffer size = 73.03 MiB
```

Device enumeration (`llama-cli --list-devices`):

```
Available devices:
  Vulkan0: Adreno (TM) 825 (8425 MiB, 2599 MiB free)
```

`vulkaninfo` also enumerated a second, software `llvmpipe (LLVM 19.1.7, 128
bits)` device — not used; `-dev Vulkan0` pinned execution to the hardware
Adreno device explicitly.
