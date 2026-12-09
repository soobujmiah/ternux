# Ternux Manager engineering baseline

**As of:** 2026-12-09 · **Repository baseline:** `b4f2fd0cfa654507861503946633bfcea635983f` (`main`)  
**Status:** Initial source/GitHub baseline; not a full device qualification.

[বাংলা সংস্করণ](../../bn/docs/manager/ENGINEERING-BASELINE.md)

## Evidence boundaries

- **Source evidence** means behavior is present in the inspected checkout.
- **Automated evidence** means a named test in this checkout exercises that behavior; it does not prove Android behavior.
- **Device evidence** requires owner-operated physical-device results. None were produced in this session.
- **PR evidence** describes unmerged work and is not part of the baseline checkout.

The checkout is shallow at `b4f2fd0`; local history beyond that commit is unavailable. Current branch is `arena/f78bbfda-ternux`. GitHub state was re-fetched on 2026-12-09.

## Current system inventory and maturity

| Capability | Where / current implementation | Interfaces consuming it | Source maturity | Automated evidence | Device evidence | Principal gap / action |
|---|---|---|---|---|---|---|
| Management operations | `lib/manager.sh`, dispatched through existing `tx manager` commands; shell owns much of the operation logic and state | CLI; some adapters call CLI | **IMPLEMENTED** for existing commands; unified-core objective **EXPERIMENTAL** | `tests/manager_api.sh`, `manager_protocol.py`, `manager_service.py`, `manager_supervisor.py` exist; baseline runs pending | Not established here | Expand typed contract and route all clients to one operation implementation; avoid a competing engine |
| Manager daemon/API | `lib/managerd.py`; bounded Unix-socket JSON protocol, UUID request IDs, peer UID check, socket/lock safeguards; maps a small read-only set to the CLI and filters capability responses to only socket-dispatchable operations | Unix-socket clients | **IMPLEMENTED** as a restricted transport; full management API **PLANNED** | Protocol/service/supervisor tests exist | Not established here | Mutating operations, shared typed contract, job model and operational lifecycle are not yet demonstrated as complete |
| CLI | `bin/tx`, `bin/ternux`, `lib/manager.sh` | Terminal/scripts | **IMPLEMENTED** for existing command surface | Existing focused and manager tests; current session has not run full suite | Not established here | Preserve compatibility; expose API-backed manager clients without breaking direct standalone CLI |
| TUI | No dedicated Manager TUI identified in the checkout inventory | N/A | **NOT_STARTED** (as unified manager client) | None identified | None | Decide scope and implement only after shared API/client contract |
| GTK Manager | `lib/ternux-gui.py`; GUI is present and launcher integration exists in the baseline commit history | GTK desktop | **IMPLEMENTED** as an application; shared-API consumption **EXPERIMENTAL** | `tests/gui_cli.sh` and GUI-related contracts exist | No evidence in this session | Audit each action path; remove independent management logic and validate themes/layout on device |
| Control Center / Web UI | `lib/control_center.py`, `lib/control-center/{index.html,app.js,app.css}`; security and UI tests exist | Local browser | **IMPLEMENTED** as a distinct adapter; shared-core usage not yet proven | `tests/control_center.py` | No evidence in this session | Confirm actions dispatch to authoritative core; preserve loopback, origin/CSRF, plan-confirmation and job safeguards |
| Welcome Center | `lib/ternux-welcome-gui.py`, `lib/ternux-welcome.sh` | GTK onboarding | **IMPLEMENTED** for welcome/onboarding UI | No complete end-to-end check verified in this audit | No evidence in this session | Keep onboarding distinct and non-authoritative for management operations |
| Guest and display management | `lib/manager.sh` plus distro/state/display modules | CLI and selected GUI/browser paths | **IMPLEMENTED** in shell; cross-interface parity **EXPERIMENTAL** | manager and display tests present | No evidence in this session | Make capability availability explicit per environment; route clients through shared API |
| Service supervision / boot | `managerd.py`, `manager.sh`, Termux:Boot integration files/tests | CLI/service scripts | **IMPLEMENTED** in slices; complete registry **EXPERIMENTAL** | `tests/manager_supervisor.py` and related coverage | Android boot evidence not established here | Validate companion presence, boot scripts, restart/recovery and service status on real Termux |
| ADB and backup | Current branch now includes PR-informed read-only ADB diagnostics and allowlisted backup inventory/create plus `lib/manager/backup_restore.py` hardened restore helper | CLI direct dispatch; shared daemon/UI mutation integration not implemented | Source **IMPLEMENTED** in this branch; complete lifecycle/device behavior **EXPERIMENTAL** | `tests/manager_api.sh` 26/26; `tests/backup_restore_security.py` 9/9; syntax and packaging-manifest checks pass | None in this session | Independent code review, interrupted/failure recovery validation, CI and packaging verification, physical-device tests; PR #397 remains unmerged |
| Cron and SSH | No complete implementation merged into this branch; PR #397 includes proposed operations | Proposed CLI/UI integration only | **PLANNED** in baseline; PR work separate | Extracted PR locally: manager API 28/29 and focused 250/253; failures include SSH lifecycle; GitHub Validate run failed | Not independently verified | Re-review operations, resolve CI and perform real scheduler/SSH authentication tests |
| Recovery / release | v3.0.0 tag/release exists as pre-release | GitHub release | **IMPLEMENTED** as historical reference; complete system backup **NOT_VALIDATED** | Tag resolves to commit `db094f09649e8f8ecea35069335f66b9f32c942a`; release has no assets | Not applicable | Preserve tag and pre-release; establish independently verifiable backup and recovery runbook before stable release |
| English/Bengali docs | `docs/` and substantial `bn/docs/` mirrors | Human/project docs | **IMPLEMENTED**, completeness and equivalence **EXPERIMENTAL** | `tests/docs_check.py` exists | N/A | Audit all active English docs and corresponding Bengali mirrors; consolidate progress into this tracker |

## Repository and PR state

- Open PR #393 (repo-state synchronization): open, base `main`, GitHub checks reported successful on latest observed check set; generated-state changes must follow its established workflow, not hand edits.
- Open PR #397 (TernuxX consolidation and ADB/backup/SSH/cron): open, base `main`, merge state **BLOCKED**; latest observed Validate check failed. Other observed checks succeeded. PR author reports cron tested with a stub and explicit device limitations. This branch is not integrated into the baseline.
- Open PR #398 (portable SKB context brief): open and documentation-only; not integrated into the baseline.
- Recent merged PRs include #392 (manager supervision/boot), #394 (native GTK Manager), #395 and #396 (native desktop integration). These are context, not substitute evidence for physical-device acceptance.
- Current release `v3.0.0` is a GitHub pre-release, has no attached assets, and points via its annotated tag to commit `db094f09649e8f8ecea35069335f66b9f32c942a`. It is preserved; no stable release is authorized by this baseline.
- Remotes advertise many historical and active branches. This audit did not perform a full patch-by-patch review of every remote branch; specific PRs and recent merged work above were inspected.

## Architecture findings

1. Existing modules already provide a management command surface, a restricted socket daemon, a browser control center and a native GTK GUI. They are not yet evidenced as four clients of one fully capable shared API.
2. `managerd.py` currently executes selected `tx manager ... --json` commands as subprocesses. Thus shell operation logic remains authoritative for those operations, while the daemon supplies transport and a constrained allowlist. Replacing this boundary without evidence would risk compatibility.
3. The least disruptive target is a versioned local Unix-socket API with typed request/response/error contracts and capability discovery. Preserve the CLI as a supported client/fallback while migrating interfaces incrementally to API adapters; one operation registry and executor must own management semantics.
4. Termux's per-app UID makes a Unix-domain socket appropriate for local use when permissions, peer credentials, request bounds, lifecycle and stale-socket recovery are verified. It does not itself establish authorization for future privileged or destructive operations; those need explicit operation policy and confirmation.
5. No stable release, destructive migration, branch integration, or TernuxX archival is performed by this audit.

## Priority defects and validation gaps

- **P0 confirmed in PR #397; mitigation implemented but not yet independently accepted on this branch.** PR #397 head `7456962cea695b49660bcce2f95443300be93f45` accepted a crafted manifest traversal and wrote outside `TERNUX_STATE_DIR`; source inspection also found no recomputed manifest digest, ignored rollback-copy errors, unconditional journal deletion after rollback, and no cleanup of newly created files on failure. This branch now routes restore through `lib/manager/backup_restore.py`, which uses a strict allowlist, dirfd + `O_NOFOLLOW` access, recomputed manifest and payload hashes, atomic writes, journalled existing/absent targets, rollback failure reporting and retained journals. Eight adversarial tests pass locally. This is `IMPLEMENTED`, not yet `VALIDATED`: full CI, independent review, Android/Python runtime and physical-device verification are still required. PR #397 must remain unmerged until its own changes are fixed. The sandbox could not retrieve the GitHub Actions log archive (results receiver EOF); GitHub metadata locates its failure at `Run focused regressions`.
- **P1: unified API.** The daemon is read-only and narrow; interfaces are not shown to share a complete operation model.
- **P1: device evidence.** Termux:Boot, Termux:X11, real scheduler, SSH authentication handshake, ADB pairing/connectivity and GUI theme/layout remain unverified in this session.
- **PR blocker:** #397's most recent reported Validate workflow failed. Inspect the exact failed job and rerun after correction before considering integration.
- **Repository-state freshness:** `.repo/STATUS.md` records a generated snapshot older than the current baseline commit. Do not hand-edit generated fields; use the repository's deterministic sync workflow.

## Dependencies and boundaries

The current manager boundary is primarily Bash/Python and Unix sockets. GUI requires GTK/Termux:X11; browser control is local-only; Android companion features depend on Termux:API and/or Termux:Boot availability and user permissions. This baseline makes no claim that these optional companions exist on the test device. No physical device was available to this audit.

## Audit limits and continuation

SKB is not present in this checkout and no connected app is available in this conversation. The named SKB policies and knowledge-review record could therefore not be read or independently reconciled here. Repository-local SKB handoff guidance is present in `SKB_KNOWLEDGE_RETURN.md` and `SKB_KNOWLEDGE_SYNC.md`; use the portable context in PR #398 only after verifying its live status/content. Do not claim SKB knowledge return is complete.

This is an authoritative initial engineering baseline for this execution, not a claim that every source file, remote branch, TernuxX file, or active English/Bengali document has been exhaustively reviewed. The phase tracker below is the sole current progress ledger for this effort.

## References

- [Unified architecture decision](ARCHITECTURE-DECISION.md)
- [Unified phase tracker](PHASE-TRACKER.md)
- [Repository architecture](../ARCHITECTURE.md)
- [Control Center architecture](../next/architecture/CONTROL-CENTER-ARCHITECTURE.md)
- [Shared manager contract ADR](../next/architecture/ADR/0004-shared-manager-contract.md)
- [SKB knowledge return guidance](../../SKB_KNOWLEDGE_RETURN.md)
