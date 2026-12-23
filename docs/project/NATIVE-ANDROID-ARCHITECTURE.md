---
title: "Ternux native Android architecture (current)"
description: "What runs natively on the Android host display, versus inside a PRoot guest, and how the native GTK Manager and XFCE workspace are wired."
lang: "en"
---

## Ternux native Android architecture (current)

"Native" here means: runs directly under Termux on the Android host, on
display `:0` (ADR-0005) — not inside any PRoot guest. This is deliberately a
small surface; ternux's primary product is the PRoot guest desktops, not a
native Android app. See [SYSTEM-ARCHITECTURE.md](SYSTEM-ARCHITECTURE.md) for
how `:0` relates to the guest displays.

## What's native vs. what's guest-only

| Capability | Native (`:0`) | Guest (`:1`+) |
|---|---|---|
| Full XFCE desktop (panel, Thunar, File Roller) | Yes, per owner direction (not a single bare window) | Yes, per-distro XFCE |
| `tx gui` GTK3 Manager window | Yes | N/A (not installed in guests) |
| `tx control` browser Control Center | Served from the host Termux process; reachable from any browser, not display-bound | N/A |
| GPU-accelerated rendering | Zink/Turnip → VirGL → llvmpipe fallback chain (see System Architecture) | Same fallback chain, per-guest Mesa |
| Terminal app | `xterm`/`aterm` (Termux's own `xfce4-terminal` was found, on real-device testing, to exit without ever mapping a window under X11 on this display — not usable here) | Guest's own `xfce4-terminal` from its distro repos (works there) |
| ADB/SSH/cron management | Native-only (`tx adb/ssh/cron`) — these manage the *host* Termux environment | N/A |
| Camera/microphone capture | Native-only (`tx mic`/`tx cam`, Termux:API) | N/A |

## `tx gui`: the native GTK3 Manager

`lib/ternux-gui.py`, launched via `tnx_cmd_gui` in `lib/manager.sh`:

- Opens a GTK3 window titled "Ternux Manager" on `:0`, starting the native
  XFCE session fresh if it isn't already running (reusing the exact
  stale-socket-aware startup path `tnx_cmd_start_impl` already uses for
  guests — `tnx_remove_stale_x11_socket`, `tnx_x11_server_running_on_display`
  — so other native apps can coexist, not just the Manager).
- Has no in-app singleton guard of its own; `tnx_cmd_gui` adds one
  externally via an identity-verified pidfile (same pattern as the manager
  supervisor's crash-detection), so a second `tx gui` invocation reuses the
  existing window instead of stacking a duplicate process.
- Three sections beyond the guest list: per-guest **Restart** (`GuestRow`),
  **Manager service** controls (`ManagerServiceSection`: `tx manager
  start`/`stop`, `tx boot enable`/`disable`/`status`), and
  **Backend** controls (`BackendSection`: `tx backend show`/`set`/`update`).
  Guest install/uninstall and a "Diagnostics" tab (`doctor`/`repair`/etc.)
  are explicitly not built — install's real flow (15-distro picker,
  workload checklist, two password prompts, a live multi-minute progress
  dashboard) has no GTK dialog/password-entry pattern in this codebase to
  build on yet; this would be a from-scratch wizard, not a thin wrapper.
- Reads the active Green/Crimson colorway via `xfconf-query -c xsettings -p
  /Net/ThemeName` (see [THEME-ARCHITECTURE.md](THEME-ARCHITECTURE.md)) —
  it does not hardcode a palette.
- Installs a `.desktop` entry (`ternux-manager.desktop`, `Exec=tx gui`) into
  the XFCE panel's application menu so the window can be reopened without a
  terminal; installs a second entry so a working terminal (`xterm`) is both
  present and discoverable, since `xfce4-terminal` doesn't map a window on
  this display.

## GPU backend detection on the native display

Uses the same `tnx_vulkan_probe_host`/`_has_hardware` hardware-enumeration
check described in System Architecture — not just "is there a Vulkan
loader" — because on this reference device, `vulkaninfo --summary` itself
reports `VK_ERROR_INCOMPATIBLE_DRIVER` for the native (non-PRoot) Vulkan
path even though the Adreno 825 chip *is* supported by Turnip via the
newer, Termux-packaged-separately `mfac-mesa` build. The probe is what lets
`tx gui` tell the difference between "Vulkan is unsupported on this chip"
and "Vulkan is supported, but not through Termux's currently packaged
Mesa" — and fall back to VirGL only in the former case.

## Camera, microphone, and other Android-bridged features

`tx mic`/`tx cam` (`lib/permissions.sh`) check and request the corresponding
Termux:API permission; an installation does so once, before its first phase.
They record nothing and take no photo. These are Android-API-bridge features, not PRoot
guest features — a guest has no direct hardware access. A direct check
during this session's related research work (see
[NATIVE-TERMUX-RESEARCH-ARCHIVE.md](../NATIVE-TERMUX-RESEARCH-ARCHIVE.md))
found no usable native Android *thermal*-status bridge reachable from a
Termux process at all (`termux-thermal-status`/`dumpsys` unavailable, NDK
`AThermal_*` calls can't link from Termux's linker namespace) — so thermal
awareness, unlike camera/mic, would need a separate companion-app bridge if
ternux ever builds it; this is a known gap, not an oversight.

## What this document does not cover

- The browser Control Center (`tx control`) is reachable from any browser
  and isn't display-bound the way `tx gui` is; see
  [SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md) for its own trust
  model.
- The dedicated native Android *app* (as opposed to a GTK window
  inside Termux) is the subject of [PR #400](https://github.com/soobujmiah/ternux/pull/400).
  The owner has included this initiative in v3.1.0; the PR remains Draft
  pending architecture review. It is not implemented or device-qualified yet.
