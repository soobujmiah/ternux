---
title: "Ternux implementation and capability status"
description: "Current source implementation, evidence boundaries, and support limitations for the Ternux Android Linux workstation."
lang: "en"
alt_url: "/bn/docs/project/IMPLEMENTATION-STATUS.html"
---

## Current implementation

This page describes the current Ternux source and the pinned source-installer path. It does not imply that every feature is qualified on every Android device. A capability being present in source, passing a focused test, and being measured on physical hardware are different evidence levels.

| Area | Current state | Boundary |
| --- | --- | --- |
| Host and runtime | Native ARM64 Termux host with managed PRoot Linux guests | No root, bootloader unlock, kernel patch, or hardware-virtualized VM. PRoot is not a security boundary. |
| Maintained desktop profiles | Debian, Ubuntu, Kali Linux, Alpine | Four maintained desktop recipes. Eleven additional named recipes are available to try but are not part of the same maintained/qualified baseline. Generic OCI images may be shell-only. |
| Desktop | Xfce through Termux:X11, PulseAudio routing, window-fit service, Bengali input in maintained recipes | Android background policy and vendor power management still apply. |
| Graphics | Zink/Freedreno/Turnip where supported; VirGL compatibility route; llvmpipe software fallback | Renderer is device- and guest-dependent; inspect <code>glxinfo -B</code> inside the active guest. |
| Development | Optional Git, Python, Node.js, compilers, editors, Android SDK/NDK tool workloads | ADT build-to-device is validated on the shared Termux/PRoot host; use from inside Xfce is not formally qualified. |
| Blender and 3D | Optional Blender EEVEE Next, headless render helpers, MPFB2 character workflow, local Blender GPU MCP | Published performance is bounded to named scenes and the reference device. Cycles GPU is not established. |
| Local LLM | Managed llama.cpp CPU and Adreno Vulkan extension; user-supplied GGUF weights | Measured Vulkan results are workload/device-specific. |
| Image generation | Stable Diffusion CPU/Vulkan extension preview | One bounded successful output record; not general model or image-quality qualification. |
| Hexagon HTP / QNN | Research tooling and local artifacts only | The public extension package lacks its broker/launcher, so managed HTP installation is disabled. Operator coverage, numerical correctness and thermal qualification remain open; do not call it supported NPU acceleration. |
| Native GTK Manager | `tx gui`: guest lifecycle and install wizard, manager service, boot, SSH, backups, scheduled jobs, backend and diagnostics; the Operations page holds every other manager operation. | Not yet run on the reference device in this form. |
| Terminal UI | `tx tui`: the same operations in the terminal, without X11 or a browser, in eight tabs that load in the background. | Checked in a PTY, not on the reference device. |
| Termux desktop programs | `tx app` and `tx install`: a browser, Synaptic and 39 other programs from Termux's own repositories. | Not yet installed on the reference device through Ternux. Some do not exist for 32-bit processors. |
| Browser Control Center | `tx web`: guest start/stop/restart with a state-bound plan, confirmation, durable jobs and cancellation; every other manager operation is listed and confirmed before a change. | Loopback only. Cannot start or stop the manager service. Runs other than guest start/stop/restart are tracked in memory. |
| Unified manager operation catalog | 89 operations in one registry with access class, argument kind and allowed clients. The GTK, terminal and browser clients share one table of them, which CI checks against the registry. | The Native Android adapter is deferred. `uninstall`, passwords, microphone, camera and interactive shells are CLI-only. |
| Manager socket | Optional supervised Unix-socket service with four read-only operations: status, guests, displays, capabilities; its allowlist now derives from the central manager operation catalog. | Transport remains separate and read-only, not a GUI transport. Termux:Boot integration is optional. |
| Backup, SSH and cron | Configuration backup/restore, loopback-only SSH service, scheduled backup, health-check, update-check and approved script jobs with run-now, cancel, preview and history | Backup excludes guest root filesystems. The scheduler's newest parts have not run on the reference device. |
| Android integration | Audio routing, Termux:API still-photo capture, shared storage when permission is granted | Camera is not a live webcam stream. One-off guest commands can disable shared-storage mounting. |
| Installer and package channel | Pinned source installer is the documented route | The stable Termux APT package channel is unavailable; <code>pkg install ternux</code> is not a working install path. |

## Evidence and device scope

The published benchmark and device-verification record is concentrated on a configured Redmi Turbo 4 Pro / SM8735 / Adreno 825 running Android 16. It includes real-device desktop, guest, graphics, audio and bounded workload checks. It is not a compatibility guarantee for every Android phone or SoC.

- [Benchmark methods and results](../BENCHMARKS.html)
- [Device verification history](https://github.com/soobujmiah/ternux/blob/main/docs/audit/DEVICE-VERIFICATION.md)
- [Feature and qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md)
- [Service architecture](SERVICE-ARCHITECTURE.html)
- [Known limitations](KNOWN-LIMITATIONS.html)

## Installation status

The current documented installation path uses an immutable source snapshot. Install Termux and Termux:X11 from compatible sources, check the device requirements, then follow the [installation guide](../INSTALLATION.html). Do not use an old APT package command or an unpinned script copied from a mutable branch.

## How to read the labels

- **Implemented:** the code and command path exist.
- **Verified:** a bounded test reached its expected result.
- **Measured:** a named workload produced a recorded result with device and conditions.
- **Optional:** the user selects or installs it separately.
- **Preview / experimental:** important qualification gates remain open.
- **Device-dependent:** support depends on the Android build, SoC, GPU, guest packages or vendor policy.

The [current project direction](PROJECT-ROADMAP.html) tracks engineering priorities without treating a version number as a capability statement.
