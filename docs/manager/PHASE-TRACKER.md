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
| 6. Backup, recovery and security | `IN_PROGRESS` | PR-informed allowlisted backup operations were ported into this branch; restore now uses a Python dirfd/O_NOFOLLOW helper with recomputed hashes, atomic writes, journalled absent/existing files and interruption recovery; 9 adversarial tests pass | Independent security review; CI and package install validation; physical-device verification; validate recovery after real process interruption and confirm no unsupported Python runtime gap |
| 7. GUI/theme/UX | `IN_PROGRESS` | Native GTK Manager merged; test hooks exist | Green/Crimson and responsive layout acceptance on device; shared API client evidence |
| 8. TernuxX consolidation and PRs | `BLOCKED` | #397 open and blocked; #393 open and checks succeeded; #398 open docs-only | Review changed source, dependencies, tests, provenance and overlaps; do not archive TernuxX without explicit owner authorization |
| 9. Full regression and physical-device verification | `NOT_STARTED` | CI and device evidence distinguished in baseline | Automated cross-interface/security/regression suite plus owner-operated Termux/Android evidence |
| 10. Stable release qualification | `NOT_STARTED` | Historical v3.0.0 pre-release preserved; tag has no attached assets | Current release gates, recovery artifacts, documentation, CI and physical-device mandatory checks all pass |

## Next task (exact handoff)

**TASK-MGR-002 — Independently review and qualify hardened backup restore.**

1. PR #397 remains open and blocked at head `7456962cea695b49660bcce2f95443300be93f45`; its Validate run previously failed and the run logs were unavailable. This implementation is in PR #399, open at head `1888ec7750f0a963e764b0028875aafb8117e9ed`.
2. Reproduced PR #397's out-of-root path traversal and reported it in [PR review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230).
3. PR #399 includes the read-only ADB and backup inventory/create slices, and replaces the restore path with `lib/manager/backup_restore.py`: strict allowlist; no-follow dirfd traversal; recomputed manifest and payload SHA-256; lock; atomic writes; existing/absent target journal; rollback and retained journal on rollback failure; pending-journal recovery before another restore.
4. Automated evidence on PR #399 head `1888ec7`: GitHub Validate passed, including the full `tests/focused.sh`, 9 adversarial restore tests, manager socket, supervisor and documentation checks; clean-v2 browser qualification passed; unsigned Termux APT artifact build/inspection passed; repository contract and knowledge-sync test passed. Host checks previously passed restore security 9/9, manager API 26/26, service 7/7, protocol 17/17, supervisor 4/4, package dispatch and document inventory (225 paths). Host full focused run was 252/253 because Lua was unavailable; CI focused regressions passed. No physical-device evidence exists. The CI whitespace gate now checks the full PR diff; trailing spaces found by that gate were removed. Status remains `IMPLEMENTED`, not security `VALIDATED`.
5. PR #399 is open and pushed to `arena/f78bbfda-ternux`; Validate, clean-v2 browser qualification, package artifact, repository contract and knowledge-sync test are green at `1888ec7`. The separate knowledge sync job is still pending. PR #397 remains unresolved; no merge or release occurred.
6. Next: obtain independent security review of Android/Termux Python compatibility and race/error handling; test installing the generated artifact (not just building/inspecting it); perform owner-approved physical-device backup/restore qualification. SKB policy/KR-2026-12-10-001 remain inaccessible (read access returned 403); no knowledge return claim. Do not promote maturity until these blockers are addressed.

**Verification commands:** `python3 tests/backup_restore_security.py`; `bash tests/manager_api.sh`; `python3 tests/manager_protocol.py`; `python3 tests/manager_service.py`; `python3 tests/manager_supervisor.py`; `python3 tests/document_scope.py`; `python3 tests/docs_check.py` (site output requires generated `dist/`). Never describe host tests as physical-device validation.

English is canonical; update the corresponding `bn/docs/manager/PHASE-TRACKER.md` evidence and keep the bidirectional mirror link intact.

## Completed work in this session

- Verified branch and baseline commit; no pre-existing local modifications were present at start.
- Re-fetched current open PRs and their reported checks. #397 is blocked by a failed Validate run; #393 reported successful checks; #398 remains open.
- Verified v3.0.0 remains a pre-release and annotated tag dereferences to `db094f09649e8f8ecea35069335f66b9f32c942a`; release currently has no assets.
- Added initial engineering inventory, architecture decision, and this consolidated tracker in English and Bengali.
- Added bilingual initial engineering baseline, architecture decision and sole phase tracker; verified v3.0.0 remains the historical pre-release and re-fetched current PR checks.
- Reproduced PR #397's backup restore traversal, integrity and rollback defects in an isolated temporary checkout; reported the P0 in [PR review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230).
- Ported ADB read-only diagnostics and backup inventory/create into this branch; implemented restore via `lib/manager/backup_restore.py` with strict path policy, no-follow dirfd access, recomputed hashes, atomic replacement, rollback and pending-journal recovery.
- Tests on the current worktree: full `tests/focused.sh` 252/253 (only failure: devilspie2 window-fit fallback; Lua runtime unavailable in this sandbox); `tests/backup_restore_security.py` 9/9; `bash tests/manager_api.sh` 26/26; `python3 tests/package_manager_dispatch.py` passed; Python compile, Bash syntax, packaging manifest contract and `git diff --check` passed. Earlier protocol/service/supervisor tests passed 17/17, 7/7 and 4/4 respectively. Docs site check still requires a generated `dist/`; no dependencies were downloaded. Automated host evidence only; no physical-device validation.
- SKB canonical policies remain inaccessible (read-only GitHub access returned 403). No PR merge, release, or SKB knowledge return has occurred.

## Required update for every future slice

Record phase/task, changed files, maturity before/after, test command and raw outcome, device evidence (or explicit absence), documentation/mirror/link updates, commit SHA when available, PR reference when available, blockers, and the exact next action. Do not manually edit generated `.repo` state.
