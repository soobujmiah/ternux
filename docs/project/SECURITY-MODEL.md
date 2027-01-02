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
- **`tx ssh start`**: Termux's own `sshd` defaults to listening on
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

## PRoot and host/guest trust boundary

**PRoot is not a security boundary and does not provide kernel isolation.**
A guest's apparent root identity is emulated in user space; guest processes
remain processes of the Termux Android application and share its Android app
UID and SELinux domain. PRoot does not create a separate Android UID, SELinux
domain, kernel namespace, cgroup security boundary, or independent permission
principal. A guest compromise must therefore be treated as compromise of the
Termux app's reachable data and capabilities.

The current isolation choices reduce accidental exposure; they do not turn
PRoot into a sandbox:

- Managed guest commands use PRoot-Distro's isolated login mode and do not
  bind the complete Termux HOME as the guest HOME.
- The startup verifier is selectively bind-mounted for the interactive
  startup prompt. This is convenience authentication, not protection against
  a process already executing under the same Termux app UID.
- Android shared storage may be available at `/sdcard` when the user has
  granted Termux storage permission. The explicit `--no-shared-storage`
  option denies the canonical shared-storage bind and scoped allowlist binds
  for that command. Scoped subdirectory grants are separate user-selected
  entries; Ternux must not scan the SD card to discover them.
- GPU device nodes and other host resources are exposed only where the
  selected workload/backend requires them. Their presence does not confer
  permission to claim hardware execution or unrestricted device access.
- Termux:API bridges are invoked on demand by host-side Ternux commands;
  guests do not receive direct Android camera/microphone API access.
- The Android app sandbox and SELinux remain the real OS-level boundaries.
  Ternux relies on them and does not claim to replace or audit them.

### Host/guest data-flow inventory

Every storage-, credential-, and identity-sensitive bind a managed guest
login can receive is constructed and guarded in three mirrored
implementations that must stay in parity: `tnx_storage_guest_args()` in
`lib/core.sh` (used by `tnx_guest_login()` for direct CLI guest commands),
`guest_login_isolated()` in `lib/phases.sh` (desktop launches), and the
generated `_ternux_guest_login()` shell helper in `lib/phases.sh` (the
interactive `db`/`ubuntu` aliases). `tests/focused.sh` carries
adversarial guards for the shared policy parsing in all three, including
symlink-policy, wrong-mode-bits, and path-escape refusals. (GPU device-node binds like
`/dev/kgsl-3d0` are supplied by the specific caller that already knows
which workload/backend needs them — e.g. the Vulkan/VirGL launch paths —
and are passed through this function as opaque extra arguments rather
than constructed here; they carry no credential or user data, only
hardware device access the selected backend already requires.)

| What is exposed | Why | Guard |
|---|---|---|
| Android system paths (`/apex`, `/system`, `/system_ext`, `/vendor`, `/odm`, `/product`, two `linkerconfig` files) | The guest's dynamic linker and runtime need the host's real system libraries; PRoot has no separate OS image. | None needed — always present, read-only host paths outside any user-writable location. |
| The Termux `usr` prefix (`$PREFIX:$PREFIX`) | The guest's PRoot-Distro tooling and the ternux CLI itself run from here. | None needed — same reasoning as above; this is ternux's own installed tree, not user-writable guest-reachable data. |
| `ANDROID_*`/`TERMUX_*` environment variables | Some guest tooling expects standard Android env vars to resolve paths correctly. | Sourced only from Termux's own `termux.env` file, never from the caller's environment — a guest login cannot inject arbitrary env vars through this path. |
| Shared storage at `/sdcard` (`full` mode) | The user explicitly chose unscoped Android storage access (`tx storage allow-all`). | `--no-shared-storage` denies it per-invocation; defaults to `none`. |
| Shared storage, scoped subdirectories (`scoped` mode) | The user explicitly granted specific directories (`tx storage grant PATH`). | Each entry is re-resolved and checked for an exact match against its own path (symlink substitution refused) and must map to the expected `/sdcard/...` guest path (no path-escape) before being bound. |
| The storage policy/allowlist files themselves | Needed to decide which, if any, of the above two rows apply. | Must be regular (non-symlink) files; the policy file's mode bits and exact byte length are checked before its content is trusted. |
| The startup-password verifier (`~/.config/ternux/startup-password`) | Lets the interactive guest shell prompt check a password without ever seeing Termux's HOME. | Must be a regular (non-symlink), readable file. |
| Termux HOME and HOME's `.cache` directory | Needed so API-bridge staging directories (next row) have a real place to live. | Refused outright if either is a symlink — no complete-HOME bind ever happens (see the isolated-login point above). |
| Termux:API camera/recorder staging directories (`~/.cache/ternux-camera`, `~/.cache/ternux-recorder`) | Lets on-demand Termux:API camera/mic bridges exchange files with the guest without the guest calling the Android API directly. | Each directory is refused if it is a symlink before being created/bound. |

`tests/focused.sh` has an adversarial test proving each symlink/path-escape
guard above actually fires (see the "PRoot login bind adversarial checks"
section); `tx doctor` reports the current shared-storage mode and grant
count so exposure is visible to the user, not just inferable from `tx
storage status`.

A feature must not silently add a HOME, storage, device, socket, or credential
bind outside this one function. Shared storage defaults and existing
compatibility behavior must be changed only through a reviewed migration
with an explicit owner decision.

## v3.1.0 LAN and remote-administration boundary

Current Ternux-managed browser Control Center and SSH management remain
loopback-only. A user manually launching an unmanaged network service is
outside the managed service guarantee and must not be presented as a Ternux
remote-admin feature.

Any v3.1.0 LAN/remote-admin implementation must be a separate, explicit
opt-in capability. Its minimum design constraints are:

- No LAN/public listener by default; loopback remains the default.
- Explicit bind-address and exposure preview, including the actual interface
  and port, before enabling a listener.
- TLS for network transport, authenticated sessions, least-privilege
  operation authorization, short session expiry, credential rotation and
  revocation.
- Rate limits, bounded request sizes, replay/idempotency controls, audit logs,
  and fail-closed behavior on malformed requests.
- Browser adapters retain exact Origin and CSRF protections; bearer tokens
  are not placed in URLs or logs.
- No arbitrary shell text, unrestricted filesystem paths, or caller-selected
  environment maps. Mutations use typed operations, immutable plans,
  confirmation bound to the exact plan, and durable jobs.
- Exposure diagnostics and a clear disable/revoke path must be available
  before the feature can be called production-ready.

## v3.1.0 scheduler boundary

The current manager cron operation manages one Ternux-owned backup job; it is
not a general-purpose scheduler. The v3.1.0 scheduler must not become an
unrestricted command runner. Jobs require named, typed operations and explicit
execution authority; schedule grammar, timezone, missed-run behavior,
concurrency, resource limits, cancellation, audit history and recovery must
be defined before enabling multiple jobs. User-supplied arbitrary shell
commands are not an acceptable default execution model.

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

- **Older startup-password records** (SECURITY-006). New records use Argon2id
  v2. `tx install` still writes the older single salted SHA-256 record while an
  installed guest lacks Argon2 or the new hook. Such a record keeps working
  until `tx auth startup`, `tx auth migrate` or `tx password startup` replaces
  it. Only the host writes the record, and only after every installed managed
  guest can verify the new one. The shell comparison loop is not a formal
  constant-time primitive; startup authentication remains a convenience gate,
  not a security boundary. A run under deliberate memory pressure is the one
  device test not made. See [RISK-REGISTER.md](RISK-REGISTER.md) and
  [KDF-MIGRATION-ADR.md](KDF-MIGRATION-ADR.md).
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
