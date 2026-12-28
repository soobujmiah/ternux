---
title: "Ternux full feature inventory"
description: "Every Ternux feature, tagged by status, cross-linked to the requirements tracker."
lang: "en"
alt_url: "/bn/docs/project/ALL-FEATURES.html"
---

## Ternux full feature inventory

This page is the single list of every feature in the project, each tagged
with a status. [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) is the
authoritative record of *why* and *evidence*; this page is the quick index
of *what exists and what doesn't*. The two must stay in sync — when a
tracker ID's status changes, update the matching row here in the same
commit.

Status labels: `IMPLEMENTED` (real, working code, may still have open
qualification gaps — see the tracker ID for exact evidence), `IN_PROGRESS`,
`PLANNED` (not started, still in scope), `DROPPED` (removed from scope by
an explicit owner decision, not merely deferred), `DEFERRED_POST_RELEASE`
(in scope, but after the current Termux-only release, not blocking it).

**This release's scope (owner decision, 2026-12-23): Termux-only** — CLI,
native GTK Manager, loopback browser Control Center, and the manager
daemon. The Native Android Workstation app and its Management-API adapter
are a separate, later initiative and do not block this release.

## Core host and runtime
| Feature | Status | Tracker ID |
|---|---|---|
| Native ARM64 Termux host, no root/bootloader-unlock/VM | IMPLEMENTED | — |
| Managed PRoot guests: Debian, Ubuntu, Kali, Alpine (4 maintained) | IMPLEMENTED | — |
| Pinned, SHA-256-verified source installer, resume support | IMPLEMENTED | — |
| Mirror auto-selection (Termux + Debian archive, failover) | IMPLEMENTED | — |

## Desktop
| Feature | Status | Tracker ID |
|---|---|---|
| Xfce4 via Termux:X11, PulseAudio routing | IMPLEMENTED | — |
| Bangla input (Avro phonetic, IBus) on the native (`tx gui`) and guest desktops — Ctrl+Space switches English/Bangla | IMPLEMENTED | — |
| Window-fit service (phone-sized work area) | IMPLEMENTED — code reviewed, no defect found; real-device dynamic-resize verified 2026-12-23 (xdotool-driven forced off-bounds move/resize, confirmed via daemon log and screenshots); physical rotation gesture itself not separately exercised | WINDOWFIT-001 |
| Theme: Green (only theme) | IMPLEMENTED — professionally polished (keyboard-focus indicator added) | THEME-002 |
| ~~Theme: Crimson~~ | DROPPED (2026-12-23 owner decision) | THEME-002 |
| Wallpaper gallery | IMPLEMENTED — 5 new Green-only concepts (replaced the 30-wallpaper, 15×2 colorway gallery) | WALLPAPER-002 |
| Native GTK Welcome Center | IMPLEMENTED — live backend/renderer/guest-count info, improved layout | WELCOME-001 |
| Camera / Sound Recorder (Termux:API) | IMPLEMENTED, permission UX polished | PERM-001 |

## Graphics
| Feature | Status | Tracker ID |
|---|---|---|
| Zink/Freedreno, Turnip, VirGL, llvmpipe fallback chain | IMPLEMENTED (device-dependent) | — |

## Development / optional workloads
| Feature | Status | Tracker ID |
|---|---|---|
| Dev toolchains, Android SDK/NDK, Blender, local LLM (CPU+Vulkan) | IMPLEMENTED | — |
| Stable Diffusion preview | IMPLEMENTED (preview only) | — |
| Stable Diffusion full hardware-acceleration qualification | PLANNED | ACCEL-SD-001 |
| Hexagon HTP/QNN production readiness | PLANNED | ACCEL-HTP-001 |

## Manager API / CLI
| Feature | Status | Tracker ID |
|---|---|---|
| Typed manager operation catalog (89 operations) | IMPLEMENTED | MANAGER-013 |
| `tx -h` help text completeness | IMPLEMENTED — every top-level command and all 89 registered operations documented, regression-guarded | HELP-001 |
| Every operation is `tx COMMAND`, with no `manager` in between; the older spelling still works | IMPLEMENTED | CLI-002 |
| `tx info`: parallel checks, remembered graphics probes, companion apps found or reported as unknown | IMPLEMENTED (no reference-device run yet) | CLI-003 |
| `tx status` native section: `tx gui` display/Xfce/manager state and MFAC Mesa presence, in human and JSON output | IMPLEMENTED | CLI-004 |
| `tx app`: 41 programs for the native Termux desktop, also offered by `tx install` | IMPLEMENTED (no reference-device run yet) | APPS-001 |
| One operation table for GTK, `tx tui` and `tx web`, checked against the CLI registry | IMPLEMENTED | GUI-005 |
| MANAGER-013 unified API (CLI/browser/GTK/TUI) | IN_PROGRESS — only the Native Android adapter remains | MANAGER-013 |
| MANAGER-013 Native Android adapter | DEFERRED_POST_RELEASE | MANAGER-013 |

## Native GTK Manager (GUI-002)
| Feature | Status | Tracker ID |
|---|---|---|
| Guest start/stop/restart/uninstall | IMPLEMENTED | GUI-002 |
| Diagnostics | IMPLEMENTED | GUI-002 |
| Boot autostart toggle | IMPLEMENTED | GUI-002 |
| GPU backend controls | IMPLEMENTED | GUI-002 |
| Guest install wizard | IMPLEMENTED — every profile, software picker, passwords or the no-password choice, Stop (no reference-device run yet) | GUI-002 |
| SSH management panel | IMPLEMENTED | GUI-004 |
| Backup and scheduled-job panels | IMPLEMENTED | GUI-005 |
| Operations page: every manager operation by group | IMPLEMENTED (no reference-device run yet) | GUI-005 |
| `tx gui` works on a default fresh install | IMPLEMENTED — the installer copies the client files and `tx gui` offers the full package set; not yet run on a clean device | GUI-003 |

## Terminal UI (`tx tui`)
| Feature | Status | Tracker ID |
|---|---|---|
| Tabs for desktops, programs, backups, jobs, services, setup and health, read in the background | IMPLEMENTED (no reference-device run yet) | TUI-001 |
| All: every operation by group, with search | IMPLEMENTED | GUI-005 |

## Browser Control Center
| Feature | Status | Tracker ID |
|---|---|---|
| Loopback-only guest start/stop/restart, plan+confirmation+durable job+cancellation | IMPLEMENTED | — |
| Operations: every other manager operation, confirmed before a change (manager service start/stop/restart left out) | IMPLEMENTED | GUI-005 |
| LAN / remote administration | DROPPED (2026-12-23 owner decision) | REMOTE-001 |

## Manager socket
| Feature | Status | Tracker ID |
|---|---|---|
| Optional read-only Unix socket (status/guests/displays/capabilities) | IMPLEMENTED | — |
| Termux:Boot autostart integration | IMPLEMENTED | MANAGER-004 |

## Backup / SSH / Cron
| Feature | Status | Tracker ID |
|---|---|---|
| Config backup/restore (allowlisted, excludes guest rootfs) | IMPLEMENTED, no further work planned now | MANAGER-006, MANAGER-009 |
| SSH diagnostics/enroll/start/stop (CLI, loopback-only) | IMPLEMENTED | MANAGER-007, MANAGER-010 |
| Cron: `backup-create` shortcut | IMPLEMENTED | MANAGER-008, MANAGER-011 |
| Scheduled jobs: create, change, enable, run now, history, no overlapping runs | IMPLEMENTED | SCHED-001 |
| Scheduled jobs: cancel, preview, two-at-a-time limit, approved script jobs | IMPLEMENTED (no reference-device run yet) | SCHED-001 |
| Scheduled jobs: a timezone other than the device's | Not supported by cron without affecting your own jobs; the commands say so | SCHED-001 |

## Android integration
| Feature | Status | Tracker ID |
|---|---|---|
| Termux:API camera/mic/wake-lock/storage | IMPLEMENTED | — |
| Install-time mic/camera permission request | IMPLEMENTED | PERM-001 |
| Runtime permission re-prompt from GTK apps on failure | IMPLEMENTED — one-click retry in the camera app; recorder's existing retry (its main action button) now documented in its own hint text | PERM-001 |

## Security
| Feature | Status | Tracker ID |
|---|---|---|
| Pinned/SHA-verified fetch, constant-time password compare | IMPLEMENTED | — |
| PRoot security-model hardening | IMPLEMENTED | PROOT-SEC-001 |
| Startup password hashed with Argon2id, with migration of older records | IMPLEMENTED (one phone test, under memory pressure, not run yet) | SECURITY-006 |
| Optional no-password install: no startup password, passwordless guest sudo; switchable later with `tx password on`/`off` | IMPLEMENTED (no reference-device run yet) | — |

## Distribution / release
| Feature | Status | Tracker ID |
|---|---|---|
| GPL-3.0-or-later licensing | IMPLEMENTED | — |
| Device qualification (4 guests, real-device) | IMPLEMENTED | DEVICE-001, DEVICE-002 |
| Stable Termux APT republication | DEFERRED_POST_RELEASE — not required for this release | RELEASE-001 |

## Native Android Workstation (separate, later initiative)
| Feature | Status | Tracker ID |
|---|---|---|
| Native Android Workstation app | DEFERRED_POST_RELEASE | NATIVE-001 |
