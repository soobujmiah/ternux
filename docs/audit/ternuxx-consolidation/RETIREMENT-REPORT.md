---
title: "Ternuxx consolidation: retirement report"
description: "Status against every retirement-readiness condition. Honest status, not a completion claim -- ternuxx has NOT been archived yet."
lang: "en"
---

## Retirement report

**Status: NOT YET ARCHIVED.** This report exists to make the exact remaining blocker visible, per the
owner's own directive ("if a genuine blocker prevents safe archival, keep the repository active
temporarily and report the exact blocker; do not falsely report completion"). Read this top line before
anything else in this document.

## Exact SHAs recorded for the retirement record

- **ternuxx `main`**: `419f9109b7e210d230d72faf9e17213a2e247f50` — unchanged since the Phase 0 audit
  began (2026-11-05 commit date; re-verified via live `gh api` call during this report, same SHA, no
  drift).
- **ternux `main`** (local, not yet pushed): `bce2bc4...` (3 commits ahead of `origin/main`'s
  `b4f2fd0...` — the research-archive commit, the unrelated GUI-002 feature, and the `DOCUMENT-SCOPE.md`
  fix; none of these three are this consolidation effort's own commits, they predate/sit alongside it).
- **`migration/ternuxx-consolidation`** (local, not pushed, not merged): 20 commits ahead of `main`,
  branched from `main` at `7dc1562`.
- **ternuxx open PR**: `#43` ("docs: refresh current P12 runtime state") — still `OPEN`, unchanged.
- **ternuxx closed-unmerged PR**: `#29` ("Record GPL project license decision") — reviewed in
  `LICENSE-AND-PROVENANCE.md`; its disposition (GPL-3.0-or-later, resolved by the owner separately) makes
  the PR itself moot, not something that needs merging.
- **ternux open PR**: `#393` (repo-knowledge sync) — unrelated to this effort, still `OPEN`, unchanged.

## Retirement checklist (owner's directive §13)

| # | Condition | Status |
|---|---|---|
| 1 | Final accepted migration merged into ternux `main` | **NOT MET** — sits on `migration/ternuxx-consolidation`, unmerged |
| 2 | Final migration commit SHA verified | Pending #1 — branch tip is `a072deb`, not yet a `main` SHA |
| 3 | Final migration coverage report | Done — this document + `FILE-MIGRATION-MATRIX.csv` (126/126 rows classified, 14 with a real destination commit recorded) |
| 4 | All critical tests and CI checks verified | Done locally (`tests/manager_api.sh` 29/29, `tests/focused.sh` 232/253 with an unchanged, documented failing set, `docs_check.py`/`document_scope.py` passing) — **CI itself has not run**, since nothing is pushed |
| 5 | Licensing and provenance verified | Done — `LICENSE-AND-PROVENANCE.md`: both projects GPL-3.0-or-later, owner-authored, zero blockers |
| 6 | No required runtime dependency points to ternuxx | Done — confirmed by direct grep: `lib/manager.sh`'s only mentions of "ternuxx" are four provenance comments, zero code paths, zero imports/sourcing |
| 7 | Ternux documentation and installer references verified | Done for the features built (`docs/CLI.md`/`bn/docs/CLI.md` updated and bilingual-doc-checked for every new command); `dist/` static site **not yet rebuilt** for the ADR-0004 fix (CONSOL-401, tracked, not blocking) |
| 8 | Ternuxx open PRs resolved, including #43 | **NOT MET** — #43 is still open on ternuxx; reviewed but not merged, closed, or otherwise dispositioned (it's a routine state-sync PR with low migration relevance per `BRANCH-AND-PR-AUDIT.md`, but "low relevance" is not the same as "resolved") |
| 9 | Closed-unmerged PRs reviewed for useful content | Done — `#29` reviewed, its content (the GPL decision) is superseded by the owner's own later, separate relicense decision |
| 10 | Important branch-only work preserved | Done — full sweep of all 17 ternuxx + 133 ternux branches (`BRANCH-AND-PR-AUDIT.md`); nothing unique found that isn't already captured |
| 11 | Relevant tags/releases preserved | Not modified by this effort; ternuxx has one tag (`native-mesa-adreno825-2026.10.27`), untouched |
| 12 | Final retirement report generated | This document |
| 13 | Durable source archive / recoverable snapshot created | **NOT MET** — no snapshot has been created yet; GitHub's own archive action (not deletion) will itself be the durable record once performed |
| 14 | Original ternuxx `main` SHA and final snapshot SHA recorded | Original SHA recorded above; "final snapshot SHA" is the same SHA, since ternuxx has not changed and will not be modified before archival |

## What this means concretely

**Three real actions remain, each a distinct decision point, not yet taken:**

1. **Merge `migration/ternuxx-consolidation` into `main`** (local, reversible, no GitHub visibility yet).
2. **Push `main` to `origin`** (makes this work visible on GitHub — the first point where this stops
   being purely local).
3. **Archive `soobujmiah/ternuxx`** (the actual retirement action; archival, not deletion, per the
   owner's directive; irreversible-feeling enough that it should be the last step, done only once 1 and 2
   are confirmed landed).

None of these three were performed while writing this report. They are each the kind of action — shared
state, visible to others, not something to silently batch — that gets proposed, not assumed, regardless
of the broad delegation already given for the feature-building work itself.

## Final recommendation

Ternux is functionally independent of ternuxx already (confirmed: zero runtime dependency, zero import,
zero submodule reference). The four Phase 3 feature domains the owner's directive prioritized are each
complete end-to-end with real-device verification where a real device could safely exercise them. The
remaining blockers to archival are entirely procedural (merge, push, resolve PR #43, then archive) rather
than technical — there is no unfinished engineering work standing between the current state and a safe
retirement, only three explicit confirmations.
