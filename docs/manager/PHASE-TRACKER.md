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

1. PR #397 remains open and blocked at head `7456962cea695b49660bcce2f95443300be93f45`; its Validate run previously failed and logs were unavailable. This work continues in PR #399 on `arena/f78bbfda-ternux`.
2. Reproduced PR #397's out-of-root path traversal and reported it in [PR review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230).
3. PR #399 includes read-only ADB and backup inventory/create. Restore uses `lib/manager/backup_restore.py`: strict allowlist; no-follow dirfd traversal; recomputed manifest/payload SHA-256; exclusive state lock; atomic writes; journals for existing and absent targets; rollback and retained journal on rollback failure. Review found that a crash could leave a journal while a normal guest start proceeded. Commit `6735a476885a1f93689a1483bfaecaa005132cc9` added explicit `tx manager backup recover`, automatic recovery before guest start, and refusal to rewrite a profile while its manager lifecycle is active. Follow-up `d2415b7cb2c17e20cd2d6e0eae38b1fb75520430` avoided reloading manager/desktop functions on ordinary starts after focused regressions exposed four compatibility failures. Current local evidence: security tests 11/11, manager API 28/28, full focused suite 252/253 (only the known Lua-unavailable devilspie2 test), syntax, source-snapshot check, docs inventory and documented-installer check pass.
4. CI at `0f02198` passed Validate, focused regressions, restore-security tests, socket/supervisor tests, documentation and full-PR whitespace gate; clean-v2 browser qualification, unsigned Termux APT artifact build/inspection, repository contract and knowledge-sync tests also passed. CI at `6735a47` failed bootstrap source freshness because the source pins still referenced an older snapshot. `04d9477f3810f15bfa5d66950ab0c247dcb76edd` refreshes them to the verified `d2415b7` source archive; documented installer links are being refreshed to `04d9477`. CI for the recovery changes and final pins/docs has not passed yet. No physical-device evidence exists; maturity remains `IMPLEMENTED`, not security `VALIDATED`.
5. PR #399 remains open; PR #397 remains unresolved. No merge or release occurred. Do not treat checks on earlier heads as evidence for the latest code.
6. Next: run CI on the final source/document pins and recovery changes; obtain independent security review of Android/Termux Python compatibility and race/error handling; install the generated artifact (not only build/inspect it); perform owner-approved physical-device restore qualification. SKB policy/KR-2026-12-10-001 remain inaccessible (read access returned 403); no knowledge return claim. Do not promote maturity until blockers are addressed.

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
