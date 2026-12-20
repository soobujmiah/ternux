---
title: "Ternux component architecture (current)"
description: "How bin/ternux dispatches to lib/*.sh modules, and the internal structure of the manager/service components."
lang: "en"
---

## Ternux component architecture (current)

See [REPOSITORY-STRUCTURE.md](REPOSITORY-STRUCTURE.md) for what each file
*is*; this document is about how they actually call into each other at
runtime.

## `bin/ternux`'s dispatch mechanism

1. **Locate `lib/`**: tries the binary-relative installed/checkout layouts
   first (`../lib/ternux`, then `../lib`), followed by
   `$PREFIX/lib/ternux`, the canonical Termux path, and
   `$HOME/.local/share/ternux/lib`. `$TERNUX_LIB_DIR` is only a fallback,
   so an inherited stale path cannot shadow the modules shipped with the CLI.
   For an intentional alternate development/test tree, set both
   `TERNUX_FORCE_LIB_DIR=1` and `TERNUX_LIB_DIR=/path/to/lib`. A candidate
   must contain `core.sh`. This keeps installed packages, source checkouts,
   and standalone downloads working without trusting ambient environment
   state.
2. **Source `core.sh` unconditionally** — shared utilities, JSON/CLI
   framework, version info. Everything else is lazy.
3. **`_tnx_dispatch "$cmd" "$@"`**: if `tnx_cmd_<cmd>` is already a defined
   shell function, call it directly. Otherwise, map `$cmd` to a library
   module name via a `case` statement (most commands map 1:1 to their own
   `.sh` file; a few are grouped — `start`/`stop`/`restart`/`status` all
   load `desktop.sh`; `manager`/`control`/`gui` all load `manager.sh`), lazy
   `_tnx_use` that module (source it, mark it loaded in `_TNX_LOADED`, never
   source twice), then call `tnx_cmd_<cmd>` again. An unresolvable command
   name falls through to a typed `UNKNOWN_COMMAND` error (or human help
   text), never a silent no-op.

This is why adding a new top-level command is "write `tnx_cmd_newthing` in
some `lib/newthing.sh`, add one `case` arm if the command name doesn't match
the file name" — not a change to `bin/ternux`'s own control flow.

## The manager component family

`lib/manager.sh` holds the **shared machinery**, not every operation's
implementation:

- `TNX_MANAGER_OPERATION_HANDLER`/`_ACCESS`/`_CLIENTS`/`_ARGUMENT_COUNT`/
  `_ARGUMENT_KIND` — the typed registry every `manager.*` operation is
  declared in once, including its caller surfaces and argument contract.
- `tnx_manager_dispatch` — resolves an operation name to its handler,
  enforces the explicit client surface, declared argument count and the
  operation's bounded argument kind, returning a stable typed error otherwise.
- `tnx_manager_capabilities` — enumerates the registry (this is what `tx
  manager capabilities` and the capability-list assertions in
  `tests/manager_api.sh` both read).
- `tnx_cmd_manager` — the compatibility parser for `tx manager <subcommand>`;
  it normalizes `migrate`/`backup`/`ssh`/`cron`/`boot`/`start`/`stop`/
  `restart` and read-only actions to registered operation IDs, then routes
  them through `tnx_manager_dispatch`. The optional `serve` transport command
  remains a separate service-control action.
- Service supervision (`_tnx_manager_control_dir`, `tnx_manager_supervisor_running`,
  `tnx_cmd_manager_start/stop/restart/boot`) and the browser/GUI entry points
  (`tnx_cmd_control`, `tnx_cmd_gui`).
- Display migration (`tnx_manager_migration_apply/recover/pending`,
  `tnx_manager_journal_status`) — the original ADR-0005 mutation this whole
  typed-core pattern was first proven on.

Four **domain modules**, each sourced by `lib/manager.sh` and implementing
exactly one `manager.*` family, live under `lib/manager/`:

- `adb.sh` — `manager.adb`, a bounded read-only `/dev/tcp` probe of ADB's
  `host:version` protocol frame. Never invokes the `adb` binary.
- `backup.sh` — `manager.backup` (read-only inventory) plus separately
  registered `manager.backup.create`/`restore`/`recover` mutations. The actual
  restore/recover logic is *not* in this file — see below.
- `ssh.sh` — `manager.ssh` (read-only diagnostic) plus separately registered
  `manager.ssh.enroll`/`start`/`stop` mutations. `start` unconditionally
  overrides `ListenAddress=127.0.0.1`, regardless of `sshd_config`.
- `cron.sh` — `manager.cron` (read-only diagnostic) plus separately registered
  `manager.cron.enable`/`disable` mutations, restricted to one hardcoded job
  (periodic backup create), deliberately not a general command scheduler.

**`lib/manager/backup_restore.py`** is a separate component, not a shell
function: a dependency-free Python helper that `backup.sh`'s
`tnx_manager_backup_restore`/`_recover_pending` shell out to for the actual
restore/recovery mutation. It exists as Python specifically so the
dirfd+`O_NOFOLLOW` symlink/traversal defenses it relies on
(`open_anchor_fd`, `open_dir_chain`, `open_child_dir`) are expressible
without bash's much weaker path-safety primitives. See
[SECURITY-MODEL.md](SECURITY-MODEL.md) for what it actually defends against,
and `tests/backup_restore_security.py` for its adversarial test coverage.

## The three service surfaces, concretely

- **`managerd.py`** speaks a tiny, intentionally read-only JSON-over-Unix-socket
  protocol (status, guests, displays, capabilities — four operations,
  nothing that mutates). `tx manager start` supervises it with a generated
  bash wrapper script (setsid + identity-file pattern, bounded restart rate).
- **`lib/control_center.py`** is a full `http.server`-based app with its own
  job-tracking/durability layer (`_run_guest_action_tracked`, `do_DELETE`
  for job cancellation, state-bound action plans, one-use confirmation
  tokens) — it does **not** talk to `managerd.py`'s socket; it calls the CLI
  core directly, same as everything else.
- **`lib/ternux-gui.py`** is a GTK3 app (`ManagerWindow`, `GuestRow`,
  `ManagerServiceSection`, `BackendSection`) that also calls the CLI
  directly via `subprocess`, with its own single-instance pidfile guard
  (since the underlying GTK app has none).

The manager operation subset now shares the CLI's typed registry/dispatcher,
and the managerd read-only allowlist plus Control Center read-only snapshot
are derived from that catalog. The three surfaces still do **not** share a
complete request/plan/confirmation/idempotency/job backend: browser guest
start/stop retains its own HTTP job orchestration, GTK remains a CLI subprocess
client rather than a catalog-driven adapter, and managerd remains read-only.
The remaining shared mutation protocol and client adapters are tracked as
MANAGER-013 work, not claimed as complete.
