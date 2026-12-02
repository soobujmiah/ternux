# Native Manager / Control Center Audit — 2026-12-02

Scope: read-only, file-by-file verification of the Ternux native manager stack
at `main` commit `f562beb69fc43ffff85b1f5c22f6e699395f7688`, superseding the
stale snapshot in `docs/audit/CURRENT-STATE.md` (dated 2026-11-13, snapshot
commit `9a35bac`). No files were modified; this is a new report only.

## Executive summary

`CURRENT-STATE.md` is now materially stale on every one of its manager claims.
At current `main`:

- There are still exactly **4 read-only CLI/socket operations**
  (`manager.status`, `manager.guests`, `manager.displays`,
  `manager.capabilities`) — that part of the old snapshot is still correct.
- But `tx manager serve` (the "explicit foreground Unix-socket service")
  is unchanged and still read-only/foreground-only — **no supervision, no
  auto-restart** (`lib/managerd.py:305-313` is a bare `if __name__` entrypoint;
  nothing daemonizes or respawns it).
- The biggest change since 11-13: a **fully built, production-grade browser
  Control Center** (`lib/control_center.py`, 783 lines) now exists with real
  **mutating** guest start/stop actions — plan → confirm → idempotent job →
  durable job record with crash recovery. This is far beyond "no GUI Control
  Center" in the old snapshot. It is a *loopback browser* UI, not a native
  Android GUI (none exists).
- **No cancellation anywhere.** Jobs are created with `"cancelable": False`
  hardcoded (`lib/control_center.py:696`) and this is explicitly asserted by
  `tests/control_center.py:303`.
- **No Termux:Boot autostart integration exists in code.** Grep of the whole
  repo found zero boot-hook scripts; every Termux:Boot reference is prose in
  docs telling the *user* they may optionally configure it themselves
  (`docs/INSTALLATION.md:29`, `docs/TROUBLESHOOTING.md:122-125`). This matches
  the old snapshot's silence on the topic — still true, still absent.
- No root/sudo assumptions anywhere in the manager/Control Center code path;
  all privilege checks are same-UID checks (`lib/managerd.py:143,205,216`).
- Test coverage for both the socket service and the Control Center is real
  integration/behavioral testing (actual subprocess spawning, actual
  sockets/HTTP, race conditions, idempotency conflicts, stale-plan rejection),
  not smoke tests.
- The mutating guest-lifecycle path (`tx manager migrate --apply/--recover`,
  and Control Center start/stop) is real, journaled, and lock-protected, but
  is **not exposed over the read-only Unix socket** — `managerd.py`'s
  `OPERATIONS` dict (line 26-31) only maps to the 4 read-only CLI verbs.
  Migration and guest start/stop only happen via direct CLI invocation
  (`tx manager migrate`) or via the Control Center's own separate HTTP job
  system, which itself shells out to the CLI's `start`/`stop` commands, not to
  managerd.

---

## 1. CLI/socket operations that exist today

### Native `tx manager` subcommands (`lib/manager.sh`)

| Operation | Access | Source |
|---|---|---|
| `manager.capabilities` | read-only | `lib/manager.sh:20,352-374` |
| `manager.displays` | read-only (computes a migration **preview**, does not mutate) | `lib/manager.sh:22,132-182,289-326` |
| `manager.guests` | read-only | `lib/manager.sh:21,244-288` |
| `manager.status` | read-only | `lib/manager.sh:23,203-243` |
| `tx manager migrate --apply sha256:PLAN_ID` | **mutating** (moves a guest's saved display assignment; lock+journal protected) | `lib/manager.sh:400-409,506-568` |
| `tx manager migrate --recover` | **mutating** (rolls back an interrupted journal) | `lib/manager.sh:401-404,475-484` |
| `tx manager serve` | starts the read-only socket daemon in foreground | `lib/manager.sh:410-419` |
| `tx control [--no-open]` | starts the browser Control Center (`lib/control_center.py`) in foreground | `lib/manager.sh:384-394` |

`TNX_MANAGER_OPERATION_HANDLER` (`lib/manager.sh:19-24`) and
`TNX_MANAGER_OPERATION_DESCRIPTION` (`lib/manager.sh:25-30`) list only the
4 dispatchable, argument-free, **read-only** operations. `migrate` and
`serve`/`control` are handled as special-cased verbs in `tnx_cmd_manager`
(`lib/manager.sh:396-421`), outside the capability-reported operation table —
i.e. `tx manager capabilities` will *not* list `migrate` as an operation, even
though it mutates state. **IMPLEMENTED_UNDOCUMENTED**: migration capability
exists and is real, but is invisible to the `capabilities` introspection
contract that ADR-0004 says should be the source of truth for any future
client menu (`docs/next/architecture/ADR/0004-shared-manager-contract.md:40-41`).

### Unix-socket daemon (`lib/managerd.py`)

`OPERATIONS` dict (`lib/managerd.py:26-31`) maps exactly the same 4 read-only
verbs to `tx manager <verb> --json` subprocess calls (`lib/managerd.py:90`).
The socket is strictly read-only by construction — no operation id outside
that dict is dispatchable (`validate_request`, `lib/managerd.py:60-75`
raises `UNKNOWN_OPERATION` for anything else). **IMPLEMENTED_VERIFIED** as
read-only transport; confirmed unchanged from the old snapshot's description.

### Browser Control Center (`lib/control_center.py`) — new since 11-13

- `GET /` — serves `index.html`/`app.css`/`app.js` static assets
  (`lib/control_center.py:518-525,728-740`).
- `GET /api/v1/snapshot` — read-only; runs all 4 `tx manager … --json`
  commands and returns a combined bearer-token-gated snapshot
  (`lib/control_center.py:46-74,526-537`).
- `GET /api/v1/jobs/{uuid}` — read-only job-status lookup
  (`lib/control_center.py:538-558`).
- `POST /api/v1/guest-plans` — **mutating precursor**: computes an immutable
  plan (`start`/`stop` for one guest), returns a plan id + one-time
  confirmation token, TTL 120s (`lib/control_center.py:585-615`, `PLAN_TTL_SECONDS=120`).
- `POST /api/v1/guest-actions` — **mutating**: given `{plan_id, confirmation,
  idempotency_key}`, re-validates the plan is still fresh, then spawns
  `tx start <guest>` / `tx stop <guest>` as a background job tracked in a
  durable on-disk job record (`lib/control_center.py:617-717,297-371`).

This is a real confirm-then-execute mutation path with idempotency-key replay
protection, concurrent-request race protection (confirmation reservation
before revalidation, `lib/control_center.py:606-659`, tested explicitly at
`tests/control_center.py:311-332`), and crash/interruption recovery
(`_recover_interrupted_jobs`, `lib/control_center.py:261-280`, tested at
`tests/control_center.py:386-394`). **IMPLEMENTED_VERIFIED.**

---

## 2. Cancellation

Not implemented. Every job record is created with `"cancelable": False`
literally hard-coded (`lib/control_center.py:696`), there is no DELETE/cancel
route (`do_DELETE` at `lib/control_center.py:725-727` just returns 405 via
`do_PUT`), and the test suite explicitly pins this:
`tests/control_center.py:303` (`self.assertFalse(final["cancelable"])`).
A running guest-start/stop subprocess can only be preempted by its own
timeout (`lib/control_center.py:312-357`, `timeout=300`/`120`), which then
kills the process group and marks the job `INTERRUPTED`. There is no
user-triggered cancel. **DOCUMENTED_NOT_IMPLEMENTED** (the job schema even
carries a `cancelable` field, implying it was designed for future use, but
no path ever sets it `true`).

## 3. Service supervision / auto-restart

None, for either daemon.

- `managerd.py` (`lib/managerd.py:305-313`): plain `__main__` guard, runs
  `serve()` once in the foreground, exits on `SIGTERM`/`SIGINT`
  (`lib/managerd.py:276-277`). No systemd/runit/sv unit, no watchdog, no
  respawn loop anywhere in the repo (confirmed by the Termux:Boot grep below
  turning up nothing).
- `control_center.py` (`lib/control_center.py:743-767`): same pattern —
  `serve_forever()` until `KeyboardInterrupt`, no supervision.
- `tx manager serve` and `tx control` both `exec python3 …`
  (`lib/manager.sh:393,418`) — replacing the shell process, which is itself
  evidence there is no wrapper intended to restart the child.

Both services do implement **instance locking** (flock-based single-instance
guard: `lib/managerd.py:209-225`; `lib/control_center.py:130-144`) and
**stale-socket/stale-lock recovery on next manual start**
(`lib/managerd.py:240-273`, tested at `tests/manager_service.py:155-186`), but
that is crash-safety on next manual invocation, not supervision/auto-restart.
**DOCUMENTED_NOT_IMPLEMENTED**, matching the old snapshot's "service
supervisor are not implemented" — this part of CURRENT-STATE.md is still
accurate.

## 4. Native Android GUI

Does not exist. `tx control` only launches a loopback HTTP server plus the
system/Termux browser (`webbrowser.open` or `termux-open-url`,
`lib/control_center.py:751-759`). No Android Activity/APK/native toolkit code
was found anywhere in the repo for this. The Control Center is explicitly a
**browser-based** local-web UI, confirmed by its own CSP headers and loopback
enforcement (`lib/control_center.py:455-488`), not a native app. ADR-0001
explicitly frames the Control Center as a "service" with Web adapter, and the
"Device Bridge" (a plausible native-permission-broker component) is named as
still in progress (`docs/next/architecture/ADR/0001-native-manager.md:9,21`).
**DOCUMENTED_NOT_IMPLEMENTED.**

## 5. What the browser Control Center actually does

Confirmed by full source read (`lib/control_center.py`) and the test suite
(`tests/control_center.py`):

- Binds to `127.0.0.1` only, random port; enforces request `Host`/`Origin`
  match + loopback source IP before anything else
  (`_is_loopback_request`, `lib/control_center.py:477-488`, tests at
  `tests/control_center.py:216-221,237-242`).
- One-hour bearer session token printed to the terminal at startup, embedded
  in the URL fragment so it never hits server logs
  (`lib/control_center.py:744-750`); `log_message` is overridden to suppress
  all HTTP access logging (`lib/control_center.py:451-453`).
- Mutations additionally require Origin match + a separate CSRF header equal
  to the session token (`_mutation_authorized`, `lib/control_center.py:494-501`).
- Read path: pulls a combined read-only snapshot by shelling out to
  `tx manager status|guests|displays|capabilities --json`
  (`lib/control_center.py:46-74`) — it has no direct state access of its own,
  it is a thin JSON-aggregating client of the same CLI the socket daemon
  wraps.
- Write path: typed plan→confirm→execute for exactly two guest actions,
  `start`/`stop`, for one named guest at a time, guest name validated by
  regex (`GUEST_NAME`, `lib/control_center.py:33`); it explicitly refuses to
  act if a display migration is pending for that guest
  (`ActionBlocked`, `lib/control_center.py:241-242`, tested at
  `tests/control_center.py:255-266`).
- Jobs are durable JSON files under `$PREFIX/var/lib/ternux/control/jobs`,
  written atomically with fsync (`_write_job`, `lib/control_center.py:171-196`),
  pruned after 30 days once terminal (`_prune_expired_jobs`,
  `lib/control_center.py:249-258`), and any job left `QUEUED`/`RUNNING` across
  a restart is marked `INTERRUPTED`/`reconcile-required`
  (`_recover_interrupted_jobs`, `lib/control_center.py:261-280`).
- It does **not** expose `tx manager migrate` over HTTP at all — migration
  remains CLI-only; the Control Center's UI text literally tells the user to
  run `tx manager migrate --apply` themselves (confirmed string check at
  `tests/control_center.py:108,119`).

Overall: **IMPLEMENTED_VERIFIED** as a real, carefully hardened, but
deliberately narrow (2-verb) mutation surface — not a general management
GUI.

## 6. Termux:Boot integration

**Does not exist**, plainly. Full-repo search for `termux-boot`, `termux:boot`,
`boot-completed`, and `autostart` found:

- No `~/.termux/boot/*` script writer anywhere in `lib/`, `bin/`, or
  `packaging/`.
- Every `autostart` hit is XDG desktop-autostart entries written **inside the
  Linux guest's** `~/.config/autostart/` for XFCE session helpers (window-fit
  helper, xiccd, polkit agents, `ternux-welcome`) — `lib/phases.sh:897-1041`.
  These run inside the guest's desktop session, not via Termux:Boot, and have
  nothing to do with starting Termux or the manager on device boot.
- All prose mentions of Termux:Boot are purely informational, telling the user
  it is an *optional companion app* they may install and configure themselves
  if they want a script to run after Android reboot
  (`docs/INSTALLATION.md:29`: "Boot only runs configured scripts after
  reboot"; `docs/TROUBLESHOOTING.md:120-125` points to the upstream
  Termux:Boot README for the user to follow).

**DOCUMENTED_NOT_IMPLEMENTED** — and stated candidly as such in the docs
themselves (it's presented as the user's own optional setup, not a Ternux
feature). This matches the old snapshot's silence; nothing changed here.

## 7. Root/sudo assumptions

None in the manager/Control Center code path. Every privilege-sensitive check
in `lib/managerd.py` and `lib/control_center.py` is a same-UID ownership/
ownership-of-socket-directory check (`os.getuid()` comparisons at
`lib/managerd.py:143,205,216`, `lib/control_center.py:630`) — these exist to
*reject* cross-user access, not to require root. `lib/manager.sh` has no
`sudo` usage at all in the manager code; its only "root"-looking hits are the
unrelated variable name `root="$TERNUX_STATE_DIR/migrations"`
(`lib/manager.sh:487`).

One unrelated hit worth flagging even though it's outside this audit's file
scope: `lib/phases.sh:2060` runs `sudo -n rm -f /etc/xdg/autostart/light-locker.desktop`
— but this executes **inside the PRoot Linux guest** during desktop phase
setup (guest-local sudo, not Termux/Android root), not in the manager/Control
Center path. Flagged for completeness only; **not a manager-path finding**.

**IMPLEMENTED_VERIFIED**: no root assumption in the audited manager/Control
Center path.

## 8. Known defects / TODOs

`grep -n 'TODO\|FIXME\|XXX'` over `lib/manager.sh`, `lib/managerd.py`,
`lib/control_center.py` returned **zero matches** — no open TODO markers in
these three files. That doesn't mean zero defects; based on the code read:

- `tx manager capabilities` doesn't list `migrate`, `serve`, or `control` as
  operations even though they are real dispatchable verbs — a capability
  catalog gap against ADR-0004's stated principle (see §1 above).
- Control Center's `_guest_reached_desired_state` polls `_plan_snapshot` in a
  busy loop with 1s sleep up to a timeout (`lib/control_center.py:283-294`);
  functionally correct but shells out to the CLI repeatedly during
  verification — acceptable for this scale but a latent inefficiency, not a
  correctness bug.
- No rate limiting beyond the 128-pending-plan cap
  (`lib/control_center.py:611-613`) and the 512-job cap
  (`MAX_JOBS = 512`, `lib/control_center.py:29`); not a bug, just a ceiling to
  be aware of.

No other correctness defects surfaced from the read.

## 9. Test coverage quality

Both `tests/manager_service.py` (191 lines) and `tests/control_center.py`
(416 lines) are genuine integration tests, not smoke tests:

- `manager_service.py` spins up the real `managerd.py serve` subprocess
  against a temp `PREFIX`, connects real Unix-domain sockets, and asserts:
  socket/lock file permissions (`0700`/`0600`), all 4 real read-only
  operations round-trip correctly including displays' `1.3.0` schema version,
  malformed/duplicate-key/oversized/wrong-schema-version requests fail
  closed with precise error codes, 4 concurrent clients succeed and the
  socket is cleanly removed on `SIGTERM`, a stale leftover socket file is
  correctly detected and replaced, and a second instance refuses to start
  while the first is live without deleting the live socket
  (`tests/manager_service.py:97-186`).
- `control_center.py` drives the real `HTTPServer` (and once, the real CLI
  subprocess end-to-end via `bash bin/ternux control --no-open`,
  `tests/control_center.py:168-208`) with a fake `tx` CLI stub that logs every
  invocation. It verifies: loopback/Host/Origin enforcement, bearer vs CSRF
  separation, the full plan→confirm→execute→poll job lifecycle including
  idempotent replay and cross-plan idempotency-key conflict rejection, a
  deliberately injected concurrency race on confirmation reservation, stale
  plan rejection after guest state changes mid-flight, migration-required
  guests being blocked from actions, interrupted-job reconciliation on
  restart, job pruning, and that error-status manager responses propagate as
  errors rather than silently becoming an empty guest list.

This is well above smoke-test level — it exercises actual concurrency,
actual subprocess behavior, and actual failure-mode paths, including ones
that are hard to get right (TOCTOU on confirmation, idempotency key reuse
across different plans, crash-mid-job recovery). **IMPLEMENTED_VERIFIED**
as solid test coverage for what exists; it does not and cannot test
cancellation, supervision, or a native GUI, because none of those exist to
test.

---

## Superseded / still-open findings vs `docs/audit/CURRENT-STATE.md` (2026-11-13, commit `9a35bac`)

| Old claim | Status now | Verdict |
|---|---|---|
| "Current `main` has four read-only manager operations" | Still true: `manager.status/guests/displays/capabilities` | **Confirmed, unchanged.** |
| "the explicit foreground Unix-socket service" | Still true and unchanged; still read-only-only transport | **Confirmed, unchanged.** |
| "the graphical Control Center ... are not implemented" | **Superseded.** A full browser-based Control Center with real mutating guest start/stop, confirmation, idempotency, and journaled jobs now exists (`lib/control_center.py`). It is a *browser* UI, not a native Android GUI — so "graphical Control Center absent" is now false, but "native Android GUI absent" (if that was the intended meaning) remains true. | **Partially superseded — the old text is ambiguous and now misleading if read as "no Control Center at all."** |
| "[service] supervisor are not implemented" | Still true for both `managerd.py` and `control_center.py` — no auto-restart/watchdog for either. | **Confirmed, unchanged.** |
| (not mentioned) cancellation | Not implemented; explicitly hard-coded `cancelable: false` and test-pinned. | **New finding, not in old snapshot.** |
| (not mentioned) Termux:Boot | Does not exist as a Ternux feature; purely optional user-configured companion app per docs. | **New finding (gap), not in old snapshot, but consistent with it.** |
| (not mentioned) root/sudo assumptions | None in the manager/Control Center path; one unrelated in-guest `sudo -n` in `phases.sh` outside scope. | **New finding, not in old snapshot.** |
| ADR status language ("Accepted for Next Version design/implementation") | Still accurate — both ADRs explicitly describe partial implementation and list open items (ADR-0004 §Consequences explicitly disclaims full-implementation claims). | **Confirmed, unchanged, and honest.** |

**Single most important correction to make to `CURRENT-STATE.md`:** its
"graphical Control Center ... not implemented" line is now wrong in the sense
a reader would take it (i.e., "nothing exists yet") — a substantial, tested,
security-hardened Control Center with real mutating actions has landed since
11-13. It should be reworded to distinguish "browser-based Control Center:
implemented, read-only + narrow mutating" from "native Android GUI: not
implemented" and "service supervision: not implemented," which are two
different, still-true gaps that the old wording conflates.
