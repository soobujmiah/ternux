---
title: "Ternux v3 release readiness"
description: "Current v3.0.0 pre-release status, what's been verified so far, and what's still open before a stable v3 release."
lang: "en"
alt_url: "/bn/docs/V3-RELEASE-READINESS.html"
---

## Current status — 2026-12-10

**v3.0.0 is a GitHub pre-release.** It has not been through the same
multi-day, 20-gate physical-device qualification process `docs/release-gates.json`
records for v2.0.0 — that file's `target_release` is explicitly `"2.0.0"` and
it must not be read as v3 evidence. **The owner decided 2026-12-16 that v3
does not need an equivalent 20-gate process or record of its own** — see
[REQUIREMENTS-TRACKER.md](project/REQUIREMENTS-TRACKER.md)'s
resolved-questions entry; DEVICE-001/002's device evidence stands in its
place for v3. This document remains a readiness snapshot, not a substitute
for whatever device/code evidence *is* still required (see "what's still
open" below) — the waiver is specifically of the formal 20-gate process and
record, not of needing evidence at all. The stable APT channel remains
unavailable; source installation is the only distribution route (see
[release status](project/RELEASE-STATUS.md)).

The earlier post-stable gate on [PR #400](https://github.com/soobujmiah/ternux/pull/400)
has since been superseded by the owner's 2026-12-20 scope amendment: Native
Android Workstation is included in v3.1.0. PR #400's plan and description have
been updated accordingly and remain Draft pending architecture review. This
readiness snapshot does not claim that the Native Android app is implemented
or device-qualified.

## What's been verified for v3 so far

- **PR #397** (ternuxx consolidation — manager.adb/backup/ssh/cron) is merged
  into this branch, conflict-free against current `main`, and its known
  safety defects are fixed:
  - Backup-restore now uses main's independently-hardened
    `lib/manager/backup_restore.py` (path-traversal/symlink validation, hash
    recomputation, proper rollback) instead of the branch's older pure-bash
    implementation that an earlier SKB audit (KR-2026-12-10-001) flagged for
    missing those checks.
  - Cron enable now verifies (and starts, if installed but idle) `crond`
    instead of silently reporting success with nothing to run the job; cron
    disable only drops its registry marker after the crontab write is
    confirmed, not before.
  - A real-device-only bug in that same hardened `backup_restore.py` is now
    fixed: it assumed `os.open()` on the filesystem root succeeds, which
    Android's app sandbox denies — this broke real-device restore/recover
    even though it passed CI (Ubuntu's root is readable there). See
    [device verification](audit/DEVICE-VERIFICATION.md)'s 2026-12-10 entry.
  - `lib/manager.sh` is split into `lib/manager/{adb,backup,ssh,cron}.sh` per
    the same audit's recommendation, verified to change nothing behaviorally
    (diffed against the pre-split file) and rechecked end-to-end against this
    device's real `tx manager {adb,backup,ssh,cron}` output, not only against
    `tests/manager_api.sh`'s mocks.
  - The Manager GUI's hardcoded Green palette now reads the active
    Green/Crimson colorway, matching `lib/ternux-welcome-gui.py`'s existing
    pattern.
  - Several stale doc claims the same audit flagged are corrected: API-DESIGN.md
    and CONTROL-CENTER-ARCHITECTURE.md (English + Bengali) no longer claim
    `DELETE`/job-cancellation is unimplemented (it is, in
    `lib/control_center.py`); REQUIREMENTS-TRACKER.md's Phase 2 heading and
    AGENT-INSTRUCTIONS.md's phase-gate note no longer contradict the tracker's
    own header (Phase 2 was owner-approved 2026-12-07 and most of its Manager
    domains are `COMPLETED`).
- `tests/focused.sh` (the full regression suite) and `tests/manager_api.sh`,
  `tests/gui_cli.sh`, `tests/manager_supervisor.py`, `tests/docs_check.py`,
  `tests/document_scope.py`, and `tests/palette_consistency.py` all pass on
  this real device after the above fixes.
- A number of test-suite-only failures on this real device turned out to be
  an artifact of the agent harness's own sandboxed shell (it overrides
  `LD_PRELOAD`, displacing termux-exec's shim, so `#!/usr/bin/env bash`
  shebangs in test-generated mock scripts don't resolve) — not bugs in
  ternux's own shipped scripts, which use that same shebang correctly for
  real Termux sessions and CI. Those test mocks were adjusted to generate
  their shebang from the running shell instead, with no production code
  changed.
- **PR #397's GitHub Actions CI is fully green for the first time** (all 6
  checks SUCCESS: Build/inspect package artifact, Clean v2 browser
  qualification, Shell/behavior/documentation, repo-contract, sync, test).
  Its best prior recorded result was 252/253 with the one failure already
  flagged by the SKB audit. Fixing it surfaced three more real,
  CI-environment-only bugs along the way, none reproducible in this
  session's sandboxed shell: a stale self-referential bootstrap source pin
  (install.sh/lib/core.sh/uninstall.sh hadn't been refreshed after this
  session's own source changes -- `tests/bootstrap_source_sync.sh` and
  `tests/documented_install_pin.sh` exist specifically to catch this); a
  test-only missing `TMPDIR` in the ssh start/stop lifecycle test, which
  made `TERNUX_LOG_DIR` fall back to a hardcoded Termux path and fail
  `mkdir` on Ubuntu; and a duplicate `<h1>`/missing Bengali mirror/missing
  `alt_url` combination that only the full Astro-build-then-check pipeline
  (not `tests/docs_check.py` alone) exercises.

## What's still open before "stable"

- **Independent review — RESOLVED 2026-12-16.** A second, independent
  reviewer read `lib/manager/backup_restore.py`, `lib/manager/ssh.sh`, and
  `lib/manager/cron.sh` in full against merged `main` and found no new
  defects; see [RISK-REGISTER.md](project/RISK-REGISTER.md)'s RISK-004 entry.
  Real key-auth SSH login, real `cronie` execution, and a real-device
  backup-restore cycle against a live multi-guest host still remain to be
  exercised beyond read-only `tx manager ssh|cron|backup` spot checks and
  this source-level review (see device verification above) — that is
  physical-device exercise, not code review, and stays open.
- **This device currently has only `debian` installed** (confirmed
  2026-12-16 via `tx status`/`tx distro list`); no guest reports
  `lifecycle: FAILED` on it. The `alpine` `FAILED` state noted earlier was
  specific to a different session's device state and is not reproducible
  here — nothing to clear on this host right now.
- **DOC-005** (owner bn-mirror scope decision for `docs/audit/`/`docs/project/`)
  remains `NOT_STARTED`/open per REQUIREMENTS-TRACKER.md. **DOC-006**
  (current-state System/Component/Repo-Structure/Native-Android/CLI/
  Installer/Theme/Service-Architecture docs, a current Security Model, and
  a Risk Register) is now `COMPLETED` — written this session, owner-authorized
  2026-12-10; see `docs/project/`'s ten new documents, cross-linked from
  REQUIREMENTS-TRACKER.md's DOC-006 entry. They describe the system as
  *this session* inspected it from source; they are not re-verified against
  every future commit automatically.
- **No v3-specific 20-gate-style record exists — RESOLVED 2026-12-16, owner
  decision: not needed.** v3 does not require a `docs/release-gates.json`-
  equivalent record of its own; see
  [REQUIREMENTS-TRACKER.md](project/REQUIREMENTS-TRACKER.md)'s
  resolved-questions entry. DEVICE-001/002's device evidence (fresh installs
  of all 4 profiles on two devices, plus owner-confirmed real multi-hour use)
  is accepted as sufficient in its place.
- **DEVICE-003 (real v2.0.1→v3.0.0 upgrade test) — RESOLVED 2026-12-16,
  owner decision: not needed.** New installs go straight to v3; there is no
  real user upgrade path from v2.0.1 worth qualifying. `DEFERRED` in
  REQUIREMENTS-TRACKER.md.
- **RELEASE-001 (APT-channel republication) — decision made 2026-12-16:
  republish.** Execution (build/sign/host the v3 package, then update
  `docs/TERMUX-APT.md`/`RELEASE-STATUS.md`) is the remaining work; the
  channel itself is not live yet — `pkg install ternux` still doesn't work.
  `IN_PROGRESS` in REQUIREMENTS-TRACKER.md.
- **DOC-005** (owner bn-mirror scope decision for `docs/audit/`/`docs/project/`)
  remains `NOT_STARTED`/open per REQUIREMENTS-TRACKER.md. **DOC-006**
  (current-state System/Component/Repo-Structure/Native-Android/CLI/
  Installer/Theme/Service-Architecture docs, a current Security Model, and
  a Risk Register) is now `COMPLETED` — written this session, owner-authorized
  2026-12-10; see `docs/project/`'s ten new documents, cross-linked from
  REQUIREMENTS-TRACKER.md's DOC-006 entry. They describe the system as
  *this session* inspected it from source; they are not re-verified against
  every future commit automatically.
- Known v2-era evidence gaps that haven't been independently re-verified for
  v3: the Kali clean-install/browser CI matrix, and AI-workload/camera/
  microphone coverage depth — see
  [device verification](audit/DEVICE-VERIFICATION.md) and
  [feature matrix](audit/FEATURE-MATRIX.md) for exactly what has and hasn't
  been checked.

## Bottom line

v3 is materially closer to mergeable/stable than it was before this session
(PR #397 merged-ready and fully green, three real CI-only bugs fixed, docs
corrected, DOC-006's architecture/security/risk documentation written), and
the owner has since resolved several of the remaining open questions
2026-12-16: no v3-specific 20-gate record is needed, a real v2.0.1→v3.0.0
upgrade test is not needed, and the APT channel will be republished (not yet
live). What's left: real SSH login, real `cronie` execution, and a
backup-restore cycle against a live multi-guest host (RISK-004's remaining
physical-device exercise, which source-level review doesn't substitute
for); DOC-005's bn-mirror policy decision; and actually executing the APT
republication (RELEASE-001). None of this should be skipped or invented to
declare stable faster.
