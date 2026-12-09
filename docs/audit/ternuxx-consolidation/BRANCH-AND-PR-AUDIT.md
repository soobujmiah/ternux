---
title: "Ternuxx consolidation: branch and PR audit"
description: "Git-level state of both repositories at the time of the Phase 0 audit (2026-12-09)."
lang: "en"
---

## Branch and PR audit (captured 2026-12-09)

Live state, pulled directly via `gh api`/`gh pr list`/`gh repo view` — not from memory or prior reports.

## ternux (this repository)

- Default branch `main`. HEAD at audit time: `79ca9ccb` (1 commit ahead of `origin/main`, **not yet
  pushed** — "docs: archive ternuxx's ternux-relevant native-Termux research", adds
  `docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md`).
- 134 branches total. Branches matching management/recovery/security/graphics/migration keywords:
  `codex/display-migration-transaction`, `codex/license-terms-review-20261016`,
  `feature/wallpaper-apply-manager`, `fix/managed-htp-extension-prerequisites`,
  `security/phase1-sec-fixes`, `work/v3-manager-contract-site-refresh`. Not individually diffed in this
  pass — flag for a follow-up unique-commit check before archiving anything.
- Open PRs: **#393** (repo-knowledge sync, matches task brief).
- Closed-and-unmerged PRs (last 50): **#385** ("docs: add independent engineering and global competitor
  analysis (draft)") — not reviewed for salvageable content in this pass.
- Tags: `v3.0.0`, `v2.0.1`, `v2.0.0`, `v1.4.0`, plus three dated benchmark/probe tags
  (stable-diffusion-vulkan, qnn-native-probe, llama-vulkan/htp). `v3.0.0` is the current release; do not
  touch its assets per the owner's directive.
- A historical ternux PR **also numbered #35** exists and is unrelated to ternuxx: it proposed a PolyForm
  Noncommercial license for ternux and was rejected (see ternux's own relicense decision in
  `REQUIREMENTS-TRACKER.md`, resolved 2026-12-07 as GPL-3.0-or-later from the next release onward,
  v3.0.0 and earlier staying Apache-2.0). **Do not confuse this with ternuxx PR #35 below — different
  repository, different PR, coincidental number.**

## ternuxx (`soobujmiah/ternuxx`)

- Default branch `main`. 18 branches total — far fewer than ternux's 134, and all but one are
  `codex/p12-*` or `codex/production-p12` / `codex/recover-stale-external-x11-*` / `audit/*` branches
  (P12 accelerator-qualification and licensing-audit work).
- Open PRs: **#43** — "docs: refresh current P12 runtime state" (matches task brief; modifies
  `CURRENT_STATE.md` and `docs/audit/document-inventory.json` only — a routine state sync, low migration
  relevance).
- Closed-and-unmerged PRs: **#29** — "Record GPL project license decision"
  (`codex/p12-hexagon-sdk-license-audit`). **This is the actual unmerged licensing PR, not #35.**
- **Correction to the original task brief:** the brief describes ternuxx PR #35 as "proposed license
  terms, previously closed without merging." The real PR #35 is *"Add safe previewed HTP runtime
  removal,"* **merged** 2026-10-30 (147 targeted tests passed; explicitly notes "No live inference or
  thermal test was run," consistent with the AI/NPU qualification gap noted in `AUDIT-REPORT.md`). The
  brief's claim about #35 should not be propagated into any later deliverable.
- Tags: one — `native-mesa-adreno825-2026.10.27`.

## Follow-up work not yet done

- Per-branch unique-commit diffing against each repo's own `main` (task brief §2.3) — only the branch
  *names* were enumerated here, not their content. Needed before any branch can be dispositioned as safe
  to drop at ternuxx archival time.
- GitHub Actions workflow/run history and release assets were not pulled in this pass.
