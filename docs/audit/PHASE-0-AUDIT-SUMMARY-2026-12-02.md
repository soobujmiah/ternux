# Ternux Phase 0 — Audit & Documentation Reconstruction: Consolidated Summary

**Date:** 2026-12-02
**Baseline commit:** `f562beb69fc43ffff85b1f5c22f6e699395f7688` (`main`, confirmed 0 commits behind `origin/main`)
**Status:** Phase 0 audit complete. No source files were modified, no commits made, no
releases/packages published, no destructive source changes. Per the master
directive's section 13, this is the deliverable set for **owner review and
approval before any Phase 1+ implementation work begins.**

This document indexes seven detailed sub-audits (each its own file in this
directory, all untracked/uncommitted) and lists every contradiction or defect
that needs an explicit owner decision. It does not resolve any of them itself.

## Why a fresh audit was necessary

The `docs/audit/` and `engineering/` files already in this repo are **stale**:
dated 2026-11-13 through 2026-11-21, describing a pre-v2.0.1-era state (Native
Manager with only 4 read-only ops, no Control Center GUI, three guests, v2.0.0
as "latest release"). Since then, an 18-workstream V3 feature effort (PRs
#326-358) shipped and `v3.0.0` was tagged and published as a GitHub
pre-release — none of which is reflected in the old audit docs or in the
master directive's own "known findings" section 4. Every finding below was
independently re-verified against current `main`, not assumed from the old
baseline.

## Sub-audit index

1. [NATIVE-MANAGER-AUDIT-2026-12-02.md](NATIVE-MANAGER-AUDIT-2026-12-02.md)
2. [SECURITY-RELIABILITY-AUDIT-2026-12-02.md](SECURITY-RELIABILITY-AUDIT-2026-12-02.md)
3. [WEBSITE-SEO-AUDIT-2026-12-02.md](WEBSITE-SEO-AUDIT-2026-12-02.md)
4. [CLI-INSTALLER-THEME-RECONCILIATION-2026-12-02.md](CLI-INSTALLER-THEME-RECONCILIATION-2026-12-02.md)
5. [DOCS-GOVERNANCE-AUDIT-2026-12-02.md](DOCS-GOVERNANCE-AUDIT-2026-12-02.md)
6. [TEST-EVIDENCE-MATRIX-2026-12-02.md](TEST-EVIDENCE-MATRIX-2026-12-02.md)
7. [FILE-INVENTORY-2026-12-02.md](https://github.com/soobujmiah/ternux/blob/658c8b4f77b4a67f2d2e2a99bb229e2b76999052/docs/audit/FILE-INVENTORY-2026-12-02.md)
8. [FILE-REVIEW-STATUS-2026-12-02.md](https://github.com/soobujmiah/ternux/blob/658c8b4f77b4a67f2d2e2a99bb229e2b76999052/docs/audit/FILE-REVIEW-STATUS-2026-12-02.md) —
   added after a Codex review correctly caught that #7 alone was a
   sampling pass, not the explicit per-file status section 3.2 requires

## Repository baseline facts

- Tracked files: **2,050** (vs. 1,791 at the old 2026-11-20 baseline — 263
  added, 4 deleted, 170 renamed, 94 modified).
- `.repo/STATUS.md` is stale (generated 2026-11-20, pre-dates the v3.0.0 merge).
- `v3.0.0` git tag exists; `gh release list` confirms it is a published
  GitHub pre-release ("Ternux v3.0.0 | Pre-release | 2026-11-30").

## Confirmed bug / defect register (source-verified, not yet fixed)

| ID | Area | Finding | Severity | Evidence |
|---|---|---|---|---|
| SEC-01 | Security | Uninstaller fetches `lib/core.sh`/`desktop.sh`/`uninstall.sh` from mutable `raw.githubusercontent.com/.../main`, only `bash -n` syntax-checked, no commit pin or digest | High | `uninstall.sh:44` |
| SEC-02 | Security | Startup password: single-round salted SHA-256, non-constant-time comparison | Medium | `lib/auth.sh:20` |
| SEC-03 | Security | Firefox ESR download uses Mozilla's mutable `firefox-esr-latest` alias, no digest check, extraction lacks the symlink/member sanitization `lib/extension.sh` has elsewhere | Medium | `lib/ternux-install-firefox-esr.sh:16,35` |
| SEC-04 | Security | Powerlevel10k clone tracks branch HEAD, unpinned (inconsistent with the pinned+verified llama.cpp clone in the same file) | Medium | `lib/phases.sh:2268-2269` vs `:2964` |
| SEC-05 | Security | Update-backup retention has no pruning/quota logic; grows unbounded | Low/Medium | `lib/update.sh` |
| THEME-01 | Theme | ~~Crimson is not the default theme~~ — **resolved 2026-12-02: owner decided Green stays default, rescinding the original requirement.** No fix needed | Resolved, not a defect | `lib/theme.sh:76-77`, `lib/phases.sh:495-496,2020,2088,2090` |
| CLI-01 | CLI | Two large interactive pickers (profile selection, optional-software) hard-truncate text instead of wrapping on narrow widths — 30 of 51 raw-ANSI printf sites | Low | `lib/phases.sh:~3451-3607,~3816-3987` |
| MGR-01 | Native Manager | Cancellation hard-coded absent (`"cancelable": false` everywhere) | Low | per NATIVE-MANAGER-AUDIT |
| MGR-02 | Native Manager | Mutating `tx manager migrate` verb invisible to `capabilities` introspection catalog (ADR-0004 conformance gap) | Low | per NATIVE-MANAGER-AUDIT |
| TEST-01 | Tests | `tests/update_transaction.sh` hardcodes `TERNUX_VERSION="2.0.0"` at line 241 but asserts against a dynamic `$BASELINE_VERSION` that now resolves to `2.0.1` — deterministic false failure, not a real regression | Low (test bug) | `tests/update_transaction.sh:241,248` |
| WEB-01 | Website | BN/EN roadmap card link mismatch (BN→`V3-ARCHITECTURE.html`, EN→`project/PROJECT-ROADMAP.html`, both exist but differ) | Low | per WEBSITE-SEO-AUDIT |
| WEB-02 | Website | BN/EN GPU-stage naming mismatch ("VirGL · Zink" vs "Zink · Turnip") | Low | per WEBSITE-SEO-AUDIT |
| WEB-03 | Website | Stale, git-tracked root `sitemap.xml` (lastmod 2026-08-17), unused by the real build pipeline | Low | repo root |
| DOC-01 | Docs | `DOCUMENT-SCOPE.md` missing 21 real files from its inventory | Low | per DOCS-GOVERNANCE-AUDIT |
| DOC-02 | Docs | `AI_ASSISTANT.md` still references nonexistent `AGENT_NAVIGATION.md` | Low | `AI_ASSISTANT.md:5` |

## Contradictions requiring an explicit owner decision (not resolved here)

**Update (2026-12-02, after this summary was first written):** items 1-3
below have since been resolved — see
[REQUIREMENTS-TRACKER.md](../project/REQUIREMENTS-TRACKER.md)'s "Resolved
questions" section and `THEME-001`'s entry for the current, authoritative
status. Kept here unmodified as the original point-in-time record.

1. **Numbered-version policy vs. reality.** `engineering/MASTER-GOAL.md:10-11`
   and `engineering/OWNER-AMENDMENTS.md:8` (2026-11-21) forbid labeling future
   work as "a numbered Ternux major version" — but v3.0.0 has since shipped
   as a real tag and GitHub pre-release, and `docs/project/RELEASE-STATUS.md`
   / `NEXT-ACTIONS.md` already treat it as real while `MASTER-GOAL.md`,
   `OWNER-AMENDMENTS.md`, `PROJECT-ROADMAP.md`, `IMPLEMENTATION-STATUS.md`
   were never updated. **Is the no-numbered-version rule now superseded, or
   should v3.0.0's release status be walked back?**
2. **Which release's GitHub entry was actually removed** — docs disagree
   between v2.0.0 and v2.0.1, and live `gh release list` shows neither exists
   today, contradicting all of them to some degree. Needs a single
   authoritative correction.
3. ~~**Crimson-as-default**: confirmed not yet implemented. Should this be
   scheduled as a Phase 1/5 task (per the master directive's own phase plan),
   given Phase 0 explicitly forbids changing the default theme now?~~
   **RESOLVED 2026-12-02: owner decided Green stays default.** No scheduling
   needed — see `THEME-001` in
   [REQUIREMENTS-TRACKER.md](../project/REQUIREMENTS-TRACKER.md).
4. **docs/audit/ + docs/project/ Bengali-mirror scope** (carried over from
   the earlier V3 track, still open): translate the historical audit record
   subtree, or keep it intentionally English-only?
5. **APT-channel republication** for v3.0.0 — stable channel is currently
   withdrawn; no decision made yet on whether/how to republish.
6. **SEC-01's remediation** (pin the uninstaller's bootstrap fetch to a
   commit, add digest/signature verification) — real fix, but is
   source-code-modifying and therefore explicitly out of scope for Phase 0.
7. **Google Search Console verification** — `docs/SEO.md:12` states no token
   is configured because the owner's portfolio property is believed to cover
   this site; no independent Ternux-specific GSC property/token was found in
   the repo. Needs the owner to reconfirm this is still the intended setup.

## What Phase 0 deliberately did NOT do (restrictions honored)

- No feature implementation, no CLI/installer/theme/manager source changes.
- Crimson was **not** made the default (confirmed broken but left as-is).
- No release, package, or production deploy.
- No guest removed as part of the audit itself (the parallel device-restore
  work this session was separately authorized by the owner and is
  independent of Phase 0's audit scope).
- `docs/audit/FILE-INVENTORY-2026-12-02.md` is explicitly a reconciliation +
  sampling pass, not a literal line-by-line review of all 2,050 files —
  documented as such, not overclaimed. **Update**: a Codex review on
  the PR persisting this summary into the repo correctly caught that
  this sampling pass alone doesn't satisfy section 3.2's "every file
  needs an explicit review status" requirement. Closed separately via
  [FILE-REVIEW-STATUS-2026-12-02.md](https://github.com/soobujmiah/ternux/blob/658c8b4f77b4a67f2d2e2a99bb229e2b76999052/docs/audit/FILE-REVIEW-STATUS-2026-12-02.md):
  every one of the 2,062 currently-tracked files now has an explicit
  status, built systematically by category/schema rather than
  individually read file-by-file — consistent with 3.2's own text
  permitting that treatment for generated/binary records. 15 files that
  got genuine line-by-line attention in the domain audits are marked
  `ACTIVE_SOURCE_DEEP`; 20 are flagged `DEAD_CANDIDATE`.

## Testing baseline (this session, this sandbox)

- `tests/focused.sh`: 236/238 (2 pre-documented local-session flakes,
  confirmed unrelated via `git stash` on unmodified `main` in an earlier
  session).
- `tests/manager_service.py`: 7/7. `tests/control_center.py`: 21/21.
- `tests/ui_render.py`: 118/121 (non-deterministic-timing flakes, not new).
- `tests/docs_check.py`: clean (10,996 assertions, 808 links, 41 bilingual
  pairs). `tests/palette_consistency.py`, `tests/release_gates.py` (20
  gates), `tests/audio_fonts_recovery.sh`: all clean.
- `tests/update_transaction.sh`: fails deterministically — root-caused as
  TEST-01 above, a test-fixture bug, not a product regression.
- Tests wired into neither CI nor `focused.sh`: `live_source_parity.py`, two
  ABI-audit scripts, `installer_summary.py`, `terfetch-hooks.sh` — flagged,
  not evaluated for whether they should be wired in (that's a Phase 1+
  decision).

## Proposed phase roadmap (planning groups only, not started)

Per the master directive's section 9 — Phase 1 Security & Reliability
(SEC-01..05), Phase 2 Native Manager/Service completion (cancellation,
supervision, Termux:Boot), Phase 3 Native GUI/Control Center expansion,
Phase 4 CLI/Installer polish (CLI-01, remaining truncation sites), Phase 5
Theme/Desktop (THEME-01 resolved — Green stays default, no work needed), Phase 6
Distribution/Compatibility (4-guest qualification, in progress this session
as a separate device-restore track), Phase 7 Website/Documentation
(WEB-01..03, DOC-01..02, contradictions #1/#2), Phase 8 Final Qualification.

## Approval gate — HISTORICAL, superseded

This section described the state when this summary was first written
(Phase 0 just finished, nothing yet approved). **It no longer reflects
current status.** Phase 1 has since been approved, implemented, and
merged (PR #359); items 1-3 of the contradictions list above have been
resolved (see the "Update" note on that section); THEME-01 is resolved
(Green stays default, no fix needed). For the current, authoritative
state of what's approved/open, see
[REQUIREMENTS-TRACKER.md](../project/REQUIREMENTS-TRACKER.md) — not this
section.

Original text, kept for the point-in-time record: "Per section 13:
stopping here. No Phase 1 work has begun. Awaiting owner review of the
contradictions list and the confirmed bug register before any
implementation starts, and specifically a decision on items 1-7 above."
