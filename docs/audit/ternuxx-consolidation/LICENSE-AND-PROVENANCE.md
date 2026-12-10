---
title: "Ternuxx consolidation: license and provenance"
description: "Current license status for both projects, third-party scope, and one unresolved historical ambiguity."
lang: "en"
---

## License and provenance

## Current state (verified directly from each repository's `LICENSE` file, not from docs or memory)

- **ternux:** GNU General Public License v3 text is the file at `LICENSE` today. Per
  `docs/project/REQUIREMENTS-TRACKER.md`'s "Resolved questions": owner decision, resolved 2026-12-07 —
  relicense to **GPL-3.0-or-later applies from the next release onward**; releases up to and including
  `v3.0.0` remain **Apache License 2.0** as originally published. Commit authorship is solely the owner's,
  so no third-party relicensing consent was required.
- **ternuxx:** `LICENSE` is unambiguous — **GPL-3.0-or-later**, SPDX `GPL-3.0-or-later`, "Copyright (C) 2026
  Sobuj Miah," explicitly scoped to *"original Ternuxx material for which the project owner controls
  copyright"* — third-party code/models/binaries/SDKs/firmware are excluded from that grant and keep their
  own upstream terms.
- Both projects are solely owner-authored; no external contributor consent is a blocker for relicensing or
  for migrating owner-authored code between them.

## Documentation drift found and fixed in this pass

`docs/next/architecture/ADR/0004-shared-manager-contract.md` (English) still stated, twice, that "Ternux
remains Apache-2.0" — written 2026-11-13, before the 2026-12-07 relicense decision. Its own Bangla sibling
(`bn/docs/next/architecture/ADR/0004-shared-manager-contract.md`) had already been corrected to
GPL-3.0-or-later. Fixed in commit `03eed31` on this branch (two lines corrected to match the Bangla
wording and the actual current decision). **Not yet propagated to `dist/`** — the generated static-site
HTML still has the old text until the project's normal `npm run build` step runs; tracked as CONSOL-401,
intentionally deferred rather than running a broad, unscoped site rebuild mid-audit.

## Unresolved historical ambiguity — carried forward, not erased by either GPL decision

Ternuxx's own `docs/readiness/LEGAL-IP.md` records that **ternuxx's first commit** claimed a "PolyForm
Noncommercial 1.0.0 plus a Ternux commercial-use addendum" license in its README/headers, referencing
`LICENSE-SCOPE.md` and `LICENSE-COMMERCIAL-ADDENDUM.md` files that are **not present in that commit or the
current tree**. GitHub's own license detector found "no detected license" at that point. Ternuxx's own
audit already flags this explicitly as *"a historical legal ambiguity... not something this audit can
erase."*

**New finding from this pass (`BRANCH-AND-PR-AUDIT.md`):** ternux's own branch `codex/license-terms-review-
20261016` (3 commits, never merged, fully superseded) proposed exactly this same scheme for *ternux* —
`LICENSE-APACHE-2.0`, `LICENSE-COMMERCIAL-ADDENDUM.md`, `LICENSE-SCOPE.md`, `TRADEMARKS.md`,
`THIRD_PARTY_NOTICES.md` — and was rejected (this is almost certainly the real PR behind
`REQUIREMENTS-TRACKER.md`'s note: "PR #35 (PolyForm Noncommercial proposal) was rejected and closed
without merging," referring to a *ternux* PR #35, not to be confused with ternuxx's own unrelated,
merged PR #35 — see `BRANCH-AND-PR-AUDIT.md`).

**Working hypothesis, not yet confirmed by a direct content diff:** the same scheme and the same two
missing filenames appearing in both ternux's rejected draft branch and ternuxx's abandoned first-commit
claim suggests ternuxx's first commit drew its (later-abandoned) license text from this same draft,
before both projects separately settled on GPL. This does not change either project's *current* license —
both are unambiguously GPL today — but it is relevant provenance context if anyone ever needs to explain
why two unrelated-sounding license schemes turn up in both repositories' history. **Next action, if ever
needed:** diff `codex/license-terms-review-20261016`'s `LICENSE-COMMERCIAL-ADDENDUM.md`/`LICENSE-SCOPE.md`
content against what ternuxx's `docs/readiness/LEGAL-IP.md` describes from its first commit, to confirm or
rule out the hypothesis. Not required for the consolidation itself to proceed.

## Third-party scope (not separately re-audited in this pass)

- Ternux: bundled Mesa driver licenses live under `lib/licenses/`; fonts under OFL-1.1. Not re-verified
  here; carried forward from existing project knowledge.
- Ternuxx: explicitly excludes third-party code/models/binaries/SDKs/firmware from its GPL grant per its
  own `LICENSE` file. The Qualcomm/Hexagon SDK redistribution question is separately unresolved inside
  ternuxx itself — its reproducible HTP build is `distribution_cleared=false` (see `AUDIT-REPORT.md`,
  AI/GPU/NPU section). This is a reason the AI/NPU domain is classified `RESEARCH_ONLY` in
  `FEATURE-MATRIX.md`, independent of the licensing question above: even if the code were qualified,
  redistribution terms for the toolchain it depends on are not resolved.

## What this means for migration decisions

No row in `FILE-MIGRATION-MATRIX.csv` is currently `BLOCKED` on licensing grounds — both projects are
solely owner-authored under compatible (in fact, now identical) GPL-3.0-or-later terms, so an eventual
code migration is not licensing-blocked. The things actually blocking most `MIGRATE`-classified rows are
architectural (ternux's own typed management core doesn't exist yet — see `MIGRATION-STATUS.md` Phase 2),
not legal.
