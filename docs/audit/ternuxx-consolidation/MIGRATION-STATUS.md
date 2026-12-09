---
title: "Ternuxx consolidation: migration status tracker"
description: "Living, phase-by-phase status of the ternuxx→ternux consolidation. Read this first in any new session."
lang: "en"
---

## Ternuxx consolidation: migration status tracker

**Current phase: Phases 0 and 1 complete. All four Phase 3 domains (CONSOL-300/301/302/303) are now
fully complete** — `manager.adb`, `manager.backup` (+ `create`/`restore`), `manager.ssh` (+ `enroll`/
`start`/`stop`), `manager.cron` (+ `enable`/`disable`), each added to ternux's existing `manager.*`
registry with zero changes to dispatch or capability-catalog machinery. Three real mutating features
now exist (backup, SSH, cron), each with its own safety discipline appropriate to its actual risk —
backup/SSH-enroll are purely additive, backup-restore/SSH-start carry full identity/liveness-verified
tracking, cron is deliberately restricted to one hardcoded job rather than a generic scheduler. Branch:
`migration/ternuxx-consolidation`, not yet merged to `main`, not yet pushed, now 15 commits ahead of
the branch point.

**What's left, in priority order:**
1. **Phase 7 — Final Consolidation Audit and Retirement.** Not started. This is the actual
   ternuxx-retirement work the owner's original directive was ultimately for: re-audit against the
   final state of both repos, confirm every `FEATURE-MATRIX.md`/`FILE-MIGRATION-MATRIX.csv` row has a
   real disposition (not just a classification), resolve every remaining open ternuxx PR/branch,
   generate the final migration coverage report, and only then archive (never delete) `ternuxx`.
2. Mechanical loose ends: rebuild `dist/` for the ADR-0004 fix (CONSOL-401, still NOT_STARTED); backfill
   `FILE-MIGRATION-MATRIX.csv`'s `migration_commit_or_pr` column for the rows actually touched this
   session (adb/backup/ssh/cron).
3. Optional, not urgent: GUI sections in `lib/ternux-gui.py` for `adb`/`backup`/`ssh`/`cron` (CONSOL-008's
   "grow incrementally" recommendation); the still-open Phase 0 stretch items (exhaustive per-branch
   content diffs beyond the ones already sampled, ternuxx's `tests`/`schemas`/`tools` directories never
   opened).

Don't restart any of CONSOL-300/301/302/303 from scratch in a future session — all four are genuinely
complete end-to-end for their now-decided scope. None of these are placeholders.

Statuses (same vocabulary as `docs/project/REQUIREMENTS-TRACKER.md`): `NOT_STARTED`, `IN_PROGRESS`,
`BLOCKED`, `IMPLEMENTED`, `TESTING`, `VERIFIED`, `COMPLETED`, `DEFERRED`. A row is `COMPLETED` only when
its acceptance criteria actually passed — not because a document was written about it.

**If you are picking this up in a new session: read `README.md` in this directory, then this file's
"Next action" lines below, in order. Don't restart the audit from scratch — `AUDIT-REPORT.md`,
`BRANCH-AND-PR-AUDIT.md`, and `FEATURE-MATRIX.md` already exist and are grounded in a direct read of both
repos as of 2026-12-09, not guesses.**

**Methodology note, learned the hard way during this session:** if you need to run a long-lived process
(a full test suite, anything backgrounded) against one branch, do it from a separate `git worktree`, not
from the same working directory you'll keep running `git checkout`/`git stash` in. A first baseline run in
this session got contaminated exactly that way (branch-switched mid-run) and had to be discarded and
redone in `git worktree add <path> main`. The worktree can be removed with `git worktree remove <path>`
once you're done with it; it was left in place at the end of this session for potential reuse — check
`git worktree list` before creating a new one.

## Phase 0 — Audit and Baseline

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| CONSOL-000 | Record exact baseline SHAs, branches, tags, PRs for both repos | `BRANCH-AND-PR-AUDIT.md` | Live `gh api`/`gh pr list` pulls, not cached assumptions | COMPLETED | ternux HEAD `79ca9ccb` (1 ahead of origin, unpushed); ternuxx `main` shallow-cloned 2026-12-09. Full branch/PR/tag lists recorded. |
| CONSOL-001 | Independent audit of ternux's existing capabilities (destination side) | `AUDIT-REPORT.md` | Grounded in `REQUIREMENTS-TRACKER.md`, ADRs, `lib/` inventory — not prior-session claims | COMPLETED | Domain-by-domain findings for all 9 brief domains plus licensing and CLI surface |
| CONSOL-002 | Independent audit of ternuxx's existing capabilities (source side) | `AUDIT-REPORT.md` | Grounded in `CURRENT_STATE.md`, `docs/architecture/*`, `lib/` module docstrings — skeptical of verification claims | COMPLETED | Domain-by-domain findings; 3 corrections to the original task brief identified and documented |
| CONSOL-003 | Resolve the two PR-identity discrepancies in the original task brief | `BRANCH-AND-PR-AUDIT.md` | Live PR state checked, not assumed | COMPLETED | Ternuxx PR #35 ≠ license PR (that's #29); ternux's own unrelated PR #35 (PolyForm, rejected) disambiguated from it |
| CONSOL-004 | Fix the stale ADR-0004 Apache-2.0 claim (brief §6 explicitly flagged this risk) | `docs/next/architecture/ADR/0004-shared-manager-contract.md` | English text matches the already-corrected Bangla sibling and the actual 2026-12-07 relicense decision | COMPLETED | Two lines corrected (Context + Consequences); Bangla version was already correct, used as the reference wording. **Not yet rebuilt into `dist/`** — the site's generated HTML under `dist/docs/next/architecture/ADR/0004-shared-manager-contract.html` still has the old text until the project's normal doc-build step runs. |
| CONSOL-005 | Domain-level feature matrix | `FEATURE-MATRIX.md` | Every domain in the brief's §5 taxonomy classified | COMPLETED | 13 rows, domain granularity |
| CONSOL-006 | File-level migration matrix (126 ternuxx `lib/` files + ternux equivalents) | `FILE-MIGRATION-MATRIX.csv` | Every file gets source/destination/classification/verification/notes columns per brief §4 | COMPLETED | All 126 `lib/` files (95 `.py`, 30 `.sh`, 1 `.html`) classified, grouped by the same domain taxonomy as `FEATURE-MATRIX.md`. Breakdown: MIGRATE 26, DUPLICATE 26, IMPROVE 21, PARTIAL 18, ALREADY_PRESENT 16, OBSOLETE 13, RESEARCH_ONLY 5, HISTORICAL 1. `lib/proot_alpine.py` individually flagged as a compat-fix module, not a shipped Alpine profile. `migration_commit_or_pr` column is intentionally blank until a row's actual migration happens — don't backfill it speculatively. |
| CONSOL-007 | Per-branch unique-commit diff for both repos (brief §2.3) | `BRANCH-AND-PR-AUDIT.md` | Every branch with commits not on `main` gets a disposition, not just a name in a list | COMPLETED | Full sweep via batched `gh api compare`: all 133 ternux + all 17 ternuxx branches diffed against their own `main`, not sampled. ternux: 99/133 fully merged, 34 with unique commits — all superseded pre-v3 WIP, none relevant to consolidation. ternuxx: 8/17 fully merged, 9 with unique commits — all map onto already-classified domains (P12 licensing/research, X11 recovery), nothing new. No branch content was missed that would change any `FEATURE-MATRIX.md`/`FILE-MIGRATION-MATRIX.csv` classification. |
| CONSOL-008 | Dedicated comparison: `apps/management-center.c` (ternuxx) vs. `lib/ternux-gui.py` (ternux GUI-001/002) | `GUI-CLIENT-COMPARISON.md` | Explicit migrate/merge/discard call with rationale | COMPLETED (recommendation given; not an owner decision yet) | Structural comparison done: 2,409-line C file, ~75 named widgets, 119 `static` functions, business logic embedded directly in C (not a thin wrapper). Recommendation: don't port the C code; keep growing `ternux-gui.py` one thin-adapter section at a time, only after the matching CLI command exists (same order GUI-002 already followed). Content of the 119 functions beyond their names was not read — flag for later if the owner wants a specific domain looked at closer. |
| CONSOL-009 | Ternux's own test baseline recorded | `tests/focused.sh` (253 cases) | Full suite run cleanly, failures classified regression vs. pre-existing | COMPLETED | Run in an isolated `git worktree` on `main` (not `~/ternux`'s own working directory, after an earlier run was invalidated by switching branches mid-run in the same directory — see note below). Result: **231 pass / 22 fail**. One real regression found and fixed on `main` directly (commit `bce2bc4`): commit `79ca9cc` added `docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md` without registering it in `docs/DOCUMENT-SCOPE.md`/`bn/docs/DOCUMENT-SCOPE.md`, failing `tests/document_scope.py`. The other 21 failures are consistent across two independent runs and are sandbox-environment limitations, not regressions: no GPG keyring (APT signing tests), no real X11/XFCE session (desktop-session tests), missing bundled helper binaries/`tools/verify_release_artifact_run.sh` (release-artifact tests), no network path for curl/wget fallback testing, etc. — all the kind of thing that needs a real Termux+device environment per the owner's own evidence taxonomy, not a bug. Full failing-test list and categorization in this row's evidence; not reproduced in full here to avoid duplicating `tests/focused.sh`'s own output. |
| CONSOL-010 | Ternuxx's own test baseline recorded | `scripts/repo_test.sh` (`python3 -m unittest discover -s tests` + `tests/test_cli_help.sh`) | Full suite run, failures classified | COMPLETED | Full (non-shallow) clone + `pip install -r requirements-dev.txt` (PyYAML only). Result: **1,380 pass / 20 fail / 4 errors, out of 1,404.** ~21 of the 24 are environment-dependent (no real Native Termux process supervision, no X11 session, no `bwrap` sandbox, missing `dpkg-deb` — all of `test_desktop_lifecycle_fixture` (9 fail+1 error), `test_desktop_supervisor` (6 fail), `test_cli_entrypoint` (1 error), `test_p12_mesa_build_evidence` (1 fail+2 errors), `test_proot_alpine`'s sandbox test (1 fail)). **3 are a genuine ternuxx-side pre-existing bug, not environment-related**: `test_proot_setup_catalog_lists_only_complete_install_profiles`, `test_managed_guest_install_catalog_comes_from_pinned_profiles`, and `test_debian_install_cli`'s unknown-route test all fail because Alpine is leaking into the "complete/managed" install-profile catalog when it shouldn't (expected `{debian, ubuntu}`, got `{debian, ubuntu, alpine}`; the unknown-route CLI test gets an Alpine install suggestion instead of the expected "not yet managed" error). **This independently corroborates `FILE-MIGRATION-MATRIX.csv`'s existing note that `proot_alpine.py` is a compat-fix module, not a shipped profile** — ternuxx's own test suite agrees Alpine isn't actually ready, it's just not being filtered out correctly. Not ternux's or this session's bug to fix (read-only audit of an external repo); noted here as further evidence against treating ternuxx's PRoot catalog as production-ready. |

**Phase 0 is now fully complete (CONSOL-000 through CONSOL-010 all COMPLETED).** Phase 1's plan
(`MIGRATION-PLAN.md`) is also already drafted. Next real work starts at Phase 2 (CONSOL-200, ternux's
own typed management core) or Phase 3's CONSOL-301 (ADB diagnostics, which doesn't depend on CONSOL-200)
— see `MIGRATION-PLAN.md` for the full ordering and reasoning.

## Phase 1 — Architecture Reconciliation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-100 | Final prioritized migration plan from the completed file matrix | COMPLETED | `MIGRATION-PLAN.md`: ADB diagnostics first (no core dependency), then ternux's own typed core (CONSOL-200), then SSH/backup/terminal in that order, GUI sections trailing each CLI step. PRoot/display/AI-NPU/management-center.c explicitly out of scope. |

## Phase 2 — Core Management Consolidation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-200 | Design and implement ternux's own typed management core per ADR-0004's accepted decision | **CORRECTED, see `MIGRATION-PLAN.md`** | A deep read of `lib/manager.sh` (not just the ADR text) on 2026-12-09 found this substantially already built for the `manager.*` namespace: operation registry, capability catalog, plan-id+preview+confirm, atomic journal with crash recovery — all real, device-evidenced. Phase 0's audit calling ADR-0004 "accepted but unbuilt" was wrong; it only read the ADR, not the implementation that followed it. Revised plan: extend the existing registry (CONSOL-301) rather than build a parallel one. |

## Phase 3 — Feature Consolidation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-300 | SSH (greenfield design, informed by ternuxx's preview-first pattern) | COMPLETED (both read-only diagnostic and enroll/start/stop mutation) | Read-only diagnostic (`manager.ssh`, MANAGER-007) plus the mutation (`tx manager ssh enroll --key "..."` / `start` / `stop`, MANAGER-010). Owner explicitly chose the fuller scope (enroll + service start/stop, not enroll alone) when asked. Key safety decision: `tx manager ssh start` unconditionally overrides Termux's all-interfaces default with `-o ListenAddress=127.0.0.1` — ternux never widens SSH exposure on its own; a user wanting LAN-reachable SSH still has to run `sshd` themselves outside ternux's management. **Verified for real on this device** (isolated `PREFIX` so real state tracking was untouched): started the real `sshd`, proved loopback-only via a live competing-bind test against the device's actual LAN IP, confirmed idempotent start and clean stop. Automated suite grew to 28 cases. Full-suite regression: 232/253, identical fail list to CONSOL-302's run (diff-confirmed), zero new regressions. |
| CONSOL-301 | ADB/Shizuku read-only diagnostics | COMPLETED | `manager.adb` added to ternux's existing `TNX_MANAGER_OPERATION_HANDLER` registry in `lib/manager.sh` — see `docs/project/REQUIREMENTS-TRACKER.md` MANAGER-005 for full evidence. Confirms the registry generalizes to a new domain with zero changes to dispatch/capability-catalog machinery. This was the "prove the pattern first" step from `MIGRATION-PLAN.md`'s revised ordering. **Full-suite regression check on this branch: 232 pass / 21 fail out of 253** — exactly one fewer failure than `main`'s own clean baseline (231/22), the difference being this branch's earlier `DOCUMENT-SCOPE.md` fix; the same 21 remaining failures are identical environment-dependent cases, confirming no regression from this change. |
| CONSOL-302 | Backup/recovery/continuity | COMPLETED (both read-only inventory and create/restore mutation) | Read-only increment (`manager.backup`, MANAGER-006) plus the mutation increment (`tx manager backup create` / `tx manager backup restore --apply sha256:MANIFEST_HASH`), mirroring `manager.migrate`'s plan-id + preview + atomic journal pattern exactly: create is purely additive (new backup dir, atomic rename into place, no existing file touched); restore journals every file it's about to overwrite first, requires the caller to pass the exact manifest hash shown by the inventory, and refuses when any guest whose `distros/NAME/profile` would be overwritten isn't `STOPPED` or unregistered. Two real bugs found and fixed by actually testing the round-trip (not just by inspection): (1) the guest-skip precheck originally walked *current* live state instead of the *backup's own manifest* -- a guest removed since the backup was taken would never even be considered for skipping, so restore would have silently recreated it; (2) a `chmod 500` on the finished backup directory broke normal deletion/cleanup, including the test harness's own `rm -rf`. **Verified for real on this device**: created an actual backup of the live `TERNUX_STATE_DIR` (state/phases/4 guest profiles, hashes confirmed identical before and after), then attempted to restore that *same* backup back onto itself as a safe no-op -- it was correctly **refused** because 2 of the 4 real installed guests (`debian`, `alpine`) are registry-lifecycle `READY`, proving the liveness safety gate holds against real state, not just mocks (`kali` is `STOPPED` and `ubuntu` is unregistered -- both fine; the all-or-nothing design still blocks the whole restore when any guest in the manifest is unsafe). The verification backup was deleted afterward, leaving the device exactly as found. Automated: `tests/manager_api.sh` grew from 23 to 26 cases (full create->drift->restore round trip, running-guest block, stale-hash refusal); `manager.backup`'s capability-catalog entry updated to `mutating`/`variable` args, matching `manager.boot`/`manager.migrate`'s precedent for "sometimes read, sometimes mutates" operations. Full-suite regression after the mutation increment: 232/253, identical fail list to CONSOL-303's run (diff-confirmed), zero new regressions. |
| CONSOL-303 | Terminal broker + cron/automation | COMPLETED (cron diagnostic + enable/disable mutation; terminal broker deliberately not started) | `manager.cron` (MANAGER-008) plus the mutation `tx manager cron enable/disable --job backup-create` (MANAGER-010 — note: tracker ID MANAGER-011, see REQUIREMENTS-TRACKER.md). Scoping decision made explicitly with the owner before building: exactly one hardcoded, named job (periodic `backup create`, the one cron use case with no destructive risk), never a generic schedule-any-command primitive — cron has no single obvious target the way SSH ("append a key") or backup ("copy allowlisted files") did, so this needed a product decision first, not just mechanics. Manages ternux's own crontab lines via a `# ternux:cron:JOB` marker, same append-safely/idempotent pattern as `manager.ssh enroll`; verified a pre-existing unrelated crontab line survives both enable and disable untouched. Real `cronie` isn't installed on this device (mirrors SSH's own OpenSSH-happened-to-be-installed asymmetry) so this was tested against a `PATH`-level fake `crontab` stub rather than the real binary. **Terminal broker scoped out of this pass, not silently dropped**: ternux already has direct guest shell access under the same local trust boundary a broker would otherwise provide. Full-suite regression: 232/253, identical fail list to CONSOL-300's run (diff-confirmed), zero new regressions. |

## Phase 4 — Documentation and Provenance

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-400 | `LICENSE-AND-PROVENANCE.md` | COMPLETED | Both projects confirmed GPL-3.0-or-later, owner-authored, no licensing blockers on any matrix row. Carries forward the PolyForm historical ambiguity plus a new finding: ternux's own rejected branch `codex/license-terms-review-20261016` is the likely source of the same abandoned scheme in ternuxx's first commit (working hypothesis, not confirmed by content diff) |
| CONSOL-401 | Rebuild `dist/` for the ADR-0004 fix (CONSOL-004) | NOT_STARTED | Needs the project's normal doc-build command; not run yet |

## Phase 5 — Full Validation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-500 | Test and acceptance evidence consolidated | COMPLETED | `TEST-AND-ACCEPTANCE.md`: both baselines, per-feature regression diffs (all byte-for-byte identical since the first fix), `tests/manager_api.sh` growth 17→29 cases, explicit "what has NOT been verified" section |

## Phase 6 — Physical Device Verification

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-600 | Real-device verification, separated from fixture/mock evidence | COMPLETED (for the features that could be safely exercised) | `manager.backup` and `manager.ssh` verified for real on this device (see `TEST-AND-ACCEPTANCE.md`); `manager.cron`'s crontab-editing logic was NOT verified against a real `cronie` (not installed on this device) — tested via a `PATH`-level stub instead, documented as a limitation rather than silently claimed. No cold-boot or sustained-workload evidence for any feature — not needed at this risk level, but explicitly unverified rather than assumed. |

## Phase 7 — Final Consolidation Audit and Retirement

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-700 | Re-audit against final state of both repos (drift check) | COMPLETED | Live re-check via `gh api`: ternuxx `main` is still exactly `419f910...`, the same SHA as the Phase 0 audit — zero drift since this effort began. ternux's own GitHub state also unchanged (nothing pushed yet). |
| CONSOL-701 | Final migration coverage report | COMPLETED | `RETIREMENT-REPORT.md` + `FILE-MIGRATION-MATRIX.csv` (126/126 rows classified; 14 rows now carry a real destination commit SHA, backfilled from NOT_STARTED placeholders) |
| CONSOL-702 | No duplicate manager/service owner | COMPLETED | Confirmed via grep: `lib/manager.sh` is still the only file declaring an `OPERATION_HANDLER`-style registry; nothing parallel was introduced across all four Phase 3 features |
| CONSOL-703 | No ternuxx runtime dependency | COMPLETED | Confirmed via grep: the only "ternuxx" mentions in `lib/manager.sh` are 4 provenance comments, zero code paths |
| CONSOL-704 | Ternuxx PRs resolved (including #43) | **NOT MET** | `#43` (ternuxx, open) still open — reviewed, low migration relevance, but not closed/merged. This is a real retirement blocker, not yet actioned. |
| CONSOL-705 | Retirement report with exact SHAs | COMPLETED | `RETIREMENT-REPORT.md` |
| CONSOL-706 | Merge `migration/ternuxx-consolidation` → `main` | **NOT MET, awaiting explicit confirmation** | 20 commits ready; not merged |
| CONSOL-707 | Push `main` to `origin` | **NOT MET, awaiting explicit confirmation** | Nothing from this entire effort (or the 3 unrelated prior commits) has been pushed yet |
| CONSOL-708 | Archive (not delete) `soobujmiah/ternuxx` | **NOT MET, blocked on CONSOL-704/706/707** | The actual retirement action; deliberately last |

**Phase 7 is NOT complete.** The audit/report portion is done; the three remaining items (resolve PR #43,
merge, push, then archive) are real actions on shared state, each proposed to the owner rather than
assumed, per `RETIREMENT-REPORT.md`'s own "what this means concretely" section.

## Unrelated work completed alongside this audit (not part of the consolidation, logged here only for
## session continuity since it touched the same branch history)

| ID | Requirement | Status | Notes |
|---|---|---|---|
| GUI-002 (Phases A/B/C) | Native Manager GUI restart button + manager-service section + backend section | IN_PROGRESS, wiring complete | Done on `main` (not this branch), left **uncommitted** for the owner to review before committing. See `docs/project/REQUIREMENTS-TRACKER.md` GUI-002 row for full detail. |
