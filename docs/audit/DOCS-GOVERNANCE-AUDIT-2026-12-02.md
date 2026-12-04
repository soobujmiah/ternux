# Ternux documentation-governance audit — 2026-12-02

**Scope:** Read-only Phase 0 audit. No files modified, committed, or pushed except this
report. Working clone: `~/ternux-audit/repo`, branch `main`, commit
`f562beb69fc43ffff85b1f5c22f6e699395f7688` (merge of PR #358, "v3.0.0 shipped: fold
V3-NEXT-STEPS.md into canonical docs").

## Executive summary

The single biggest finding is a direct conflict between the owner-authority
engineering documents and the live repository state: `engineering/MASTER-GOAL.md` and
`engineering/OWNER-AMENDMENTS.md` (both "Last updated: 2026-11-21") instruct that future
work must **not** be labeled as a numbered Ternux major version or presented as shipped —
yet `v3.0.0` was tagged on 2026-12-01, merged into `main` as of this audit's commit, is
referenced by name throughout `CHANGELOG.md`, `docs/project/RELEASE-STATUS.md`, and
`docs/project/NEXT-ACTIONS.md`, and exists as a published GitHub pre-release
(verified live via `gh release list`). Some project docs (`RELEASE-STATUS.md`,
`NEXT-ACTIONS.md`) have been updated to describe v3.0.0 as real; others
(`engineering/MASTER-GOAL.md`, `engineering/OWNER-AMENDMENTS.md`,
`docs/project/PROJECT-ROADMAP.md`, `docs/project/IMPLEMENTATION-STATUS.md`) were not
updated and still describe a pre-v3.0.0 world. The documentation set is internally split
on its own central fact.

A second, independent contradiction: three governance documents disagree on **which**
version's GitHub Release entry was withdrawn — v2.0.0 or v2.0.1 — and live GitHub state
shows neither currently has a published Release.

Beyond those two, this audit found: `docs/DOCUMENT-SCOPE.md`'s inventory is missing 21
real Markdown files (8 of them `docs/audit/*` files with no bn mirror, which also
contradicts that file's own "missing BN mirror" bookkeeping); `.repo/STATUS.md` is 11
days and ~30 commits stale against current `main`; `AI_ASSISTANT.md` still references a
nonexistent `AGENT_NAVIGATION.md` (already self-flagged elsewhere); and the bn/ mirror is
structurally complete for every file this audit checked except the 8 newer
`docs/audit/*` files.

---

## 1. DOCUMENT-SCOPE.md vs actual Markdown inventory

`docs/DOCUMENT-SCOPE.md` claims (line 8) to classify "every Markdown document ... under
`src/pages/`". Diffing its listed paths against a full repo-wide `find . -iname "*.md"`
(197 real files, excluding `dist/`-generated output) found:

**No files listed in DOCUMENT-SCOPE.md that don't exist** — the document is not
describing anything imaginary.

**21 real files not listed in DOCUMENT-SCOPE.md's inventory table (docs/DOCUMENT-SCOPE.md:33-219):**

- `docs/NEXT-ARCHITECTURE.md`, `bn/docs/NEXT-ARCHITECTURE.md`
- `docs/NEXT-PROPOSALS.md`, `bn/docs/NEXT-PROPOSALS.md`
- `docs/ORIGIN.md`, `bn/docs/ORIGIN.md`
- `docs/next/README.md`, `bn/docs/next/README.md`
- `docs/next/IMPLEMENTATION-ROADMAP.md`, `bn/docs/next/IMPLEMENTATION-ROADMAP.md`
- `docs/next/APT-DISTRIBUTION-FEASIBILITY.md`, `bn/docs/next/APT-DISTRIBUTION-FEASIBILITY.md`
- `docs/project/KNOWN-LIMITATIONS.md`, `bn/docs/project/KNOWN-LIMITATIONS.md`
- `docs/audit/BINARY-ASSET-AUDIT.md`
- `docs/audit/FILE-INVENTORY.md`
- `docs/audit/IGNORED-ARTIFACT-INVENTORY.md`
- `docs/audit/IMPLEMENTATION-DOCUMENTATION-MATRIX.md`
- `docs/audit/REPOSITORY-FULL-AUDIT-V3-BASELINE.md`
- `docs/audit/SECURITY-RELIABILITY-AUDIT.md`
- `docs/audit/TEST-EVIDENCE-MATRIX.md`
- `docs/audit/V3-ENVIRONMENT-BASELINE-2026-11-20.md`
- `docs/audit/V3-GAP-ANALYSIS.md`
- `dist/assets/fonts/LICENSES.md` (build output copy of `assets/fonts/LICENSES.md`,
  docs/DOCUMENT-SCOPE.md:49 — likely intentionally excluded as a generated artifact, but
  DOCUMENT-SCOPE.md does not say so anywhere)

Of these, the first 7 pairs (NEXT-ARCHITECTURE/NEXT-PROPOSALS/ORIGIN/docs-next-flat-files/
KNOWN-LIMITATIONS) are structurally fine — each has a bn/ sibling already present
(verified — see §7) — they are simply absent from the scope table, i.e. a bookkeeping
gap, not a translation gap.

The 8 `docs/audit/*` files are a compounding gap: not listed in DOCUMENT-SCOPE.md **and**
missing their bn mirror (see §7), even though DOCUMENT-SCOPE.md already tracks "Missing
BN mirror" as an explicit category for sibling audit files (`docs/audit/CURRENT-STATE.md`
at docs/DOCUMENT-SCOPE.md:140, `docs/audit/DEVICE-VERIFICATION.md` at line 141,
`docs/audit/FEATURE-MATRIX.md` at line 142, `docs/audit/REPOSITORY-FULL-AUDIT-2026-11-20.md`
at line 143, `docs/audit/REPOSITORY-STATE.md` at line 144). These 8 files appear to
postdate the 2026-11-20 "Reviewed" stamp on DOCUMENT-SCOPE.md (docs/DOCUMENT-SCOPE.md:8)
and were never folded into either the inventory or the "Missing BN mirror" bookkeeping
convention already established for that directory.

Also worth noting, `docs/DOCUMENT-SCOPE.md:225` claims `.repo/STATUS.md` "remains
unchanged because its owning workflow ... defines the repository state" — true as of
inspection (see §2), but that sentence asserts a *policy*, not a currently-verified
freshness claim, and the file is in fact stale (§2).

## 2. .repo/STATUS.md freshness

`.repo/STATUS.md` (generated, "do not hand-edit" per its own header and per
`AI_ASSISTANT.md:15`) reads:

- Generated at: `2026-11-20T03:55:20Z`
- Head: `3bfb0fbdd9fedb8ccc2aa9d37ff125ec55be27d1` on `main`
- Version: `v2.0.1-23-g3bfb0fb`

Current `main` is `f562beb69fc43ffff85b1f5c22f6e699395f7688` (merged 2026-12-01 02:53
+0600, PR #358). `git log --oneline 3bfb0fb..f562beb | wc -l` confirms dozens of commits
of drift, spanning the entire v3.0.0 feature set (themes, wallpapers, installer progress,
log viewer, Welcome Center, graffiti branding — see §6) and the v3.0.0 tag/release
itself. `.repo/STATUS.md` is **11 days and the whole v3.0.0 release cycle stale**.

The sync tool is `tools/repo_knowledge/` (its own doc is listed at
`docs/DOCUMENT-SCOPE.md:208`, README at `tools/repo_knowledge/README.md`); it was not
run as part of this audit per instructions. The STATUS.md header itself attributes
generation to `tools/repo_knowledge collect`, confirming that tool is the intended
refresh path and that main has simply moved on without a re-run since 2026-11-20.

## 3. engineering/MASTER-GOAL.md and engineering/OWNER-AMENDMENTS.md vs current reality

Both files carry **"Last reviewed/updated: 2026-11-21"**
(`engineering/MASTER-GOAL.md:3`, `engineering/OWNER-AMENDMENTS.md:3`) — i.e. 9 days
before the v3.0.0 tag/merge.

- `engineering/MASTER-GOAL.md:10-11`: "Treat future architecture and feature ideas as
  proposals under Next Version / পরবর্তী সংস্করণ, not as shipped features or a numbered
  future release."
- `engineering/OWNER-AMENDMENTS.md:8`: "Do not label future work as a numbered Ternux
  major version or imply it has shipped."

Live repository state contradicts both lines directly:

- `git tag -l` lists `v3.0.0` (verified live).
- `git show v3.0.0 --no-patch` shows the tag was created 2026-12-01 02:26:11 +0600 by
  the owner, with message beginning "Ternux v3.0.0" and body "Platform release: live
  Green/Crimson desktop theming, a 30-piece wallpaper gallery ... See CHANGELOG.md's
  [3.0.0] entry for the full list of changes."
- `gh release list` (gh CLI available and already authenticated in this environment) shows
  a live GitHub Release: `Ternux v3.0.0 | Pre-release | v3.0.0 | 2026-11-30T20:26:34Z`.
- `CHANGELOG.md:13` has a `## [3.0.0] — 2026-11-30` section with full release notes.
- `docs/project/RELEASE-STATUS.md:10` calls v3.0.0 "the Latest GitHub Release."
- `docs/project/NEXT-ACTIONS.md:21` states outright: "v3.0.0 shipped as a pre-release
  without the full v2.0.0-style 20-gate physical-device qualification."

So v3.0.0 is unambiguously a numbered, tagged, merged, released version — exactly what
`engineering/OWNER-AMENDMENTS.md:8` and `engineering/MASTER-GOAL.md:10-11` say not to do.
It was published as a *pre-release* (not a full GA release), which is the one mitigating
nuance, but the name and number ("v3.0.0", "3.0.0") are used throughout, unambiguously
violating the letter of the no-numbered-future-version rule even under that reading.

The "four maintained desktop setups" claim does hold up: `engineering/MASTER-GOAL.md:23-25`
and `engineering/OWNER-AMENDMENTS.md:11` both say Debian/Ubuntu/Kali Linux/Alpine, and the
v3.0.0 tag message itself confirms "Debian, Ubuntu, Kali Linux, and Alpine remain the four
verified desktop profiles" — consistent.

The "v2.0.1 GitHub Release entry was removed" claim (`engineering/MASTER-GOAL.md:17`,
`engineering/OWNER-AMENDMENTS.md:10`) is contradicted by a *different* governance
document's account of which version was removed — see §6 for the three-way version-number
conflict.

## 4. SKB_KNOWLEDGE_SYNC.md vs SKB_KNOWLEDGE_RETURN.md

These are **not duplicates** — they cover different moments and different content, though
their framing overlaps enough to read as redundant at a glance:

- `SKB_KNOWLEDGE_SYNC.md` is the *trigger/taxonomy* document: "Before ending any
  meaningful work session, review whether the work created or materially changed durable
  knowledge" (`SKB_KNOWLEDGE_SYNC.md:7`), and it defines the classification vocabulary
  (`NEW`, `UPDATE`, `DUPLICATE`, `CONTRADICTION`, `HISTORICAL`, `UNCERTAIN`, `REJECTED` —
  `SKB_KNOWLEDGE_SYNC.md:24`). It points to a canonical external contract:
  `soobujmiah/skb` → `standards/automatic-knowledge-sync.md` (`SKB_KNOWLEDGE_SYNC.md:30`).
- `SKB_KNOWLEDGE_RETURN.md` is the *content/mechanics* document: what kinds of knowledge
  qualify for return (`SKB_KNOWLEDGE_RETURN.md:11`), how to preserve provenance and handle
  conflicts (`SKB_KNOWLEDGE_RETURN.md:16`), and explicit security/authority boundaries —
  no credentials, no write without verified permission, forks/clones don't inherit write
  authority (`SKB_KNOWLEDGE_RETURN.md:19-25`).

They are complementary layers of one workflow (when/what to consider vs. how to actually
write it back and under what constraints), not a true duplicate pair. Neither references
the other explicitly, which is itself a minor cross-linking gap but not a contradiction.

## 5. AI_ASSISTANT.md and the missing AGENT_NAVIGATION.md

`AI_ASSISTANT.md:5` reads: "Load SKB's `ASSISTANT_CONTEXT.md` and
`profile/assistant-guidance.md`; use `AGENT_NAVIGATION.md`, `standards/policy-resolution.md`,
and the relevant task-specific standards as the shared engineering, evidence,
authorization, and knowledge-return baseline."

A repo-wide search (`find . -iname "AGENT_NAVIGATION*"`) confirms: **this file does not
exist anywhere in the repository.** This matches the earlier check referenced in the task
— still true, not fixed since. The absence is already self-documented at
`docs/audit/V3-ENVIRONMENT-BASELINE-2026-11-20.md:16`: "Repo contract: `AI_ASSISTANT.md`.
It requests `AGENT_NAVIGATION.md`, but no such file exists in this checkout; this absence
is recorded and not silently replaced." So the dangling reference is known and intentionally
left unresolved rather than silently papered over — but `AI_ASSISTANT.md` itself still
carries the broken pointer with no inline caveat.

(Note: `AGENT_NAVIGATION.md` is presumably an SKB-side file reached through the external
`soobujmiah/skb` knowledge base referenced elsewhere, not a Ternux-repo file — but
`AI_ASSISTANT.md` does not say that, so a fresh reader of this repo alone cannot tell
whether it's missing-by-bug or missing-by-design.)

## 6. Release/roadmap doc set — internal contradictions

Files read in full: `CHANGELOG.md`, `docs/project/RELEASE-STATUS.md`,
`docs/project/IMPLEMENTATION-STATUS.md`, `docs/project/PROJECT-ROADMAP.md`,
`docs/project/NEXT-ACTIONS.md`, `docs/release-gates.json`, `docs/next/IMPLEMENTATION-ROADMAP.md`.
(`docs/next/architecture/IMPLEMENTATION-ROADMAP.md` also exists as a second,
differently-scoped file under the `docs/next/architecture/` subtree — see note at end of
this section.)

**Ground truth, independently verified:**
- `git tag -l`: tags `v1.4.0`, `v2.0.0`, `v2.0.1`, `v3.0.0` all exist in git.
- `gh release list` (live, authenticated): only `Ternux v3.0.0` (Pre-release,
  2026-11-30T20:26:34Z) and `Ternux v1.4.0` (Latest) currently exist as GitHub Releases,
  plus four unrelated experimental-artifact releases (llama/QNN/stable-diffusion builds).
  **Neither v2.0.0 nor v2.0.1 has a GitHub Release right now.**

**Contradiction A — v3.0.0's reality is unevenly reflected across the doc set:**
- `docs/project/RELEASE-STATUS.md:10-12` — **updated, accurate**: "Latest GitHub Release:
  v3.0.0, published as a pre-release ... see `docs/release-gates.json`."
- `docs/project/NEXT-ACTIONS.md:21-39` — **updated, accurate**: "v3.0.0 shipped as a
  pre-release without the full v2.0.0-style 20-gate physical-device qualification,"
  lists concrete v3.0.0 follow-up work including a "real v2.0.1-to-v3.0.0 upgrade" test
  (`NEXT-ACTIONS.md:35`).
- `docs/project/PROJECT-ROADMAP.md:10-11` — **stale, contradicts the two above**: "Do not
  present a numbered future major version or unshipped design as a release," with no
  mention anywhere in the file that v3.0.0 already is exactly that.
- `docs/project/IMPLEMENTATION-STATUS.md:15` — **stale, contradicts RELEASE-STATUS.md and
  NEXT-ACTIONS.md**: its "Release" status row says only "v1.4.0 release artifacts remain
  unchanged; a later source tag is retained for provenance, but its GitHub Release entry
  was removed" — no mention of v3.0.0 at all, reading as if v2.x is still the latest state
  of affairs.
- `engineering/MASTER-GOAL.md` and `engineering/OWNER-AMENDMENTS.md` — see §3, same staleness.

**Contradiction B — which version's GitHub Release entry was "removed," v2.0.0 or v2.0.1
(three-way disagreement, plus live-state mismatch with all three):**
- `docs/project/RELEASE-STATUS.md:15-16`: "v2.0.0's GitHub Release entry was removed after
  a withdrawal; its source tag remains in Git history for provenance only."
- `engineering/MASTER-GOAL.md:17` and `engineering/OWNER-AMENDMENTS.md:10`: "The v2.0.1
  GitHub Release entry was removed. Its Git source tag is retained solely for provenance."
- `docs/release/README.md:14`: "[Ternux v2.0.1 — published installation guide] — tag,
  commit, source archive, checksum, and GitHub release page **verified**." This phrasing
  implies the v2.0.1 GitHub release page currently exists and was checked — directly at
  odds with both of the "removed" claims above, and also with live state.
- Live `gh release list` shows **neither** v2.0.0 nor v2.0.1 as a current Release — so all
  three documents are inconsistent with each other on *which* version lost its Release
  entry, and `docs/release/README.md:14` is additionally inconsistent with the live
  GitHub state it claims to have verified.
- `CHANGELOG.md` itself has already de-numbered both: `## [Withdrawn source-tag release] -
  2026-11-13` (CHANGELOG.md:122, confirmed via `git log -1 --format=%ai v2.0.0` =
  2026-11-13, i.e. this section is v2.0.0) and `## [Historical source tag] — 2026-11-19`
  (CHANGELOG.md:91, confirmed via `git log -1 --format=%ai v2.0.1` = 2026-11-19, i.e. this
  section is v2.0.1). So CHANGELOG.md has no numbered `[2.0.0]` or `[2.0.1]` heading at
  all, while three other docs still refer to one of those two numbers by name when
  describing what was removed — and disagree on which one.

**Contradiction C — `docs/release-gates.json` target vs its citation context:**
- `docs/release-gates.json:4`: `"target_release": "2.0.0"`, `"audit_date": "2026-11-13"` —
  this is the 20-gate physical-device qualification file for v2.0.0 specifically.
- The v3.0.0 git tag message and `docs/project/RELEASE-STATUS.md:10-12` both cite this
  same file as the comparison baseline ("not put through the same ... process used for
  v2.0.0; see `docs/release-gates.json`") — that citation is accurate and consistent, not
  a contradiction, but it means the repository has no equivalent gates file yet for
  v3.0.0's own qualification, which `NEXT-ACTIONS.md:21-39` lists as open follow-up work.
  Flagging this as a structural gap, not a doc-vs-doc contradiction.

**Duplicate-path structural note (not a content contradiction, but worth flagging):**
`docs/next/README.md`, `docs/next/IMPLEMENTATION-ROADMAP.md`, and
`docs/next/APT-DISTRIBUTION-FEASIBILITY.md` each have a same-named sibling one level
deeper at `docs/next/architecture/README.md`,
`docs/next/architecture/IMPLEMENTATION-ROADMAP.md`, and
`docs/next/architecture/APT-DISTRIBUTION-FEASIBILITY.md`. Spot-checking the two
`README.md`s shows the top-level one is a short index pointing into the `architecture/`
subtree (consistent with `docs/next/README.md`'s own description, "Future proposals,
architecture notes, and qualification plans"), so this looks like an intentional
index-vs-detail split rather than accidental duplication — but it was not confirmed for
the other two pairs, and no doc explains the split explicitly.

`docs/V3-ARCHITECTURE.md` / `docs/V3-PROPOSALS.md` vs `docs/NEXT-ARCHITECTURE.md` /
`docs/NEXT-PROPOSALS.md` were also checked for staleness: confirmed **not** a
contradiction — `docs/V3-ARCHITECTURE.md:8-13` is a deliberate 13-line redirect stub ("This
older documentation URL is retained for existing links...") pointing at
`NEXT-ARCHITECTURE.md`, i.e. intentional URL-compatibility redirects, not duplicate/stale
content.

## 7. bn/ mirror structure check

Checked every file touched by this audit (items 1–6) for bn/ sibling presence (presence
only, not translation quality, per task scope):

**In sync (bn/ sibling exists):** `docs/NEXT-ARCHITECTURE.md`, `docs/NEXT-PROPOSALS.md`,
`docs/ORIGIN.md`, `docs/next/README.md`, `docs/next/IMPLEMENTATION-ROADMAP.md`,
`docs/next/APT-DISTRIBUTION-FEASIBILITY.md`, `docs/project/KNOWN-LIMITATIONS.md`,
`docs/project/RELEASE-STATUS.md`, `docs/project/NEXT-ACTIONS.md`,
`docs/project/PROJECT-ROADMAP.md`, `docs/project/IMPLEMENTATION-STATUS.md`,
`CHANGELOG.md` — all have their `bn/` counterpart present.

**Missing bn/ sibling (structural gap):** all 8 newer `docs/audit/*` files —
`BINARY-ASSET-AUDIT.md`, `FILE-INVENTORY.md`, `IGNORED-ARTIFACT-INVENTORY.md`,
`IMPLEMENTATION-DOCUMENTATION-MATRIX.md`, `REPOSITORY-FULL-AUDIT-V3-BASELINE.md`,
`SECURITY-RELIABILITY-AUDIT.md`, `TEST-EVIDENCE-MATRIX.md`,
`V3-ENVIRONMENT-BASELINE-2026-11-20.md`, `V3-GAP-ANALYSIS.md` — none have a `bn/docs/audit/`
counterpart. This is consistent with the pre-existing pattern for older `docs/audit/*`
files (`docs/DOCUMENT-SCOPE.md:140-144` already lists 5 older audit files as "Missing BN
mirror"), so it looks like an established, accepted convention for this directory rather
than an oversight specific to these 8 — but DOCUMENT-SCOPE.md's own inventory table has
not been extended to say so for them (see §1).

Not independently re-verified for every one of the ~174 rows in DOCUMENT-SCOPE.md's full
table (out of scope per the task's file list), only for the files this audit's items 1–6
actually touched.

---

## Contradictions requiring an explicit owner decision

1. **Is v3.0.0 a committed numbered release, superseding
   `engineering/OWNER-AMENDMENTS.md:8`'s "do not label future work as a numbered Ternux
   major version or imply it has shipped," or should that rule still be treated as
   binding and v3.0.0 be considered an out-of-process exception?** Right now
   `docs/project/RELEASE-STATUS.md` and `docs/project/NEXT-ACTIONS.md` behave as though
   the rule no longer applies to v3.0.0, while `engineering/MASTER-GOAL.md`,
   `engineering/OWNER-AMENDMENTS.md`, `docs/project/PROJECT-ROADMAP.md`, and
   `docs/project/IMPLEMENTATION-STATUS.md` were never updated to reflect that, so the
   doc set currently disagrees with itself on which rule is live.

2. **Which version's GitHub Release entry was actually removed — v2.0.0 or v2.0.1 — and
   should `docs/release/README.md:14`'s "GitHub release page verified" language for
   v2.0.1 be corrected, given live `gh release list` shows neither version currently
   published?** `docs/project/RELEASE-STATUS.md:15-16` says v2.0.0;
   `engineering/MASTER-GOAL.md:17` and `engineering/OWNER-AMENDMENTS.md:10` say v2.0.1;
   `docs/release/README.md:14` implies v2.0.1's release page still exists and was
   verified. All three cannot be correct simultaneously.

3. **Should `engineering/MASTER-GOAL.md` and `engineering/OWNER-AMENDMENTS.md` (both
   dated 2026-11-21) be refreshed now that v3.0.0 has shipped, and if so, who has
   authority to edit owner-amendment files — is that an owner-only edit, or can an agent
   propose the refresh for owner approval?**

4. **Should `docs/project/PROJECT-ROADMAP.md` and `docs/project/IMPLEMENTATION-STATUS.md`
   be updated to mention v3.0.0 explicitly, matching `RELEASE-STATUS.md` and
   `NEXT-ACTIONS.md`, or is there a reason they were deliberately left describing the
   pre-v3.0.0 state?**

5. **Should `docs/DOCUMENT-SCOPE.md`'s inventory table be extended to include the 21
   untracked files found in §1 (7 pairs + 8 `docs/audit/*` singles + the `dist/` build
   copy), and should the 8 `docs/audit/*` files receive bn/ mirrors or be explicitly
   added to the "Missing BN mirror" convention already used for their older siblings?**

6. **Should `.repo/STATUS.md` be refreshed via `tools/repo_knowledge collect` (or its CI
   trigger) now, given it is 11 days and the entire v3.0.0 cycle stale, or is the next
   scheduled/CI-triggered run sufficient and no manual action is needed?**

7. **Is `AGENT_NAVIGATION.md` meant to be an SKB-side (external) file reached through
   `soobujmiah/skb`, or a Ternux-repo file that was never created? `AI_ASSISTANT.md:5`
   does not say, and the only place this is currently flagged is a side note in
   `docs/audit/V3-ENVIRONMENT-BASELINE-2026-11-20.md:16` — should `AI_ASSISTANT.md`
   itself carry an inline note so a reader doesn't need to find that audit file first?**
