---
title: "Ternuxx consolidation: test and acceptance evidence"
description: "Consolidated test evidence for the whole ternuxx-consolidation effort, Phase 0 through Phase 3."
lang: "en"
---

## Test and acceptance evidence

## Baselines (Phase 0)

- **ternux** (`tests/focused.sh`, 253 cases, run in an isolated `git worktree` on `main`): **231 pass / 22
  fail** before this effort touched anything. One real regression found and fixed directly on `main`
  (commit `bce2bc4`, unrelated to this effort's own features): a prior commit added
  `docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md` without registering it in `docs/DOCUMENT-SCOPE.md`. The other
  21 failures are sandbox-environment limitations (no GPG keyring, no X11/XFCE session, missing bundled
  helper binaries, no network path for some fallback tests) — confirmed identical across every
  regression run performed during this entire effort, never changing.
- **ternuxx** (full non-shallow clone, `scripts/repo_test.sh`, 1,404 cases): **1,380 pass / 20 fail / 4
  errors**. ~21 of 24 are the same class of environment limitation. **3 are a genuine ternuxx-side bug**,
  not environment-related: Alpine leaks into the "complete install profiles" catalog that should only
  contain Debian+Ubuntu — independently corroborating `FILE-MIGRATION-MATRIX.csv`'s classification of
  `proot_alpine.py` as a compat-fix module, not a shipped profile. Not ternux's bug to fix (read-only
  audit of an external repository).

## Per-feature regression discipline (Phase 3)

Every one of the eight feature commits (`manager.adb`, `manager.backup` ×2, `manager.ssh` ×2,
`manager.cron` ×2, plus the two Phase-0 fixes) was followed by a full `tests/focused.sh` run, and each
run's failing-test list was diffed (`diff`, not eyeballed) against the previous run's list before being
accepted:

| After commit | Pass/Fail | Diff vs. previous run |
|---|---|---|
| `e52cafe` (`manager.adb`) | 232/253 | One fewer failure than the 231/22 baseline — this branch's own `DOCUMENT-SCOPE.md` fix, not a side effect of `manager.adb` |
| `e1dd64b`→`31033b6` (`manager.backup`) | 232/253 | Identical to the row above |
| `0285102`→`3c70c6b` (`manager.ssh`) | 232/253 | Identical |
| `8974752`→`a072deb` (`manager.cron`) | 232/253 | Identical |

No commit in this effort ever introduced a new failure. The failing-test set has been byte-for-byte
identical since the first post-fix run.

## Dedicated test suite growth (`tests/manager_api.sh`)

Grew from 17 cases (pre-existing) to **29 cases** across this effort — every new operation got its own
case(s), not just a capability-list assertion:

| Operation | Cases added | What they cover |
|---|---|---|
| `manager.adb` | capability-list entry only (behavior is inherently exercised by the read-only diagnostic's own correctness, verified manually — see below) | — |
| `manager.backup` (read) | 2 | populated host with saved profiles/guest profiles/markers; fully empty host reported truthfully |
| `manager.backup create`/`restore` | 3 | full create→drift→restore round trip (exact recovery + removed-guest skip); running-guest block; stale/non-existent-hash refusal |
| `manager.ssh` (read) | 2 | mocked `sshd -T` with real `authorized_keys` content; fully SSH-less host |
| `manager.ssh enroll`/`start`/`stop` | 2 | idempotency/format validation; full start/stop lifecycle against a `PATH`-level fake `sshd` |
| `manager.cron` (read) | 2 | mocked installed/running/populated registry; fully cron-less host |
| `manager.cron enable`/`disable` | 1 | full enable→idempotent→disable→idempotent cycle against a crontab pre-seeded with an unrelated line that must survive untouched |

Two real product bugs were caught by these tests before being trusted (not found by inspection):
`manager.backup restore`'s guest-skip logic originally walked live state instead of the chosen backup's
manifest; a `chmod 500` on finished backup directories broke ordinary deletion. Both documented in detail
in `docs/project/REQUIREMENTS-TRACKER.md` MANAGER-009.

## Real-device verification (beyond fixtures and mocks)

Explicitly separated from unit/fixture evidence, per the owner's own evidence taxonomy:

- **`manager.backup`**: created an actual backup of this device's live `TERNUX_STATE_DIR` (state, phases,
  4 real installed guest profiles — sha256 confirmed identical before and after `create`); attempted to
  restore that exact same backup back onto itself as a safe no-op — correctly **refused** because 2 of
  the 4 real guests (`debian`, `alpine`) are registry-lifecycle `READY`, proving the liveness safety gate
  holds against real state, not only mocks. Verification backup deleted afterward; the device's real
  configuration was never modified.
- **`manager.ssh`**: started the real `sshd` binary (isolated `PREFIX` so ternux's own real control-state
  tracking was untouched), proved loopback-only via a live competing-bind test against the device's
  actual LAN IP (`192.168.0.101`) — another process successfully bound that address on the same port
  while `sshd` ran, proving nothing beyond `127.0.0.1` was exposed. Confirmed idempotent restart detection
  and a clean stop.
- **`manager.cron`**: real `cronie`/`crontab` is not installed on this device (confirmed via
  `command -v`), so enable/disable's crontab-editing logic was verified against a `PATH`-level fake
  `crontab` stub instead — this is explicitly documented as a limitation, not silently presented as
  real-device-verified.
- **`manager.adb`**: inherently read-only and side-effect-free; its three response paths (`not_observed`,
  `available`, `protocol_error`) were each verified against a throwaway local socket server standing in
  for an ADB server, since none is installed on this device.

## What has NOT been verified

- Cold-boot behavior of any new feature (none of `manager.adb`/`backup`/`ssh`/`cron` touch boot flow, so
  this is low-risk, but it is explicitly unverified, not assumed fine).
- Sustained-workload/long-running behavior of `manager.ssh start` (tested for seconds, not hours).
- `manager.cron enable`'s actual cron-triggered execution (the crontab line was verified to be written
  and removed correctly; whether `cronie`, if installed, would actually fire it on schedule was not
  observed, since `cronie` isn't installed on this device).
- GTK/GUI integration — none of these operations have a `lib/ternux-gui.py` section yet (deliberately
  deferred, see `MIGRATION-STATUS.md`).
