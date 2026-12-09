---
title: "Ternuxx consolidation: prioritized migration plan"
description: "Phase 1 output: what to build, in what order, and why -- derived from FEATURE-MATRIX.md and FILE-MIGRATION-MATRIX.csv."
lang: "en"
---

## Prioritized migration plan (Phase 1 output)

Derived from the completed `FEATURE-MATRIX.md`, `FILE-MIGRATION-MATRIX.csv`, and `GUI-CLIENT-COMPARISON.md`.
This is a plan, not an in-progress log — see `MIGRATION-STATUS.md` for live status as each item actually
starts.

## Ordering principle

Everything classified `MIGRATE` in `FEATURE-MATRIX.md` except ADB diagnostics depends on ternux having its
own typed management core (ADR-0004's accepted-but-unbuilt decision). Building SSH, backup/recovery, or
the terminal broker before that core exists would mean bolting new mutation surfaces onto `lib/manager.sh`
directly, repeating exactly the duplicated-validation problem ADR-0004 was written to avoid. So the real
first milestone is the core itself, not any one feature.

## Order

1. **CONSOL-200 — Ternux's own typed management core.** ~~Prerequisite for everything below except step
   2.~~ **Correction (found during Phase 2 kickoff, by reading `lib/manager.sh` in full rather than
   trusting the Phase 0 audit's characterization of ADR-0004 as "accepted but unbuilt"): this already
   exists**, for the `manager.*` operation namespace specifically — `TNX_MANAGER_OPERATION_HANDLER`/
   `_ACCESS`/`_ARGUMENT_COUNT` registry, `tnx_manager_capabilities` introspection, a sha256 plan-id +
   preview + bound-confirmation flow, and an atomic journal with crash recovery, all real and
   device-evidenced (`manager.capabilities`, `manager.migrate`). What's genuinely missing is narrower than
   originally scoped: guest-desktop lifecycle (`tx start/stop/restart`) predates this pattern and has its
   own separate, non-overlapping job/journal system in `control_center.py` (HTTP job files,
   `_recover_interrupted_jobs`) — two independently-built, non-conflicting-but-duplicated infrastructures
   for different resources, not one unified core. **Revised step 1: don't build a new core. Prove the
   existing `manager.*` registry generalizes to a brand-new domain by adding one new read-only operation
   to it** (see step 2, now first in practice) before deciding whether unifying with `control_center.py`'s
   job system is ever worth the risk to working, device-tested code. Owner confirmed this approach
   2026-12-09.
2. **CONSOL-301 — ADB/Shizuku read-only diagnostics.** DONE. Proved the registry pattern generalizes
   with `manager.adb`, no coupling to ternuxx's management core beyond using it as a design reference.
3. **CONSOL-300 — SSH.** DONE, both the read-only diagnostic (`manager.ssh`) and the mutation
   (`tx manager ssh enroll --key "..."` / `ssh start` / `ssh stop`). Owner chose the fuller scope
   (enroll + service management, not enroll alone) when asked directly, given the real network-exposure
   surface (Termux's `sshd` defaults to listening on all interfaces). `ssh start` unconditionally
   overrides that with `-o ListenAddress=127.0.0.1` so ternux never widens exposure on its own; verified
   for real on-device via a live competing-bind test against the device's actual LAN IP.
4. **CONSOL-302 — Backup/recovery/continuity.** DONE, both the read-only inventory (`manager.backup`)
   and the mutation (`tx manager backup create` / `backup restore --apply sha256:MANIFEST_HASH`), each
   verified for real on this device (create: real config backed up, hashes confirmed; restore: correctly
   refused against real live guests, proving the safety gate holds outside of mocks too). This was the
   concrete template CONSOL-300's mutation followed.
5. **CONSOL-303 — Terminal broker + cron/automation.** DONE, both the read-only diagnostic
   (`manager.cron`) and the mutation (`tx manager cron enable/disable --job backup-create`); terminal
   broker deliberately out of scope (see `MIGRATION-STATUS.md`). Scoping decision made explicitly with
   the owner: exactly one hardcoded job (periodic `backup create`), never a generic schedule-any-command
   primitive — resolved the "no obvious single concrete target" gap by picking the one genuinely
   zero-risk cron use case rather than building generic scheduling mechanics speculatively.
6. **GUI sections.** Per `GUI-CLIENT-COMPARISON.md`: add one `lib/ternux-gui.py` section per step above,
   immediately after that step's CLI lands — same thin-adapter pattern GUI-002 already used for the
   manager-service and backend sections. Do not get ahead of the CLI.
7. **Boot/service granularity (IMPROVE candidates: `boot_helpers.py`-style preview-first reconciliation,
   `wakelock_manager.py`-style ownership coordination).** Optional, lower priority — ternux's current
   MANAGER-003/004 already works and is real-device-evidenced; this would be a refinement, not a gap fix.
   Revisit only after steps 1–5 land, if the owner wants finer-grained boot/service control.

## Explicitly not planned (per `FEATURE-MATRIX.md`)

- **PRoot/distro, Display/graphics:** ternux is already the more mature, authoritative side. No migration
  work planned; ternuxx's equivalents stay as corroborating research only.
- **AI/GPU/NPU code:** `RESEARCH_ONLY`. Not planned until/unless ternuxx's own P12 phase reaches a
  qualified, `distribution_cleared=true` state — re-evaluate at that point, don't act now.
- **`apps/management-center.c`:** not ported. See `GUI-CLIENT-COMPARISON.md`.
- **Ternuxx's own installer internals** (`install_*.sh`, `optional_software.py`, etc.): `OBSOLETE`/
  `DUPLICATE` — ternux's own installer is unrelated and already working.

## What "done" looks like for this plan

Each numbered step above gets its own small, reviewable commit/PR when it starts (per the owner's
directive: no single enormous migration commit). `MIGRATION-STATUS.md` is updated with a new `CONSOL-3xx`
sub-row and real status (not this plan's placeholder) the moment work actually begins on any step.
