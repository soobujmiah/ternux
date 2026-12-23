---
title: "Ternux current project direction"
description: "Current engineering priorities, evidence gaps and capability boundaries for Ternux."
lang: "en"
alt_url: "/bn/docs/project/PROJECT-ROADMAP.html"
---

## Current direction

Ternux is developed as a capability-led, rootless ARM64 Linux workstation for Android. The public product story should describe what users can do, what has been verified, and where the limits remain—not a numbered release or a promise about a future release.

The maintained baseline remains Debian, Ubuntu, Kali Linux and Alpine. The source also contains additional distribution recipes, desktop integrations, optional developer and creative workloads, local compute extensions, and management surfaces. Availability and qualification are not interchangeable; the [implementation status](IMPLEMENTATION-STATUS.html) is the current summary. See [all features](ALL-FEATURES.html) for the complete status index and [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) for the record of decisions behind it.

The next release is **Termux-only**: CLI, native GTK Manager, loopback browser Control Center and the manager daemon. The Native Android Workstation app is a separate initiative that follows this release, not part of it.

## Engineering priorities

1. **Keep the base workstation dependable.** Protect the pinned source installer, Termux host setup, resumable guest provisioning, Xfce lifecycle, audio, input, logs and safe recovery.
2. **Keep the four maintained desktop profiles honest.** Test clean installs and upgrades for Debian, Ubuntu, Kali Linux and Alpine; label other recipes as additional and unqualified until equivalent evidence exists.
3. **Preserve graphics correctness.** Detect the actual renderer, protect the Zink/Turnip package route from silent Mesa replacement, and keep VirGL and llvmpipe clearly distinguished.
4. **Publish repeatable workload evidence.** Record the device, model or scene, backend, run duration, temperature conditions, output validation and known limitations for AI and 3D results.
5. **Keep management operations bounded.** The CLI is the primary operational interface. GTK Manager, browser Control Center and the read-only manager socket each keep their own narrow scope and trust boundary.
6. **Keep optional workloads optional.** Large AI, media, graphics and development packages should not inflate the base desktop or silently access host resources.
7. **Maintain bilingual documentation and automated checks.** English and Bengali routes should describe the same capabilities and limitations, with matching navigation and examples.
8. **Polish the desktop experience before expanding it.** One theme (Green), a small set of meaningful wallpaper concepts, a window-fit service that holds up under real resize/rotate, and a Welcome Center that surfaces genuinely useful live state — all ahead of adding new surface area.

## Open qualification work

| Area | Current boundary | What would change the status |
| --- | --- | --- |
| Wider Android device coverage | Most real-device evidence is from one Redmi Turbo 4 Pro / SM8735 / Adreno 825 | Repeat clean installs, graphics checks, desktop lifecycle and bounded workloads across more SoCs and Android builds. |
| Hexagon HTP / QNN | Experimental research only; managed HTP extension is disabled | The public extension package needs its broker/launcher; operator coverage, numerical correctness, safe lifecycle, thermal control, reproducible packaging and independent clean-device tests remain open. |
| Stable Diffusion | Constrained CPU/Vulkan preview | Repeatable output validation across models, memory budgets, guest profiles and longer runs. |
| ADT from Xfce | Shared Termux/PRoot build-to-device path is validated; Xfce-originated workflow is not formally qualified | Validate the same build, signing, deploy and device verification flow from inside the guest desktop. |
| Native GTK Manager | Guest lifecycle, installation with software and password choices, service/boot, SSH, backups, scheduled jobs, diagnostics and an Operations page for every other manager operation | A run on the reference device. |
| Browser Control Center | Loopback-only; guest start/stop/restart with durable cancellable jobs, and every other manager operation except manager service control, confirmed before a change and stoppable where safe | A run on the reference device; remote/LAN access is not a target. |
| Termux package channel | Stable APT package channel unavailable | A future package route requires a reproducible build, signing, repository metadata, update/rollback tests and a separately verified publishing process. |

## Evidence before expansion

A feature should not be described as supported merely because a script, package, API or device library exists. The evidence ladder is:

- **Implemented:** source and a reachable command path exist.
- **Verified:** a bounded automated or manual test reaches the expected result.
- **Measured:** a named workload produces a recorded result with conditions and output validation.
- **Qualified:** the behavior is repeatable across the stated device/profile scope, including failure and recovery paths.
- **Experimental:** one or more qualification gates remain open.

See [benchmarks](../BENCHMARKS.html), [known limitations](KNOWN-LIMITATIONS.html), [service architecture](SERVICE-ARCHITECTURE.html), and the [capability implementation matrix](IMPLEMENTATION-STATUS.html).

## Planning archive

Exploratory architecture proposals and historical acceptance notes remain in the repository for engineering context. They are not the current product specification and do not promise a feature, package channel, release or device support.
