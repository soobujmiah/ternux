# Standalone Android QNN discovery from Debian PRoot

## SD1.5 CLIP input preparation (2026-10-14)

I added [`clip_conditioning.py`](clip_conditioning.py) as an independent CPU-side
preparation step. Given already-tokenized content IDs, `token_emb.bin` and
`pos_emb.bin`, it emits 77 x 768 little-endian FP32 values for MNN's
`input_embedding`. It uses BOS 49406, EOS/pad 49407 and at most 75 content
tokens. It accepts either an FP16 token table or a legacy FP32 token table;
FP32 token values are narrowed to FP16 before lookup, matching the reference's
table handling. Position values remain FP32. A synthetic sparse-table unit
test checks row selection, padding, weight multiplication and position addition.

This module does not tokenize prompt text or execute `clip_v2.mnn`. Its token ID
contract comes from the pinned Local Dream reference, but actual compatibility
with the archive's MNN numerical output is not yet verified. No Qualcomm
runtime was accessed for this step.

```bash
python3 -m unittest discover -s experiments/qnn-native -p 'test_clip_conditioning.py' -v
python3 experiments/qnn-native/clip_conditioning.py \
  --content-ids-json /absolute/scratch/content-ids.json \
  --token-emb /absolute/scratch/token_emb.bin \
  --pos-emb /absolute/scratch/pos_emb.bin \
  --output /absolute/scratch/input_embedding.f32
```

The output path must be new. The example paths are placeholders; model members
must stay within the existing archive handling boundary and must not be
committed or redistributed.

After the owner authorized the four named archive members, I added
[`clip_archive_probe.py`](clip_archive_probe.py). It reads the pinned tokenizer
JSON in memory and uses [`clip_tokenizer.py`](clip_tokenizer.py), a compact
standard-library byte-level BPE implementation for that exact normalizer and
pre-tokenizer configuration. It streams the token and position tables into
anonymous memfds, verifies sizes and SHA-256, and writes only the derived FP32
input tensor to a new scratch file. The archive tokenizer known-answer `a cat`
returns content IDs `[320, 2368]`; two PRoot runs produced identical
`[1,77,768]` inputs with SHA-256
`c224f03dbd0fb9abed0dd6747f8607d1059da847e74bf6fab02c34c65c59ccb3`. This
known-answer checks tokenization and input construction, not MNN/HTP model-stage
correctness. The ZIP remains unchanged.

```bash
python3 -m unittest discover -s experiments/qnn-native -p 'test_clip_tokenizer.py' -v
proot-distro login debian --shared-tmp --user ternux -- \
  python3 /path/to/ternux/experiments/qnn-native/clip_archive_probe.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --prompt 'a cat' --output /absolute/scratch/new-input_embedding.f32
```

MNN 3.6.1 in scratch loaded the archive's `clip_v2.mnn` from an anonymous FD.
It reported model version 3.2.1 and input `input_embedding` / output
`last_hidden_state`, both `[1,77,768]`. My first probe used `fromNumpy`
directly on the session input. A readback showed the input had **not** matched
the source, and repeated outputs varied. This was a probe-input error, not a
verified model defect. The corrected [`clip_mnn_probe.py`](clip_mnn_probe.py)
creates a host tensor with the session input's dimension type, uses `copyFrom`,
and checks exact input readback before every run. Three CPU runs returned the
same finite FP32 output, SHA-256
`8b8cd4617f22a0ad429d3bc6b6a48103c2beec9cc262d8677ea9c443191a6d88`.
The derived tensor is in scratch; the model member was never extracted.

```bash
PYTHONPATH=/absolute/scratch/mnn-and-numpy-packages \
  python3 experiments/qnn-native/clip_mnn_probe.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --input /absolute/scratch/input_embedding.f32 \
  --output /absolute/scratch/new-last_hidden_state.f32
```

This verifies deterministic CLIP CPU execution for one fixed prompt/input. It
does not establish independent numerical correctness or a connected UNet/VAE
image pipeline.

This README is the maintained experiment record and continuation point. The
main accelerator gates and current release status are tracked in
[`docs/ACCELERATOR-QUALIFICATION.md`](../../docs/ACCELERATOR-QUALIFICATION.md).

This is an experimental, independently written Android/Bionic helper, not an
installed extension or a Stable Diffusion inference implementation. Local Dream
is a source reference only; it is not required or installed.

## Verified on 2026-10-13

I ran `probe.c` on Redmi Turbo 4 Pro / SM8735 / Android 16 from Debian 13 ARM64
PRoot through `/system/bin/linker64`. The existing vendor HTP and System
libraries loaded without being copied. Both provider queries returned status
0 and one provider. HTP reported core API 2.22.0, backend API 5.29.0, and runtime
build `v2.29.0.241129103708_105762`. The API getter agreed with the provider
prefix. Backend creation returned status 0 with a non-null handle; freeing it
returned status 0. The exact sanitized output is
[the discovery record](redmi-sm8735-discovery-2026-10-13.jsonl).

These results establish Android runtime discovery and backend initialization.
They do not establish a DSP session, context/model loading, graph execution, or
correct NPU inference. The native QNN experiment is separate from the existing
Debian/glibc llama.cpp Hexagon experiment.

## Reproduce the bounded probe

The source uses a bounded public API prefix and checks the observed core API
before invoking backend functions. The CI-built VAE metadata probe saw one
`model` graph: input `input` [1,3,512,512] and outputs `mean` and `std`
[1,4,64,64], all QNN UFIXED_POINT_16. The decoder has one `model` graph,
input `input` [1,4,64,64] and output `output` [1,3,512,512], also
UFIXED_POINT_16. These shapes were repeated on the physical device. Correct
tensor numerics still need an independent oracle.

Build the Android/Bionic helper in GitHub Actions with the pinned NDK
28.2.13676358 using [`qnn-native-probe.yml`](../../.github/workflows/qnn-native-probe.yml).
The PRoot Debian workstation runs `archive_input.py` and launches the Android
helper through `/system/bin/linker64`; the Debian llama.cpp build uses a Linux
ARM64/glibc toolchain. No native Termux include or compiler path is part of the
supported build. The earlier exploratory device result used Termux Clang and is
kept as historical evidence only. The CI-built ELF subsequently repeated the
device checks. A verified copy is preserved as the
[experimental QNN native probe prerelease](https://github.com/soobujmiah/ternux/releases/tag/ternux-qnn-native-probe-sm8735-2026-10-14).
This is a test/reproducibility artifact, not a supported product release or an
installable extension; it contains no model or Qualcomm runtime libraries.

The pinned NDK build passed [run 38405297620](https://github.com/soobujmiah/ternux/actions/runs/38405297620)
at commit `ddbece7009ab5d062d312da3999c1c6c70205a6e`. Its artifact is
`ternux-qnn-native-probe-android-arm64` (expires 2026-10-27). The owner
explicitly authorized downloading this **test artifact** in this session.
It and the later graph probe artifact from
[run 38406862573](https://github.com/soobujmiah/ternux/actions/runs/38406862573)
were downloaded to isolated scratch. After unzipping, run
`sha256sum -c SHA256SUMS` from inside that directory. The workflow checked
AArch64 ELF and rejected Termux-specific RUNPATHs. The downloaded CI ELF has
only `libc.so` and `libdl.so` dependencies, no RUNPATH, and passed physical
device checks on SM8735. No Qualcomm library or model is in it.

The post-merge reproducibility build, [run 38499747244](https://github.com/soobujmiah/ternux/actions/runs/38499747244),
produced the same three AArch64 helper executables. Its verified package is
preserved in the prerelease above because Actions artifacts expire after 14
days. Archive SHA-256:
`805a4a97fb17cb6e3e1795b9e14bc9ec1a9a0c973a2155a6bfbf0a6b744819c9`.
This new build was not run on the physical device; device claims above remain
based on the earlier, separately identified CI artifacts and device checks.

```bash
# In PRoot, after the authorized artifact is in scratch and checksums pass:
env -u LD_PRELOAD \
  LD_LIBRARY_PATH=/vendor/lib64:/vendor/lib64/egl:/system/lib64 \
  /system/bin/linker64 /absolute/path/to/ternux-qnn-native-probe
```

## VAE context load on the physical device

The owner-authorized archive stayed at its original `/sdcard/Llms/` path.
`archive_input.py` streamed only `vae_encoder.bin` into a sealed anonymous
memfd, verified the ZIP CRC and SHA-256, and passed the FD to `context_inspect.c`.
No model member was extracted to disk. The member was 41,438,176 bytes with
SHA-256 `c7bd0cf7cce2cda7b073379bef97f58f5c0ea850d8e3d86933a5939f80570faa`.
QNN System 1.2.0 reported binary metadata version 3, backend ID 6, compiled
core API 2.21.0/backend API 5.28.0, build
`v2.28.0.241029232508_102474`. The metadata output size was zero despite a
valid metadata pointer/status 0, so it is not a byte count of the graph.

The first device-create attempt **failed** with QNN status 14001: Android's
linker could not access the existing vendor `libQnnHtpV73Stub.so` from this
process. Qualcomm's official `qnn-runtime` 2.29.0 Maven AAR contains a V73 stub
and skel. The AAR was downloaded to scratch, SHA-256
`6fc813b1195801462ef6c8f70a2d7767eec7fb4e75f64db032c63b3f81ad9c00`.
Its AI Stack License permits copying for application development and benchmarking
but prohibits standalone redistribution. No Qualcomm binary is committed here
or approved as a Ternux release asset. The two necessary files were extracted
only to scratch. The helper used those runtime files through `LD_LIBRARY_PATH`
and `ADSP_LIBRARY_PATH`, without changing Android permissions or firmware.

On Redmi Turbo 4 Pro / SM8735, Android 16, the retry returned **status 0** for
HTP backend create, device create, VAE context create-from-binary, and all
context/device/backend/logger free calls. The QNN log reported CDSP transport,
SM8735 detection, one graph named `model`, weight transfer and successful
context deserialization. The CI-built helper repeated context and graph
retrieval for both VAE encoder and decoder. This verifies **compatible VAE
context loading** for this device/process/runtime combination. It does not
verify a correct image, UNet, CLIP, or independent tensor numerics.

The initial successful-load process then crashed during `dlclose` of HTP,
after all QNN handle free calls returned 0. The short-lived helper now retains
that library until process exit after explicit handle cleanup; the repeated
probe exited 0. Keep this lifecycle limitation when designing a persistent
helper. Full raw logs are local scratch evidence under
`/home/sbj/npu-probe-2026-10-13/qnn-context-vae-encoder-official-runtime-final.txt`.

Reproduce with the **CI-built** helper and a licensed QNN 2.29.0 Android
runtime directory containing the V73 stub/skel. The archive remains at its
original path:

```bash
python3 experiments/qnn-native/archive_input.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --member vae_encoder.bin \
  --inspect-helper /absolute/path/to/ternux-qnn-context-inspect \
  --load-htp --runtime-dir /absolute/path/to/licensed/qnn-2.29-v73-runtime
```

For a bounded graph execute probe, replace `--load-htp` with `--execute-htp`.
This option currently accepts only `vae_encoder.bin`. CI run `38406862573` on
the physical device executed that graph twice with one fixed raw zero `uint16`
input. Both QNN calls returned status 0, CDSP logs reported graph completion,
both output buffers changed, and each output repeated bit-for-bit. The FNV64
hashes were `ae97b25a95bdac33` (`mean`) and `7fb11db45bb92b10` (`std`)
on both runs. This is **verified HTP graph execution and repeatability**, not a
known-output correctness result. The raw log is local scratch evidence at
`/home/sbj/npu-probe-2026-10-13/ci-qnn-vae-execute-run-38406862573.log`.

The decoder context load and graph retrieve also returned status 0. Its member
was 59,945,848 bytes, SHA-256
`42edf1474eea665f593b8c35daf64169da220b6e4095c860eaca494610579ccc`.
No decoder graph execution was attempted. Neither VAE member was copied to disk.

The same CI-built helper inspected and loaded `unet.bin` from the original ZIP
through a sealed anonymous memfd. Its 880,827,736 bytes had SHA-256
`32ab6474a0bf5150f484dc48d68a7db22d56bc9a908edb9620a839daf47c9f60`.
The `model` graph has `sample` [1,4,64,64] UFIXED_POINT_16, `timestamp`
[1] datatype 50, and `text_embedding` [1,77,768] UFIXED_POINT_16 inputs;
`output` is [1,4,64,64] UFIXED_POINT_16. HTP backend/device/context create,
CDSP graph retrieve, and all handle cleanup returned status 0. This verifies
UNet context compatibility for this exact process/runtime, not UNet execution
or image generation. Raw local log:
`/home/sbj/npu-probe-2026-10-13/ci-qnn-unet-load-run-38406862573.log`.

## Current gate status

The fixed-seed runner has been executed on SM8735. The first generated image
was colorful noise. Diagnosis found that sigma-scaled latents were fed through
VP-space DPM++ equations, and the model input was also scaled incorrectly. The
runner now follows the reference scheduler's unit-Gaussian initialization,
unscaled model input and VP-normalized sigma update. Two fixed-seed outputs
match exactly (SHA-256 `1a13957f5cb65132d98fc212756bdcf8d8b959d69feba84902a9314036764fc3`);
visual review found a coherent landscape and one small cyan artifact. This
establishes bounded image generation and repeatability, not independent QNN
tensor correctness. Current release status and the separate llama.cpp HTP gate are maintained only in the
[accelerator qualification](../../docs/ACCELERATOR-QUALIFICATION.md). This file
keeps the implementation and reproduction details.

## Remaining inference gates

### End-to-end image runner (device execution complete; quality failed)

`sd15_qnn_image.py` now independently connects the existing archive pieces:
it streams CLIP, token/position tables, UNet and decoder from the original ZIP
(model contexts/tables only enter sealed anonymous memfds), runs CLIP on CPU,
and keeps QNN UNet and VAE decoder contexts alive in separate Bionic helper
processes. The helper protocol uses framed stdin/stdout tensors; the runner
implements fixed-seed SD1.5 DPM++ 2M denoising with scaled-linear betas and
trailing timestep spacing, then emits a new PNG plus per-stage logs. Initial
noise and UNet model input use the scheduler's sigma scaling. The trailing
step formula follows the reference [Diffusers DPM solver implementation](https://github.com/huggingface/diffusers/blob/main/src/diffusers/schedulers/scheduling_dpmsolver_multistep.py#L2898-L2904).
The corrected phone run completed 20 steps and emitted a 512×512 PNG in
30.641 seconds; its same-seed repeat took 36.828 seconds and had an identical
SHA-256. The scheduler correction resolved the noise-like output. Use
independent stage values to qualify QNN numerical correctness and investigate
the small cyan artifact before broader release claims.

The runner now accepts --count 2 through --count 8. A bounded batch computes
prompt conditioning once, streams and verifies each large QNN member once, and
keeps the UNet and decoder helper contexts open while processing all images.
For an output path /path/image.png, it creates image-001.png,
image-002.png, and so on; seeds increment from --seed. Default --count 1
retains the original output name and runner path. This can reduce repeated
setup and archive-stream cost across a batch, but leaves both serial CFG
requests per denoising step intact.

On 2026-11-07, the phone ran a 2-image, 2-step batch and separate 2-step
single-image controls with the existing QNN archive and licensed test runtime.
For seeds 20261014 and 20261015, each batch PNG SHA-256 exactly matched its
single-image control. The batch loaded one UNet and one decoder context, streamed
the 880,827,736-byte UNet member and 59,945,848-byte decoder member once each,
and completed in 20.321 s. The separate single-image runs took 14.275 s and
12.197 s (26.472 s combined).

A full 20-step, 2-image batch then completed in 49.923 s. Its PNG hashes again
matched the first two images from the earlier 25-image soak: seed 20261014
1a13957f5cb65132d98fc212756bdcf8d8b959d69feba84902a9314036764fc3 and seed
20261015 d20bf183909928236e02c8a1f7fe869e5883eb7931e3f5fe5eb65c0f74ee5aec.
Per-image UNet/decode-and-PNG work was 14.815/0.850 s and 16.129/0.824 s.
The old soak measured those single images at 28.233 s and 28.911 s (57.144 s
combined); the 12.6% shorter batch wall time is an observed, non-interleaved
cross-session comparison, not a controlled performance claim. Battery
temperature sampled at 40.7–40.9°C; no NPU-specific thermal sensor was
identified. Exact hash repeatability confirms this batch path preserves those
two outputs, not independent stage-tensor correctness.

Three same-day, 20-step paired sequences measured batch totals of 47.825,
46.946 and 45.931 s (mean 46.901; range 45.931–47.825). Same-seed single
controls totaled 60.429, 57.145 and 60.012 s (mean 59.195). Batch mean wall time
was 20.8% lower in these three samples. Order was single→batch→single twice,
then batch→single→single once. All six batch/control PNG hashes matched exactly;
the individual timings and hashes are in the device benchmark record. This small
set is not randomized or statistically powered and is not a release performance
guarantee. Android battery API sampled 36.5°C before and 37.1°C after the two
new sequences; it does not provide an NPU-specific temperature. Archive SHA-256
remained `f479f3221fb90d31de1e695577f5aec9a5afb5fb7e076cfac40f00e039b22977`.
The runner still misses the owner's 3–5 second target and has no independent
CLIP/UNet/VAE stage-tensor oracle.

These checks reuse the same existing archive and do not close the owner's
3–5 second target. The original archive SHA-256 remained
f479f3221fb90d31de1e695577f5aec9a5afb5fb7e076cfac40f00e039b22977; no model
member was written to disk. Batch timing reports per-image UNet and decode/PNG
work plus cumulative batch time; CLIP, archive streaming, and context startup
are shared batch costs.

The 2026-11-07 device outputs are preserved under
/sdcard/Llms/ternux-v2-validation/: batch and single-image controls for both
seeds. The two hashes are
cf1cb7bbf4fa3e67dc9d82fc24d93201d103d2e3f552214a54749383ccd68ef2 (seed
20261014) and
8bf689f9c555357a1c7704fcbc330e95eaebf3e87c9a3fc075ea85adcac0a0f1 (seed
20261015). Host-side mocked batch tests also pass. On 2026-11-08, the full
`experiments/qnn-native` Python unittest set ran on the live Debian 13 guest with
NumPy 2.2.4: **9 tests passed**, including the mocked batch runner. The temporary
`python3-numpy` packages used for the run were removed afterward; this verifies
host-side test logic only, not accelerator inference or image correctness.

Run the host-side mocked batch tests in a Debian Python environment with NumPy:

~~~~bash
PYTHONPATH=experiments/qnn-native \
  python3 -m unittest -v test_sd15_qnn_image
~~~~

### Repeated image-generation soak (2026-10-14)

Using the checksum-verified helper from pinned-NDK workflow run
`38563223426`, I generated 25 consecutive 512×512 images with 20 steps each
from `/sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip`. All 25 completed. The
runner's exact `image_complete.total_seconds` was median 29.758 s, mean 31.116 s
(28.233–55.803 s). Its UNet HTP 20-step sum was median 15.962 s, mean 17.027 s
(15.869–41.594 s); one UNet step took 26.242 s, accounting for the slowest
image. CLIP prompt encoding is CPU work; UNet denoising and VAE decoding use
QNN HTP. These figures describe this mixed end-to-end route and cannot be
compared directly with CPU/GPU runs of a different model. One image was
visually reviewed and retained the coherent landscape plus the small cyan
artifact; the other 24 were not individually reviewed.

The batch monitor observed a 17m36s wall interval, including up to 10 s of
polling delay between generation processes. It sampled battery up to 41.9°C,
`quiet_therm` up to 47.9°C, and GPU-labelled thermal zones up to 64.2°C. No
NPU-specific thermal sensor was identified. The archive stayed at its original
path and its SHA-256 remained
`f479f3221fb90d31de1e695577f5aec9a5afb5fb7e076cfac40f00e039b22977`; model
members were streamed to sealed anonymous memfds and not copied to disk. All
25 output PNGs, `sd15-npu-soak-report-2026-10-14.json`, the run manifest, and
thermal samples are saved under `/sdcard/sdgen/`. Local raw runner logs and
images are under
`/home/sbj/npu-probe-2026-10-13/sd15-npu-soak-20261014-182316/`. This is a
single-device repeated workload, not general NPU stability or an independent
correctness qualification.

The run used the CI helper with `--serve-unet` and `--serve-decoder`, existing
local runtime dependencies, and the original model ZIP. Model members were
streamed to sealed anonymous memfds; no model copy was written. The saved run
manifest and PNG are local under `artifacts/verified/` and are not release
assets. Do not use the older helper artifact for this runner; it lacks the
persistent server modes. The original model ZIP remains in place.

### Performance follow-up

The same device has a separate Local Dream NPU observation at 512×512 and 20
steps: 5.7 s, versus this runner's 29.758 s median (about 5.2× longer). Model
and runtime differ, so this is a substantial optimization gap, not a controlled
A/B benchmark. Per-image `runner_seconds - unet_20step_seconds` has a 13.848 s
median; that includes CLIP, helper/context startup, VAE decode, and PNG output.
The Python runner makes separate unconditional and conditional UNet graph
requests per denoising step (40 serial requests per 20-step image); default
single-image mode starts fresh UNet/decoder helper processes for each image.
These are concrete profiling targets, but the cause of the gap remains unknown.
QNN HTP/DSP execution is
recorded in the helper logs; the performance gap does not by itself show a GPU
fallback. Profile startup, stage time, and CFG execution on-device before
changing the model path or making performance claims.

An instrumented three-image follow-up on 2026-10-14 completed in 30.797–31.122
s. The representative 30.797 s run separately measured 3.482 s for the complete
CPU CLIP stage, 7.275 s to stream, hash, and seal the 880,827,736-byte UNet ZIP
member into a memfd, 17.015 s across 40 serial HTP UNet requests, 1.209 s for
both helper startups, 0.791 s for decoder execution, and 0.044 s for PNG output.
The 59,945,848-byte decoder member took 0.477 s to acquire. Timings are from one
instrumented run, so small residuals from surrounding Python work and timer
boundaries are expected. This narrows the performance follow-up: repeated
per-image UNet archive streaming and the serial UNet requests both cost several
seconds. It does not establish why Local Dream is faster, and no optimization
has yet been qualified. The original model archive remained unchanged. On 2026-11-08, I also called the
same MNN 3.6.1 CPU model through its native Android helper from an anonymous
model FD, avoiding a Python MNN wheel. For `a cat`, its finite output repeated
exactly and had the same hidden-state SHA-256 above. Using that helper for the
positive and negative default prompts, the full 20-step QNN image runner again
produced the prior image hash `1a13957f5cb65132d98fc212756bdcf8d8b959d69feba84902a9314036764fc3`
in 34.21 s. This confirms repeatability for this model, seed, runtime and device;
it does not provide an independent UNet/VAE tensor oracle or qualify a faster
route. The generated image still has the previously recorded small cyan/black
water artifact. The original model archive remained unchanged. The
instrumented outputs and raw log are local under `/sdcard/Llms/ternux-profile-20261014-*.png`
and `/home/sbj/npu-probe-2026-10-13/sd15-profile-20261014-precise.log`.

The opt-in runner invocation after that handoff is:

```bash
PYTHONPATH=/absolute/scratch/mnn-and-numpy-packages \
  python3 experiments/qnn-native/sd15_qnn_image.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --helper /absolute/path/to/ternux-qnn-context-inspect \
  --runtime-dir /absolute/path/to/licensed/qnn-2.29-v73-runtime \
  --output /sdcard/Llms/ternux-npu-realistic-test-seed-20261014.png
```

The output path is create-only. The runner reports seed, steps, scheduler,
stage timings and hashes. This experimental QNN image path is not an installed
Ternux extension or a release capability.

The opt-in [`known_add.c`](known_add.c) diagnostic was built by the pinned
Android NDK workflow. [CI run 38411428947](https://github.com/soobujmiah/ternux/actions/runs/38411428947)
passed and its checksum-verified AArch64 artifact ran on Redmi Turbo 4 Pro /
SM8735 / Android 16 from Debian PRoot. It constructed a 64-element
UFIXED_POINT_16 `ElementWiseAdd` graph. Backend, device, context, graph,
three tensors, node, finalize, execute, and all handle cleanup returned 0.
Every output matched an independently calculated integer sum: 0 mismatches
of 64. Verbose QNN logs identify the V73 skeleton on `cdsp`, an active
transport session and completed graph execution. This is **verified
known-answer QNN HTP tensor computation through a PRoot-launched Bionic
process**. It does not prove the VAE/UNet outputs are numerically correct.

The first attempt returned QNN tensor status 7004 because the probe attached
APP_WRITE client buffers during tensor registration. HTP requires those
buffers to be null until graph execution. The corrected CI build registered
tensors first and then attached buffers. A matching licensed QNN 2.29
`libQnnHtpPrepare.so`, V73 stub and skel were used in isolated scratch,
extracted from the official runtime AAR. The Prepare file SHA-256 was
`3aff1dcffde399a41ac13ad6a933a49f67c0ef26df5acc876731884a7c735294`.
Neither it nor any Qualcomm runtime is in the CI artifact or Ternux repo.

After verifying the CI artifact with `sha256sum -c SHA256SUMS`, the bounded
reproduction from Debian PRoot is:

```bash
env -u LD_PRELOAD \
  LD_LIBRARY_PATH=/absolute/path/to/licensed/qnn-2.29-v73-runtime:/vendor/lib64:/vendor/lib64/egl:/system/lib64 \
  ADSP_LIBRARY_PATH=/absolute/path/to/licensed/qnn-2.29-v73-runtime \
  /system/bin/linker64 /absolute/path/to/ternux-qnn-known-add
```

An additional opt-in decoder preview accepts only the pinned VAE decoder
SHA-256. It executes the decoder twice for a quantized real-zero latent,
compares the raw tensors, returns the output through an anonymous FD, and
converts NCHW UFIXED_POINT_16 output to a PNG in Debian scratch. The output
file must be a new absolute path; the original ZIP stays in place. This
preview is a graph/output-transport check, not a known image oracle or a
Stable Diffusion text-to-image pipeline. [CI run 38412413332](https://github.com/soobujmiah/ternux/actions/runs/38412413332)
passed after a transient NDK-download unzip failure on its first attempt. The
checksum-verified artifact ran on SM8735: two decoder executions returned 0
and repeated exactly (raw FNV64 `d478b3703844afbe`). The anonymous output FD
carried 1,572,864 bytes. Debian rendered a 512x512 RGB PNG, 62,004 bytes,
SHA-256 `37e5cab392140b53b262bdbaf9c976adaee4e725789515115330eaa4424a54cf`.
A visual check found a mostly uniform muted image with edge variation, expected
for a zero-latent diagnostic but not independently checked against a reference.
The PNG and raw log remain in local scratch; no model member was extracted.

```bash
python3 experiments/qnn-native/archive_input.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --member vae_decoder.bin \
  --inspect-helper /absolute/path/to/ternux-qnn-context-inspect \
  --execute-decoder --output-png /absolute/scratch/path/decoder-zero.png \
  --runtime-dir /absolute/path/to/licensed/qnn-2.29-v73-runtime
```

An opt-in fixed-input UNet diagnostic uses only the pinned `unet.bin` member:
quantized real-zero sample and text embedding, integer timestep `999`, two
executions, and an exact repeat check. This is a bounded compute test; no
text prompt, scheduler, expected tensor or final image is involved.
[CI run 38413205585](https://github.com/soobujmiah/ternux/actions/runs/38413205585)
passed and its checksum-verified helper executed the UNet graph twice on the
physical SM8735. Both calls returned 0 with V73/CDSP logs and exact repeated
output FNV64 `43f9d6c70dc574c9`. Inputs were quantized real-zero sample
(raw code `34900`), quantized real-zero text embedding (raw code `30105`) and
INT32 timestep `999`. This verifies bounded UNet graph execution, not a
known-output UNet result or a prompt-driven generation.

```bash
python3 experiments/qnn-native/archive_input.py \
  --archive /sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip \
  --member unet.bin \
  --inspect-helper /absolute/path/to/ternux-qnn-context-inspect \
  --execute-unet \
  --runtime-dir /absolute/path/to/licensed/qnn-2.29-v73-runtime
```

A later CI artifact from [run 38410204285](https://github.com/soobujmiah/ternux/actions/runs/38410204285)
also re-ran the encoder with a quantized **real-value zero** input. The input
uses scale `3.05180438e-05`, offset `-32768`; raw code `32768` represents real
zero, while the earlier raw code `0` represents approximately `-1`. Two
real-zero executions matched bit-for-bit (`mean` FNV64
`deb8b84b57841ffd`, `std` `c9f7be81df56cb75`). A third run with raw code
zero reproduced the earlier `ae97b25a95bdac33` and `7fb11db45bb92b10`
hashes. The outputs differed between these two inputs. This verifies input
sensitivity and repeatability, not an independent VAE expected tensor. The
metadata probe now reports per-tensor scales and offsets for encoder, decoder
and UNet; see the device log for exact values.

1. Obtain an independent expected tensor for the exact fixed VAE input, verify
   output encoding/quantization, and compare numerical values. Then qualify
   decoder and UNet outputs against suitable independent references. Their
   fixed-input execution is already verified.
2. Prove a fixed-input, known-output VAE graph result with explicit HTP
   attribution and repeat cleanup. The current repeated-output probe is an
   execution gate, not a numerical-correctness gate.
3. Diagnose the noise-like image by comparing CLIP conditioning and each QNN
   UNet/VAE boundary with independent expected tensors; record input/output
   quantization and layout.
4. Investigate the localized cyan artifact; keep CPU, GPU and HTP attribution
   explicit in further fixed-prompt/seed/size runs.
5. Build portable pinned artifacts, inspect ABI/ELF/RUNPATH, validate licensing,
   then perform installed-artifact tests before any Ternux release.

## Source references

- [Qualcomm Android QNN runtime 2.29.0 AAR/POM](https://repo.maven.apache.org/maven2/com/qualcomm/qti/qnn-runtime/2.29.0/qnn-runtime-2.29.0.pom)
- [Qualcomm public QNN interface](https://docs.qualcomm.com/bundle/publicresource/topics/80-63442-10/api-rst_file_include_QNN_QnnInterface_h.html)
- [Qualcomm public API version types](https://docs.qualcomm.com/nav/home/api-rst_program_listing_file_include_QNN_QnnTypes_h.html?product=924033590759186372)
- [Local Dream source reference, fixed revision](https://github.com/xororz/local-dream/tree/647dc6f54b2859e4af59000746fde9c047627ff1)
- [Reference SD1.5 stage assignment](https://github.com/xororz/local-dream/blob/647dc6f54b2859e4af59000746fde9c047627ff1/app/src/main/cpp/src/PipelineSd15Npu.hpp)

The reference's current build requests QAIRT 2.50.0.260828; my vendor runtime
is 2.29.0. No equivalence or compatibility is assumed. No reference pipeline
code, proprietary libraries, firmware, headers, or weights are committed here.
