---
title: "Native Android Workstation — Architecture and Delivery Plan"
description: "Owner-approved Native Android Workstation initiative included in the Ternux v3.1.0 delivery scope."
lang: "en"
alt_url: "/bn/docs/next/native-android-workstation/PLAN.html"
---

## Native Android Workstation — Architecture and Delivery Plan

**Status: OWNER-APPROVED FOR v3.1.0 — staged implementation scope; this proposal remains Draft pending review.**

**Owner scope amendment (2026-12-20):** The Native Android Workstation initiative represented by this PR is explicitly included in Ternux v3.1.0. The former post-v3-stable sequencing gate is superseded. Work must proceed through the v3.1.0 execution plan, with the Unified Typed Management API (MANAGER-013), security model, and existing Termux/PRoot preservation as prerequisites. This proposal is not permission to bypass review, merge this PR, replace Termux, migrate or delete user data, install heavyweight runtimes, or change existing environments. Deliver in small, reviewable slices and require owner approval for destructive or externally exposed operations.

This is the durable record of the owner's decisions and technical discussion. It records approved v3.1.0 scope and architecture intent, but is not evidence that any feature is implemented, qualified, or shipped, and is not permission to modify existing installations.

## 1. Product goal

Evolve Ternux from a Termux/PRoot-hosted Linux desktop into a **Mobile Workstation Platform managed primarily by a native Android application**. The phone should serve as a personal computer, multi-distro development workstation, local AI and multimodal inference machine, home server/development host, and automation platform. Routine operation must not require Linux command knowledge.

The native app is the main entry point and control plane. A polished graphical Dashboard is the default interface. An integrated Terminal is available for shells, CLI, scripts, SSH and TUI applications. Neither interface requires the other to be open. All displayed state must be truthful and evidence-backed.

## 2. Scope boundaries and sequencing

1. This initiative is part of v3.1.0 and must be reconciled with the v3.1.0 requirements tracker and execution plan.
2. This proposal remains a separate Draft PR until its scope and architecture are reviewed; its former post-stable gate is no longer applicable.
3. Start with repository/source audit, ADRs, threat model, compatibility matrix and bounded prototypes. The shared typed Management API is a prerequisite for UI integration.
4. Preserve current Termux and Debian/Ubuntu/Kali/Alpine PRoot environments. Do not replace Termux, migrate data, install heavyweight runtimes, or modify existing user environments without a reviewed migration plan and explicit approval.
5. Preserve Debian, Ubuntu, Kali and Alpine PRoot environments and all user data. No silent reinstall, overwrite, deletion or migration. Migration must be opt-in, reversible and verified.
6. Termux independence is a long-term goal, not a big-bang replacement. Existing Termux/PRoot adapters remain until a replacement is proven and migration is approved.
7. Android/OEM/kernel/PRoot/GPU/NPU/codec/runtime differences require capability detection and per-device qualification. Never promise universal support.

## 3. Native app experience

### 3.1 Graphical Dashboard

Main areas: Dashboard/Control Center; Workspaces/Distributions; Desktop/Display; Terminal; Software Center; AI Center; Hosting/Services; Automation Lab; System Monitor; Storage/Backups; Network/Remote Access; Security/Permissions; Logs/Diagnostics/Recovery; Settings/Profiles/Extensions.

Visual direction is black/dark with crimson accents, high contrast, readable typography, consistent icons, careful spacing and restrained motion. Support phone, landscape and external displays, lazy loading, preserved navigation state, reduced motion, scalable text, TalkBack, keyboard navigation and visible focus. Avoid idle polling and unnecessary animation.

Routine operations—start a workspace, install a runtime, select a model, start a website, view logs or schedule a job—must be available graphically without requiring a command.

### 3.2 Integrated Terminal

Terminal is an optional, first-class area inside the native app. It is not the Dashboard, and the Dashboard must not become a terminal wrapper.

It provides Native Ternux CLI (ternux and tx), per-distro Linux shells, multiple tabs/sessions, distro selection, session persistence/reconnect, TUI apps, scripts, SSH/SFTP, environment inspection, logs, copy/paste, scrollback, search, font scaling, shortcuts, external keyboard and soft-keyboard handling. Show active distro, shell, user and working directory. Provide a plain terminal fallback if advanced rendering is unavailable.

It is an app-hosted terminal emulator connected to shell/process adapters. Native graphical management must work without it. Native CLI also needs scriptable JSON output, stable exit codes and non-interactive operation. A Linux shell is a separate workspace capability, not the Android app's own shell.

### 3.3 State and jobs

Represent states such as Not Installed, Installing, Installed, Configured, Stopped, Starting, Running, Stopping, Degraded, Failed, Unsupported, Partially Supported and Not Yet Tested.

Absent components remain visible in Software Center with purpose, source, license, size, dependencies, RAM/storage, permissions and compatibility. Management actions stay unavailable until installation succeeds. A config file alone does not mean a service is running.

Long operations return durable job IDs, phases, progress, logs, results and cancellation state. Dashboard, Terminal, API and automation observe the same job. Destructive actions preview exact targets, data ownership and rollback.

## 4. Target architecture and ownership

The target layers are:

1. **Native Android App:** Dashboard, Terminal, Software Center, AI Center, settings and monitoring.
2. **Android Integration Layer:** Storage Access Framework, URI grants, foreground service, boot receiver, notifications, audio, camera/microphone, input, display, network, battery and thermal integration.
3. **Ternux Platform Core:** versioned API, state store, registries, event bus, durable job queue, authorization, policy, runtime supervisor, workspace adapters, display manager, package adapters, AI manager, scheduler, hosting manager, security, monitoring, diagnostics, backup and extension SDK.
4. **Execution adapters:** native Android workloads, existing Termux host during transition, and Linux workspace adapters for Debian/Ubuntu/Kali/Alpine.

Rules:
- One versioned Ternux Management API is shared by Android UI, CLI, Terminal, Linux clients, automation, optional Web UI and MCP.
- UI calls typed operations; it does not directly mutate system files or accept arbitrary shell strings.
- Core owns state, policy, authorization and job records; adapters own platform-specific execution.
- UI lifecycle is separate from runtime lifecycle. Closing Dashboard must not stop a selected server, AI job or scheduled task.
- One guest or UI crash must not terminate unrelated guests/services.
- Use stable IDs and schema versions, not mutable labels or ports, as identity.
- APIs are local by default. Remote access requires explicit authenticated, scoped setup.

Do not freeze a language/framework by preference. After V3, compare Kotlin, Rust, C/C++ and combinations for Android lifecycle, safe process control, JNI/FFI, maintainability, performance, tests and library maturity. Kotlin UI/lifecycle with an isolated native core is a candidate, not a decision. Prototype and record an ADR. Evaluate transactional storage for registries/jobs and Android-backed secure storage for secrets.

## 5. Hybrid storage and Linux workspaces

Use **Hybrid Storage**:
- Preserve current Termux/PRoot data and paths.
- Allow app-managed storage for new native components.
- Let users select one or more model, project, media, backup and artifact folders.
- Use Android Storage Access Framework grants and persist only permissions Android actually grants.
- Show read/write status, offline/removable availability and suitability for large random-access model files.
- Never assume an Android URI is a normal Linux path. Use a broker or explicit file handoff where PRoot cannot access it.
- Model discovery is read-only. Import/copy/move is explicit and checks free space, integrity and rollback.
- Support approved migration/export with manifests, hashes, resumability and restore verification.

The user chooses model folders. A suggested default is acceptable; a forced path is not. Support multiple model roots and one configurable default. Model weights, runtime installation and converted artifacts have separate ownership. Compatible runtimes can reference the same model without duplicate copies.

Preserve Debian, Ubuntu, Kali and Alpine PRoot as first-class workspace adapters. Each workspace has stable ID, distro/profile, rootfs and home ownership, package adapter, mounts/grants, shell, desktop session, resource policy, lifecycle, logs and backup state. Provide install/update/start/stop/restart/shell/package/storage/health/backup/restore/safe uninstall.

Do not assume PRoot provides systemd, kernel namespaces, cgroups, privileged networking, kernel modules, DRM/KMS or Docker-compatible behavior. Detect each capability and label Supported, Limited, Unsupported or Not tested with evidence.

## 6. Runtime supervision

A supervisor owns process trees, process identity, startup order, dependencies, restart policy, health checks, timeouts, cancellation, shutdown and crash recovery. Distinguish Android app, Android foreground service, Ternux core, Linux runtime/workspace, desktop/display session and individual server/AI/automation processes.

Never report Running from a stale PID file. Use process identity checks and bounded health probes. Reconcile durable state after crashes, avoid restart loops, and preserve logs. Stopping the Desktop must not automatically stop Linux runtime or background services.

## 7. AI and multimodal platform

AI is an optional but first-class subsystem: a **Native AI Runtime and Model Management Platform**, not one bundled model or one Linux package. CPU, GPU and NPU are used only where a specific runtime/model/device combination supports them.

### 7.1 One Model Registry, all clients

User selects a model and storage location once. Registry metadata includes model ID, task, format, architecture, quantization, source, license, digest, file locations, size, tokenizer/processor, compatible runtimes/backends, constraints, conversion artifacts and evidence.

Dashboard, CLI, PRoot, Desktop GUI, Cron, API and MCP all use the same registry and Runtime Manager. A model started in Dashboard can be inspected/stopped from CLI; Cron calls the same model service; PRoot apps use a scoped local API. No independent per-interface model configuration.

Discovery is read-only. Import, move, conversion, deletion and cleanup are explicit. Removing a runtime must not delete user model files. Removing a model previews dependent jobs and artifacts.

### 7.2 Model task families

The extensible catalog covers text generation/chat/reasoning/translation/classification; embeddings/reranking/retrieval; image generation/editing/inpainting/upscaling/understanding; OCR/document extraction; speech-to-text/transcription/audio classification; text-to-speech/voice synthesis/audio generation; music and sound generation where models/licenses permit; video understanding/frame analysis/summarization/generation where feasible; and multimodal text/image/audio/video.

These are catalog categories and research targets, not a claim that every model can run on the phone. Video and diffusion may need substantial RAM, storage, time and thermal headroom.

### 7.3 Runtime ecosystem

Do not hard-code one runtime. Define an adapter contract and catalog to add, version, test, update and remove runtimes. Evaluate compatibility—not assume it—for llama.cpp/GGUF, Ollama, Stable Diffusion-compatible engines, ONNX Runtime and verified execution providers, Qualcomm QNN/QAIRT, Android-native AI APIs such as NNAPI, MNN, TFLite/LiteRT, MediaPipe and custom L.AI components after audit.

Each adapter declares tasks, model formats, quantization, backends, OS/API, ABI, dependencies, permissions, resource needs, conversion, lifecycle, cancellation, logs, update/rollback and uninstall ownership. Runtime installation is optional; base installation stays lean.

### 7.4 CPU, GPU and NPU

Detection, initialization, execution, correctness, benchmarking and qualification are separate states.
- CPU is the compatibility baseline.
- GPU routes may include Vulkan and verified Android/Qualcomm paths. Adreno/Mesa/Turnip/Zink graphics evidence does not automatically prove AI compute support.
- NPU routes may use QNN/QAIRT or other supported backends. Android app access to NPU does not imply direct NPU access from PRoot Linux.
- Use capability probes and operation tests, not device-name heuristics.
- Allow explicit backend choice where valid and documented automatic selection. A failed accelerator may fall back only to a declared compatible backend and must report the actual backend.
- Record driver/runtime, device/backend, model digest, input/task, correctness, memory, latency/throughput, thermal context and failure logs.
- Provide job queues, priorities, concurrency limits, pause/cancel and thermal/battery policies to protect shared memory and Desktop responsiveness.

### 7.5 L.AI audit and reuse

The owner explicitly authorizes auditing the separate L.AI project for potentially reusable native GPU, native graphics and NPU work. This is audit/reuse authorization, not proof that experiments are stable or permission to create an L.AI runtime dependency.

After the V3 gate:
1. Confirm the exact L.AI repository/source and branch/commit; do not guess its identity.
2. Inventory modules, builds, native libraries, Android APIs, GPU/NPU backends, model formats, device targets, tests, failures, licenses and third-party provenance.
3. Reproduce relevant results on the physical target device where possible.
4. Classify each item: reusable as-is, adaptation required, research only, incompatible, license unclear or unverified.
5. Create a file/module reuse matrix and ADRs; preserve attribution and license obligations.
6. Port only justified components into Ternux-owned adapters/modules. Do not copy private data, credentials, user models or unrelated product logic.

Reconcile findings with existing Ternux AI/accelerator documentation. Build success, backend detection or one inference is not proof of sustained correctness or support.

### 7.6 AI jobs

Use the shared durable job lifecycle: QUEUED → VALIDATING → PREPARING → LOADING → RUNNING → SUCCEEDED / FAILED / CANCELLED / INTERRUPTED. Record model/runtime/backend, input/output references, progress, timestamps, resource observations, cancellation, structured error and log reference. Prompts/media stay local by default and are not exported in diagnostics without consent. Local authenticated endpoints only by default; never expose inference publicly automatically.

## 8. Desktop, display and graphics

Keep these states/actions distinct:
- Open or Resume Desktop.
- Hide Display while the desktop session continues.
- Minimize/floating where Android/OEM supports it.
- Suspend desktop where safe.
- Stop desktop processes only.
- Stop selected Linux workspace/runtime.
- Stop selected background services separately.

Returning to Dashboard must not kill Desktop, server or AI. Multiple distro desktop sessions are a target subject to measured RAM/GPU/thermal/window constraints.

Evaluate a nested Wayland compositor rendered into an Android Surface, XWayland for legacy X11 apps, and X11 fallback. Compare Weston, Smithay-based compositors, Mir and other candidates through prototypes. Do not assume direct DRM/KMS access from an ordinary Android app or PRoot. Wayland does not itself prove GPU acceleration; verify buffer sharing, actual renderer, input, audio and frame stability.

Support immersive fullscreen, status/navigation bar behavior, gesture return, scaling/DPI/resolution, portrait/landscape, keyboard/mouse/touch, clipboard, soft keyboard, external monitor and reconnect. Windows remain inside the visible work area or can be deterministically recovered/centered.

Research floating per Android/OEM: freeform/resizable activities, in-app floating panels and explicitly permissioned overlays. Picture-in-Picture is not a general desktop window manager. Do not promise floating on unsupported devices. Graphics and AI GPU compute share resources but are distinct capabilities; resource arbitration is required.

## 9. Software Center

A multi-source catalog, not an APT-only GUI: native Android/Ternux components; Debian/Ubuntu/Kali APT; Alpine APK; PRoot-compatible binaries/runtime bundles; Python/Node ecosystems; AI runtimes; desktop environments; server software; extensions.

Each entry declares source, version, license, ABI, dependencies, install/temporary size, RAM/storage, permissions, compatibility, install/remove/update/configure/start/stop actions, health checks, logs and rollback.

Flow: preflight → dependency/space/permission review → confirmation → staged download → digest/signature verification → install → post-install probe → activation → report. Failure retains logs and recovery plan. Uninstall previews exact owned files/data. Heavy optional components are never installed by default.

## 10. Hosting and network

The phone may act as a personal development/home server when device, Android lifecycle, network and ISP permit. Evaluate SSH/SFTP, Nginx/Apache/Caddy, static sites, reverse proxy, virtual hosts, domains/TLS, PHP-FPM, MariaDB/PostgreSQL/SQLite, Git deployment and supported language toolchains. Container adapters are considered only after kernel/runtime compatibility is proven.

Dashboard workflows: Add Website, Deploy Project, Create Database, Configure TLS, Manage Backups, View Logs and Monitor Traffic. Show when a catalog item is unavailable on a backend and why.

Local-network and public/remote access are separate paths. Local access is default. Public exposure requires explicit consent, DNS/TLS/authentication checks and a risk summary. Carrier-grade NAT, changing IPs, router/ISP restrictions and mobile networks may prevent inbound hosting. Evaluate WireGuard, Tailscale, Cloudflare Tunnel and alternatives for security, licensing, reliability and Android compatibility.

No web server, database, SSH service or model endpoint becomes public automatically. Default bind is loopback or explicitly selected LAN interfaces. PRoot does not imply firewall, iptables, privileged ports, cgroups or container networking.

Docker Engine inside PRoot is not assumed to work. Probe kernel, cgroups, namespaces, storage and networking before alternatives. A remote Docker host is an adapter, not an on-device container claim. Podman also requires tests; package installation alone is not compatibility evidence.

## 11. Automation, scheduler and MCP

Provide a persistent automation service independent of Dashboard: scheduled/cron-like jobs; scripts with explicit workspace, identity, environment and permission scope; webhooks/events, retries, timeouts, concurrency and notifications; AI jobs via the same AI Manager; website checks, Git sync, backups, deployments and data processing; run history, logs and failure diagnosis.

A visual workflow builder exposes triggers, conditions, delays, actions, retries, approvals and notifications without requiring cron syntax. Advanced users can inspect/export supported workflows. Never accept arbitrary remote shell commands through unauthenticated webhooks.

Evaluate distro crond and a Ternux-owned scheduler. Account for Android background limits and test durable job recovery after service/device restart. MCP management may register compatible servers/tools/resources. Each declares capabilities, secrets, network/filesystem scope and approval. MCP is optional and least-privilege, not a privilege bypass.

## 12. Android lifecycle and background operation

When Auto Start is enabled, restore selected profiles/services after reboot only through supported Android mechanisms. A persistent Foreground Service may show truthful status and actions such as Open Dashboard, Open Desktop, Stop or Restart selected services.

Distinguish Android app, Ternux service, Linux runtime, Desktop and individual workload lifecycles. Hiding UI does not stop selected services. Stopping Desktop does not stop AI/server/automation unless the profile says so.

Research Android 12+ foreground-service launch rules/types, Android 15/16 boot restrictions and job quotas, Doze, battery optimization, notification permission, thermal shutdown and Force Stop. Never misuse service types. A persistent notification does not guarantee Android will never kill a process. Force Stop may block auto-restart until the user opens the app. Provide truthful health state and battery/background guidance.

Profiles may include Developer, Home Server, AI Lab, Desktop, Lightweight and Full Workstation. They are inspectable/editable presets, not hidden privileges.

## 13. Monitoring, security, backup and recovery

Monitoring should show CPU, RAM, storage, battery, thermal state, network, process/service state, uptime, per-workspace usage, AI job usage and GPU/NPU metrics where reliable APIs expose them. Mark unavailable metrics honestly. Avoid idle sensor polling; provide resource warnings and graceful job deferral.

Security:
- Android app sandbox is the primary host boundary; PRoot is not kernel-container isolation.
- Least-privilege storage grants, revocation and point-of-use permission prompts.
- Authenticated scoped local APIs; private Unix sockets or loopback transports where available.
- Secrets in Android-backed secure storage where supported, never logs/manifests/shell history.
- Ownership and rotation rules for SSH keys, DB credentials, API keys, certificates and model endpoints.
- Explicit review and visible indicator for public exposure.
- Extension/runtime manifests declare capabilities, provenance, license, digest and rollback.
- Destructive actions preview targets; recovery never recursively deletes unknown files.
- Diagnostic export redacts prompts, media, tokens, private paths and credentials unless explicitly included.

Back up workspaces, user-selected model/config folders, databases, service config, app settings, component manifests and restore points. Provide selective/full restore, integrity verification, encryption where appropriate, device migration and storage estimates. A backup is not complete until restore is tested. Runtime uninstall and distro removal preserve model weights by default.

## 14. Capability matrix and evidence

Every feature needs a device/runtime-specific record: operation; Android API/OEM/device; kernel requirements; runtime/ABI/driver/SDK; permissions; model task/format or distro profile; detection method/result; initialization/execution/correctness; resource/thermal limits; limitations, date and evidence.

Use distinct states: DETECTED, AVAILABLE, EXECUTED, CORRECTNESS_VERIFIED, MEASURED, QUALIFIED, LIMITED, UNSUPPORTED and NOT_TESTED. Detection is not execution; execution is not correctness; one successful run is not stability qualification.

Initial reference-device research may use Redmi Turbo 4 Pro, Android 16, Snapdragon 8s Gen 4 and Adreno 825. This is a test target, not a universal compatibility claim. NPU, Android graphics composition, audio, floating windows and boot behavior require direct device tests.

## 15. Reliability and quality gates

No responsible plan can promise zero defects. Require explicit invariants, fault isolation, reproducible tests, recovery and evidence.

Core invariants:
1. No UI client is required for core services to run.
2. No guest/extension silently expands host permissions.
3. No component is Ready until post-install checks pass.
4. No backend fallback is silent; actual backend is recorded.
5. No data is deleted outside selected ownership boundaries.
6. Every long operation has durable job state and logs.
7. No service is publicly exposed by default.
8. Desktop/display is not conflated with runtime/service state.
9. User model folders are not forcibly relocated.
10. Unsupported Android/kernel features are never shown as working.
11. Updates do not overwrite last known-good state before validation.
12. Release claims do not exceed exact device/runtime/workload evidence.

Testing layers: unit tests for state machines/parsers/manifests/paths/policy; API/schema contract tests; fake-adapter integration tests; fault injection (service killed mid-install, corrupt state, revoked storage, full disk, network loss, cancellation, reboot, thermal pressure, runtime crash); security tests (path traversal, symlink swaps, malicious manifests, invalid/replayed tokens, unauthorized clients, secret leakage); reference and second-OEM device tests; long-duration AI/desktop/server/mixed-workload soak tests; backup/restore and upgrade/downgrade tests; accessibility, localization, low-memory and battery tests.

Each report names commit, device, Android build, runtime versions, steps, expected/actual results and artifacts. CI does not replace physical-device qualification.

## 16. Phased delivery — v3.1.0 staged work

No dates before feasibility and resource baselines are measured. Phases overlap only after interfaces/dependencies are accepted.

| Phase | Scope | Required exit evidence |
|---|---|---|
| 0. Research and architecture freeze | Audit Ternux manager, AI/graphics experiments and L.AI; source/license review; Android lifecycle/storage research; capability matrix; threat model; ADRs; high-risk prototypes | Owner-approved architecture, alternatives/rejections and reproducible evidence |
| 1. Native foundation | Android app shell, navigation/design, state store, versioned core API, permission broker, capability registry, jobs/logs/diagnostics | App works without Linux guest; UI/core separation; recovery; secure local API; idle budget |
| 2. Runtime and terminal | Supervisor, terminal emulator, CLI bridge, distro shell adapters, tabs/session recovery | Dashboard works without terminal; terminal works without Dashboard; safe shell/session recovery |
| 3. Workspace and storage | Hybrid grants, multi-root registry, PRoot discovery/adapters, migration preview, backup foundation | Existing environments preserved; scoped grants/revocation tested; model roots selectable |
| 4. Display and graphics | Android Surface prototype, Wayland/XWayland, X11 fallback, input/audio/clipboard, fullscreen/floating/external display | Device frame/input/audio tests, window bounds, lifecycle separation, measured GPU path |
| 5. Software Center | Multi-source package adapters, dependency preflight, transactional install/update/remove, distro/profile management | Idempotence, ownership-safe rollback, compatibility matrix |
| 6. AI platform | Model registry, user-selected roots, runtime adapter SDK, CPU/GPU/NPU, multimodal catalog, job API, qualified L.AI reuse | Task correctness, memory/thermal/soak, cancellation/cleanup, no duplicate model ownership |
| 7. Hosting and automation | SSH/web/DB, local hosting, optional secure remote access, scheduler, visual workflows, MCP | Private-by-default, authenticated access, reboot/recovery, NAT limits documented, backup verified |
| 8. Hardening and release | Security, accessibility, performance, battery/thermal, migration, docs and support matrix | Blocking gates pass on exact commit; restore/rollback proven; owner approves release |

## 17. Required ADRs for v3.1.0

Create ADRs for native app/core language and process model; API transport/authentication; native runtime independence and Termux migration; storage URI grants and model-root registry; terminal emulator and shell/session ownership; Wayland/Android Surface/XWayland/X11; GPU compute versus graphics arbitration; Qualcomm NPU/QNN/QAIRT; runtime adapter and extension security; scheduler and Android background execution; local/public hosting; state migration, backup encryption and recovery; package provenance, signing, update and rollback.

Each ADR records context, constraints, alternatives, chosen/rejected option, security impact, test evidence, migration and revisit conditions.

## 18. v3.1.0 implementation instructions

The lead agent must:
1. Read current AI_ASSISTANT.md, AGENT-INSTRUCTIONS.md, master assignment, v3.1.0 execution plan and requirements tracker; reconcile all changes with current source.
2. Verify the merged plan commit and current repository state.
3. Audit manager, Control Center, display allocation, workload manifests, accelerator guides, QNN/Vulkan evidence, installer and migration before coding.
4. Locate the exact L.AI source repository confirmed by the owner; do not guess its identity.
5. Create a mapped backlog with component IDs, ADRs, risks, tests and acceptance evidence.
6. Work in small reviewable PRs, not one giant implementation PR. Preserve stable source and user data.
7. Never silently expand scope, change release policy, delete environments, expose services or install heavyweight components.
8. Update evidence only after actually running tests/device checks.
9. Ask the owner only for decisions not derivable from source, evidence or recorded decisions.
10. Handoff exact commit, changed files, tests run/not run, risks, next dependency and recovery instructions.

## 19. Owner decisions captured

- Product: native Android-managed Mobile Workstation, not merely a Linux desktop launcher.
- Main UX: integrated native graphical Dashboard/Control Center.
- Terminal: optional first-class app area with Native Ternux CLI and per-distro Linux shells; routine management remains graphical.
- Storage: hybrid; user selects one or more model folders; no forced fixed path.
- AI: extensible multimodal runtime catalog; CPU/GPU/NPU only for verified combinations.
- Model control: one Model Registry/Runtime Manager shared by Dashboard, CLI, PRoot, Desktop, Cron, API and MCP.
- Existing distros: preserve Debian, Ubuntu, Kali and Alpine PRoot; gradual opt-in migration.
- Hosting: local-network and secure remote/public hosting are goals, subject to security/NAT constraints.
- Display: fullscreen, hide/continue, supported floating, suspend and stop are distinct states.
- Background: selected services, AI and automation can continue independently of Dashboard/Desktop, subject to Android limits.
- L.AI: audit and selective reuse of relevant native GPU, graphics and NPU work is authorized after verification and license review.
- Visual: black/dark foundation, crimson accents and accessible UI.
- Scope: Native Android Workstation is included in v3.1.0 by explicit owner decision on 2026-12-20; delivery is staged behind MANAGER-013, security review and preservation gates.

## 20. Explicit non-goals and unresolved research

This plan does not claim root access, unrestricted Android hardware access, direct DRM/KMS, full kernel-container support, systemd, Docker Engine, arbitrary firewall control, guaranteed public inbound networking, universal NPU support, every model on every backend, guaranteed persistence after Force Stop/Doze/OEM killing/thermal shutdown, universal floating windows or zero bugs.

The first research phase must resolve Android API/OEM behavior, L.AI provenance, runtime licensing, GPU/NPU interfaces, storage semantics, process supervision, display composition, networking and feasible resource budgets before implementation commitments.
