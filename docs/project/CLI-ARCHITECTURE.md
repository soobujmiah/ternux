---
title: "Ternux CLI architecture (current)"
description: "The CLI's internal design conventions: output framework, JSON mode, error handling, and command naming -- distinct from docs/CLI.md's user-facing command reference."
lang: "en"
---

## Ternux CLI architecture (current)

[`docs/CLI.md`](../CLI.md) documents what a user types. This document is
about the conventions behind it — what a contributor needs to know to add a
command consistently. See [COMPONENT-ARCHITECTURE.md](COMPONENT-ARCHITECTURE.md)
for how `bin/ternux` locates and lazy-loads modules; this picks up from
inside a loaded module.

## Naming convention

- One function per top-level command: `tnx_cmd_<name>` is what `_tnx_dispatch` calls.
  For manager operations, `tnx_cmd_manager` normalizes the established CLI
  syntax (for example `backup create`) to a registered operation ID and calls
  `tnx_manager_dispatch`; the registered handler then delegates to the
  existing domain implementation. This preserves user-facing CLI spellings
  without keeping a second dispatch path for each mutation.
- An operation is typed as `tx <command>`. `tnx_manager_command_line` turns
  that into the operation; `tx manager <command>` is the older spelling of the
  same call. Two words differ: the lifecycle of the optional service is `tx
  service start`, because `tx start` starts a desktop, and `tx guest start NAME`
  without a plan ID is a person's shortcut for `tx start NAME`, refused for a
  client that names itself in `TERNUX_MANAGER_CLIENT`.
- Internal helpers that aren't directly dispatchable are `tnx_<noun>_<verb>`
  (`tnx_manager_backup_create`) or, for module-private helpers never called
  from outside their file, `_tnx_<...>` (`_tnx_manager_control_dir`).
- Every externally-dispatchable `manager.*` typed operation additionally
  gets a dotted name (`manager.backup`) distinct from its shell function
  name — the dotted name is the stable, user/schema-facing identifier (used
  in `tx capabilities` output and `TNX_MANAGER_OPERATION_HANDLER`);
  the shell function name can be refactored freely as long as the registry
  entry still points at it.

## Dual output modes: human text vs. `TERNUX_JSON=1`

Every command supports both a human-readable mode (colorized, boxed
headers via `tnx_header`, two-column field printing via `tnx_print_field`)
and a machine-readable JSON mode, selected by the `TERNUX_JSON` environment
variable — never a `--json` flag that has to be threaded through every
function's argument parsing. `tnx_ok`/`tnx_warn`/`tnx_fail`/`tnx_info`
silently no-op when `TERNUX_JSON=1` (or `TERNUX_QUIET=1`); JSON output is
built separately via `tnx_json_init`/`tnx_json_add`/`tnx_json_add_raw`/
`tnx_json_end`, or the one-shot `tnx_json_object` for simple result
objects. Every JSON response includes `schema_version`, `command`,
`status`, and a `timestamp` — `tests/manager_protocol.py` enforces this
shape contract independent of any one command's specific fields.

## Error handling convention

- A command detects a user error (bad arguments, unknown subcommand) and
  returns a small, stable, non-zero exit code immediately — `2` for usage
  errors is the most common convention (grep `tnx_fail "Usage:` across
  `lib/` for the pattern), not a crash or a Python-style traceback.
- `tnx_fail` **writes to stdout, not stderr** — a historical convention
  that has caused at least one real test-authoring bug (a test that
  redirected only stderr saw nothing); this is worth knowing before writing
  a new test that expects `tnx_fail` output on stderr.
- `tnx_die` is reserved for conditions that should abort the whole process
  (a required library genuinely can't be found), not ordinary command
  failures.
- Operations with a declared typed-registry shape (`manager.*`) get
  structured errors via `tnx_manager_error` with a stable uppercase error
  code (`UNKNOWN_OPERATION`, `INVALID_ARGUMENTS`), not an ad-hoc message —
  this is what lets a JSON client branch on error *type*, not string-match
  a human sentence.

## Lazy-loading discipline

A module is sourced exactly once, on first use, tracked in `_TNX_LOADED`
(an associative array in `bin/ternux`). This means:

- A module's top-level code (anything outside a function definition) runs
  at most once per CLI invocation, and only if that module's command was
  actually reached — a module must not assume another module's top-level
  code has already run, since load order is demand-driven, not fixed.
- Cross-module calls are safe regardless of *definition* order (bash
  resolves function calls at call time, not source time) but are **not**
  safe to assume available before the module that defines them has been
  `_tnx_use`'d at least once somewhere in the current process — in
  practice this is rarely an issue because `lib/manager.sh` and its
  `lib/manager/*.sh` siblings are sourced together as one unit, and
  `core.sh`/`desktop.sh`/`detect.sh` are sourced unconditionally by anything
  that needs them (each file sources its own direct dependencies at the
  top, e.g. `lib/desktop.sh` sources `core.sh` itself rather than assuming
  the caller already did).

## Testing convention

Dependency-free by design: bash tests use a plain `ok`/`not_ok` TAP-style
helper (no bats, no shunit2); Python tests use the standard library's
`unittest`. A test exercising a command sets `TERNUX_STATE_DIR`/`HOME`/
`PREFIX`/`TMPDIR` explicitly to isolated temp directories — omitting
`TMPDIR` has caused at least one real CI-only failure (code that falls
back to a hardcoded Termux path when `TMPDIR` is unset works by accident
in a real Termux session, where it's always set, but fails on a CI runner
where it isn't).
