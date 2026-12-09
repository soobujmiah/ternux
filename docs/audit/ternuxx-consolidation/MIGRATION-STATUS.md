---
title: "Ternuxx consolidation: migration status tracker"
description: "Living, phase-by-phase status of the ternuxx→ternux consolidation. Read this first in any new session."
lang: "en"
---

## Ternuxx consolidation: migration status tracker

**Current phase: Phase 0 (Audit and Baseline) — in progress; Phase 1 (plan) already drafted ahead of
Phase 0's full close since enough was known to do so safely.** Branch:
`migration/ternuxx-consolidation`, not yet merged to `main`, not yet pushed.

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
| CONSOL-010 | Ternuxx's own test baseline recorded | n/a | What ternuxx's own suite reports on its `main`, for comparison after any port | NOT_STARTED | Not attempted — would need a full (non-shallow) clone and its dev dependencies |

**Phase 0 exit condition: CONSOL-006 through CONSOL-009 complete. Only CONSOL-010 (ternuxx's own test
baseline) remains** — it needs a full, non-shallow clone of ternuxx with its own dev dependencies
installed, a bigger lift than this session's shallow-clone audit allowed. Phase 1's plan
(`MIGRATION-PLAN.md`) was already drafted since enough was known to do so safely without CONSOL-010.

## Phase 1 — Architecture Reconciliation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-100 | Final prioritized migration plan from the completed file matrix | COMPLETED | `MIGRATION-PLAN.md`: ADB diagnostics first (no core dependency), then ternux's own typed core (CONSOL-200), then SSH/backup/terminal in that order, GUI sections trailing each CLI step. PRoot/display/AI-NPU/management-center.c explicitly out of scope. |

## Phase 2 — Core Management Consolidation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-200 | Design and implement ternux's own typed management core per ADR-0004's accepted decision | NOT_STARTED | This is the actual prerequisite for the SSH/backup/terminal MIGRATE candidates in `FEATURE-MATRIX.md` — none of those should be started before this lands, or they'll bolt onto nothing |

## Phase 3 — Feature Consolidation

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-300 | SSH (greenfield design, informed by ternuxx's preview-first pattern) | NOT_STARTED | Blocked on CONSOL-200 |
| CONSOL-301 | ADB/Shizuku read-only diagnostics | NOT_STARTED | Smallest, lowest-risk candidate — could plausibly go before CONSOL-200 since it has no mutation path |
| CONSOL-302 | Backup/recovery/continuity | NOT_STARTED | Blocked on CONSOL-200 |
| CONSOL-303 | Terminal broker + cron/automation | NOT_STARTED | Blocked on CONSOL-200 |

## Phase 4 — Documentation and Provenance

| ID | Requirement | Status | Notes |
|---|---|---|---|
| CONSOL-400 | `LICENSE-AND-PROVENANCE.md` | COMPLETED | Both projects confirmed GPL-3.0-or-later, owner-authored, no licensing blockers on any matrix row. Carries forward the PolyForm historical ambiguity plus a new finding: ternux's own rejected branch `codex/license-terms-review-20261016` is the likely source of the same abandoned scheme in ternuxx's first commit (working hypothesis, not confirmed by content diff) |
| CONSOL-401 | Rebuild `dist/` for the ADR-0004 fix (CONSOL-004) | NOT_STARTED | Needs the project's normal doc-build command; not run yet |

## Phase 5 — Full Validation
## Phase 6 — Physical Device Verification
## Phase 7 — Final Consolidation Audit and Retirement

All `NOT_STARTED`. Not reachable before Phases 0–4 above.

## Unrelated work completed alongside this audit (not part of the consolidation, logged here only for
## session continuity since it touched the same branch history)

| ID | Requirement | Status | Notes |
|---|---|---|---|
| GUI-002 (Phases A/B/C) | Native Manager GUI restart button + manager-service section + backend section | IN_PROGRESS, wiring complete | Done on `main` (not this branch), left **uncommitted** for the owner to review before committing. See `docs/project/REQUIREMENTS-TRACKER.md` GUI-002 row for full detail. |
