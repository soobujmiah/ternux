---
title: "Ternux documentation"
description: "A task-oriented guide to installing, operating, understanding and verifying the Ternux Android Linux workstation."
lang: "en"
alt_url: "/bn/docs/"
---

Ternux documentation is arranged around the questions you need to answer: how to get started, how to use the workstation, what you can add, how the platform works, and what the evidence actually establishes.

> **Current installation route:** the stable Termux APT channel is unavailable. The command <code>pkg install ternux</code> is not a supported installation route. Follow the pinned source installer in the [Quick start](QUICK-START.html) or [Installation guide](INSTALLATION.html). The current product overview is the [capability map](../capabilities/).

**Maintained desktop profiles:** Debian, Ubuntu, Kali Linux and Alpine. Debian is the recommended starting point. The repository also contains eleven additional named profiles/recipes; these are not part of the four-profile maintained desktop baseline and do not share the same qualification status. Consult the [feature and qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md).

## 01 — Start with the workstation

| Your goal | Start here |
|---|---|
| Install the recommended Debian desktop | [Quick start](QUICK-START.html) |
| Compare guest profiles and installer options | [Installation guide](INSTALLATION.html) |
| Install manually and inspect each command | [Manual installation](MANUAL.html) |
| Check prerequisites, compatibility and common questions | [FAQ](FAQ.html) |
| Understand why the package channel is unavailable | [Termux package status](TERMUX-APT.html) |

## 02 — Use and manage your environment

<div class="doc-grid">
<a class="doc-card" href="USAGE.html"><span class="doc-card__icon">01</span><strong>Daily use</strong><span>Start and stop desktops, switch guests, manage files and use the phone display.</span></a>
<a class="doc-card" href="CLI.html"><span class="doc-card__icon">02</span><strong>CLI reference</strong><span>Commands, aliases, options, exit behavior and machine-readable output.</span></a>
<a class="doc-card" href="CONFIGURATION.html"><span class="doc-card__icon">03</span><strong>Configuration</strong><span>Environment variables, audio, fonts, locale, storage and graphics selection.</span></a>
<a class="doc-card" href="TROUBLESHOOTING.html"><span class="doc-card__icon">04</span><strong>Troubleshooting</strong><span>Diagnose failures, inspect logs, run safe repair and protect guest data.</span></a>
</div>

## 03 — Extend the workstation

<div class="doc-grid">
<a class="doc-card" href="WORKLOADS.html"><span class="doc-card__icon">DEV</span><strong>Development and software workloads</strong><span>Optional toolchains, Android SDK/NDK utilities, media tools and desktop software.</span></a>
<a class="doc-card" href="GRAPHICS-PERSISTENCE.html"><span class="doc-card__icon">GPU</span><strong>Graphics persistence</strong><span>Understand Mesa, Zink/Turnip, VirGL and driver persistence after updates.</span></a>
<a class="doc-card" href="BLENDER-MCP.html"><span class="doc-card__icon">3D</span><strong>Blender GPU MCP</strong><span>Use the documented headless rendering route and inspect its evidence.</span></a>
<a class="doc-card" href="ACCELERATOR-RELEASE-PLAN.html"><span class="doc-card__icon">AI</span><strong>AI and accelerator qualification</strong><span>Separate optional CPU/Vulkan workloads, preview image generation and experimental HTP/QNN.</span></a>
</div>

## 04 — Understand the platform

<div class="doc-grid">
<a class="doc-card" href="ARCHITECTURE.html"><span class="doc-card__icon">SYS</span><strong>System architecture</strong><span>Host/guest boundaries, PRoot, display, audio, storage and graphics routes.</span></a>
<a class="doc-card" href="project/SERVICE-ARCHITECTURE.html"><span class="doc-card__icon">OPS</span><strong>Service architecture</strong><span>Manager daemon, GTK Manager, loopback Control Center and bounded operations.</span></a>
<a class="doc-card" href="../capabilities/"><span class="doc-card__icon">MAP</span><strong>Capability map</strong><span>What is implemented, optional, measured, limited or experimental today.</span></a>
<a class="doc-card" href="ANDROID-PHANTOM-PROCESS.html"><span class="doc-card__icon">OS</span><strong>Android background limits</strong><span>Understand vendor scheduling, process lifetime and foreground behavior.</span></a>
</div>

## 05 — Project and evidence

<div class="doc-grid">
<a class="doc-card" href="ORIGIN.html"><span class="doc-card__icon">STORY</span><strong>Origin story</strong><span>The mobile-only workflow that led to Ternux and the separate ADT project.</span></a>
<a class="doc-card" href="project/IMPLEMENTATION-STATUS.html"><span class="doc-card__icon">STATE</span><strong>Implementation status</strong><span>Current source capabilities, support scope and qualification boundaries.</span></a>
<a class="doc-card" href="project/KNOWN-LIMITATIONS.html"><span class="doc-card__icon">LIMIT</span><strong>Known limitations</strong><span>Device, graphics, workload, storage and Android policy boundaries.</span></a>
<a class="doc-card" href="BENCHMARKS.html"><span class="doc-card__icon">DATA</span><strong>Benchmarks and evidence</strong><span>Measured results, device context, test methods and explicit limitations.</span></a>
</div>

The repository retains historical release records and exploratory engineering proposals for provenance. They are not the current product specification. Use the capability map and implementation status for current behavior.
