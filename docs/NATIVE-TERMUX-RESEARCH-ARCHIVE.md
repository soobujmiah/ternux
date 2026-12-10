---
title: "Native Termux research archive (from ternuxx)"
description: "Dated device-level Vulkan/GPU research findings folded forward from the retired soobujmiah/ternuxx project."
lang: "en"
alt_url: "/bn/docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.html"
---

## Native Termux research archive (from ternuxx)

This file preserves device-level research findings from `soobujmiah/ternuxx`
("Native Termux desktop — no PRoot required"), a separate, independent project
that the owner retired on 2026-12-09 after folding its ternux-relevant findings
in here. Ternuxx's own architecture, product vision, phase tracking, and
process/CI docs are not reproduced — they describe ternuxx's product, not
ternux's. What follows is empirical device evidence, gathered on the same
class of hardware ternux targets (Redmi Turbo 4 Pro, Adreno 825 / SM8735,
Android 16), that was not already present in ternux's own docs. Treat it as a
dated research snapshot from a sibling project, not independently re-verified
by ternux.

## Native (non-PRoot) Vulkan is rejected on this hardware

Ternuxx's read-only native Termux `vulkaninfo --summary` (not inside any
PRoot guest) failed on Adreno 825 / SM8735 with `mesa-vulkan-icd-freedreno`
26.2.4:

```text
TU: error: .../tu_device.cc:1686: device (chip_id = 44030000, gpu_id = 6830)
is unsupported (VK_ERROR_INCOMPATIBLE_DRIVER)
```

A later live OpenGL follow-up confirmed the native Termux:X11 desktop itself
renders with `llvmpipe (LLVM 21.1.8, 128 bits)`, `Accelerated: no` — i.e.
software-only. This matches ternux's own observation in
`docs/GRAPHICS-PERSISTENCE.md` that the Termux host Vulkan probe fails the
same way, while the Debian PRoot guest enumerates Adreno 825 through Turnip.
Two independent projects on the same device class reached the same result:
**native Termux Vulkan is not usable on this hardware; the PRoot Zink/Turnip
guest route is the one that works.** This reinforces ternux's existing
architecture choice rather than suggesting a change.

## Nested Xephyr (`:2`) lacks DRI3 — GLX fails, Vulkan still works

Repeated ternuxx device checks on nested PRoot GUI sessions (Xephyr display
`:2`) found a consistent split: Vulkan draw calls and the audio endpoint pass,
but GLX initialization fails with `couldn't find RGB GLX visual or fbconfig`
because the nested Xephyr server has no DRI3. The same guest's **standalone**
(`:0`) or **Native-handoff** (`:1`) display, by contrast, passes full
Zink/Turnip GLX draws. This was reproduced across Debian and Ubuntu guests
and multiple XFCE sessions. If ternux offers or extends a nested/Xephyr
display mode, expect GLX-dependent apps to fail there specifically — it is
an Xephyr limitation, not a guest Mesa/driver problem, and switching
rendering environment variables does not fix it.

## NPU (Hexagon HTP) thermal launch gate on this device class

Ternuxx instrumented an empirical pre-launch thermal gate for its
experimental SM8735 HTP backend (distinct from ternux's own HTP/HVX
correctness work in `ACCELERATOR-RELEASE-PLAN.md`): CPU must be below 40°C
and HTP below 40°C (Vulkan: 45°C; separate GPU/HTP launch ceilings 50°C/40°C
in another pass) before starting inference. On this device, repeated
preflight samples through 2026-10-30 almost always failed the gate —
observed CPU/HTP readings commonly sat in the 41–54°C range even at rest,
and passive cooling from 52.8°C only reached 41.2°C after 79 minutes. This is
useful corroborating evidence if ternux does further HTP/accelerator thermal
work on the same hardware: expect the device to run warm enough that a
conservative thermal gate will reject most casual-use-time launch attempts,
not just sustained-load ones.

## Android thermal status is not reachable from a Termux process

A direct check found no usable Android thermal-status bridge from Native
Termux: `termux-thermal-status` and `dumpsys` were unavailable, and the NDK
`AThermal_*` calls could not link/dlopen the needed system libraries
(`libandroid.so`, `libbinder_ndk.so`) from the Termux app's linker namespace.
`termux-battery-status` exposes battery data only, not thermal headroom. Any
future ternux thermal automation would need a separate Android-side bridge
(companion app or similar) — this is not available via plain Termux APIs on
this Android version, regardless of PRoot vs. native context.

## Native Blender (no PRoot) — KGSL render artifacts, not production-ready

Ternuxx ran Blender 4.5 directly in native Termux (no PRoot) against the
experimental `kgsl-freedreno` driver path, as a point of comparison to
ternux's own PRoot Zink/Turnip Blender route (`docs/BLENDER-MCP.md`). A
single-frame EEVEE Next render succeeded enough to identify
`Vendor: freedreno`, `Renderer: Adreno (TM) 825`, but the output had severe
repeated black/colored tile artifacts and missing scene elements — not
usable for a full animation render. This is a negative result for the native
path specifically; it does not bear on ternux's PRoot-based Blender route,
and is recorded here only so the native alternative isn't re-explored from
scratch later without knowing it was already tried and rejected.

## Wine/Hangover — research only, not implemented anywhere

Neither ternuxx nor ternux implements Wine/Hangover. Ternuxx's research
(not previously in ternux's docs) found Termux:X11-repo candidates
`hangover`, `hangover-wine`, `hangover-libarm64ecfex`, `hangover-libwow64fex`,
`hangover-wowbox64` at version 11.16 (older 10.0-1 in TUR), all uninstalled
at check time. Hangover upstream requires Vulkan 1.3+ for its DXVK (x86/x86-64
Windows app) path. Since native Vulkan is rejected on this device (see above),
native DXVK is unverified/unavailable there; the PRoot Zink/Turnip route is a
separate, untested question for Wine specifically (Ternuxx did not test Wine
inside a PRoot guest). Official Termux package issues reported version-specific
x86/x86-64 launch and update failures for this package — risk signals, not
proof the current candidate is broken. If ternux ever considers Wine support,
start here rather than re-researching package availability from zero.

## NPU/NNAPI runtime research leads (background, not new capability)

Confirms Android NNAPI was deprecated in Android 15 and should not be a new
foundation. Documents two runtime candidates beyond the llama.cpp
Hexagon/HVX path ternux has already implemented and tested: Google's LiteRT
Qualcomm NPU delegate (itself NNAPI-backed, so same deprecation caveat) and
Qualcomm's own QAIRT/QNN AI Engine Direct runtime. Neither was shown to be
callable from a Termux shell or PRoot guest — these remain unverified leads,
not working paths. Two upstream llama.cpp issues are flagged as risk signals
for Hexagon/HTP sessions on Snapdragon devices: [#27677](https://github.com/ggml-org/llama.cpp/issues/27677)
(session failure under a particular Termux `LD_LIBRARY_PATH`) and
[#25876](https://github.com/ggml-org/llama.cpp/issues/25876) (HTP operation
correctness bug on a different device). Ternux's own HTP work has already
gone further (HVX/HMX/flash-attention empirical results), so these are only
useful as external risk pointers, not a capability upgrade.

---
*Archived 2026-12-09 from `soobujmiah/ternuxx` prior to its retirement. Source: ternuxx `docs/PROOT-GPU.md`, `RESEARCH.md`, `WINE-NATIVE.md`, `BLENDER-NATIVE-ANIMATION-PIPELINE.md`, `CURRENT_STATE.md`, and `PHASE-STATUS.md` (P12 evidence).*
