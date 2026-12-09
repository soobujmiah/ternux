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
| Manager daemon/API | `lib/managerd.py`; bounded Unix-socket JSON protocol, UUID request IDs, peer UID check, socket/lock safeguards; currently maps a small read-only operation set to the `ternux` CLI | Unix-socket clients | **IMPLEMENTED** as a restricted transport; full management API **PLANNED** | Protocol/service/supervisor tests exist | Not established here | Mutating operations, shared typed contract, job model and operational lifecycle are not yet demonstrated as complete |
| CLI | `bin/tx`, `bin/ternux`, `lib/manager.sh` | Terminal/scripts | **IMPLEMENTED** for existing command surface | Existing focused and manager tests; current session has not run full suite | Not established here | Preserve compatibility; expose API-backed manager clients without breaking direct standalone CLI |
| TUI | No dedicated Manager TUI identified in the checkout inventory | N/A | **NOT_STARTED** (as unified manager client) | None identified | None | Decide scope and implement only after shared API/client contract |
| GTK Manager | `lib/ternux-gui.py`; GUI is present and launcher integration exists in the baseline commit history | GTK desktop | **IMPLEMENTED** as an application; shared-API consumption **EXPERIMENTAL** | `tests/gui_cli.sh` and GUI-related contracts exist | No evidence in this session | Audit each action path; remove independent management logic and validate themes/layout on device |
| Control Center / Web UI | `lib/control_center.py`, `lib/control-center/{index.html,app.js,app.css}`; security and UI tests exist | Local browser | **IMPLEMENTED** as a distinct adapter; shared-core usage not yet proven | `tests/control_center.py` | No evidence in this session | Confirm actions dispatch to authoritative core; preserve loopback, origin/CSRF, plan-confirmation and job safeguards |
| Welcome Center | `lib/ternux-welcome-gui.py`, `lib/ternux-welcome.sh` | GTK onboarding | **IMPLEMENTED** for welcome/onboarding UI | No complete end-to-end check verified in this audit | No evidence in this session | Keep onboarding distinct and non-authoritative for management operations |
| Guest and display management | `lib/manager.sh` plus distro/state/display modules | CLI and selected GUI/browser paths | **IMPLEMENTED** in shell; cross-interface parity **EXPERIMENTAL** | manager and display tests present | No evidence in this session | Make capability availability explicit per environment; route clients through shared API |
| Service supervision / boot | `managerd.py`, `manager.sh`, Termux:Boot integration files/tests | CLI/service scripts | **IMPLEMENTED** in slices; complete registry **EXPERIMENTAL** | `tests/manager_supervisor.py` and related coverage | Android boot evidence not established here | Validate companion presence, boot scripts, restart/recovery and service status on real Termux |
| Cron, SSH, ADB, backup | No complete implementation verified in baseline main source; PR #397 proposes these operations | Proposed CLI/UI integration | **PLANNED** in baseline; unmerged PR work is separate | PR #397 reports mock-focused coverage and outstanding CI failure | PR description reports limited device work, not independently reproduced | Re-review branch implementation, resolve failed required CI, adversarial backup tests, real cron/SSH/ADB verification |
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

- **P0 confirmed: backup restore path traversal and integrity/rollback defects in PR #397.** I fetched the exact current head `7456962cea695b49660bcce2f95443300be93f45` into `FETCH_HEAD` (without switching branches) and tested an extracted temporary archive. A crafted manifest row `../../payload\tfile\t<64 zeroes>` with an attacker-controlled `manifest.sha256` was accepted by `tnx_manager_backup_restore`; restore wrote the backup content from the state tree to `$HOME/.local/payload`, outside `TERNUX_STATE_DIR`. This reproduces path escape. Source inspection also confirms the implementation trusts the stored digest instead of recomputing SHA-256 over the manifest, ignores rollback-copy errors (`|| true`), removes the journal after rollback regardless, and only journals files that already existed—so newly created files from an interrupted/partial restore are not removed. PR #397 must not be integrated until these are fixed and adversarial tests pass. The sandbox could not retrieve the GitHub Actions log archive (results receiver returned EOF); GitHub check metadata narrows the failure to `Run focused regressions`, after which later steps were skipped.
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
