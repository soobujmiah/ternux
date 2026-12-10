---
title: "Ternux agent instructions"
description: "Self-contained working rules for any AI agent (Claude Code, Codex, AI Arena Agent Mode, or otherwise) continuing Ternux V3 development."
lang: "en"
---

## Ternux agent instructions

This file is self-contained: an agent can follow it without access to any
system outside this repository. External knowledge-sync integrations (SKB,
for Claude Code sessions specifically) are optional context, never a
requirement for understanding or continuing this work.

## 1. Authority and source of truth

1. **Live repository truth** — the checked-out source, tests, and Git state
   of `soobujmiah/ternux` are authoritative for what is actually implemented.
   A document that disagrees with the source is wrong until proven
   otherwise.
2. **[MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md)** — the owner's frozen
   directive. Supersedes older project notes/amendments/handoffs when they
   conflict, per its own section 2.
3. **[REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md)** — the current,
   living status of every tracked requirement. Read this before resuming
   work; update it whenever a requirement's status changes.
4. **This file** — working rules derived from 1-3. If it ever conflicts with
   the master assignment, the master assignment wins; fix this file.
5. **Chat/session history** — lowest authority. Never treat a prior
   session's claims as fact without verifying against the source.

## 2. Current phase

Read [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md)'s header for the
authoritative current phase. As of this writing: **Phase 0 and Phase 1 are
complete and merged. Phase 2 was approved by the owner on 2026-12-07 and is
in progress (most Manager domains are COMPLETED; see the tracker's Phase 2
table). Phases 3-8 have not started**, except Phase 3's GUI-001, which is
also COMPLETED. Do not begin an unapproved phase's implementation without
the owner's explicit approval — this is a hard gate per
[MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md) section 13, not a suggestion.

## 3. Task selection

1. Read this file and the tracker first.
2. Pick the next `NOT_STARTED` or `IN_PROGRESS` item in the current phase
   from the tracker, or an item the owner explicitly names.
3. Before touching code, check whether the item's "Known findings" entry in
   [MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md) section 4 is still accurate
   against current source — a finding written before your session may
   already be fixed, partially fixed, or superseded. Re-verify, don't
   assume.
4. If a genuinely open question needs the owner's judgment (not inferable
   from source), ask — don't invent an answer. The tracker's "Open
   questions" section lists known ones.

## 4. Implementation boundaries

- Within an approved phase, implement only what that phase's section in
  [MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md) section 9 covers.
- Never implement Phase 2+ work while Phase 0/1 scope is still open, unless
  the owner explicitly directs otherwise.
- Follow [MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md) section 11's
  may/must-not list for whichever phase is active; Phase 0's restrictions
  (audit-only, no feature work, no default-theme change, no release) apply
  until Phase 0 is owner-approved as complete.
- Small, testable slices over big-bang changes — matches
  `docs/project/NEXT-ACTIONS.md` item 4's existing project convention.

## 5. Testing rules

- Run `shellcheck --severity=error` on every touched `lib/*.sh`/`bin/*`
  file.
- Run the targeted test for whatever you touched (see
  `docs/audit/TEST-EVIDENCE-MATRIX-2026-12-02.md` for the full test
  inventory and what each one actually verifies) plus a full
  `tests/focused.sh` pass before considering work PR-ready.
- **Pin-refresh dance**: if you touch anything under `lib/`, `bin/`, or
  `install.sh`, the standalone-bootstrap source pin
  (`_TNX_BOOTSTRAP_COMMIT`/`_TNX_BOOTSTRAP_SHA256` in `install.sh` and
  `uninstall.sh`, `TERNUX_SOURCE_COMMIT`/`TERNUX_SOURCE_SHA256` in
  `lib/core.sh`) goes stale and `tests/bootstrap_source_sync.sh` will fail
  in CI. After pushing: wait ~8s, download the codeload archive for the
  exact 40-character commit hash 2-3 times to confirm the SHA-256 is
  stable (a short hash and its full form produce *different* archives —
  always use the full hash), update the three files, verify
  `tests/bootstrap_source_sync.sh`, commit+push, then propagate the same
  commit hash to `README.md`/`bn/README.md`/`docs/INSTALLATION.md`/
  `docs/QUICK-START.md`/`docs/TROUBLESHOOTING.md` (+ bn mirrors) and
  `src/pages/index.astro`/`src/pages/bn/index.astro`, run `npm run build`,
  verify `tests/documented_install_pin.sh` + `tests/docs_check.py`,
  discard any `package-lock.json` reordering noise from `npm install`,
  commit+push again.
- Known, pre-documented local/CI flakes (safe to re-run, not real
  regressions unless the *specific* failing assertion changes):
  `tests/ui_render.py`'s "redesigned header names Ternux..." assertion
  (non-deterministic timing); a Stable Diffusion maturity-label test;
  `tests/update_transaction.sh`'s stale-journal-recovery test under heavy
  concurrent local load (confirmed via `git stash` on unmodified `main`).
  Confirm via `gh run rerun --failed` on a clean CI container before
  treating anything else as a flake.
- Never claim a check passed without having actually run it in this
  session.

## 6. Evidence requirements

Use these labels precisely — see
[MASTER-ASSIGNMENT.md](MASTER-ASSIGNMENT.md) sections 3.4 and 10 for the
full status vocabulary. Never call something "stable" or "done" because a
document says so; verify against source and tests yourself. State plainly
what you could not verify (no device, no network, no real GUI session)
rather than implying it passed.

## 7. Handoff protocol

- Before ending a session with Ternux work still open, update
  [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) with current status
  for every item you touched, and leave a short "where this stopped, what's
  next" note on the relevant item.
- If you're a device-connected agent (Claude Code, Codex) and found
  something only live-device testing could confirm, record it as pending
  physical-device verification, not as passed.
- If you're a repository-only agent (AI Arena Agent Mode) that cannot reach
  a real Termux host, say so explicitly in whatever you report — never
  claim real-device verification you didn't perform. Provide exact manual
  commands for the owner or a device-connected agent to run instead.

## 8. Conflict resolution

1. If the tracker and the source disagree, trust the source; fix the
   tracker.
2. If the tracker and `MASTER-ASSIGNMENT.md` disagree on status, trust the
   tracker (it's the living document; the assignment is frozen).
3. If two documents under `docs/project/` make contradictory claims about
   current state, that's itself a finding — record it (see
   `docs/audit/DOCS-GOVERNANCE-AUDIT-2026-12-02.md`'s "needs owner
   decision" list for the known ones) rather than silently picking one.
4. Never resolve a genuine project-direction question (release versioning
   policy, default theme, APT-channel republication, etc.) by guessing —
   those are the owner's calls.

## 9. Documentation-update requirements

- Update [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) status
  immediately when a requirement's state changes — not only at session end.
- Keep English and Bengali documentation aligned (structure and
  up-to-dateness) whenever you touch user-facing docs.
- Don't create a new document for something that already has a canonical
  home under `docs/project/` or `docs/audit/` — extend the existing one.
