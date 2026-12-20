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
| Native GTK Manager | Local guest start/stop/restart, manager service and boot controls, graphics backend actions; client-surface metadata is now declared in the manager catalog. | The GTK client has not yet migrated to dynamic catalog-driven actions; not a complete guest install/uninstall wizard. |
| Browser Control Center | Loopback-only guest start/stop with state-bound plan, explicit confirmation, durable jobs and cancellation; read-only snapshot command discovery now derives from the central manager operation catalog. | Not a LAN or remote administration service; mutation routes are not yet fully routed through a shared typed dispatcher. |
| Unified manager operation catalog | Draft PR #435 adds client-surface metadata and catalog-derived read-only adapters. Draft PR #436 routes the existing CLI manager operations—including backup, SSH, cron, boot and display migration—through one fine-grained handler registry and typed argument/arity dispatcher. | The shared immutable plan/confirmation and durable job protocol, browser mutation adapter, GTK migration and Native Android adapter are still incomplete; this is not yet full MANAGER-013. |
| Manager socket | Optional supervised Unix-socket service with four read-only operations: status, guests, displays, capabilities; its allowlist now derives from the central manager operation catalog. | Transport remains separate and read-only, not a GUI transport. Termux:Boot integration is optional. |
| Backup, SSH and cron | Configuration backup/restore, loopback-only SSH service, one Ternux-owned backup cron job | Backup excludes guest root filesystems; cron is not a general-purpose scheduler. |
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
