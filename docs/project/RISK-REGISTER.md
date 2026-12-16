---
title: "Ternux risk register (current)"
description: "Tracked, open risks to v3 stability, each with severity, current status, and mitigation -- not a historical incident log."
lang: "en"
---

## Ternux risk register (current)

Each entry is a currently-open risk, not a closed incident (closed items
belong in `CHANGELOG.md`/`docs/audit/` history, not here). Severity is the
project's own judgment, not a formal CVSS score. "Status" reflects this
document's last update, not a live feed — cross-check
[V3-RELEASE-READINESS.md](../V3-RELEASE-READINESS.md) and
[DEVICE-VERIFICATION.md](../audit/DEVICE-VERIFICATION.md) for anything
time-sensitive.

| ID | Risk | Severity | Status | Mitigation |
|---|---|---|---|---|
| RISK-001 | Startup-password hashing is a single salted SHA-256 round, not a proper password KDF (`lib/auth.sh`, `lib/password.sh`). | Medium | Open, deferred | Documented explicitly in [SECURITY-MODEL.md](SECURITY-MODEL.md) rather than left implicit; a PBKDF2/argon2 migration would need a format-version bump and a compatibility path for existing installs, not yet designed. |
| RISK-002 | No stable APT distribution channel — `pkg install ternux` is not a working route; source installation (pinned-archive bootstrap) is the only path. | Medium | Open, long-standing | Documented in [RELEASE-STATUS.md](RELEASE-STATUS.md); the pinned-archive bootstrap's own integrity checks (SHA-256, path-traversal rejection, syntax-check before sourcing) are the compensating control. |
| RISK-003 | GPU backend behavior is hardware/driver-specific, not universally guaranteed — observed directly on the reference device (native non-PRoot Vulkan rejected on this exact Adreno chip by Termux's packaged Mesa, works via a separately-packaged `mfac-mesa` build or inside a PRoot guest's own newer Mesa). | Medium | Open, inherent | The Zink→VirGL→llvmpipe fallback chain and the `mfac-mesa` probe are the compensating design; `docs/audit/FEATURE-MATRIX.md`/[DEVICE-VERIFICATION.md](../audit/DEVICE-VERIFICATION.md) scope exactly what's been verified on which hardware, so capability claims stay bounded rather than universal. |
| RISK-004 | PR #397 (ternuxx consolidation) had no successful independent code review recorded as of this writing — an automated review attempt failed on tool usage limits; the owner's own manual security review (reproduced against an earlier commit) found real backup-restore defects, since fixed. | Low | Closed, independent review completed 2026-12-16 | An independent reviewer (separate session/agent) read `lib/manager/backup_restore.py`, `lib/manager/ssh.sh`, and `lib/manager/cron.sh` in full against the merged `main` state: dirfd+O_NOFOLLOW path handling, the manifest allowlist/digest checks, and the journal-based atomic restore-with-rollback were all verified sound; `manager.ssh start` unconditionally enforces `ListenAddress=127.0.0.1` regardless of host `sshd` defaults; `manager.cron enable/disable` is scoped to one hardcoded job and only ever matches its own marker comment, never reading or touching unrelated crontab lines. No new defects found. `tests/backup_restore_security.py`'s adversarial cases remain the automated regression coverage. |
| RISK-005 | A prior session's device reported its `alpine` guest as `lifecycle: FAILED` (root-caused: a stale `workspaces.tsv` `READY` entry from a desktop that exited without going through `tx stop` — the live-check correctly downgraded it, not a code defect). | Low | Closed 2026-12-16 | That was device/session-specific state, not a standing defect. Reconfirmed on this device 2026-12-16 (`tx status`/`tx distro list`): only `debian` is installed, and no guest reports `FAILED`. The underlying mechanism (a stale `READY` entry from a desktop that skipped `tx stop`) remains possible on any device in principle; if it recurs, `tx stop <guest>` or `tx start <guest>` normalizes it, per [DEVICE-VERIFICATION.md](../audit/DEVICE-VERIFICATION.md)'s 2026-12-10 entry. |
| RISK-006 | DOC-005 (whether `docs/audit/`/`docs/project/` get Bengali mirrors as a deliberate policy, or stay English-only by unenforced convention) remains an open owner decision, not yet made. | Low | Open | Tracked explicitly in [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) rather than silently resolved either direction; this document and its siblings (DOC-006) are written English-only consistent with the *existing* convention for `docs/project/`, without presuming the policy question is settled. |
| RISK-007 | The three management surfaces (`tx gui`, `tx control`, `managerd.py`-supervised CLI) each independently wrap the CLI core rather than sharing one typed contract — a change to one operation's shape must currently be mirrored by hand in up to three places, which is a latent drift risk, not yet observed to have caused one. | Low | Open, architectural | Tracked as forward-looking consolidation work in `docs/next/architecture/`, not scheduled ahead of v3 stable; see [SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md). |
| RISK-008 | `manager.ssh`/`manager.cron`'s mutating paths (enroll, start/stop, enable/disable) have real-device verification for SSH (a live competing-bind test proved loopback-only exposure) but cron's crontab-editing logic had only been tested against a `PATH`-level fake `crontab` stub — `cronie` was not installed on the reference device, so the real daemon's behavior under ternux's generated crontab line had not been independently confirmed. | Low | Closed 2026-12-16 | `cronie` installed on this device and `tx manager cron enable --job backup-create` exercised against the real daemon end to end: `_tnx_manager_cron_ensure_daemon` started a real `crond` (confirmed via `pgrep`), the generated crontab line (with its `# ternux:cron:backup-create` marker) was installed correctly (confirmed via `crontab -l`), and `disable` cleanly removed it. In the course of this, found and fixed a real bug: a fresh install's `tnx_phase_cli` never copied the `lib/manager/` subdirectory at all (its module loop only globs top-level `lib/*.sh`), so `manager.adb/backup/ssh/cron` were silently absent on any fresh `bash install.sh` run — this device's own installed CLI was missing them until the fix. Fixed in `lib/phases.sh`; regression coverage added to `tests/focused.sh`. |
| RISK-009 | Three npm transitive dependency advisories (all in `css-what`, via the Astro/build toolchain) are currently open per GitHub Dependabot, all medium severity. | Low | Open, unaddressed this session | Build-tooling-only (not shipped to end users); a `package-lock.json` update was out of scope for the PR #397 consolidation work and not attempted. |

## What's explicitly not tracked here

- Closed/fixed issues — see `CHANGELOG.md` and the dated entries in
  `docs/audit/` for history.
- Hypothetical risks with no concrete trigger identified — this register
  tracks things actually found during real work on this codebase, not a
  speculative threat-modeling exercise.
