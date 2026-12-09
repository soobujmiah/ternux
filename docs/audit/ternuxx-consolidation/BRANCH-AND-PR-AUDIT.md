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

## Unique-commit diff: ternux's keyword-matched branches (via `gh api compare`, 2026-12-09)

The 6 branches flagged by name-matching above were actually diffed against `main` (not just listed):

| Branch | Ahead of main | Disposition |
|---|---|---|
| `codex/display-migration-transaction` | 0 | Fully merged, no unique content. Safe to delete whenever the owner does routine branch cleanup; not blocking. |
| `feature/wallpaper-apply-manager` | 0 | Fully merged, no unique content. |
| `fix/managed-htp-extension-prerequisites` | 0 | Fully merged, no unique content. |
| `security/phase1-sec-fixes` | 0 | Fully merged, no unique content. |
| `work/v3-manager-contract-site-refresh` | 0 | Fully merged, no unique content. |
| `codex/license-terms-review-20261016` | 3 (behind main by 1133) | **Not safe to silently drop — historically significant, but superseded.** Commits: "docs: stage license terms for owner review", "docs: fix licensing draft references", "ci: require opt-in for new Vulkan releases". Touches `LICENSE`, `LICENSE-APACHE-2.0`, `LICENSE-COMMERCIAL-ADDENDUM.md`, `LICENSE-SCOPE.md`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `TRADEMARKS.md` — this is almost certainly the actual source of the rejected PolyForm Noncommercial + commercial-addendum proposal that `REQUIREMENTS-TRACKER.md` records as "PR #35 (PolyForm Noncommercial proposal) was rejected and closed without merging" (resolved 2026-12-07 in favor of GPL-3.0-or-later). **Working hypothesis worth carrying into `LICENSE-AND-PROVENANCE.md`:** ternuxx's own `docs/readiness/LEGAL-IP.md` records that *ternuxx's first commit* claimed this exact same scheme (PolyForm + "Ternux commercial-use addendum") and referenced the same two missing filenames (`LICENSE-SCOPE.md`, `LICENSE-COMMERCIAL-ADDENDUM.md`) that exist in *this* ternux branch. The coincidence in filenames and scheme across two different repositories is strong circumstantial evidence this ternux branch is where ternuxx's first commit drew its (later-abandoned) license claim from — not proven, but worth a direct content diff before the final provenance writeup. No action needed on the branch itself: the proposal was rejected, the branch is safely superseded, nothing to migrate from it. |

## Follow-up work not yet done

- The remaining ~128 ternux branches and 12 ternuxx branches (everything not keyword-matched above) have
  not been individually diffed against their own `main` — only enumerated by name. Given ternux's current
  `main` is already 500–1100+ commits ahead of every one of the 6 branches checked above, most of the
  remaining branches are very likely equally stale/merged, but this is an assumption, not yet verified
  per-branch. Next action for a future session: batch the same `gh api compare` check across the full
  branch list rather than hand-picking by keyword.
- GitHub Actions workflow/run history and release assets were not pulled in this pass.
