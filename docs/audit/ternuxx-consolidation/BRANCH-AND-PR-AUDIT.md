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

## Full branch sweep (all branches, both repos, via batched `gh api compare`, 2026-12-09)

Every branch in both repositories was diffed against its own `main` (not sampled) — 133 ternux branches,
17 ternuxx branches.

**ternux:** 99 of 133 branches are fully merged (0 commits ahead) — safe to delete during any routine
branch cleanup, not a blocker for anything. 34 have unique commits, all several hundred to ~1,300 commits
*behind* `main` as well, i.e. old pre-v3 work-in-progress branches, not recent unmerged work. Top ones by
commit count were individually read (commit messages, not full diffs): `docs/origin-story-bilingual` (17
commits, old bilingual-pages draft), `codex/tx-uninstall-distro-profile-2026-11-11` (16, early multi-distro
lifecycle work), `fix/info-renderer-and-gpu-detection` (8, old Terfetch/diagnostics work),
`docs/v2-v3-master-audit` / `docs/v2-readiness-audit` / `docs/v2-release-report` (old v2-era release-gate
docs), `release/firefox-family-qualification` (old Firefox qualification), `codex/v3-display-registry`
(early ADR-0005 precursor — superseded by the actual shipped ADR-0005), `feature/control-center-guest-
actions` (early Control Center guest actions — superseded by MANAGER-001's more complete job-cancellation
work). **Disposition: all sampled branches are superseded by later shipped work already in `main`; none
relevant to ternuxx consolidation. No action required before ternuxx archival** — this is routine ternux-
internal branch hygiene the owner can clean up on their own schedule, not a consolidation blocker.

**ternuxx:** 8 of 17 branches fully merged. 9 have unique commits, all small (1-4 commits each) and all
map directly onto domains already classified in `FEATURE-MATRIX.md`: `codex/p12-hexagon-sdk-license-
audit` (= PR #29, already dispositioned above), `codex/p12-current-state-0907` (= open PR #43),
`codex/p12-current-state-sync`/`codex/p12-qnn-image-route-audit`/`codex/p12-qnn-inventory-fix`/
`codex/p12-qnn-license-terms`/`codex/p12-runtime-sbom-integrity` (all P12 AI/NPU licensing-audit/fix
work — already `RESEARCH_ONLY`/licensing-tracked, nothing new), `codex/recover-stale-external-x11-v2`
and its earlier `-20261101` version (X11 stale-socket recovery fixes — Display domain, already
`ALREADY_PRESENT`/ternux-authoritative; corroborates that ternux's own `tnx_remove_stale_x11_socket`
pattern addresses the same class of bug independently). **Disposition: every ternuxx branch with unique
content is already covered by an existing classification. Nothing new found. Safe to archive all branches
along with the repository once Phase 7's other conditions are met.**

## Follow-up work not yet done

- GitHub Actions workflow/run history and release assets were not pulled in this pass.
- Full line-level diffs (not just commit messages) were not read for every branch above — if the owner
  wants certainty beyond commit-message sampling for any specific ternux branch before deleting it, that's
  a cheap follow-up (`gh api repos/soobujmiah/ternux/compare/main...<branch>` gives the full file diff).
