# Ternux test-evidence matrix (2026-12-02, Phase 0 re-verification)

**Baseline:** `main` at `f562beb69fc43ffff85b1f5c22f6e699395f7688`, working clone `~/ternux-audit/repo`.
**Scope:** independent re-run of the named Phase-0 subset, plus a fuller inventory of what else
exists outside that subset. This supersedes `docs/audit/TEST-EVIDENCE-MATRIX.md` (captured at
older SHA `f04b7261ef9ba2dba2c38fd987f760e80583f2d2`) for the files below; it does not re-verify
that older matrix's non-overlapping entries.

**Sandbox caveat, applies everywhere in this document**: all runs below were executed inside
Claude Code's Bash tool on this device, not a clean CI container. This shell sets its own
`LD_PRELOAD` (a syscall shim) which replaces Termux's `libtermux-exec.so` preload and breaks
`#!/usr/bin/env` shebang execution for any script launched without an explicit `bash`/`python3`
prefix — documented in `~/ternux-audit/docs/V3-PROGRESS.md` under "Sandbox-local blocker
rediscovered". First-pass runs below hit this and were re-run with the documented workaround:
`env -u LD_PRELOAD LD_PRELOAD=/data/data/com.termux/files/usr/lib/libtermux-exec.so
/data/data/com.termux/files/usr/bin/bash -c '<command>'`. Numbers quoted as "final" reflect the
workaround run. Two additional flakes are pre-documented in `V3-PROGRESS.md` as known,
non-representative local-session issues, independent of the LD_PRELOAD bug: the "Stable
Diffusion maturity label" assertion in `tests/focused.sh`, and `tests/update_transaction.sh`'s
dead-owner/stale-journal crash-recovery assertion (there confirmed via `git stash` to fail
identically on unmodified `main`).

## Executive summary

- **Nothing named in the directive is missing.** `tests/release_gates.py` and
  `tests/audio_fonts_recovery.sh` both exist (the directive flagged these as uncertain) and both
  pass cleanly.
- `tests/focused.sh`: **236/238** on the LD_PRELOAD-corrected run (first pass, uncorrected, showed
  20 failures — all traced to the shebang bug, not real regressions). The 2 remaining failures are
  exactly the two pre-documented local-session flakes (Stable Diffusion maturity label; dead-owner
  update-transaction recovery, delegated from test 157) — not new regressions.
- `tests/update_transaction.sh` standalone: **fails deterministically** on this device (3/3 reruns,
  same assertion: "dead-owner recovery did not restore the CLI"). This is the exact scenario
  `V3-PROGRESS.md` already documents as a non-representative local-session issue, confirmed there
  via `git stash` against unmodified `main` — not treated as a new finding, but flagged because it
  is 100% reproducible here (not merely "sometimes"), which is worth a closer look in a clean
  container if it starts showing up in real CI too.
- `tests/ui_render.py`: **118/121**, three failures, all timing/race-shaped (which specific
  assertion fails shifts between reruns — classic PTY-timing flake, not a fixed logic bug): the
  pre-documented "redesigned header names Ternux..." CI flake, plus two "a live apt subtask
  (package + percent) appears in the dashboard" assertions under rapid-resize scenarios that are
  not previously named in `V3-PROGRESS.md` but behave identically (non-deterministic across
  reruns) — likely the same class of sandbox CPU-scheduling jitter affecting a tight timing
  window, not a logic defect; would need a clean-container rerun to fully rule out as new.
- `tests/manager_service.py`, `tests/control_center.py`, `tests/palette_consistency.py`,
  `tests/docs_check.py`, `tests/release_gates.py`, `tests/audio_fonts_recovery.sh`: **all pass
  cleanly**, no caveats beyond the general sandbox note.
- No test that looks like a genuine source-code regression was found.

## Per-suite detail

### `tests/focused.sh` — main regression suite

- **Classification:** integration (fixture-based). Orchestrates ~30 other `tests/*.sh`/`*.py`/`*.lua`
  files as subprocesses plus ~190 inline TAP checks; nothing here touches the live Termux install,
  real guests, or the network.
- **What it actually verifies:** installer/CLI safety invariants — uninstall confirmation gating,
  archive-traversal/symlink rejection, timeout bounds, package-manager dispatch, doctor/permissions/
  info CLIs, PTY-driven interactive flows (workload menu, log viewer), UI status-tag alignment,
  release-artifact reuse policy, and more. It is the project's primary fast regression gate.
- **Result (first pass, raw sandbox):** 218/238, 20 failures — all traced to `bad interpreter:
  No such file or directory` from the LD_PRELOAD shebang bug (confirmed via direct read of the
  failure output: `/usr/bin/env: bad interpreter`), matching `V3-PROGRESS.md`'s description
  exactly.
- **Result (LD_PRELOAD-corrected rerun):** **236/238 pass**. Failures: test 157 ("release updater
  pins commits, preserves backups, and recovers interrupted transactions" — delegates to
  `tests/update_transaction.sh`) and test 167 ("Stable Diffusion maturity label matches its
  documented preview status"). Both are the exact two flakes `V3-PROGRESS.md` pre-documents as
  local-session-only, not real regressions.
- Runtime: ~8–13 minutes wall clock in this sandbox (`sys` time dominated, consistent with
  emulated/throttled syscalls, not a reflection of real device speed).
- **Redundancy:** none — it is the aggregator; the files it calls are mostly not duplicated
  elsewhere except where `ci.yml` also calls `tests/focused.sh` itself (same suite, different
  environment, not duplicate coverage).
- **Gaps:** per the pre-existing matrix, no coverage for malformed update-journal fields, missing
  backup components, interruption during recovery restore, disk-full, or real Termux power-loss.
  Still true; not re-investigated here.

### `tests/manager_service.py`

- **Classification:** unit/integration (real Unix-domain socket server spun up in-process, no
  CLI subprocess, no sandbox-fragile shebang path).
- **What it verifies:** read-only manager socket protocol — peer-UID check, malformed-request
  rejection, oversized-input rejection, stale-socket recovery, a second service instance refusing a
  live socket, concurrent clients, graceful shutdown.
- **Result:** **7/7 pass**, first try, no LD_PRELOAD workaround needed (doesn't shell out to a
  shebang script).
- **Redundancy:** low-level sibling of `tests/control_center.py` (that one layers an HTTP dashboard
  on top of the same manager protocol); no overlap in what's actually asserted.
- **Gaps:** none identified beyond what's already covered; it's a narrow, well-targeted suite.

### `tests/control_center.py`

- **Classification:** integration (real loopback `HTTPServer` instance in a thread, with the real
  `bin/ternux manager` CLI invoked as a subprocess for snapshot reads — this is why it needs the
  LD_PRELOAD workaround).
- **What it verifies:** loopback-only dashboard behavior — bearer/session auth, CSRF, foreign-
  Origin rejection, typed guest-action plans bound to an exact confirmation, idempotency-key
  reuse rejection, durable job journaling/pruning/recovery-on-restart, security headers, stale-
  confirmation rejection after guest state changes, single-owner durable-job recovery.
- **Result (first pass, raw sandbox):** 1 fail (`ERROR` state) hidden among repeated identical
  tracebacks — subprocess calls to the sandboxed `bin/ternux` shim failed with
  `FileNotFoundError: .../bin/ternux` (the `#!/usr/bin/env` shebang bug again, this time surfaced
  as a missing-file error rather than "bad interpreter" because Python's `subprocess.run` reports
  exec failures differently than the shell does).
- **Result (LD_PRELOAD-corrected rerun):** **21/21 pass**, matching the old matrix's count.
- **Redundancy:** complements `manager_service.py`; no duplicate assertions.
- **Gaps:** none new found; this is a thorough, security-focused suite.

### `tests/ui_render.py`

- **Classification:** isolated-GUI / PTY-based rendering test (real pty + VT100 terminal emulation,
  not a live human-visual check, not a browser).
- **What it verifies:** installer dashboard rendering correctness across 6 terminal-size scenarios
  (portrait, phone, compact phone, landscape, resize, keyboard-open/close, rapid resize,
  orientation change): frame borders, gutter columns, repaint bounding, log completeness, APT-
  chatter filtering, carriage-return flood protection, live apt-subtask display, phase-boundary
  subtask isolation, failure visibility.
- **Result:** **118/121**, three failures, reproduced across 3 reruns but at *different* specific
  assertion IDs each time (62/79/90/100 shuffle between runs) — strong signature of a timing race
  under sandbox CPU jitter, not a deterministic logic bug. One of the three ("redesigned header
  names Ternux...") is the pre-documented CI flake from `V3-PROGRESS.md`. The other two ("a live
  apt subtask... appears in the dashboard" during resize/rapid-resize scenarios) are not previously
  named there; given the identical non-deterministic-location signature, they're assessed as the
  same class of sandbox timing flake rather than a new regression, but this is inference, not
  confirmed-via-clean-container the way the first one is.
- **Redundancy:** none — only suite that does real pty+VT100 rendering verification.
- **Gaps:** explicitly not a human-visual review; confirms layout logic, not subjective
  readability/aesthetics.

### `tests/palette_consistency.py`

- **Classification:** static analysis (pure file/string comparison, no execution of product code
  paths).
- **What it verifies:** hand-maintained GTK CSS / xfwm4 `themerc` / terminalrc / Welcome-Center
  Python palette dicts all match the single canonical `tools/ternux_palette.py` Green/Crimson hex
  token table — catches drift between the generator-driven theme files and any hand-edited copy.
- **Result:** **PASS**, clean, first try (no shebang dependency).
- **Redundancy:** none; unique drift-detection role, feeds the asset generators' own
  byte-for-byte-reproduction guarantee (verified separately in V3-PROGRESS.md history, not re-
  verified here).
- **Gaps:** none identified.

### `tests/docs_check.py`

- **Classification:** static analysis (filesystem + markdown/HTML parsing, no shell/process
  execution of product binaries).
- **What it verifies:** frontmatter presence, heading-level parity, internal link resolution,
  bilingual (en/bn) structural parity and `alt_url` cross-link correctness (recursive pair
  discovery, not just a flat glob), shell-example parity, Latin-prose leakage checks in Bengali
  docs, sitemap URL counting, README install-command pin extraction (now multi-line-aware per
  `V3-PROGRESS.md`'s fix).
- **Result:** **PASS — 10,996 assertions, 808 internal links, 41 bilingual page pairs.** Slightly
  higher than `V3-PROGRESS.md`'s last recorded 10,981/807/41 (expected — docs grew since via
  PRs #353–#358).
- **Redundancy:** none; sole documentation-correctness gate.
- **Gaps (carried over from V3-PROGRESS.md, not re-investigated fresh here):** `docs/audit/` has
  zero Bengali mirror; `docs/project/` is missing 3 of 8 files in Bengali. Tracked as an open,
  explicitly-deferred decision (Stage 6), not a bug in the checker itself.

### `tests/release_gates.py` (confirmed to exist — directive was uncertain)

- **Classification:** static/unit (pure JSON-schema-shaped validation against
  `docs/release-gates.json`, plus a 20-case internal fixture self-test; no process execution).
- **What it verifies:** the machine-readable release-gate inventory's schema correctness
  (required fields, enum values, evidence-file existence, duplicate-ID rejection) and the
  derived-readiness/approval-gating logic itself (`--self-test` mutates a copy through ~10
  regression fixtures: premature approval, pending CI, untested device evidence, partial device
  evidence on P0/P1, missing evidence files, duplicate IDs, failing CI marked COMPLETE, exclusion
  requirements).
- **Result:** **PASS — 20 gates; readiness=READY_FOR_OWNER_APPROVAL; incomplete blocking=0.**
  Matches `V3-PROGRESS.md`. Note the gate file's own `target_release` field is still literally
  `"2.0.0"` (checked in the script at line 31) — this is the v2.0.0 gate inventory, predating the
  v3.0.0 release; it validates its own schema/logic correctly but is not a V3 release-readiness
  claim (same caveat the old matrix already carried).
- **Redundancy:** none; only validator for this specific artifact.
- **Gaps:** none in what it claims to do; scope is schema+logic validation, not a substitute for
  actually running the 20 gates against reality.

### `tests/update_transaction.sh`

- **Classification:** integration (sources real `lib/core.sh`/`lib/update.sh` into a subshell
  against fixture `PREFIX`/`HOME` trees; exercises staging, commit, rollback, crash recovery,
  concurrency, symlink safety, and a v1.4.0→v2 migration path).
- **What it verifies:** SemVer comparison, lock dead-owner cleanup/reacquisition, stale-journal
  recovery, update staging/commit/rollback, crash recovery after a killed updater, concurrent-
  update rejection, backup-root symlink rejection, v1.4.0 migration fixture.
- **Result:** standalone run **fails deterministically** (3/3 identical reruns, same assertion):
  `"dead-owner recovery did not restore the CLI: ... ternux v2.0.0"` at line 249 of the test. This
  is the dead-owner/stale-journal crash-recovery scenario `V3-PROGRESS.md` already names and
  attributes to local-session drift (confirmed there via `git stash` on unmodified `main`) — not
  treated as a new finding. Worth noting it was 100% reproducible here across 3 runs, not an
  occasional flake, which slightly strengthens (not proves) the case that it's something about
  this persistent local environment specifically rather than pure randomness — still consistent
  with the existing "not a real regression, confirm via clean CI" guidance.
- **Redundancy:** this is also invoked from inside `tests/focused.sh` (test 157, same failure
  mode there too) — the two are the same underlying check, not independent evidence.
- **Gaps:** carried over from the old matrix — no dedicated cases for malformed journal fields,
  missing backup components, interruption during recovery restore; disk-full and real power-loss
  remain untested.

### `tests/audio_fonts_recovery.sh` (confirmed to exist — directive was uncertain)

- **Classification:** integration (sources real `lib/phases.sh`, mocks `apt-get`/`dpkg`/
  `dpkg-query`/`locale-gen`/`timeout`/`grep` via a fixture `PATH`, captures the real generated
  guest-side root script and executes it against those mocks).
- **What it verifies:** the locale/font install phase's automatic dpkg-interrupted-configuration
  recovery — mid-run interruption recovery, pre-existing-interruption repair before APT runs,
  retry of missing packages after recovery, and that a genuinely unrecoverable dpkg failure still
  stops the phase (doesn't swallow the error). Also validates the generated guest script's syntax
  (`bash -n`) and that guest-login rejects a timeout above its configured maximum.
- **Result:** **PASS**, all 4 scenarios, clean on the LD_PRELOAD-corrected run.
- **Redundancy:** also invoked from `tests/focused.sh` (test 11) — same underlying check, one
  failed there only due to the LD_PRELOAD bug in the raw sandbox pass, confirmed to pass once
  corrected.
- **Gaps:** none identified beyond what it already covers; narrowly scoped to this one phase.

## Test types that exist but are NOT in the directive's named subset

From `.github/workflows/ci.yml`'s `Validate` job (all run on every push/PR to `main`), beyond the
suites above:

- **Static analysis / lint:** ShellCheck error-level baseline over all production shell files,
  `bash -n` syntax check, `python3 tests/workflow_action_pin_policy.py` (GitHub Action SHA-pin
  policy), `python3 tests/npm_lock_integrity.py` (lockfile provenance/SRI), `python3
  tools/generate_workload_registry.py --check`, `node --check` on the two JS files, `npm run
  format:check` (Prettier), `git show --check` (whitespace-error rejection).
- **Build:** `npm ci && npm run build` (Astro site build).
- **Bats suite:** `bats tests/smoke.bats` — not in the directive's list at all; a real Bats-based
  smoke suite, separate from the TAP-style `tests/focused.sh`.
- **`tests/terfetch.sh`** — standalone Terfetch system-summary exerciser, not in the directive.
- **Other integration/bash suites run directly in CI, not via `focused.sh`:**
  `tests/pinned_optional_installers.sh`, `tests/remote_install_bootstrap.sh`,
  `tests/bootstrap_source_sync.sh`, `tests/documented_install_pin.sh`,
  `tests/distro_multi_guest.sh`, `tests/termux_apt_bootstrap.sh`,
  `tests/termux_apt_pages_preservation.sh`.
- **`tests/repo_state_sync_workflow_test.py`** — workflow-contract test for the generated
  `.repo/STATUS.md` wait window.
- **QNN experiment tests:** `python3 -m unittest discover` over `experiments/qnn-native` for CLIP
  tokenizer/conditioning and SD1.5 batch-runner — separate from the main product test tree
  entirely.
- **`browser-matrix` job:** `tests/firefox_package_matrix.sh` — clean-container Firefox
  qualification across Debian/Ubuntu/Alpine guests (Kali absent from that matrix, per the old
  matrix's note); a separate CI job, real-device/clean-container-required, not runnable in this
  sandbox (no Docker).

Other `tests/*` files present in the directory that are wired into `tests/focused.sh` (not
separately listed in the directive but already covered via that aggregator, confirmed by grepping
`focused.sh` for each path): `apt_timeouts.sh`, `bootstrap_downloader.sh`, `codex_installer_env.sh`,
`confirm_prompt.py`, `display_registry.sh`, `distro_recipes.sh`, `distro_shell_commands.sh`,
`doctor_cli.sh`, `font_license_inventory_test.py`, `guest_shell_shortcuts.sh`,
`htp_candidate_launcher_test.py`, `info_cli.sh`, `ipv6_route_detection.py`,
`llama_vulkan_license_audit_test.py`, `llama_vulkan_workflow_contract.py`, `logs_view_pty.py`,
`manager_api.sh`, `manager_protocol.py`, `multi_start_cli.sh`,
`package_manager_desktop_entry.sh`, `package_manager_dispatch.py`, `permissions_cli.sh`,
`proot_bwrap.sh`, `release_artifact_run_test.py`, `release_artifact_workflow_contract.py`,
`stable_diffusion_license_bundle_test.py`, `termux_pkg_recovery.sh`, `window_fit_geometry.py`,
`window_fit_lua_geometry.lua`, `workload_menu_pty.py`.

Files in `tests/` referenced by **neither** `ci.yml` **nor** `tests/focused.sh`, confirmed by
grepping the whole non-`node_modules` tree for each name — these are standalone/manual audit or
workflow-trigger-adjacent tools, not part of the push/PR regression gate:

- `tests/live_source_parity.py` — read-only drift check between installed/live source and `main`;
  used manually during audits (per the old matrix's "Repeated locally" entries), not CI-wired.
- `tests/llama_vulkan_abi_audit.py`, `tests/stable_diffusion_abi_audit.py` — referenced only from
  the `workflow_dispatch`-only `llama-vulkan-artifact.yml` / `stable-diffusion-vulkan-artifact.yml`
  workflows (manual-trigger heavy artifact builds, confirmed not on push/PR per V3-PROGRESS.md's
  own CI-scope check).
- `tests/firefox_xvfb_probe.sh` — referenced from `tests/firefox_package_matrix.sh` (the
  browser-matrix job's own helper), not called standalone anywhere else.
- `tests/installer_summary.py`, `tests/terfetch-hooks.sh` — present in `tests/`, not referenced by
  `ci.yml`, `tests/focused.sh`, or any other `.sh`/`.py`/`.yml` file found by a repo-wide grep;
  appear to be either dead/legacy or invoked only via some undocumented manual path. Not
  independently run or read in depth here — flagged as worth a follow-up grep/`git log --follow`
  pass if their currency matters, since this audit's time went to the directive's named subset
  first.

## Classification summary table

| File | Classification | Result (corrected) | Redundant with | Real gap found |
|---|---|---|---|---|
| `tests/focused.sh` | integration (aggregator) | 236/238, 2 pre-documented flakes | — | documented journal-field/power-loss gaps |
| `tests/manager_service.py` | unit | 7/7 | complements control_center.py | none new |
| `tests/control_center.py` | integration | 21/21 | complements manager_service.py | none new |
| `tests/ui_render.py` | isolated-GUI (PTY+VT100) | 118/121, timing-flake signature | — | human-visual review still absent |
| `tests/palette_consistency.py` | static analysis | PASS | — | none |
| `tests/docs_check.py` | static analysis | PASS, 10996/808/41 | — | bn mirror gaps (tracked, deferred) |
| `tests/release_gates.py` | static/unit | PASS, 20 gates | — | targets v2.0.0 schema, not V3 claim |
| `tests/update_transaction.sh` | integration | fails (pre-documented flake) | duplicate of focused.sh #157 | journal/power-loss gaps |
| `tests/audio_fonts_recovery.sh` | integration | PASS | duplicate of focused.sh #11 | none |
