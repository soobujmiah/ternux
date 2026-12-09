---
title: "Ternuxx → Ternux consolidation: overview"
description: "Entry point for the ternuxx consolidation/retirement effort. Read this first, then MIGRATION-STATUS.md."
lang: "en"
---

## Ternuxx → Ternux consolidation: overview

Owner decision (recorded 2026-12-09): `ternux` (this repository) is the permanent primary project.
`ternuxx` (`soobujmiah/ternuxx`) is to be retired after every valuable, verified, legally transferable
contribution it holds has been folded into ternux. This directory tracks that work.

**Do not confuse this with ternux's own existing `docs/audit/*-2026-12-02.md` series** (`PHASE-0-AUDIT-SUMMARY`,
`FILE-INVENTORY`, `FEATURE-MATRIX.md`, `NATIVE-MANAGER-AUDIT`, etc.). Those are ternux's own V3
self-audit, already complete, tracked in `docs/project/REQUIREMENTS-TRACKER.md` Phase 0. This directory is
a separate, narrower effort: auditing a *second, external* repository and deciding what — if anything —
crosses over.

## Read order

1. **`MIGRATION-STATUS.md`** — the living phase-by-phase tracker. Start here in any new session; it says
   what is done, what is next, and what evidence backs each claim.
2. `AUDIT-REPORT.md` — Phase 0 findings: what ternux already has vs. what ternuxx actually contains,
   including corrections to the original task brief's stale assumptions.
3. `BRANCH-AND-PR-AUDIT.md` — git-level state of both repositories at audit time.
4. `FEATURE-MATRIX.md` — domain-level migration classification (ALREADY_PRESENT / MIGRATE / MERGE /
   IMPROVE / PARTIAL / RESEARCH_ONLY / HISTORICAL / DUPLICATE / OBSOLETE / BLOCKED).
5. `FILE-MIGRATION-MATRIX.csv` — the same classification at file level, for all 126 ternuxx `lib/` files.
6. `LICENSE-AND-PROVENANCE.md` — current license state for both projects and one carried-forward
   historical ambiguity (not a migration blocker).
7. `GUI-CLIENT-COMPARISON.md` — `apps/management-center.c` vs. `lib/ternux-gui.py`, with a recommendation
   (not yet an owner decision).
8. `MIGRATION-PLAN.md` — Phase 1 output: build order (ADB diagnostics, then ternux's own typed core,
   then SSH/backup/terminal, GUI sections trailing each).
9. `TEST-AND-ACCEPTANCE.md` — Phase 5 output: consolidated test evidence across every feature built,
   with an explicit "what has NOT been verified" section.
10. `RETIREMENT-REPORT.md` — Phase 7 output. **Read this before assuming ternuxx can be archived** — as
    of its last update, it is not yet archived, and the document says exactly why.

Every file this directory's phases call for now exists. `MIGRATION-STATUS.md` remains the one to check
for current status, since individual documents are not re-edited after their phase completes unless a
finding in them turns out to be wrong.

## Working rules carried from the owner's directive

- Ternux's existing architecture, commands, config, and release (`v3.0.0`) stay intact. Nothing here
  replaces working ternux code just because ternuxx has a newer-looking equivalent.
- No bulk copy. Every file/feature gets its own classification and, where migrated, its own small,
  reviewable commit.
- Ternuxx is archived, never deleted, and only after every acceptance item in `MIGRATION-STATUS.md` Phase 7
  is checked off.
- Work happens on `migration/ternuxx-consolidation` (this branch), not on `main`, until a phase's output is
  ready for its own reviewable commit/PR into `main`.
