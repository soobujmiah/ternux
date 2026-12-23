---
title: "Ternux V3 master requirements tracker"
description: "Living status of every tracked requirement from the master engineering assignment, by unique ID."
lang: "en"
---

## Ternux V3 master requirements tracker

**Current phase: Phase 0 and Phase 1 both complete and merged. Phase 2
approved by the owner on 2026-12-07 and now in progress** (see
MANAGER-001/MANAGER-002 below). (Section 7's canonical architecture-doc
consolidation — System/Component/Repo-Structure/Native-Android/CLI/
Installer/Theme/Service-Architecture, Security Model, Risk Register — is a
separate, still-open item; see the note after the phase tables.)

Statuses: `NOT_STARTED`, `IN_PROGRESS`, `BLOCKED`, `IMPLEMENTED`, `TESTING`,
`VERIFIED`, `COMPLETED`, `DEFERRED`, `DROPPED`, `DEFERRED_POST_RELEASE`. A
requirement is `COMPLETED` only when its acceptance criteria and required
tests actually passed — not merely because source exists. See
[ALL-FEATURES.md](ALL-FEATURES.md) for the quick status index this tracker
feeds; update both files in the same commit when a status changes.

## v4.0.0 owner-approved scope (revised 2026-12-23)

**This release (v4.0.0) is Termux-only**: CLI, native GTK Manager, loopback
browser Control Center, and the manager daemon. Two owner-decided scope
changes from the prior v3.1.0 framing:

- **REMOTE-001 (LAN/remote administration) is `DROPPED`, not deferred** —
  removed from scope entirely; no release depends on it unless explicitly
  revisited later.
- **NATIVE-001 (Native Android Workstation, PR #400) and MANAGER-013's
  Native Android adapter are `DEFERRED_POST_RELEASE`** — they are the first
  items of the *next* initiative after v4.0.0 ships, not part of this
  release's completion bar.

v4.0.0 still includes: KDF migration (SECURITY-006); HTP/QNN production
readiness (ACCEL-HTP-001); Stable Diffusion full hardware-acceleration
qualification (ACCEL-SD-001); a general-purpose cron scheduler
(SCHED-001); PRoot security-model hardening (PROOT-SEC-001, done); the
rest of MANAGER-013 and full GUI-002 scope (install wizard, SSH panel);
stable Termux APT republication (RELEASE-001); plus new work: removing
Crimson and polishing Green (THEME-002), a 5-concept Green-only wallpaper
redesign (WALLPAPER-002), window-fit polish (WINDOWFIT-001), Welcome
Center polish (WELCOME-001), camera/mic permission UX polish (PERM-001),
the `tx -h` help-text gap fix (HELP-001), making `tx gui` work on a
default fresh install (GUI-003), and a GTK SSH management panel
(GUI-004). The only excluded scope items are REMOTE-001 (dropped),
NATIVE-001 and MANAGER-013's Native Android adapter (deferred post-release),
and broad qualification/support for additional SoCs and device families.
Testing the current reference device for in-scope features is still
required. Inclusion is not evidence of completion.

| ID | Requirement | Acceptance | Status |
|---|---|---|---|
| SECURITY-006 | Versioned startup-password KDF migration | Argon2id v=19 target with bounded parameters; v1 legacy verification; host-only migration lock and source-fingerprint re-check; prepare Argon2, validate each guest's CLI PHC contract, and deploy v1/v2-capable hooks in all installed managed guests before atomic host-side promotion; no plaintext persistence/logging; malformed-record, interruption, recovery, package-matrix, performance and reference-device tests | IN_PROGRESS (implementation shipped in PR #437; two real-device bugs found after merge — a quote-nesting bug truncating the guest readiness-verification script, and the `password` command never loading the library defining the functions it calls — both fixed in PR #472, confirmed via a real successful `tx auth migrate`/`tx password startup` run. Reference-device benchmark in `docs/project/KDF-MIGRATION-ADR.md` §2 is partial — real latency/memory/thermal numbers collected (50 runs, median 93ms, p95 116ms, peak RSS ~36.3MB, no thermal change) but under incidental heavy load, not a clean idle baseline, and without a separate repeated-login stability pass; full device qualification is not yet closed.) |
| NATIVE-001 | Native Android Workstation initiative (PR #400) | Reconciled architecture/sequence; typed Management API integration; native Dashboard and optional Terminal; lifecycle/storage ownership; reversible migration and PRoot preservation; reference-device evidence | DEFERRED_POST_RELEASE (owner decision, 2026-12-23: this is the first item of the initiative *after* v4.0.0, not part of v4.0.0's completion bar) |
| ACCEL-HTP-001 | HTP/QNN production readiness | Managed broker/launcher; runtime/model/operator matrix; numerical correctness; lifecycle/cancellation; thermal/resource controls; failure/fallback and reproducible device evidence | NOT_STARTED |
| ACCEL-SD-001 | Stable Diffusion full hardware-acceleration qualification | Demonstrated hardware backend for named model/precision combinations; output correctness; memory/cancellation/thermal tests; repeatable benchmark and honest fallback | NOT_STARTED |
| SCHED-001 | General-purpose cron scheduler | Multiple named jobs; validated schedule/timezone semantics; durable registry/history; concurrency and missed-run policy; cancellation; bounded resources; explicit execution authority and security tests | IN_PROGRESS (first slice: the existing `backup-create` job now has a durable, schema-validated record — explicit `TNX_SCHEDULE_PROVIDER_OPERATION` allowlist per `docs/project/SCHEDULER-DESIGN.md`'s "Built-in Ternux operations" provider family, atomic symlink/size/schema-rejecting writes mirroring `lib/storage.sh`'s existing discipline, replacing the old empty-marker-file placeholder — plus a new read-only `manager.schedule.list` operation. Still open: multi-job create/update/remove, timezone/DST tests beyond basic shape validation, concurrency and missed-run policy, cancellation and run history, script-job providers, and GUI/API parity; SCHED-001 is not done until the full multi-job lifecycle, security tests, real daemon exercise and documentation pass per the design doc's own closing line.) |
| REMOTE-001 | LAN/remote administration | Follow [REMOTE-ADMIN-DESIGN.md](REMOTE-ADMIN-DESIGN.md); disabled by default; explicit exposure opt-in; authenticated least-privilege access; TLS; rate limiting; session expiry/revocation; audit; browser CSRF/Origin protections and negative security tests | DROPPED (owner decision, 2026-12-23: removed from scope entirely, not deferred — no release depends on this unless explicitly revisited later) |
| PROOT-SEC-001 | PRoot security-model hardening | Explicitly state PRoot is not an OS security boundary; document host/guest data flow, mounts and shared storage; least-exposure defaults; adversarial tests and limitations | DONE (`docs/project/SECURITY-MODEL.md`'s bind-by-bind inventory; `tests/focused.sh`'s "PRoot login bind adversarial checks"; `tx doctor` now surfaces shared-storage exposure; closes RISK-012) |

## Phase 0 — Audit and Documentation

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| AUDIT-001 | Full repository audit against current `main` | `docs/audit/*-2026-12-02.md` | Every tracked file has an explicit per-file semantic review status (master assignment 3.2) | COMPLETED | 7 domain-audit passes (`docs/audit/PHASE-0-AUDIT-SUMMARY-2026-12-02.md`) with deep, cited findings per area, plus `docs/audit/FILE-REVIEW-STATUS-2026-12-02.md`: every one of 2,062 tracked files has an explicit status row — 15 files individually line-cited across the domain audits get `ACTIVE_SOURCE_DEEP`, the rest get a systematic category/schema-level status per 3.2's own instruction that generated/binary records don't need individual manual treatment. 20 `DEAD_CANDIDATE` files identified, 0 `ACTIVE_UNCATEGORIZED` remaining |
| AUDIT-002 | File inventory reconciliation vs. old baseline | `docs/audit/FILE-INVENTORY-2026-12-02.md` | Diff categorized, component breakdown, dead-file candidates flagged | COMPLETED | 2,050 files, +263/-4/170-renamed vs. 2026-11-20 baseline |
| DOC-001 | Multi-agent instruction system, self-contained | `docs/project/AGENT-INSTRUCTIONS.md` | No external KB dependency to understand/continue work | COMPLETED | this file set |
| DOC-002 | Master requirements tracker with unique IDs | `docs/project/REQUIREMENTS-TRACKER.md` | This file | IMPLEMENTED | — |
| DOC-003 | `AI_ASSISTANT.md` ambiguous SKB-relative reference, broke self-containment for non-Claude-Code agents | `AI_ASSISTANT.md` | Self-contained entry point added, SKB paths marked optional/SKB-relative | COMPLETED | Points to AGENT-INSTRUCTIONS.md first |
| DOC-004 | `DOCUMENT-SCOPE.md` inventory drift | `docs/DOCUMENT-SCOPE.md`, `bn/docs/DOCUMENT-SCOPE.md` | Inventory matches tracked Markdown and website routes | IMPLEMENTED | Both inventories refreshed and checked by `tests/document_scope.py`; translation policy and semantic parity remain open. |

## Phase 1 — Security and Reliability

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| SECURITY-001 | Pin uninstaller's remote-fetch path (was mutable `main`, no digest) | `uninstall.sh` | Pinned+SHA-256-verified codeload archive, matching install.sh's pattern | COMPLETED | PR #359, merged `aab38ab` |
| SECURITY-002 | Constant-time startup-password comparison | `lib/auth.sh` | No early-exit timing on mismatch | COMPLETED | PR #359. Full KDF migration is now tracked by SECURITY-006 and is in v3.1.0 scope |
| SECURITY-003 | Verify Firefox ESR download against an authoritative source | `lib/ternux-install-firefox-esr.sh` | Resolved alias verified against Mozilla's own SHA256SUMS; archive extraction sanitized | COMPLETED | PR #359, includes a Codex-review fix (HEAD vs. GET for alias resolution) |
| SECURITY-004 | Pin Powerlevel10k clone to a verified commit | `lib/phases.sh` | Tagged release + HEAD-commit verification, matching llama.cpp pattern | COMPLETED | PR #359 |
| SECURITY-005 | Bound update-backup retention | `lib/update.sh` | Quota/pruning logic added | COMPLETED | PR #359, keeps 5 most recent |
| TEST-001 | Fix `update_transaction.sh` fixture using a hardcoded stale version | `tests/update_transaction.sh` | Test passes against the dynamic baseline | COMPLETED | PR #359 |

## Phase 2 — Native Manager and Service Architecture (in progress)

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| MANAGER-001 | Implement cancellation for in-flight manager jobs | `lib/control_center.py` | `"cancelable"` actually true where applicable; a job can be cancelled mid-flight | COMPLETED | PR #365, merged `970554f`. DELETE `/api/v1/jobs/{id}` signals the running subprocess via `_terminate_guest_action`; for `guest.start`, also runs a synchronous `ternux stop` since `lib/desktop.sh` detaches the real launcher into its own session via `setsid` (flagged by Codex review, fixed before merge: commit `51ceb3d`). `cancelable` is computed from live state, not a trusted stored flag. Test coverage: `tests/control_center.py` verifies the subprocess is actually signalled (never reaches its "finished" line), plus auth/terminal-state rejection. |
| MANAGER-002 | Expose `tx manager migrate` in the capabilities introspection catalog | `lib/manager.sh` | ADR-0004 conformance | COMPLETED | PR #365, merged `970554f`. `manager.capabilities` reports `manager.migrate` as `access: mutating`, `argument_count: variable`. Published consumer-facing schemas (`docs/next/architecture/schemas/` and its `public/schemas/` mirror) were still constraining every operation to `read-only`/`0` and would have rejected this; loosened as part of the same PR (commit `51ceb3d`) before merge. |
| MANAGER-003 | Service supervision / auto-restart for the manager daemon | `lib/manager.sh` (`tnx_cmd_manager_start/stop/restart`) | Daemon recovers from a crash without manual restart | COMPLETED | `tx manager start` launches `managerd.py` detached under a generated bash supervisor script using the same setsid+identity-file pattern as `lib/desktop.sh`'s desktop launcher, not a new mechanism. Respawns on non-zero exit, bounded to 5 restarts per rolling 60s window. `tx manager stop`/`restart` added. Per ADR-0001, the daemon stays fully optional — this only adds supervision for users who choose to run it persistently. Real-device evidence: started, `kill -9`'d the actual `managerd.py` PID, observed automatic respawn with a new PID via `ps`; `tx manager stop` verified to kill both the supervisor and the daemon and remove the socket. Automated: `tests/manager_supervisor.py` (4 cases, spawns the real daemon in an isolated PREFIX sandbox) — this test caught and fixed a real race where `stop` polled only the supervisor's liveness instead of the socket file, returning before `managerd.py`'s signal handler had actually finished its ~0.5s graceful-shutdown window. |
| MANAGER-004 | Termux:Boot integration | `lib/manager.sh` (`tnx_cmd_manager_boot`) | Optional manager startup after boot, enable/disable from the management interface, safe startup checks | COMPLETED | `tx manager boot enable/disable/status` writes/removes `~/.termux/boot/10-ternux-manager.sh`, which runs `tx manager start` after reboot (requires the separate Termux:Boot app; a safe no-op if that app isn't installed, since nothing then calls the file). The generated script explicitly checks the CLI exists before exec'ing it and logs to `$PREFIX/tmp/ternux/managerd-boot.log` rather than failing silently. "The management interface" is the CLI, matching this project's existing primary-interface framing; the browser Control Center's mutation surface stays the deliberately narrow 2-verb (start/stop guest) one from MANAGER-001, not expanded here. Real-device evidence: enabled, confirmed the script's content/permissions, executed it directly with `env -i` (simulating a bare Termux:Boot environment) and confirmed it actually started the supervised daemon; disabled, confirmed removal. Automated: `tests/manager_supervisor.py::test_boot_enable_disable_status_roundtrip`. |

| MANAGER-005 | Extend the `manager.*` operation registry to a new domain, proving ADR-0004's typed core generalizes beyond display migration (ternuxx-consolidation CONSOL-301) | `lib/manager.sh` (`tnx_manager_adb`) | New read-only operation addable via the existing `TNX_MANAGER_OPERATION_HANDLER` table alone, with automatic capability-catalog listing and automatic zero-argument validation, no new dispatch machinery | COMPLETED | `manager.adb` added purely as a registry entry (`[manager.adb]=tnx_manager_adb` + a description string) — `tnx_cmd_manager`'s existing fallthrough to `tnx_manager_dispatch "manager.$action"` and `tnx_manager_capabilities`'s existing enumeration needed zero changes, confirming the registry pattern already generalizes. The operation itself is a bash port of the bounded-probe technique documented in ternuxx's `lib/adb_diagnostics.py` (reviewed during the consolidation audit, not copied — re-implemented natively): opens a loopback `/dev/tcp/127.0.0.1/5037` connection, sends only the ADB `host:version` protocol frame, parses the length-prefixed hex response, and closes the connection; never invokes the `adb` executable (which can auto-start a server as a side effect), lists no devices, sends no device command. Reports `available` (with parsed protocol version), `protocol_error` (something non-ADB answering), or `not_observed` (nothing reachable) — collapsed from ternuxx's Python version's finer `not_observed`/`unknown` split, since bash's `/dev/tcp` gives no distinguishable errno on connect failure. One real bash quirk found and fixed: `exec 9<>/dev/tcp/...` 's connection-refused diagnostic ignores a same-line `2>/dev/null` and must be suppressed by wrapping the `exec` in a `{ ; }` group instead. Automated: `tests/manager_api.sh` (updated to expect `manager.adb` in the capability list, alphabetically first, read-only/0-arg), `tests/manager_protocol.py` (unaffected, re-run to confirm). Manually exercised all three response paths (`not_observed` against a closed port, `available` and `protocol_error` against a throwaway Python socket server standing in for a real ADB server, since none is installed in this environment) before relying on the automated tests alone. Documented in `docs/CLI.md`/`bn/docs/CLI.md` under `### tx manager`. |

| MANAGER-006 | Backup/recovery inventory, read-only first increment (ternuxx-consolidation CONSOL-302) | `lib/manager.sh` (`tnx_manager_backup`, `_tnx_manager_backup_emit`) | Report an allowlisted inventory of ternux's own configuration identity (never guest rootfs content) with integrity hashes, as the safe first step before any create/restore mutation is built | COMPLETED; see MANAGER-009 for the create/restore mutation that followed | `manager.backup` reports presence/size/SHA-256 for `state`, `phases`, `storage-allowlist`, each file under `profiles/`, each installed guest's `distros/NAME/profile`, and each `managed-guests/NAME` marker — deliberately excludes a guest's actual PRoot filesystem (large, owned by `proot-distro`, out of scope per the owner's no-reinstall/no-redownload directive) and excludes its own future `config-backups/` destination from the allowlist (so a backup is never backed up into itself). Scope mirrors ternuxx's `config_recovery.py` ("allowlisted, integrity-checked configuration"), reviewed during the ternuxx-consolidation audit and re-implemented natively, not copied. Reports `backup_count`/`latest_backup` against a `config-backups/` directory that doesn't exist yet, honestly reporting 0/null rather than implying a capability that isn't built. Automated: `tests/manager_api.sh` (2 new cases: a populated host with saved profiles/guest profiles/markers, and a fully empty host reported truthfully rather than failing; plus the existing capability-list assertion extended to include `manager.backup` as read-only/0-arg). Manually verified against both an empty and a populated fake `TERNUX_STATE_DIR` before trusting the automated tests alone. Documented in `docs/CLI.md`/`bn/docs/CLI.md` under `### tx manager`. The create/restore mutation that followed is MANAGER-009. |

| MANAGER-007 | SSH diagnostics, read-only first increment — ternux's first SSH feature of any kind (ternuxx-consolidation CONSOL-300) | `lib/manager.sh` (`tnx_manager_ssh`) | Report Termux `sshd`'s install/running state and effective network exposure without touching any credential, key, or service state | COMPLETED (read-only increment only; enrollment/service setup intentionally NOT_STARTED) | `manager.ssh` uses `sshd -T` (OpenSSH's own config-dump mode — validates and prints the fully resolved configuration without binding a socket or forking) to report the *effective* port and listen addresses, falling back to a best-effort `sshd_config` read (and documented Termux defaults) only when `sshd -T` itself can't run (e.g. host keys not yet generated), with `config_source` saying explicitly which path was used rather than presenting a guess as fact. Verified on this real device: Termux's `sshd` defaults to port 8022 listening on `0.0.0.0`/`::` — **all interfaces, not loopback-only** — surfaced as an explicit warning in the plain-text output; this matters because it's the one domain so far that differs from every other ternux service's loopback/Unix-socket-only posture. Never reads a private key or prints key material: host keys are checked by public-half filename presence only; `authorized_keys` is only line-counted (comments/blanks excluded) via `grep -c`, never opened for content. One real bash bug found and fixed while writing the counting logic: `grep -c`'s own output ("0") plus a naive `|| echo 0` fallback (triggered because `grep -c` still exits non-zero on a zero count) double-printed the count — fixed by validating the output shape instead of branching on exit status. Scope mirrors ternuxx's `ssh_diagnostics.py` ("never reads credential files"), reviewed during the consolidation audit and re-implemented natively, not copied. Automated: `tests/manager_api.sh` (2 new cases — a mocked `sshd -T` response with real `authorized_keys` content, and a fully absent-SSH host reported truthfully; capability-list assertion extended for `manager.ssh`). Manually verified against this device's real, already-configured OpenSSH install (installed, not running, real host keys present, empty `authorized_keys`) before trusting the automated mocks alone. Documented in `docs/CLI.md`/`bn/docs/CLI.md` under `### tx manager`. Next increment (enrollment/service setup with its own plan-id + preview + atomic journal, mirroring `manager.migrate`) is open work, not started in this pass. |

| MANAGER-008 | Cron diagnostics, read-only first increment — ternux's first scheduling feature of any kind (ternuxx-consolidation CONSOL-303) | `lib/manager.sh` (`tnx_manager_cron`) | Report Termux `cronie`'s install/running state and ternux's own (currently empty) job registry, without reading any personal crontab's job content | COMPLETED (read-only increment only; job scheduling/registration intentionally NOT_STARTED) | `manager.cron` reports `cron_installed`/`cron_running` (`tnx_has_cmd crond`, `pgrep -x crond`), a job count against `$TERNUX_STATE_DIR/cron/` (doesn't exist yet, honestly 0, same placeholder pattern as MANAGER-006's `config-backups/`), and whether the user has a personal crontab at all (`crontab -l`'s exit status only, stdout discarded) — never enumerating or reading its actual job lines, for the same privacy reason MANAGER-007 never reads `authorized_keys` content: a user's own unrelated automation isn't ternux's to inventory. Scope informed by (not copied from) ternuxx's `cron_daemon.py`/`cron_registry.py`, which the consolidation audit found keep "no boot integration" at this layer by the same design logic ternux already follows elsewhere. Real-environment note: on this device, Termux's `cronie` package is available but not installed (`command -v crond`/`crontab` both fail) — the mirror case of MANAGER-007, where OpenSSH happened to already be installed; both the installed and not-installed paths are exercised by this project's actual environment, not purely simulated, though the installed/running path itself was verified via mocks (`tests/manager_api.sh`) since installing `cronie` on this real device wasn't warranted just to test a diagnostic. "Terminal broker" (ternuxx's other CONSOL-303 component) deliberately does **not** get an operation in this pass: ternux already has direct guest shell access (`tx distro shell NAME`, `db`/`ub`/etc. shortcuts) under the same "whoever can run commands in this Termux session" trust boundary `lib/ternux-gui.py` already documents, so there's no equivalent gap a broker would fill locally — flagged here rather than silently dropped, in case a future remote-access scenario (tied to MANAGER-007's SSH enrollment, not yet built) changes that trust boundary and makes a broker relevant. Automated: `tests/manager_api.sh` (2 new cases — mocked installed/running/populated-registry state, and a fully cron-less host reported truthfully; capability-list assertion extended for `manager.cron`). Manually exercised against this device's real state (cron absent) and against mocks for the installed/running/populated path, catching and fixing one real mistake: the first manual mocked-test run wrote real throwaway files under this device's actual `~/.local/share/ternux/cron/` because `TERNUX_STATE_DIR`/`HOME` weren't overridden -- caught immediately and cleaned up before anything else touched them; the automated tests isolate both correctly. Documented in `docs/CLI.md`/`bn/docs/CLI.md` under `### tx manager`. |
| MANAGER-009 | Backup create/restore mutation (ternuxx-consolidation CONSOL-302, follow-on to MANAGER-006) | `lib/manager.sh` (`tnx_manager_backup_create`, `tnx_manager_backup_restore`, `_tnx_manager_backup_walk`/`_tnx_manager_backup_manifest_walk`) | `tx manager backup create` safely creates a new backup; `tx manager backup restore --apply sha256:MANIFEST_HASH` safely restores one, refusing when the hash is stale/wrong or any affected guest isn't stopped | COMPLETED | **Create** (`tnx_manager_backup_create`): purely additive, so does not need the full preview+confirm+journal treatment reserved for operations that can destroy state — stages into `config-backups/.staging-ID`, writes a tab-separated manifest (`path`, `kind`, `sha256`) built from the same `_tnx_manager_backup_walk` allowlist MANAGER-006's inventory uses (refactored into a shared helper so inventory/create/restore can never drift about what "allowlisted" means), then atomically `mv`s into place under an `flock` held on `TERNUX_STATE_DIR` to prevent concurrent operations. **Restore** (`tnx_manager_backup_restore`) mirrors `tnx_manager_migration_apply`'s exact discipline: the caller must pass the manifest hash shown by `tx manager backup --json`'s now-extended `backups` list (a wrong or stale hash is refused, same as a stale display-migration `plan_id`); every file about to be overwritten is journaled to a temp dir first so a failure partway can roll back; any guest whose `distros/NAME/profile` would be overwritten must be registry-lifecycle `STOPPED` or unregistered first, exactly the same precondition `manager.migrate` already enforces elsewhere, refusing the *entire* restore (all-or-nothing) if any one guest in the manifest is unsafe. **Two real bugs found and fixed by testing the actual round-trip, not just by inspection**: (1) the guest-skip precheck and pre-restore journal originally iterated `_tnx_manager_backup_walk` (today's live state) instead of the chosen backup's own manifest — a guest removed since the backup was taken would never even be visited, so the skip list would stay empty and restore would silently recreate it; fixed with a new `_tnx_manager_backup_manifest_walk` that reads the manifest file directly. (2) An initial `chmod 500` on the finished backup directory (meant to discourage accidental edits) broke ordinary deletion, including the test harness's own cleanup — removed; backups now sit at the same `0700`-equivalent permissions as everything else `mkdir -m 700` creates elsewhere in this file. `The v3.1.0 typed-registry slice keeps `manager.backup` as read-only inventory and registers `manager.backup.create`, `manager.backup.restore`, and `manager.backup.recover` as separate mutating operations with fixed argument contracts; the existing CLI spellings remain compatibility wrappers. **Real-device verification**: created an actual backup of this device's live `TERNUX_STATE_DIR` (state/phases/4 real guest profiles — sha256 confirmed identical before and after create), then attempted to restore that exact same backup back onto itself as a safe no-op; it was correctly **refused** because 2 of the 4 real installed guests (`debian`, `alpine`) are registry-lifecycle `READY` — proving the liveness safety gate holds against real state, not only against mocks (`kali` is `STOPPED`, `ubuntu` is unregistered — both would have been fine on their own). The verification backup was deleted afterward; the device's actual configuration was never modified. Automated: `tests/manager_api.sh` grew from 23 to 26 cases — a full create→drift→restore round trip (confirms exact byte-for-byte recovery and the removed-guest skip), a running-guest block, and a stale/non-existent-hash refusal. Two test-authoring bugs (not product bugs) were found and fixed while writing these: `tnx_fail` writes to stdout, not stderr, so a test that redirected only stderr to a check file saw nothing; and `printf '%s' "$(cat file)"` strips the trailing newline `cat` would otherwise include, which an assertion had to account for. Full-suite regression after this increment: 232/253, identical fail list to MANAGER-008's run (diff-confirmed), zero new regressions. |
| MANAGER-010 | SSH enroll/start/stop mutation (ternuxx-consolidation CONSOL-300, follow-on to MANAGER-007) | `lib/manager.sh` (`tnx_manager_ssh_enroll`, `tnx_cmd_manager_ssh_start`, `tnx_cmd_manager_ssh_stop`) | `tx manager ssh enroll --key "..."` safely enrolls a public key; `tx manager ssh start`/`stop` safely manage a loopback-restricted sshd, tracked by identity | COMPLETED | **Enroll** (`tnx_manager_ssh_enroll`): purely additive and idempotent, so — like `manager.backup create` — does not need the plan-id+journal treatment reserved for operations that can destroy state. Validates the key is a single line (a multi-line "key" could smuggle a second `authorized_keys` entry, e.g. one with a `command=` option, past a casual glance) and matches a recognized public-key-type prefix (`ssh-ed25519`/`ssh-rsa`/`ecdsa-sha2-*`) before appending; creates `~/.ssh` (`700`) and `authorized_keys` (`600`) if missing; enrolling the same key twice is a no-op, not a duplicate line. Never reads or touches a private key. **Start/stop** (`tnx_cmd_manager_ssh_start`/`_stop`) mirror `tnx_cmd_manager_start`/`_stop`'s exact identity-verified pidfile pattern (`tnx_process_start_identity`, `tnx_signal_process_group`) but without `managerd`'s crash-respawn loop, since `sshd` is a simple opt-in service, not one needing supervision the way the always-available manager daemon does. A tiny generated launcher script writes its own identity, then `exec`s `sshd -D -o ListenAddress=127.0.0.1` — `exec` replaces the process image but keeps the PID, so the identity recorded before the exec stays valid for the `sshd` process after. **The `-o ListenAddress=127.0.0.1` override is unconditional**: `manager.ssh`'s own diagnostic (MANAGER-007) already found Termux's `sshd` defaults to listening on all interfaces, not loopback-only, so `tx manager ssh start` deliberately never widens this on its own — a user who wants LAN-reachable SSH can still run `sshd` themselves outside ternux's management. **Real-device verification** (with an isolated `PREFIX`-scoped control directory, so ternux's own real state tracking was never touched): started the real `sshd` binary for real, confirmed via a live competing-bind test that another process could successfully bind the device's actual LAN IP on the same port while it ran — proving nothing beyond loopback was exposed — then confirmed idempotent restart detection (same PID) and a clean `stop` (process gone, re-`stop` correctly reports nothing found). Automated: `tests/manager_api.sh` grew from 26 to 28 cases — enroll's idempotency/validation, and a start/stop lifecycle test using a `PATH`-level fake `sshd` stub (a real `sshd` binary isn't assumed present in every environment this suite might run in, and mocking at the function level doesn't reach the detached launcher script, which `exec`s via a fresh `bash` invocation that doesn't inherit sourced function definitions — a `PATH` stub does reach it). `manager.ssh`'s capability-catalog entry updated from read-only/0-arg to `mutating`/`variable`, same treatment as `manager.backup`. Full-suite regression after this increment: 232/253, identical fail list to MANAGER-009's run (diff-confirmed), zero new regressions. |

| MANAGER-012 | Fix: fresh installs never shipped `lib/manager/` (adb/backup/ssh/cron) at all | `lib/phases.sh` (`tnx_phase_cli`) | A fresh `bash install.sh` run installs `lib/manager/*.sh`/`*.py` alongside the other `lib/*.sh` modules | COMPLETED | Found 2026-12-16 while syncing this device's installed CLI with current `main`: `tnx_phase_cli`'s module loop only globbed top-level `lib/*.sh`, silently skipping the `lib/manager/` subdirectory PR #397 added, so `manager.adb/backup/ssh/cron` were absent from any fresh install (including this device's). `_tnx_update_run`'s `cp -a` path was unaffected (it copies the whole tree). Fixed by syntax-validating and installing `lib/manager/*.sh` the same way as the top-level modules; regression coverage added to `tests/focused.sh` ("CLI phase installs the lib/manager/ subdirectory a fresh install needs"). Verified end to end on this device: real `crond` started, the generated crontab line enabled/disabled correctly (see [RISK-REGISTER.md](RISK-REGISTER.md) RISK-008). |
| MANAGER-011 | Cron enable/disable mutation (ternuxx-consolidation CONSOL-303, follow-on to MANAGER-008) | `lib/manager.sh` (`tnx_manager_cron_enable`, `tnx_manager_cron_disable`, `TNX_CRON_JOB_COMMAND`/`TNX_CRON_JOB_SCHEDULE`) | `tx manager cron enable/disable --job backup-create` safely manages exactly one named, hardcoded scheduled job, never a generic "run any command on a schedule" primitive | COMPLETED | Deliberately scoped to the one cron use case with no destructive risk — periodic `tx manager backup create` (MANAGER-009) — rather than a free-text schedule+command pair from the caller, which would be exactly the unrestricted shell-management surface the owner's own consolidation directive warns against elsewhere; `TNX_CRON_JOB_COMMAND`/`TNX_CRON_JOB_SCHEDULE` are where a future job would be added, not something a flag can widen. Manages ternux's own crontab lines the same append-safely/idempotent way `manager.ssh enroll` manages `authorized_keys`: every ternux-owned line is paired with a preceding `# ternux:cron:JOB` marker comment so it can be found and removed without ever reading or touching any of the user's own unrelated crontab entries (verified: a pre-existing unrelated line survives both `enable` and `disable` untouched). Enabling/disabling the same job twice is a no-op, not a duplicate line or an error. The v3.1.0 typed-registry slice keeps `manager.cron` as read-only inventory and registers `manager.cron.enable`/`manager.cron.disable` as separate mutating operations with a fixed job identifier; no free-form schedule or command is accepted. Not verified against the real `cronie` package on this device (not installed here, mirroring MANAGER-008's own note) — tested against a `PATH`-level fake `crontab` stub instead, for the same reason `manager.ssh`'s lifecycle test used a fake `sshd`: the real binary's absence doesn't block correctness testing of ternux's own crontab-editing logic. Automated: `tests/manager_api.sh` grew from 28 to 29 cases (full enable→idempotent-enable→disable→idempotent-disable cycle against a crontab pre-seeded with an unrelated line, plus an unknown-job rejection; capability-list assertion extended). Full-suite regression: 232/253, identical fail list to MANAGER-010's run (diff-confirmed), zero new regressions. |

| MANAGER-013 | Unified typed Management API consolidating `manager.sh`, `managerd.py`, and `control_center.py` behind one versioned contract, so CLI, browser Control Center, GTK Manager and Native Android Workstation share operation identity, argument schemas, access classes, plans, jobs and stable errors | `lib/manager.sh`, `lib/managerd.py`, `lib/control_center.py`, `lib/ternux-gui.py`, Native Android API adapter | Follow [MANAGER-API-DESIGN.md](MANAGER-API-DESIGN.md); one typed registry/dispatcher and shared mutation protocol used by every approved management surface; preserve the managerd read-only boundary and current CLI compatibility | IN_PROGRESS (partial; PRs #435, #436, #451, #453/#454, #456/#457, #458/#459, #460/#461, #462/#463, and the CLI-job-creation slice that completes "durable shared jobs") | Owner approved MANAGER-013 for v3.1.0. PR #435 adds client-surface metadata to the central operation catalog and derives Control Center snapshot and managerd read-only allowlists from it. PR #436 makes existing CLI manager operations fine-grained registered descriptors and routes compatibility command syntax through one dispatcher with explicit client authorization, access class, argument arity and typed argument checks. PR #451 adds immutable `plan_id`/plan-bound confirmation to `manager.guest.start/stop/restart`. PRs #453/#454 add an optional, race-free idempotency key to the same three guest operations (two real review-caught bugs fixed: cache-before-staleness ordering, and failing open on a stale plan check instead of before it). PRs #456/#457 generalize that idempotency primitive to `manager.migrate.apply` and `manager.backup.restore` (one real review-caught bug fixed: a failed idempotency-record write was silently reported as success). PRs #458/#459 make `lib/ternux-gui.py` consult `manager.capabilities` before rendering each action instead of maintaining its own independent allowlist, per the design doc's own rule (one real review-caught bug fixed: the capability-gated service section was never re-evaluated after construction). `manager.backup.restore`/`manager.migrate.apply` deliberately stay CLI-only in the browser (existing considered design boundary, not addressed here). PRs #460/#461 generalize Control Center's own guest-lifecycle allowlist the same way (`manager.guest.restart` was registered `cli,gtk` only; Control Center hardcoded `operation not in {"start","stop"}` rather than deriving it from the catalog) and add the browser restart action this proves, fixing a real, independently-found `ReferenceError` bug in the existing start/stop confirm dialog along the way (`app.js`'s `conflict` variable was only ever declared in a different function), plus a review-caught bug where cancelling a running restart skipped its cleanup stop. PRs #462/#463 add a new, read-only `manager.job.status` operation so `tx manager job status JOB_ID` can observe the durable state of a job Control Center started, reading the exact same on-disk job record through `_public_job()`'s projection (one real review-caught bug fixed: the CLI lookup didn't catch `ValueError` for a corrupted job record the way the HTTP lookup already did, so it crashed instead of reporting "not found"). A further slice completes "durable shared jobs": `tx manager guest start|stop|restart ... --background` lets the CLI itself create and run a job through that same store (`lib/control_center.py` gains `job-create`/`job-set-state` subcommands; `lib/manager.sh`'s dispatcher threads an optional `--job-id` through the typed guest operations to record RUNNING/terminal transitions, and `tnx_cmd_manager`'s `guest` case turns `--background` into create-job-then-detached-relaunch). GTK deliberately needs no change for this: it already blocks on its own CLI subprocess call and shows success/failure synchronously, so it has no need for a job ID; Control Center's and GTK's existing invocations are unaffected because neither ever passes `--job-id`/`--background`. With this, MANAGER-013's "durable shared jobs" item is complete — the CLI can both read and write the one shared job store. Only the Native Android adapter (PR #400) remains open for MANAGER-013 overall, and it is now `DEFERRED_POST_RELEASE` (owner decision, 2026-12-23) along with NATIVE-001 — not part of v4.0.0's completion bar. The managerd Unix socket remains exactly four read-only operations; no network exposure is authorized by this requirement. No device qualification is implied. See [RISK-REGISTER.md](RISK-REGISTER.md) RISK-007 and the [v3.1.0 execution plan](V3.1.0-EXECUTION-PLAN.md) (historical name; current scope is v4.0.0, see the scope section above). PR #400 remains Draft pending its own architecture review and is `DEFERRED_POST_RELEASE`, not part of v4.0.0. |

## Phase 3 — Native GUI and Control Center (GUI-001 complete)

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| GUI-001 | Native Android GUI (not just the browser-based Control Center) | `lib/ternux-gui.py`, `lib/manager.sh` (`tnx_cmd_gui`), `bin/ternux` | Actual native-side graphical management experience, on the ADR-0005-reserved native display, entirely optional (CLI remains fully sufficient, no install-time prompt or dependency) | COMPLETED | `tx gui` opens a native GTK3 "Ternux Manager" window (`lib/ternux-gui.py`) on display `:0`, dispatched via `bin/ternux`'s `manager\|control\|gui` route to `tnx_cmd_gui`. Per owner direction, `:0` runs a full XFCE session (window manager, panel, desktop, Thunar, File Roller) rather than a single bare window, reusing the exact stale-socket-aware startup pattern `tnx_cmd_start_impl` uses for guests (`tnx_remove_stale_x11_socket`, `tnx_x11_server_running_on_display`), so other native apps can run alongside the Manager. The fresh-start path applies the same GPU backend precedence guests get, reusing whatever backend `tx backend`/`tx install --backend` already stored: Zink only when that stored/auto-detected choice is Zink *and* `lib/detect.sh`'s own host Vulkan probe (`tnx_vulkan_probe_host`/`tnx_vulkan_probe_has_hardware`, the same probe `tx doctor`/`tx gpu` already trust) actually enumerates real hardware, otherwise a VirGL route via a locally started `virgl_test_server_android` (Termux's own Mesa already defaults its vtest client socket to `$PREFIX/tmp/.virgl_test`, confirmed by `strings` on `libgallium`, so no proot-style bind-mount is needed here), falling back automatically to Mesa software rendering (llvmpipe) if the VirGL server does not come up. This probe was not optional in practice: real-device testing on this exact hardware (owner-reported "native e... llvmpipe dekhacce", i.e. the native desktop was rendering in software despite `backend` being stored as `zink`) traced to a genuine, independently-confirmed Turnip/Mesa limitation — `vulkaninfo --summary` itself fails with `TU: error: ...device (chip_id = 44030000, gpu_id = 6830) is unsupported (VK_ERROR_INCOMPATIBLE_DRIVER)` on this chip, so Zink (which sits on top of Vulkan) cannot work here at all regardless of what `backend` says; the KGSL device node existing only proves the kernel driver is present, not that Turnip supports this specific GPU. `tnx_cmd_gui` was fixed to check hardware enumeration before trusting a stored Zink preference and fall over to VirGL when it's not real, instead of blindly trusting file presence the way the first cut of this code did. `ternux-gui.py` has no in-app singleton guard, so `tnx_cmd_gui` adds one itself: an identity-verified pidfile (`$PREFIX/var/lib/ternux/control/gui.pid[.identity]`, same `tnx_process_start_identity`/`tnx_process_is_live` pattern as the MANAGER-003 supervisor pidfile), checked before launching, so a second `tx gui` reuses the open window instead of stacking a duplicate. Mandatory-apps follow-up: Termux's own `xfce4-terminal` package links `libgtk-layer-shell` (Wayland-only) and was found, on real-device testing, to exit cleanly without ever mapping a window under X11 on this display (confirmed via `xwininfo -root -tree` showing no window across several env-var variations, including with no D-Bus session bus at all); `tx gui` instead depends on and writes a `$PREFIX/share/applications/ternux-native-terminal.desktop` entry (`Exec=xterm`) so a working terminal is both installed and discoverable from the XFCE panel's application menu — confirmed on-device that `xterm`/`aterm` does map a real, usable window on `:0` (`xwininfo` showed the mapped `XTerm`-class window) where `xfce4-terminal` did not; guest desktops are unaffected and keep using `xfce4-terminal` from their own distro repos. Real-device evidence: `tx gui` run end-to-end confirmed the "Ternux Manager" GTK window maps on `:0` at its configured 360x420+ size (`xwininfo` showed `"Ternux Manager" 593x420+5+29`), a second invocation printed "already open (pid N)" without spawning a duplicate `python3 lib/ternux-gui.py` process (`ps` showed exactly one). The Vulkan-hardware-probe fallback above was confirmed directly, including a clean fresh-start restart of the native desktop: `tnx_vulkan_probe_host` + `tnx_vulkan_probe_has_hardware` correctly reported "no hardware" on this device's stock Termux Mesa (matching the independent `vulkaninfo` evidence), `tnx_cmd_gui` correctly logged the VirGL downgrade, started `virgl_test_server_android`, and `glxinfo -B` on the running desktop confirmed real hardware-backed rendering (`OpenGL renderer string: virgl (Adreno (TM) 825)`, `direct rendering: Yes`) rather than software llvmpipe. The owner then correctly pushed back that Zink does work on this chip (confirmed already working through guest desktops, which fetch their own newer `mesa-for-android-container` 27.0.0-devel build per-distro) — tracing it further found that Termux's own packaged Mesa (26.3.1) simply hasn't added this chip's ID yet (`strings` on `libgallium` lists Adreno 810/829/830/830v1/840 but not 825), while the same upstream project also publishes a Termux-native (bionic) build via `tur-repo` (`mfac-mesa`/`mfac-mesa-global`) that does include it. `tnx_cmd_gui` now probes `mfac-mesa` first, the same hardware-enumeration way, and uses its env vars (`MESA_LOADER_DRIVER_OVERRIDE=kgsl`, its own `VK_DRIVER_FILES`/`LD_LIBRARY_PATH`) when installed and actually working, without making it a required dependency. Confirmed on-device after installing `mfac-mesa`: `vulkaninfo --summary` through it reports `GPU0: deviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU, deviceName = Adreno (TM) 825, driverName = turnip Mesa driver`, and a clean restart of `tx gui` logged `Starting the native XFCE desktop (:0, zink)` (no VirGL downgrade warning) with `glxinfo -B` then showing `OpenGL vendor string: freedreno`, `OpenGL renderer string: Adreno (TM) 825` — real native Zink/Freedreno rendering, not VirGL or llvmpipe. Automated: `tests/gui_cli.sh` (dependency-check and usage-validation coverage: missing script/Python 3/GTK3 bindings/Termux:X11 client/native XFCE session/terminal app, each asserted against its own install-hint message, plus an `ast.parse` syntax check), `tests/palette_consistency.py`'s `check_inline_palettes` now covers `lib/ternux-gui.py`'s inline `PALETTES` dict the same way it already covered `lib/ternux-welcome-gui.py`'s. Wired into CI (`.github/workflows/ci.yml`: "Exercise tx gui dependency checks and usage validation"). Documented in `docs/CLI.md`/`bn/docs/CLI.md` under `### tx gui`. Follow-up (owner-prompted): `tnx_cmd_gui` now also writes a `$PREFIX/share/applications/ternux-manager.desktop` entry (`Exec=tx gui`, installing the project's own `ternux.svg` into `$PREFIX/share/icons/hicolor/scalable/apps/` for its icon) so the panel's application menu can reopen the Manager window after it's closed, instead of requiring a terminal; confirmed on-device that closing/relaunching through this entry reuses the same single-instance pidfile guard as the CLI path (since the entry's `Exec=` just runs `tx gui` itself, not the raw Python script). |

| GUI-002 | Complete the owner-approved native Manager GUI scope | `lib/ternux-gui.py` and typed Management API | Guest install/uninstall wizard, diagnostics, service/boot controls, backend controls and SSH/remote-administration UI; all actions use shared typed plans, confirmations and jobs | IN_PROGRESS | Phases A-C implemented; real GTK rendering evidence remains open. Phase E (diagnostics) is done (see above). Phase D's first slice is also done: a new typed, mutating `manager.guest.uninstall` operation (`cli,gtk` clients, the same `guest-name-plan`/idempotency-key/`PLAN_STALE` contract as start/stop/restart) wraps `tx distro uninstall NAME --yes`, and `lib/ternux-gui.py`'s `GuestRow` gained an uninstall button gated on that capability, confirmed through a `Gtk.MessageDialog` before it runs (the GTK dialog is this operation's real confirmation gate; `--yes` only bypasses the CLI's own now-redundant interactive prompt underneath it); `ManagerWindow.refresh()` also now prunes a guest's row once it's gone, a gap that was harmless until this was the first thing able to make a guest disappear. The full install wizard remains open and is the larger remaining piece of Phase D: `tx install` is multi-minute and network-dependent (distro/profile/workload selection, package downloads), so driving it safely needs the async/durable-job design the original tracker note pointed at — real, separate design work, not a small registration like uninstall turned out to be. CLI-side SSH diagnostics/enrollment/lifecycle exist; GTK integration is tracked separately as GUI-004. LAN/remote administration is `DROPPED` (REMOTE-001) and is no longer part of this requirement's scope. Preserve the CLI as a complete independent interface. |

## Phase 4 — CLI and Installer (not started)

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| CLI-001 | Remove remaining hard-truncation sites in interactive pickers | `lib/phases.sh` | Width-aware wrapping, no silent truncation | IMPLEMENTED | Guest-profile legend, selected summary, viewport status, and controls wrap without clipping; regression coverage in `tests/profile_menu_layout.py`. Optional-workload labels remain covered by `tests/workload_menu_layout.py`. Pending exact-head CI. |
| INSTALLER-001 | Reconcile "graffiti/3D-shaded" terminology with the actual banner rendering | `lib/ui.sh` (`tnx_brand_banner`) | Docs/CHANGELOG match what's actually rendered, or banner is upgraded to match | IMPLEMENTED | Clarified in EN/BN Unreleased changelogs that the terminal renders a gradient ASCII block-letter wordmark; graffiti/bubble-letter treatment describes brand assets. No claim of 3D terminal typography. Pending bilingual docs validation. |

## Phase 5 — Theme and Desktop Experience (not started)

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| THEME-001 | ~~Make Crimson the default theme~~ | `lib/theme.sh:76-77`, `lib/phases.sh:495-496,2020,2088,2090` | n/a | DEFERRED | **Owner decision, 2026-12-02: Green stays default.** This rescinds the master assignment's original 4.6 requirement ("Crimson should be the default"); per section 2's own precedence rule, the latest explicit owner instruction wins. Both themes remain fully implemented and switchable (`ternux theme set`); no code change needed or wanted. |

## Phase 6 — Distribution and Compatibility

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| DEVICE-001 | Fresh installs of all 4 profiles on the actual v3.0.0 release | device | All 4 guests pass `ternux doctor` on v3.0.0 | COMPLETED | 2026-12-02 session: 54 OK/0 fail across debian/ubuntu/kali/alpine, see `~/ternux-audit/docs/V3-PROGRESS.md`. This remains the only evidence meeting this item's actual acceptance criteria (the v3.0.0 release, verified with `ternux doctor`) — see the separate current-`main` install smoke test noted under DEVICE-002, which is not a substitute for this and should not be read as re-qualifying v3.0.0 itself. |
| DEVICE-002 | Sustained-use device testing (desktop lifecycle, audio, storage, new features under multi-hour use) | device | Real multi-hour session, not just fresh install | COMPLETED | A second device got a **current-`main` install smoke test 2026-12-16** (not DEVICE-001 re-qualification: this is v3.1.0-dev, not the tagged v3.0.0 release, and no `ternux doctor` pass was run) — debian was already installed; ubuntu, kali, and alpine were freshly installed via `tx install --distro NAME --resume`, each reaching `tx distro list`'s `installed · ready · qualified` state (`qualified` there reflects the static `TERNUX_DISTRO_VERIFIED` list, not a per-device doctor pass). Two real-device/environment issues were hit and resolved, neither a code defect: intermittent IPv6 connectivity to the Ubuntu mirror, and this session's own sandboxed-shell `/usr/bin/env` artifact blocking the installer's self-verification step (confirmed via direct `bash`-invoked `tx --version` that the CLI genuinely loads; see `tests/audio_fonts_recovery.sh`'s same documented artifact). Owner confirmed 2026-12-16: actively using all 4 guests in real multi-hour sessions on this device, everything working — owner self-report, accepted as the completion evidence for this item. |
| DEVICE-003 | Real-device update-transaction verification (2.0.1→3.0.0) | device | Actual upgrade path exercised, not just the local fixture | DEFERRED | **Owner decision, 2026-12-16: not needed.** New installs go straight to v3 (strictly newer/better than v2); the real-world 2.0.1→3.0.0 in-place upgrade path this item was testing has no actual user demand. The local fixture test (`tests/update_transaction.sh`) remains as regression coverage for the upgrade *mechanism* itself, which is unaffected by this decision. |
| RELEASE-001 | Stable Termux APT republication | `docs/TERMUX-APT.md` | Owner decision recorded and acted on | IN_PROGRESS | **Owner decision, 2026-12-16: republish the APT channel.** Decision made; the actual republication engineering (package build/signing/hosting, plus the docs update this entry's acceptance criteria calls for) has not been done yet — tracked here as the next concrete piece of work, not yet `COMPLETED`. |
| THEME-002 | Remove Crimson entirely; professionally polish Green (the only remaining theme) | `lib/theme.sh`, `lib/ternux-assets/themes/`, `tools/ternux_palette.py`, `tools/generate_ternux_xfwm.py`, `lib/ternux-gui.py`, `lib/ternux-welcome-gui.py` | Crimson removed from every code path, asset directory, manifest and doc reference; Green's GTK/xfwm/runtime palette copies pass `tests/palette_consistency.py` with no visual inconsistency found by direct review | IN_PROGRESS (owner decision, 2026-12-23). **Crimson removal half is done**: `TNX_THEMES` is now Green-only, every `lib/theme.sh`/`lib/wallpaper.sh`/`lib/phases.sh`/`lib/help.sh`/`bin/ternux` Crimson branch removed, `lib/ternux-assets/themes/Crimson/` deleted, `tools/ternux_palette.py`/`tools/generate_ternux_xfwm.py` drop the crimson entry, `packaging/termux/manifest.json`'s 115 Crimson file entries removed programmatically, `tests/palette_consistency.py`/`tests/live_source_parity.py` no longer check a theme that doesn't exist, `docs/project/THEME-ARCHITECTURE.md` and the public capabilities pages (EN/BN) updated to describe one colorway. The wallpaper gallery's Crimson colorway assets/manifest entries are deliberately left for WALLPAPER-002 to remove together with the new 5-concept art. The "professionally polish Green" half has not started yet. |
| WALLPAPER-002 | Replace the 30-wallpaper (15 concept × Green/Crimson) gallery with 5 new, meaningful, Green-only concepts | `tools/generate_wallpapers.py`, `lib/ternux-assets/wallpapers-v3/`, `packaging/termux/manifest.json` | 5 concepts generated, manifests regenerated, old 15 concepts and all Crimson colorway assets removed | IN_PROGRESS (owner decision, 2026-12-23) |
| WINDOWFIT-001 | Window-fit service polish — real resize/rotate correctness, consistent border theming through a resize | `lib/ternux-assets/bin/ternux-window-fit-x11` | Known stale-geometry/decoration-filtering races addressed; verified on real device through an actual resize/rotate, not PTY/mock tests alone | IN_PROGRESS |
| WELCOME-001 | Native GTK Welcome Center content/presentation polish | `lib/ternux-welcome-gui.py` | Live-useful info (theme/backend/guest count) added beyond static command text; improved layout; existing first-run gating preserved | IN_PROGRESS |
| PERM-001 | Camera/mic permission UX polish | `lib/ternux-camera.py`, Sound Recorder app, `lib/permissions.sh` | GTK apps' permission-error path offers a one-click retrigger of the existing `tx cam`/`tx mic` probe instead of only a static Settings message; install-time flow (mic proactive, camera interactive opt-in) unchanged | IN_PROGRESS |
| HELP-001 | Fix `tx -h`/`tx manager -h` gap — 13 of 31 registered manager operations undocumented | `lib/help.sh` | `boot`, `doctor`, `guest start/stop/restart/uninstall`, `job status`, `schedule list`, and the `start/stop/restart` daemon trio documented; regression test asserts every `TNX_MANAGER_OPERATION_HANDLER` key has a help-text mention | IN_PROGRESS |
| GUI-003 | Make `tx gui` work on a default (non-interactive) fresh install | `lib/manager.sh` (`tnx_cmd_gui`), `lib/phases.sh` | Missing-dependency check offers an on-the-spot install instead of only printing a how-to-fix message; base install size unaffected for users who never run `tx gui` | IN_PROGRESS |
| GUI-004 | GTK SSH management panel | `lib/ternux-gui.py`, `lib/manager/ssh.sh` | New section wrapping `manager.ssh`/`.enroll`/`.start`/`.stop`, modeled on `ManagerServiceSection`; those operations' client tags extended to include `gtk` | IN_PROGRESS |

## Phase 7 — Website and Documentation Publication

| ID | Requirement | Files | Acceptance | Status | Evidence |
|---|---|---|---|---|---|
| WEBSITE-001 | Fix bn/en roadmap-card link mismatch | `src/pages/index.astro`, `src/pages/bn/index.astro` | Both link to the same equivalent doc | IMPLEMENTED | `docs/audit/WEBSITE-SEO-AUDIT-2026-12-02.md` |
| WEBSITE-002 | Fix bn/en GPU-stage naming mismatch | same files | Consistent terminology both languages | IMPLEMENTED | Same |
| WEBSITE-003 | Remove stale root `sitemap.xml` (unused by the real build pipeline) | `sitemap.xml` | Removed or confirmed intentionally kept | COMPLETED | Confirmed unused: `scripts/finalize-site.mjs` generates `dist/sitemap.xml` at build time and both `robots.txt` files point at the deployed URL, not the repo-root file. The tracked copy's `<lastmod>` was 2026-08-17, ~4 months stale. Removed; `tests/docs_check.py` still passes (11,212 assertions). |
| WEBSITE-004 | Confirm Google Search Console verification setup | n/a | Owner reconfirms the portfolio-property assumption, or a token is added | BLOCKED | No independent Ternux GSC token found in-repo; needs owner input, not invented |
| DOC-005 | Documentation language policy | `docs/`, `bn/docs/` | Engineering/audit/project docs English-only; public user-facing documentation English and Bengali | COMPLETED | Explicit owner decision. Public-facing bilingual parity remains required; do not duplicate internal engineering docs into Bengali. |

## Phase 8 — Final Qualification

Not started. Depends on Phases 2-7.

## Section 7 — canonical architecture documentation (separate, still open)

| ID | Requirement | Status | Note |
|---|---|---|---|
| DOC-006 | Current-state System/Component/Repo-Structure/Native-Android/CLI/Installer/Theme/Service-Architecture docs, a current Security Model, and a Risk Register | COMPLETED | Owner-authorized 2026-12-10. All 10 documents written from direct source inspection (not copied from `docs/next/architecture/`'s forward-looking proposals, which remain a separate tree): [SYSTEM-ARCHITECTURE.md](SYSTEM-ARCHITECTURE.md), [COMPONENT-ARCHITECTURE.md](COMPONENT-ARCHITECTURE.md), [REPOSITORY-STRUCTURE.md](REPOSITORY-STRUCTURE.md), [NATIVE-ANDROID-ARCHITECTURE.md](NATIVE-ANDROID-ARCHITECTURE.md), [CLI-ARCHITECTURE.md](CLI-ARCHITECTURE.md), [INSTALLER-ARCHITECTURE.md](INSTALLER-ARCHITECTURE.md), [THEME-ARCHITECTURE.md](THEME-ARCHITECTURE.md), [SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md), [SECURITY-MODEL.md](SECURITY-MODEL.md), [RISK-REGISTER.md](RISK-REGISTER.md). English-only for now, consistent with `docs/project/`'s existing convention — DOC-005 follows the owner-approved policy: engineering/audit/project docs English-only; public user-facing docs bilingual. `tests/docs_check.py` (full Astro build + link/H1 checks) and `tests/document_scope.py` both pass with all 10 registered. |

## Resolved questions

1. ~~**Numbered-version policy vs. reality**~~ — **RESOLVED 2026-12-02, owner
   decision: superseded.** `v3.0.0`'s shipped/tagged/published status
   stands; the old "never label future work as a numbered version" rule
   now applies only to work *beyond* v3.0.0. Fixed in
   `engineering/MASTER-GOAL.md`, `engineering/OWNER-AMENDMENTS.md`,
   `docs/project/PROJECT-ROADMAP.md`, `docs/project/IMPLEMENTATION-STATUS.md`.
2. ~~**Which release's GitHub entry was actually removed**~~ — **RESOLVED
   by evidence, no owner input needed.** `docs/release/V2-RELEASE-RECONCILIATION.md`
   (dated 2026-11-19) documents that v2.0.0's release was withdrawn and
   v2.0.1 published to replace it; live `gh release list` today shows
   neither exists, meaning v2.0.1's own entry was *also* later withdrawn.
   Both facts are true, just different points in the same timeline — not
   a real contradiction, just `docs/project/RELEASE-STATUS.md` being
   incomplete (only mentioned the v2.0.0 half). Fixed in `RELEASE-STATUS.md`
   and `docs/release/README.md`.

3. ~~**Licensing**~~ — **RESOLVED 2026-12-07, owner decision.** PR #35
   (draft since 2026-10-16) proposed PolyForm Noncommercial 1.0.0 for
   Ternux-owned source plus a commercial-use addendum. PolyForm
   Noncommercial forbids commercial use outright, which conflicts with
   the owner's standing direction that Ternux Core stays free and open
   source and commercial revenue comes from services/add-ons layered on
   top, not a restricted core. Owner rejected the PolyForm draft and
   chose GPL-3.0-or-later instead: keeps the core fully open-source and
   copyleft (modified redistributions of Ternux itself must stay open),
   while leaving services/support/add-ons as the commercial layer PR #35
   was actually trying to protect room for. PR #35 closed without
   merging. Implemented in `LICENSE`, `NOTICE`, `README.md`,
   `bn/README.md`, `CONTRIBUTING.md`, `bn/CONTRIBUTING.md`,
   `TRADEMARKS.md`, `CHANGELOG.md`, `bn/CHANGELOG.md`. Releases up to
   and including v3.0.0 remain under Apache License 2.0 as originally
   published; the relicense applies from the next release onward. All
   commit authorship to date is solely the owner's own
   (`git log --format='%an <%ae>'` shows no external contributors), so
   no third-party relicensing consent was required. Bundled third-party
   components (Mesa driver licenses under `lib/licenses/`, OFL-1.1
   fonts) keep their own upstream licenses unchanged.

4. ~~**RELEASE-001 (APT-channel republication)**~~ — **RESOLVED 2026-12-16,
   owner decision: republish.** The stable APT channel will be brought
   back for v3. Recorded as RELEASE-001/`IN_PROGRESS` above; the decision
   itself is settled, the republication engineering (build/sign/host the
   v3 package, update `docs/TERMUX-APT.md`/`RELEASE-STATUS.md` once live)
   is the remaining work.
5. ~~**DEVICE-003 (2.0.1→3.0.0 real-device upgrade test)**~~ — **RESOLVED
   2026-12-16, owner decision: not needed.** New installs go straight to
   v3; there's no real user path upgrading from v2.0.1 worth qualifying.
   `tests/update_transaction.sh`'s fixture coverage of the upgrade
   mechanism itself is unaffected and stays.
6. ~~**A v2.0.0-style 20-gate qualification record for v3**~~ —
   **RESOLVED 2026-12-16, owner decision: not needed.** v3 does not need
   its own `docs/release-gates.json`-equivalent 20-gate record before
   being treated as stable; DEVICE-001/002's device evidence above is
   sufficient.

## Open questions (owner decision needed — do not invent)

1. **WEBSITE-004** (GSC verification) — the master assignment itself
   explicitly says to ask about this one rather than infer it (section
   4.11: "if it cannot be located, record the issue and request owner
   input").

## Follow-up: reported Debian locale/font failure (2026-12-03)

The owner reported two slow APT attempts ending with `libc-bin` unpacked during
`audio_fonts`. Download speed alone does not identify where or why dpkg stalled;
no target device was available in this session. The source now reports each APT
attempt's elapsed time and status and attempts a bounded final recovery if the
retry leaves dpkg interrupted. Mock regressions cover this path, not real PRoot
libc upgrades. Root-cause analysis, complete timing, and a fresh/resume device
verification remain **IN_PROGRESS**, not fixed or qualified. The retry and
recovery remain bounded, but can still take many minutes.

The native Terfetch selection now uses Android only; guest artwork is unchanged.
The startup password Ctrl+C issue has **not** been changed: owner discussion
and a choice of behavior are still needed, and a shell hook is not a security
boundary. Installer design and full EN/BN A–Z review remain open; source/header
and the device report must be compared against the actual intended design.

## Session continuity

This tracker and [AGENT-INSTRUCTIONS.md](AGENT-INSTRUCTIONS.md) are the
canonical handoff for any future session or agent. The older,
session-scoped narrative log at `~/ternux-audit/docs/V3-PROGRESS.md` (not
part of this repository — a local working-session memory file) has more
granular play-by-play detail if needed, but this tracker is authoritative
for current status.

### 2026-12-03 follow-up evidence and boundaries

- `audio_fonts` guest APT install/retry now forwards APT status-fd records to
  the dashboard and the parser handles architecture-qualified package names.
  The generated-script test simulates the fd and multi-arch record; actual
  PRoot fd inheritance and the reported libc stall require device validation.
- The tall dashboard used an ASCII block wordmark at that time, with a compact fallback;
  PTY tests cover resizing and borders. This is not proof of physical rendering
  on the owner's terminal, nor a claim of completed graffiti/3D typography.
- The `NEXT-ACTIONS` claim that only one v3 guest was checked conflicts with
  `DEVICE-001` in this tracker, which cites a four-guest session outside this
  checkout. That external evidence was not independently available here; do
  not silently use either claim as verified current-device qualification.
- The broader manager/service supervision, job cancellation, native Android
  GUI, CLI picker wrapping, canonical architecture documents, complete
  bilingual A–Z review, sustained device testing, and APT publication decision
  remain open as recorded above. This follow-up is not a complete repo audit.

### 2026-12-03 installer presentation follow-up

- The tall dashboard uses a restrained moving terminal-color wave and a single
  tagline; `--no-anim` freezes it. The bar counts completed phases, not the
  active one. PTY tests cover geometry and completion handoff; actual Android
  fonts, performance and visual appearance still require owner testing.
- Completion summaries are printed after dashboard restore, once for a
  single- or multi-guest run. The next-step guide includes installed-profile
  user/root shortcuts and explains that the Termux shell must be restarted.
- The English/Bengali homepage roadmap link and GPU-stage labels now agree.
  This is not a full audit of all CLI output or all documentation; CLI-001,
  DOC-006 and the other scoped items above remain open.

### Installer badge and scope inventory follow-up

- The tall dashboard now uses a four-row ASCII badge with an enclosed `< T / X >`
  monogram and a restrained colour cycle; compact layouts use a text header.
  PTY tests exercise the badge at 46 and 58 terminal columns. This does not establish
  physical Android rendering or completion of every branding requirement.
- Both documentation scope inventories now include tracked Markdown and Astro
  routes, and a regression checks for missing or stale paths. Classifications,
  Bengali semantic parity and the owner’s mirror-policy decision still need review.
- Device qualification, service supervision, native GUI and the other open
  v3 requirements above remain outstanding; this is not v3 completion.

### FIGlet and workload-picker follow-up

- The installer header now shows a complete slanted `TERNUX` FIGlet-style
  wordmark inside a colour-cycling border. Narrow or short layouts use a compact
  text header. PTY coverage is not a substitute for an Android visual check.
- The optional-workload menu wraps full names and keeps the cursor and controls
  within tested phone-sized viewports, even with all items selected. Very small
  terminals use the scrolling selection prompt. Guest-profile picker truncation
  is still open; CLI-001 is not complete.

### Installer motion and command emphasis follow-up

- The FIGlet wordmark moves within the existing dashboard frame; its extra
  inner border was removed. Animation freezes with `--no-anim`. Automated PTY
  tests cover movement and compact geometry, but physical Termux rendering
  remains to be checked on-device.
- The completion guide highlights command spans in colour terminals, with
  monochrome and narrow-width regression tests.

### Stationary animation and black-screen investigation

- FIGlet glyphs now stay in place while colours update at a bounded faster
  cadence; true-colour terminals interpolate hues. The completion screen
  centers a full-name wordmark with a compact fallback. PTY and no-animation
  tests are automated; actual Termux visual testing remains outstanding.
- A reported Debian :1 Zink session reached the existing ready checks but
  showed a black screen with a cursor. The provided log tail included system
  bus and DPMS warnings; neither establishes the cause. Guest X11 probes now
  have a bounded wait and useful failure message, but that safeguard does not
  claim to fix this already-ready black screen. Device evidence is still needed.

- Follow-up: the shared managed launcher no longer forces Termux:X11 legacy
  drawing; it delegates to the companion's automatic selection and offers an
  explicit legacy override. Launcher version 22 refreshes older generated
  scripts. This is a compatibility candidate, not a proven fix: X11 windows
  were mapped on the reported device, but pixel presentation remains unverified.

### Locale/font repeat work and Ubuntu device report

An Ubuntu Resolute log fetched 20 MB in 25 seconds, then the locale/font APT
transaction reached its 900-second timeout while libc packages were being
upgraded. This does not identify the stalled process or root cause. On resume,
the installer now skips a redundant package transaction only when every
requested package is installed, dpkg audit succeeds cleanly, and `apt-get
check` succeeds. It does not accelerate missing packages or resolve a libc
stall. Progress ignores APT's `dpkg-exec` pseudo-package, and the phase warns
that silence is not proof of progress. The user reports Ubuntu GUI working and
Debian still black; Kali and Alpine tests are pending. This does not establish
the Debian graphics cause. Real-device tests of both changes remain required.

- The Ubuntu Resolute APT log subsequently showed `dpkg-exec` at 0%, an
  initial 900-second timeout, then failed dependency repair leaving `libc6`
  unpacked and `libc-bin` triggered. Locale/font APT now disables APT's nested
  dpkg PTY and logs repair elapsed time/status. This is a targeted compatibility
  candidate, not an established root cause or physical-device fix; retain
  interrupted-package checks and do not claim the guest was repaired.
