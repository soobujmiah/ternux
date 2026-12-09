# Unified Manager execution tracker

**Tracker owner:** Ternux engineering · **Baseline:** `b4f2fd0cfa654507861503946633bfcea635983f` · **Updated:** 2026-12-09

[বাংলা সংস্করণ](../../bn/docs/manager/PHASE-TRACKER.md) · Evidence inventory: [engineering baseline](ENGINEERING-BASELINE.md) · Architecture: [decision record](ARCHITECTURE-DECISION.md)

This is the single authoritative progress ledger for the unified-management effort. Other current-state documents should link here rather than maintain parallel task status. Status meanings: `NOT_STARTED`, `IN_PROGRESS`, `IMPLEMENTED`, `VALIDATED`, `BLOCKED`, `DEFERRED`, `COMPLETED`. `COMPLETED` requires all acceptance checks, not merely code changes.

## Current status

- **Current phase:** Phase 0 — verified baseline and orientation.
- **Current task:** Complete source/PR/SKB reconciliation, then establish shared architecture contract.
- **Overall:** `IN_PROGRESS`; no project-wide completion claim.
- **Release:** v3.0.0 pre-release is retained as historical recovery reference; stable release is not qualified or authorized.
- **SKB:** `BLOCKED` for governance-specific review/return because the SKB repository/policies are unavailable in this workspace and no app is connected. Repository-local handoff instructions were found, not substituted for canonical SKB policy.

## Phases and acceptance

| Phase | Status | Completed / evidence | Acceptance still required |
|---|---|---|---|
| 0. Repository and knowledge orientation | `IN_PROGRESS` | Current checkout and PR #393/#397/#398 status re-fetched; v3.0.0 tag/release checked; initial source baseline documented | Read canonical SKB policy and review KR-2026-12-10-001; exhaustive relevant source and remote PR review; resolve generated-state freshness with established workflow |
| 1. Unified architecture | `IMPLEMENTED` | Decision record establishes incremental Unix-socket API and one-registry approach | Contract owner/operation model acceptance; implementation contract schema and compatibility tests |
| 2. Documentation baseline | `IN_PROGRESS` | Initial EN baseline, decision and tracker created with BN mirrors | Full active-doc inventory, canonical/duplicate decisions, mirror and link audit; update documents alongside each implementation slice |
| 3. Shared Management Core/API | `NOT_STARTED` | Existing read-only daemon and shell operations evidenced | Versioned typed contract, operation registry, health/capabilities, common execution and tests |
| 4. CLI/TUI/GTK/Web clients | `NOT_STARTED` | CLI/GTK/Web present; dedicated TUI not found | Each management action uses common API, with explicit unavailable capabilities and parity tests |
| 5. Services, Boot, Cron, SSH, ADB and local hosting | `BLOCKED` | Several existing slices and unmerged PR #397 work reported | Audit and integrate only after CI/security gates; real Termux companion/scheduler/SSH/ADB evidence; clarify local vs public hosting |
| 6. Backup, recovery and security | `BLOCKED` | Backup/restore is proposed in unmerged PR #397 | Adversarial traversal/symlink/digest/rollback/interruption tests; no ignored rollback failures; required CI pass |
| 7. GUI/theme/UX | `IN_PROGRESS` | Native GTK Manager merged; test hooks exist | Green/Crimson and responsive layout acceptance on device; shared API client evidence |
| 8. TernuxX consolidation and PRs | `BLOCKED` | #397 open and blocked; #393 open and checks succeeded; #398 open docs-only | Review changed source, dependencies, tests, provenance and overlaps; do not archive TernuxX without explicit owner authorization |
| 9. Full regression and physical-device verification | `NOT_STARTED` | CI and device evidence distinguished in baseline | Automated cross-interface/security/regression suite plus owner-operated Termux/Android evidence |
| 10. Stable release qualification | `NOT_STARTED` | Historical v3.0.0 pre-release preserved; tag has no attached assets | Current release gates, recovery artifacts, documentation, CI and physical-device mandatory checks all pass |

## Next task (exact handoff)

**TASK-MGR-001 — Complete baseline and validate backup restore blocker.**

1. Re-fetch PR #397's latest checks, source diff and failing CI job; compare its head to current `main` without merging or switching branches.
2. Review `lib/manager.sh` backup/restore logic and associated adversarial tests on that PR (read-only GitHub inspection or a temporary archive outside the tracked tree; do not alter shared history).
3. Reproduce current failures in the relevant isolated tests. Identify whether the backup safety properties in the baseline inventory hold; do not mark them fixed from PR prose.
4. Update this tracker and both-language management docs with concrete source/test findings.
5. Obtain/read SKB canonical policies and KR-2026-12-10-001 through the approved knowledge system before claiming governance compliance or returning knowledge.

**Verification commands:** `python3 tests/docs_check.py`; `python3 tests/manager_protocol.py`; `python3 tests/manager_service.py`; `python3 tests/manager_supervisor.py`; `bash tests/manager_api.sh` (run only after inspecting runtime assumptions; report exact result). Never describe these as physical-device validation.

## Completed work in this session

- Verified branch and baseline commit; no pre-existing local modifications were present at start.
- Re-fetched current open PRs and their reported checks. #397 is blocked by a failed Validate run; #393 reported successful checks; #398 remains open.
- Verified v3.0.0 remains a pre-release and annotated tag dereferences to `db094f09649e8f8ecea35069335f66b9f32c942a`; release currently has no assets.
- Added initial engineering inventory, architecture decision, and this consolidated tracker in English and Bengali.
- Tests: `bash tests/manager_api.sh` passed 17/17; `python3 tests/manager_protocol.py` passed 7/7; `python3 tests/manager_service.py` passed 7/7; `python3 tests/manager_supervisor.py` passed 4/4. `python3 tests/docs_check.py` was attempted and failed because no generated `dist/` exists (Astro build output missing); `node_modules` is absent, so this session did not download dependencies or run a site build. These are host-side automated results, not physical-device evidence.
- `git diff --check` passed. No application implementation, device operation, PR merge/close, release, or SKB knowledge return has occurred.

## Required update for every future slice

Record phase/task, changed files, maturity before/after, test command and raw outcome, device evidence (or explicit absence), documentation/mirror/link updates, commit SHA when available, PR reference when available, blockers, and the exact next action. Do not manually edit generated `.repo` state.
