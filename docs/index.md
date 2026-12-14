---
title: "Ternux documentation"
description: "A task-oriented guide to installing, operating, understanding, and verifying the Ternux Android Linux workstation."
lang: "en"
alt_url: "/bn/docs/"
---

Ternux documentation is arranged around the questions you need to answer: how to get started, how to use the workstation, what you can add, how the platform works, and what the evidence actually establishes.

> **Current distribution route:** the stable Termux APT channel is unavailable. The command `pkg install ternux` is not a supported installation route. Follow the pinned source installer in the [Quick start](QUICK-START.html) or [Installation guide](INSTALLATION.html). Ternux v3.0.0 is published as a pre-release; see [release status](project/RELEASE-STATUS.html).

## 01 — Start with the workstation

| Your goal | Start here |
|---|---|
| Install the recommended Debian desktop | [Quick start](QUICK-START.html) |
| Compare guest profiles and installer options | [Installation guide](INSTALLATION.html) |
| Install manually and inspect each command | [Manual installation](MANUAL.html) |
| Check prerequisites, compatibility, and common questions | [FAQ](FAQ.html) |
| Understand why the package channel is unavailable | [Termux package status](TERMUX-APT.html) |

**Maintained desktop profiles:** Debian, Ubuntu, Kali Linux, Alpine. Debian is the recommended starting point. The repository also contains 11 additional profiles/recipes, bringing the inventory to 15 named profiles; these additional recipes are not part of the four-profile maintained desktop baseline and do not share the same qualification status. Consult the [feature and qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md).

## 02 — Use and manage your environment

<div class="doc-grid">
<a class="doc-card" href="USAGE.html"><span class="doc-card__icon">01</span><strong>Daily use</strong><span>Start and stop desktops, switch guests, manage files, and use the phone display.</span></a>
<a class="doc-card" href="CLI.html"><span class="doc-card__icon">02</span><strong>CLI reference</strong><span>Commands, aliases, options, exit behavior, and machine-readable output.</span></a>
<a class="doc-card" href="CONFIGURATION.html"><span class="doc-card__icon">03</span><strong>Configuration</strong><span>Environment variables, audio, fonts, locale, storage, and graphics selection.</span></a>
<a class="doc-card" href="TROUBLESHOOTING.html"><span class="doc-card__icon">04</span><strong>Troubleshooting</strong><span>Diagnose failures, inspect logs, run safe repair, and protect guest data.</span></a>
</div>

## 03 — Extend the workstation

<div class="doc-grid">
<a class="doc-card" href="WORKLOADS.html"><span class="doc-card__icon">DEV</span><strong>Development and software workloads</strong><span>Optional toolchains, Android SDK/NDK utilities, media tools, and desktop software.</span></a>
<a class="doc-card" href="GRAPHICS-PERSISTENCE.html"><span class="doc-card__icon">GPU</span><strong>Graphics persistence</strong><span>Understand Mesa, Zink/Turnip, VirGL, and driver persistence after updates.</span></a>
<a class="doc-card" href="BLENDER-MCP.html"><span class="doc-card__icon">3D</span><strong>Blender GPU MCP</strong><span>Use the documented headless rendering route and inspect its evidence.</span></a>
<a class="doc-card" href="ACCELERATOR-RELEASE-PLAN.html"><span class="doc-card__icon">AI</span><strong>AI and accelerator status</strong><span>Separate optional CPU/Vulkan workloads, preview image generation, and experimental HTP/QNN.</span></a>
</div>

## 04 — Understand the platform

<div class="doc-grid">
<a class="doc-card" href="ARCHITECTURE.html"><span class="doc-card__icon">SYS</span><strong>System architecture</strong><span>Host/guest boundaries, PRoot, display, audio, storage, and graphics routes.</span></a>
<a class="doc-card" href="V3-ARCHITECTURE.html"><span class="doc-card__icon">V3</span><strong>V3 architecture</strong><span>Current design direction, component boundaries, and migration constraints.</span></a>
<a class="doc-card" href="next/README.html"><span class="doc-card__icon">NEXT</span><strong>Next-version plans</strong><span>Proposals and designed architecture—not a list of shipped features.</span></a>
<a class="doc-card" href="ANDROID-PHANTOM-PROCESS.html"><span class="doc-card__icon">OS</span><strong>Android background limits</strong><span>Understand vendor scheduling, process lifetime, and foreground behavior.</span></a>
</div>

<div class="doc-grid">
<a class="doc-card" href="ORIGIN.html"><span class="doc-card__icon">STORY</span><strong>Origin story</strong><span>The mobile-only workflow that led to Ternux and the separate ADT project.</span></a>
<a class="doc-card" href="project/PROJECT-ROADMAP.html"><span class="doc-card__icon">PLAN</span><strong>Project roadmap</strong><span>Current implementation status, open work, and the next milestones.</span></a>
<a class="doc-card" href="project/RELEASE-STATUS.html"><span class="doc-card__icon">REL</span><strong>Release status</strong><span>What is published, what remains pre-release, and the package-channel state.</span></a>
</div>

## 05 — Evidence, status, and project history

- [Benchmarks and evidence](BENCHMARKS.html) — measurements, device context, reproduction steps, and caveats.
- [Feature and qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md) — what is implemented, partially verified, experimental, planned, or unsupported.
- [Current project roadmap](project/PROJECT-ROADMAP.html) and [release status](project/RELEASE-STATUS.html) — source, package, and release state kept distinct.
- [Origin story](ORIGIN.html) — the mobile-only workflow behind Ternux and the separate ADT project.
- [Changelog](../CHANGELOG.html) and [contributing guide](../CONTRIBUTING.html) — project history and ways to contribute.

## Read status labels carefully

- **Maintained profile** means a named desktop setup has an actively maintained recipe; it does not imply universal device certification.
- **Optional** means the workload is installed separately from the base workstation.
- **Preview** means the path has limited evidence and is not a general-purpose guarantee.
- **Experimental** means correctness, compatibility, or performance gates remain open.
- **Planned** means design or roadmap material only; it is not shipped functionality.

For reproducible bugs and documentation gaps, use the [GitHub issue templates](https://github.com/soobujmiah/ternux/issues/new/choose). For security reports, follow the [security policy](https://github.com/soobujmiah/ternux/security/policy).
