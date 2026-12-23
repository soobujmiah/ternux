---
title: "Architecture"
description: "How Android, Termux, PRoot Debian, Termux:X11 and Mesa cooperate in ternux — the graphics routes, the boundaries, and the failure modes to watch for."
lang: "en"
alt_url: "/bn/docs/ARCHITECTURE.html"

---

Understanding the stack makes every symptom in
[Troubleshooting](TROUBLESHOOTING.html) obvious. This page explains how the
pieces cooperate, and where they fail when they don't.

---

## The stack

```text
┌─────────────────────────────────────────────────────┐
│ Android                                             │
│                                                     │
│  Termux:X11 app ◀──── X11 display ────┐             │
│                                       │             │
│  Termux host                          │             │
│  ├─ display and audio services        │             │
│  ├─ PRoot supervisor                  │             │
│  └─ optional VirGL service            │             │
│               │                       │             │
│               └─ PRoot Debian ────────┘             │
│                  ├─ Xfce4 desktop                   │
│                  ├─ Debian applications             │
│                  └─ Mesa / Zink / VirGL             │
│                                                     │
│  Adreno kernel GPU interface ◀── Turnip path        │
└─────────────────────────────────────────────────────┘
```

### Android

Android owns the kernel, hardware drivers, the app sandbox, power policy and
process limits. ternux never replaces Android, unlocks the bootloader or asks
for root. This reduces privileged-system risk, but does not make downloaded
code harmless. It also means PRoot cannot grant capabilities Android does not expose.

### Termux

Termux is the host-side Linux environment. It coordinates the PRoot container
and the services that must live outside it (display, audio). Closing or
force-stopping Termux can end the desktop even while Termux:X11 remains
visible.

### PRoot Debian

PRoot provides a Debian userland **without a privileged chroot**. It rewrites
paths and selected system calls in userspace. Its root identity is emulated and
does not cross Android's Termux app sandbox. PRoot itself is not an additional
security boundary: Termux-accessible and explicitly bound paths remain reachable.

*What that means in practice:*

- Most normal arm64 Debian applications work.
- `systemd`, kernel modules, privileged mounts and direct hardware control do
  **not** — there is no real init system inside the container.
- The container is just files: backup = archive, uninstall = delete.

Alpine's current Glycin image loaders use Bubblewrap namespaces that PRoot
cannot provide. The Alpine profile therefore uses a narrowly scoped launcher
for those Glycin loaders so Xfce can decode its icons; all other Bubblewrap
commands still use the system binary. This compatibility path removes the
image loader's Bubblewrap isolation: it runs as the guest user with access to
the guest filesystem. Treat image files opened in Alpine as input to code
running inside that guest, and keep the guest user and shared-storage grants
limited to what you trust. Other distro profiles do not install this shim.

### Termux:X11

Termux:X11 is the Android app that *renders* the X11 session — it is not the
desktop itself. A black Termux:X11 view can mean the app is healthy while the
host service, socket or Xfce4 session is not.

## Shared CLI core and future frontends

`tx` and `ternux` enter the same dispatcher and command libraries. Lifecycle,
guest selection, validation, state changes, and recovery belong in that shared
core so a second interface cannot quietly implement different behavior.

The GTK window, the terminal UI and the browser Control Center follow this
model: each submits fixed CLI arguments for an operation in the manager
registry and asks before a change. The optional local socket exposes only
read-only snapshots. Interactive guest shells, passwords, capture commands and
`tx uninstall` stay in the CLI; every manager operation has a JSON reply, while
some older top-level commands do not
have a stable JSON contract.

Future TUI, GUI, and WebUI clients should call named core operations and use
versioned JSON results. They should not parse human-formatted output or copy
desktop lifecycle logic. Before a command is exposed to another frontend, give
it a documented request shape, schema-versioned result, stable status/error
semantics, and shared operation tests. Interactive CLI prompts should have an
explicit-argument path so clients can make choices in their own interface;
destructive operations must retain the core's validation and confirmation
rules. Keep frontend rendering separate from operation behavior.

---

## Graphics routes

### Zink + Turnip — Adreno devices (preferred)

```text
OpenGL application
       │
       ▼
     Zink          OpenGL → Vulkan translation
       │
       ▼
 Vulkan loader
       │
       ▼
    Turnip         Mesa's Vulkan driver for Adreno
       │
       ▼
 Android / kernel GPU interface
```

**Why two layers?** Adreno phones expose Vulkan to userland but have no
desktop OpenGL driver. Zink translates desktop GL calls to Vulkan; Turnip
implements Vulkan on Adreno. Together they give desktop apps a genuine
hardware path. Every layer must agree — a missing loader, ICD file or driver
binary leaves a desktop that opens but renders on the CPU.

### VirGL — cross-distro GPU route

```text
OpenGL application
       │
       ▼
 virpipe / VirGL
       │
       ▼
 host-side VirGL service  (virgl_test_server_android)
       │
       ▼
 Android graphics stack
```

VirGL is the shared graphics route for Ubuntu and the other named desktop
profiles, and the fallback when Debian cannot use its pinned Adreno/Turnip
path. Guest Mesa's `virpipe` driver sends GL commands to the Termux host
renderer, which uses the Android graphics stack. This makes the path available
across the supported package-manager families; whether it is hardware-backed
still depends on the host renderer and Android build. Check `glxinfo -B` in
the guest: a `virpipe` renderer confirms the route, while a software renderer
means GPU acceleration is not active.

---

## Audio and file boundaries

**Audio** crosses the PRoot boundary through a loopback-only TCP bridge:
Debian apps → `tcp:127.0.0.1:4713` → host PulseAudio → phone speakers.
Loopback binding matters: a mobile workstation must not expose an
unauthenticated audio or model service to the local network by default.

**Storage** is three distinct locations:

| Location | What it is |
|---|---|
| Debian home (`/home/<user>`) | Inside the container; travels with backups |
| Termux home (`~`) | Host side; launcher, state, scripts |
| Shared storage (`~/storage/shared` ↔ `/sdcard`) | Not mounted in managed guests by default; only explicit scoped grants or opt-in full access are bound |

Source code and irreplaceable projects should have a Git remote backup. Managed guests receive no Android shared-storage bind by default, even when Termux has permission. Grant only required subdirectories with `tx storage grant /sdcard/DIRECTORY`, then apply them with `tx storage scoped-only`. Full-tree access requires explicit `tx storage allow-all`; `tx storage deny-all` disables all binds while retaining saved grants.

---

## Silent failure modes

| Failure | Why the desktop may still open | Evidence |
|---|---|---|
| **Vulkan loader/driver path incomplete** | Mesa falls back to CPU rendering | Renderer string must not say `llvmpipe` |
| **Mesa replaced by an update** | Stock Mesa still renders a desktop | Compare renderer string with known-good baseline |
| **Wrong backend selected** | A compatible but slower route still works | GPU evidence and chosen route must agree |
| **VirGL host service missing** | Software fallback hides the missing service | Launcher warns; renderer says `llvmpipe` |
| **Android process policy or memory pressure intervenes** | Session works, then loses processes | Correlate Signal 9 with memory, OEM battery policy and readable Android settings |

**A visible Xfce4 desktop is not the definition of success.** The renderer
string, service health and a clean second launch are stronger evidence. That
is why the installer verifies each phase instead of assuming.

---

## Workload consequences

- **Blender:** viewport usefulness depends on the graphics route, scene
  complexity, memory and thermals. A smooth low-poly scene does not predict a
  large render.
- **Local AI:** Vulkan offload shares physical memory and thermal budget with
  Android and the desktop. No fixed model size is guaranteed across 6–8 GB phones.
- **Development agents:** tool execution happens inside your environment;
  provider credentials and command approval remain your boundaries.
- **Security tools:** PRoot gives Debian userspace, not monitor mode, USB
  passthrough or arbitrary kernel capabilities.
- **Sustained compute:** long constant load hits throttling, battery wear and
  heat — not a recommended target for any phone.

---

## Why the installer is phased and verified

Mobile networks drop, Android reclaims processes, multi-hundred-MB downloads
interrupt. A professional installer must treat interruption as an *expected
state*:

- **Idempotency** — a completed phase can be checked or re-entered without
  duplicating configuration.
- **Recorded resume** — host bootstrap phases share one ledger, while desktop
  phases are recorded under each guest. `--resume` skips only phases completed
  for the selected guest, so a different guest's successful phase cannot mask
  an interrupted setup. Older aggregate-only state is treated conservatively
  and reruns guest setup; saved optional workloads are restored. Resume is not repair.
- **Targeted repair** — `--doctor` maps a failure to its phase.
- **Verification before progression** — every critical file and binary is
  confirmed present before the next phase runs.
- **Supportable output** — failures name the check, the expected result and
  the safe next action.

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · GPL-3.0-or-later*
