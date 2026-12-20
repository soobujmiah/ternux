---
title: "Ternux security model (current)"
description: "Trust boundaries, the mutation-safety discipline shared across manager.* operations, loopback/bearer-token enforcement, and known deferred security debt."
lang: "en"
---

## Android shared-storage policy

Managed guest sessions default to `none`: no Android shared-storage bind is
created unless the owner explicitly chooses a policy. Existing allowlist
entries are preserved as `scoped` grants when no policy file exists, because
those entries represent prior explicit consent. The `full` mode is enabled
only by `tx storage allow-all`; `tx storage deny-all` disables both full and
scoped mounts without deleting saved grants, and `tx storage scoped-only`
re-enables only those grants. The per-invocation `--no-shared-storage` option
overrides every saved mode. The same persisted policy is consulted by direct
guest-login helpers, phase relaunches, and generated interactive shell aliases;
there is no alternate managed-guest launch path that silently restores a
shared-storage bind. Policy files are regular, non-symlink files with strict
values and private permissions; malformed or unsafe policy state fails closed.


## Ternux security model (current)

This describes what ternux's current source actually defends against and
what it explicitly does not. It is not a penetration-test report; see
[RISK-REGISTER.md](RISK-REGISTER.md) for open, tracked risks and
`docs/audit/` for dated security/reliability audit findings.

## The primary trust boundary

**Whoever can already run commands in the current Termux session** is the
trust boundary for everything that has no network listener (the CLI, `tx
gui`). This is identical to any other desktop app's trust model and is
stated explicitly in `lib/ternux-gui.py`'s own docstring, not assumed
silently. Ternux does not attempt to defend against another process
*already running as the same Android app UID* — that is outside what any
app-level tool can meaningfully enforce.

## Network-exposed surfaces get a narrower, explicit model

Only two things in ternux ever bind a socket other than loopback-restricted
ones, and both are opt-in:

- **`tx control`**: binds `127.0.0.1` only, a random port, a one-hour
  in-memory bearer token delivered only via URL fragment (never sent to a
  server), every mutating route additionally requires an exact-match
  `Origin` header, a custom CSRF header, and a one-use confirmation token.
  See [SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md) for the full
  breakdown.
- **`tx manager ssh start`**: Termux's own `sshd` defaults to listening on
  **all** interfaces, not loopback — found and documented by `manager.ssh`'s
  own read-only diagnostic. `ssh start` unconditionally overrides this with
  `-o ListenAddress=127.0.0.1`, regardless of what `sshd_config` says, and
  never widens it. A user who wants LAN-reachable SSH can still run `sshd`
  themselves outside ternux's management — ternux's own supervision never
  does this on its own.
- **`managerd.py`**: a Unix domain socket, not a network socket at all;
  access is gated by filesystem permissions (`0700` directory, `0600`
  socket) plus a Linux peer-credential check, and its protocol is
  read-only regardless.

## The shared mutation-safety discipline

Every `manager.*` operation that can actually destroy or overwrite state
(backup restore, display migration) follows the same shape, proven first on
display migration (ADR-0005) and then reused rather than reinvented for
backup/restore:

1. **Strict allowlisting** of what a mutation is allowed to touch.
   `lib/manager/backup_restore.py`'s `allowed(path, kind)` rejects any
   manifest path outside `state`/`phases`/`storage-allowlist`/
   `profiles/NAME`/`distros/NAME/profile`/`managed-guests/NAME` before it
   is ever opened; every directory traversal uses dirfd+`O_NOFOLLOW` opens
   (`open_child_dir`, `open_dir_chain`), never a raw joined path string, so
   a symlink swapped in mid-walk can't redirect a write outside
   `TERNUX_STATE_DIR`.
2. **Recomputed integrity, never a trusted stored value.** The manifest's
   own SHA-256 is recomputed from its actual bytes and compared against
   what the caller supplied — the stored `manifest.sha256` file is read
   only to *locate* the right backup directory, not trusted as proof of
   integrity on its own. Every individual backup file's digest is
   independently reverified immediately before it's applied.
3. **Journal before write, then complete-or-retained.** A pre-write
   journal captures exactly what existed before. On a partial-apply
   failure, rollback is attempted; if rollback *itself* fails, the journal
   is explicitly **kept** (not deleted) and the error says so — a silent
   "rollback succeeded" claim is never made when it didn't. The journal is
   only removed after the operation fully succeeds.
4. **Live-state preconditions, not just file presence.** Backup restore
   refuses entirely (all-or-nothing) if any affected guest's manager
   lifecycle isn't `STOPPED`; display migration refuses active sessions,
   occupied targets, and stale/mismatched registry data. Both check the
   registry *and* live observation (socket, process), never the registry
   alone.

`tests/backup_restore_security.py` and `tests/manager_api.sh` carry
adversarial coverage for this discipline specifically: manifest traversal,
payload symlinks, destination-parent symlinks, tampered/mismatched
digests, partial-failure file creation, and rollback failure. This exists
because a real security review (reproduced against commit `7456962`) found
exactly these gaps in an earlier revision of the restore path before it was
replaced with the implementation described here — see
[the fix commit's own writeup](https://github.com/soobujmiah/ternux/pull/397)
for the full before/after.

## Deliberately narrow scope, by design

- **`manager.cron`** supports exactly one hardcoded job (periodic backup
  create) — deliberately not a general "run any command on a schedule"
  primitive, which the project's own consolidation review flagged as
  exactly the kind of unrestricted shell-management surface to avoid.
- **`manager.adb`** never invokes the `adb` executable itself (which can
  auto-start a server as a side effect) — it only sends a single bounded
  `host:version` protocol frame over a loopback socket it opens and closes
  itself.
- **`manager.ssh enroll`** never reads or touches a private key, and
  validates a submitted public key is a single line (a multi-line "key"
  could otherwise smuggle a second `authorized_keys` entry — e.g. one with
  a `command=` option — past a casual glance).

## Known, deferred security debt

- **Startup-password hashing is a single salted SHA-256 round**
  (`lib/auth.sh`, `lib/password.sh`) — not a proper password KDF
  (PBKDF2/bcrypt/argon2/scrypt). This is tracked as deferred technical
  debt, not an oversight; see [RISK-REGISTER.md](RISK-REGISTER.md).
- **`backup_restore.py`'s own real-device-only bug** (fixed this session):
  it assumed `os.open()` on the filesystem root succeeds, which Android's
  app sandbox denies — not a security defect in the narrow sense (it
  failed closed, refusing the operation, rather than silently
  misbehaving), but worth recording here since it's in the same file this
  section is about.

## What this document does not cover

- Android-OS-level sandboxing (SELinux, app UID isolation) is relied upon,
  not reimplemented or audited here.
- Supply-chain/dependency security (npm packages for the website build,
  pinned upstream binaries like Mesa) is tracked separately in
  `docs/audit/` provenance records, not repeated here.
