---
title: "Ternux system architecture (current)"
description: "The current Ternux system: host, PRoot guests, display allocation, GPU routing and management surfaces."
lang: "en"
alt_url: "/bn/docs/project/SYSTEM-ARCHITECTURE.html"
---

## Ternux system architecture (current)

This describes the **current Ternux system**, inspected from source as of
this writing. It is not a design proposal — the engineering proposal archive
contains exploratory work, which this document does not duplicate. Where current
behavior is device-verified, that is noted; where it is source-only, that is
noted too (see [DEVICE-VERIFICATION.md](../audit/DEVICE-VERIFICATION.md) for
exactly what has been checked on real hardware).

## Layers

```
Android (host OS, kernel, GPU driver)
  └─ Termux (the only app-sandboxed process tree ternux runs in)
       ├─ Native Termux workspace — display :0 (ADR-0005)
       │    ├─ tx gui            native GTK3 Manager window
       │    ├─ tx control        loopback-only browser Control Center
       │    ├─ managerd.py       optional read-only status daemon
       │    └─ XFCE desktop      panel, Welcome Center, terminal
       └─ PRoot guests — displays :1, :2, :3, :4, ... (ADR-0005)
            ├─ Debian  (:1)  the recommended/verified default
            ├─ Ubuntu  (:2)
            ├─ Kali    (:3)
            ├─ Alpine  (:4)
            └─ 11 further named profiles, installable but not in the
               verified baseline (archlinux, fedora, opensuse, void,
               artix, chimera, deepin, manjaro, pardus, rockylinux, adelie)
```

No root is required anywhere in this stack. A "guest" is a PRoot-managed
user-space root filesystem, not a VM or a kernel container. It shares the
Android host kernel; PRoot mediates the guest's process and filesystem view
from user space. It is not a kernel-enforced security boundary or namespace
isolation mechanism.

## Display allocation (ADR-0005)

Display `:0` is permanently reserved for the native Termux workspace and is
never assigned to a guest. Guest displays are allocated in stable serial
order (Debian `:1`, Ubuntu `:2`, Kali `:3`, Alpine `:4`, then the next free
serial for additional profiles), tracked in a versioned, lock-protected
registry (`workspaces.tsv`) that records workspace identity, current/target
display, socket owner class, and lifecycle state (`STOPPED`/`STARTING`/
`READY`/`STOPPING`/`FAILED`/`RECOVERING`). Allocation cross-checks the
registry against *live* observation (X socket, lock file, server process) —
a stale registry entry is never trusted blindly; `lib/desktop.sh`'s own
live-check will downgrade a stale `READY` to `FAILED` if the process isn't
actually running (see the [2026-12-10 device verification entry](../audit/DEVICE-VERIFICATION.md)
for a real example of this working as designed).

Changing an existing assignment goes through `tx manager migrate --apply
sha256:PLAN_ID`, which previews an exact plan, requires its hash to match
the *current* registry state (a stale plan is refused), journals the
pre-migration profile and registry state before writing, and restores that
journal automatically on failure or (via `tx manager migrate --recover`) on
an interrupted write. It never starts or stops a guest itself and refuses to
touch an active session.

## GPU backend routing

Each guest profile stores a `backend` of `zink`, `virgl`, or `auto`.
`tx backend`/`tx gpu` compute the actual route:

1. **Zink** (Mesa's OpenGL-over-Vulkan) via **Turnip**, if Vulkan hardware is
   actually enumerable (`tnx_vulkan_probe_host`/`_has_hardware` — not just
   "a Vulkan loader exists", since a loader can be present while the actual
   chip is rejected, as device evidence has shown for native/non-PRoot
   Vulkan on this reference hardware's stock Termux Mesa build).
2. **VirGL**, via a locally started `virgl_test_server_android`, as the
   fallback when Zink/Turnip isn't real on this device.
3. **llvmpipe** (Mesa software rendering) as the final fallback if neither
   of the above comes up.

`tx gui`'s native desktop (`:0`) applies the same precedence, additionally
probing an optional `mfac-mesa`/`mfac-mesa-global` Termux-native (bionic)
Mesa build when installed, since Termux's own packaged Mesa can lag behind
specific newer Adreno chip IDs that `mfac-mesa` already supports — this was
found and fixed via real device evidence (`vulkaninfo`/`glxinfo` output),
not assumed.

## Management surfaces

Three separate surfaces exist; none of them share one combined backend, and
none of them require the others to be running (see
[SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md) for the full breakdown):

- **`tx` CLI** — the only *required* interface. Every other surface is a
  thin client over the same CLI core (directly, as a library, or by
  shelling out to it).
- **`tx gui`** — a native GTK3 window on `:0`, for users who want a local
  graphical Manager without a browser.
- **`tx control`** — a loopback-only (`127.0.0.1`, random port, one-hour
  bearer token) browser dashboard, for users who want the Manager from a
  phone browser tab.
- **`managerd.py`** (optional, via `tx manager start`) — a Unix-socket
  status daemon with a strictly read-only protocol (4 operations); supervised
  with crash-restart and optional Termux:Boot autostart. Nothing requires it
  to be running; the CLI always works by calling the core directly.

## Typed operation core

`lib/manager.sh` and its `lib/manager/{adb,backup,ssh,cron}.sh` siblings
implement a single typed operation registry (`manager.*`): each operation
has a declared access level (`read-only`/`mutating`) and argument shape,
enumerable via `tx manager capabilities`. This is the mechanism ADR-0004
generalizes beyond display migration — adding a new read-only domain (e.g.
`manager.adb`) required zero changes to dispatch or capability-listing code,
only a registry-table entry. Mutating operations that can destroy state
(backup restore, display migration) follow one shared discipline: strict
path allowlisting, a recomputed integrity digest (never a trusted stored
one), a pre-write journal, and complete-rollback-or-retained-journal
semantics on failure — see [SECURITY-MODEL.md](SECURITY-MODEL.md) for the
full threat-model writeup.

## What this document does not cover

- Per-module internals (`lib/manager.sh`'s dispatch table, `bin/ternux`'s
  lazy-loading) — see [COMPONENT-ARCHITECTURE.md](COMPONENT-ARCHITECTURE.md).
- The installer's own bootstrap/verification mechanism — see
  [INSTALLER-ARCHITECTURE.md](INSTALLER-ARCHITECTURE.md).
- Theme/palette plumbing — see [THEME-ARCHITECTURE.md](THEME-ARCHITECTURE.md).
- Exploratory material under `docs/next/architecture/` is an archived
  engineering proposal, not part of the current system specification. See the
  [current project direction](PROJECT-ROADMAP.md) for active qualification work.
