---
title: "Ternuxx consolidation: Phase 0 audit report"
description: "Independent capability audit of ternux (destination) and ternuxx (source), captured 2026-12-09."
lang: "en"
---

## Phase 0 audit report

Independent audit of both repositories' actual current state, not of prior summaries. ternux audited from
the local clone (branch `main`, HEAD `79ca9ccb`); ternuxx audited from a fresh shallow clone of its `main`
branch. Full per-domain detail lives in the two source audit passes this report is built from; this
document is the reconciled, structured version for the migration matrix.

## Executive summary

- Ternux is a mature, real-device-evidenced PRoot multi-distro workstation (Debian/Ubuntu/Kali/Alpine)
  with its own native manager, GTK3 GUI, and browser Control Center, already on release `v3.0.0`.
- Ternuxx is a real, substantial codebase (126 `lib/` modules, a 147-operation shared management service,
  a ~198KB native GTK3+VTE client) but its scope does **not** overlap ternux's core product the way the
  original task brief assumed — ternuxx has **no PRoot Kali/Alpine support**, and its flagship AI/NPU
  work is explicitly unqualified (fails its own thermal gates). Its genuinely new ground relative to
  ternux is: SSH, cron/automation, backup/recovery/continuity, a terminal broker, ADB diagnostics, and a
  typed shared-management-service architecture ternux has only decided to imitate the *pattern* of
  (ADR-0004), not yet built.
- Two factual corrections to the original task brief are load-bearing enough to flag up front (see
  "Corrections" below): ternuxx PR #35 is not the license PR, and ternuxx's PRoot catalog is a narrower
  subset of ternux's, not a superset.
- One real documentation bug was found and fixed in this pass: ternux's `ADR-0004` still claimed "Ternux
  remains Apache-2.0" in its English text (its own Bangla translation had already been corrected) after
  the project relicensed to GPL-3.0-or-later on 2026-12-07. Fixed in this branch.

## Corrections to the original task brief (don't propagate the originals)

1. **Ternuxx PR #35 is not a license PR.** It is *"Add safe previewed HTP runtime removal,"* merged
   2026-10-30. The real closed-and-unmerged license PR is **ternuxx #29**, "Record GPL project license
   decision." (A *different*, unrelated PR coincidentally also numbered #35 exists in the *ternux*
   repository, proposing — and having rejected — a PolyForm Noncommercial license for ternux itself. Two
   different repos, two different PRs, same number.)
2. **Ternuxx's PRoot support is narrower than ternux's, not broader.** Ternux: Debian, Ubuntu, Kali,
   Alpine, with a validated Debian Turnip graphics route. Ternuxx: pinned Debian Trixie + Ubuntu Noble
   only, with a documented retire → skip → restore history across its own phases (P4 removed PRoot guests
   under a native-only direction; P9 skipped a planned isolated-workload profile under the same direction;
   P11 restored Debian support after the owner reversed course; Ubuntu Noble was added afterward). A
   `proot_alpine.py` file exists in ternuxx but is a compatibility-fix module, not a shipped Alpine
   profile — the install catalog is still Debian+Ubuntu only. Do not treat ternuxx's PRoot work as
   something ternux is missing.

## Domain findings

### Shared management core
Ternux already has `lib/manager.sh`, `lib/managerd.py` (optional supervised daemon, MANAGER-003/004
`COMPLETED` with real-device kill/respawn evidence), `lib/control_center.py`, and `lib/ternux-gui.py`
(GUI-001, `COMPLETED`). **ADR-0004 (2026-11-13) already formally audited ternuxx's shared-management
architecture** — `management_service.py`, `management_catalog.py`, `management_authorization.py`,
`management_request_store.py`, `operation_journal.py` — and explicitly decided these are *"research
references, not Ternux dependencies or imported implementation."* The decision: build ternux's own typed
core, with CLI/future clients as narrow adapters, preview+confirm+idempotent+journaled mutations, no raw
shell/env/filesystem exposure. **Correction, found when Phase 2 actually started (2026-12-09) by reading
`lib/manager.sh` in full instead of trusting the ADR's own status line:** this core is already
substantially built for the `manager.*` operation namespace — `TNX_MANAGER_OPERATION_HANDLER`/`_ACCESS`/
`_ARGUMENT_COUNT` registry, `tnx_manager_capabilities` introspection, a sha256 plan-id + preview +
bound-confirmation flow for `manager.migrate`, and an atomic journal with crash recovery, all real and
device-evidenced. What's actually still open: guest-desktop lifecycle (`tx start/stop/restart`) predates
this pattern and runs through `control_center.py`'s own separate, non-overlapping job/journal system
instead — two independently-built infrastructures, not one unified core, though they don't conflict since
they govern different resources. See `MIGRATION-STATUS.md` CONSOL-200/CONSOL-301 for the corrected
Phase 2 plan. Ternuxx's 147-operation catalog remains a legitimate design reference for new domains, per
ADR-0004's own framing.

### Service / boot / Android integration
Ternux folds this into the manager core (MANAGER-003/004, Termux:Boot autostart script, no separate
`boot_helpers.py`/`runit_*`/`wakelock_manager.py` equivalents). Ternuxx has a much more granular,
consistently "preview-first"/"opt-in"/"never starts services" layered design
(`boot_helpers.py`, `boot_profiles.py`, `service_recovery.py`, `runit_service.py`/`runit_deployment.py`,
`wakelock_manager.py`, `resource_ownership.py`, `cron_daemon.py`/`cron_scheduler.py`). Genuinely more
developed than ternux's equivalent, but tightly coupled to ternuxx's own management core and runit usage —
not a drop-in; needs its own design pass if adopted.

### SSH
**Absent in ternux.** `docs/project/REQUIREMENTS-TRACKER.md` states outright: "no SSH feature exists
anywhere in the CLI today... it needs its own CLI-side design/owner-decision first." Ternuxx has a full,
consistently preview-first SSH stack (`ssh_diagnostics.py`, `ssh_key_inventory.py`, `ssh_key_manager.py`,
`ssh_client_keys.py`, `ssh_managed_config.py`, `ssh_service_setup.py`, `ssh_service_autostart.py`,
`remote_access_policy.py`), loopback-only by default. This is ternuxx's clearest greenfield-addition
candidate for ternux — but it is a *design* import (the preview-first/credential-isolation pattern), not a
code port, since it assumes ternuxx's own management core underneath.

### Display and graphics
Ternux's ADR-0005 (native-first display allocation) plus `desktop.sh`/`detect.sh`/`backend.sh` and GUI-001's
Zink/VirGL/llvmpipe probing is mature, real-device-evidenced, and already has its own migration/recovery
journal. Ternuxx's equivalent (`graphics_manager.py`, `x11_display.py`, a layered stale-session/crash
recovery stack) independently confirms some of the same hardware findings (native Vulkan rejection on
this Adreno 825 device class, nested Xephyr DRI3/GLX failure) — already folded into ternux's
`docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md` as corroborating research, not as code to adopt. Ternux's
implementation stays authoritative here.

### PRoot and distro management
Ternux is the broader, more mature implementation (see "Corrections" above). Authoritative on the ternux
side; ternuxx's PRoot code is not a migration source for distro coverage. Specific small safety patterns
(SHA-256-verified package-fetch plans, exact-plan account setup) could be worth a side-by-side read later,
but this is a minor, optional follow-up, not a priority. **Corroborated by ternuxx's own test baseline
(CONSOL-010):** 3 of ternuxx's 24 non-passing tests are a genuine (non-environment) bug where Alpine
leaks into the "complete/managed" install-profile catalog that should only contain Debian+Ubuntu —
independent confirmation that `proot_alpine.py` is a compat-fix module sitting on an incomplete profile,
not evidence of a real shipped Alpine route. Reinforces: don't treat ternuxx's PRoot catalog as
production-ready.

### ADB / Shizuku
Ternux: no dedicated subsystem (a couple of incidental string matches only). Ternuxx: one file,
`adb_diagnostics.py`, "read-only, loopback-only ADB server protocol diagnostics," plus some read-only
Shizuku evidence probes, no mutation path. Small footprint either way; a plausible low-risk MIGRATE
candidate once ternux has somewhere to put a read-only diagnostics command.

### Backup, recovery, continuity
Ternux has only `lib/update.sh`'s bounded update-backup retention (update-rollback scoped, not general).
Ternuxx has a dedicated, consistently preview-first stack (`backup_recovery.py`, `restore_recovery.py`,
`config_recovery.py`, `continuity.py`) wired through the same shared operation journal as the management
core. Genuine capability gap in ternux — but, like SSH, this is coupled to ternuxx's own journal/core and
needs ternux's own typed-core work (see "Shared management core" above) before it can land cleanly rather
than as a bolt-on.

### Terminal and automation
Ternux: none (no terminal-broker or cron/scheduler equivalent). Ternuxx: `terminal_broker.py` +
`terminal_broker_service.py` (explicitly "optional," behind named operations, not raw shell) plus a full
cron stack. Another genuine gap, same core-dependency caveat as above.

### AI / GPU / NPU
Ternux already folded ternuxx's *research findings* forward into
`docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md` (unpushed HEAD commit `79ca9ccb`) — thermal gate data, Wine/
Hangover feasibility, the native KGSL Blender negative result. Ternuxx's actual AI/NPU **code**
(`ai_backend_selection.py`, `cpu_inference.py`, `npu_inference.py`) sits behind an active, explicitly
unresolved P12 phase: repeated late-October thermal preflights fail a documented 40°C HTP/50°C CPU
launch-headroom gate back-to-back, and its reproducible HTP build is `distribution_cleared=false`
(Qualcomm SDK redistribution terms unresolved). **Classification: research-grade, not a migratable
capability** — matches the owner's own task brief warning almost verbatim, and matches what ternuxx's own
docs already say about itself.

### Native GUI client (`apps/management-center/management-center.c`)
Not a "GTK4 web client" as loosely assumed — it's a single ~198KB C file, GTK3 + libVTE, with deep
per-feature dialog/confirmation logic for SSH, boot/cron, graphics, backup/restore, AI, terminal, and PRoot
lifecycle actions. This is large enough and independent enough that it needs its own dedicated comparison
against ternux's `lib/ternux-gui.py` (GUI-001/GUI-002) before any migrate/merge/discard call — not
something to fold into this pass's domain-level classification. Tracked as open work in
`MIGRATION-STATUS.md`.

### Licensing
Current ternux license: GPL-3.0-or-later from the next release onward (owner decision, resolved
2026-12-07); `v3.0.0` and earlier stay Apache-2.0. Current ternuxx license: GPL-3.0-or-later, scoped
explicitly to original ternuxx material the owner controls copyright on (third-party code/models/
binaries/SDKs/firmware excluded). Both projects are solely owner-authored (no third-party relicensing
consent needed). One unresolved historical item, not erased by either decision: ternuxx's own
`docs/readiness/LEGAL-IP.md` records that its first commit's README/headers claimed a PolyForm
Noncommercial + "Ternux commercial-use addendum" license, referencing `LICENSE-SCOPE.md`/
`LICENSE-COMMERCIAL-ADDENDUM.md` files that never existed in that commit or since; GitHub's own detector
found "no detected license" at that point. Carry this forward as a documented historical ambiguity in the
eventual `LICENSE-AND-PROVENANCE.md`, not as a solved question.

## Scope not yet covered (flag for later phases, do not assume status)

- Per-branch unique-commit diffing for either repository (see `BRANCH-AND-PR-AUDIT.md`).
- `tests/`, `schemas/`, `tools/` in ternuxx; `docs/architecture/decisions/` and `docs/architecture/history/`
  in ternuxx; ternuxx's commercial/business-framing docs (`PREMIUM-DISTRIBUTION.md` etc. — likely
  OBSOLETE/HISTORICAL for ternux's purposes, not yet formally dispositioned).
- Ternux's own existing `docs/audit/*-2026-12-02.md` series and `docs/CLI.md` were not deep-read against
  ternuxx line-by-line in this pass — only confirmed to exist and not duplicated.
- A full file-by-file (126-row) migration matrix — this report classifies at domain granularity; see
  `FEATURE-MATRIX.md` and `MIGRATION-STATUS.md` for what's done vs. pending.
