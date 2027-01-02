---
title: "CLI Reference"
description: "Reference for ternux commands, subcommands, flags, and the commands that emit structured JSON."
lang: "en"
alt_url: "/bn/docs/CLI.html"
---

The host package installs both `tx` and `ternux` in `$PREFIX/bin`; either runs
the same management CLI for installation, diagnostics, repair, benchmarking,
desktop lifecycle, and system information. `tx` is an executable wrapper, so it
works in fresh shells and scripts without relying on a startup-file alias. Use it
for install/resume, distro management, desktop lifecycle, diagnostics, repair,
logs, update, and scoped removal.

This reference uses the primary **Termux host** command `$PREFIX/bin/tx`
(`$PREFIX/bin/ternux` remains a compatibility name). The Debian/Xfce terminal has a separate guest-aware
`/usr/local/bin/ternux` companion with only `status`, `info`, `doctor` (`verify`
is an alias), `env`, `--version`, and help. It rejects host lifecycle commands instead of nesting a
second PRoot session. Switch to Termux for every host command documented below.

Both commands are executed and version-checked during installation; file
presence by itself is not considered a successful CLI installation.

## Usage

```bash
tx <command> [options] [subcommand]
```

## Global flags

| Flag | Description |
|------|-------------|
| `--help`, `-h` | Show help for any command |
| `--json` | Request structured output; only commands documented with JSON below promise a JSON object |
| `--verbose` | Enable debug messages where a command provides them |
| `--quiet` | Suppress shared informational/status messages; child-program output may remain |
| `--version`, `-V` | Show version information |

The dispatcher recognizes these flags before loading a command, so they may
appear before or after the command name. Recognition is not a promise that
every command has a machine-readable implementation. Do not pass `--json` to
`install`, the live `logs tail` stream, or `uninstall` and expect a JSON schema;
use it only where this page explicitly shows structured output. Shared
dispatch/environment failures use `command: "error"`, `status: "fatal"`, and a
`message` field; an unknown command also includes `requested_command`. A failure
before `lib/core.sh` can load is necessarily plain stderr, not JSON.

## Commands

### `tx -h` and `tx mic` / `tx cam`

`tx -h` presents the centered "Ternux — Command Reference" header, version,
color-coded command tree, grouped aliases, global options and examples --
deliberately distinct from `tx guides`' friendlier onboarding screen so the
two are never confused for each other. `ternux -h` prints the same reference;
use `tx COMMAND -h` for command-specific details. The built-in `tx guides`
gives a formatted quick-start path with the full "Workstation In Your Pocket"
tagline, guest user/root shell shortcuts, and links to the longer guides.

`xgo` opens the installed guest desktop picker; `killx` stops selected desktop sessions; `sysmon` summarizes CPU, memory and GPU information. The guest-only `clean-mesa` shortcut clears the current guest’s Mesa shader cache. There is no one-letter `x` command.

For example, Debian accepts `db` for a user shell and `dbr` or `dbroot` for a
root shell; Ubuntu accepts `ub`/`ubr`/`ubroot`, Kali accepts
`kali`/`kalir`/`kaliroot`, and Alpine accepts `alp`/`alpr`/`alproot`.

`tx mic` and `tx cam` check whether Termux:API may use the microphone and the
camera. When it may not, Android shows its own permission dialog and the
terminal says so plainly: tap Allow there and the command (or the installer)
continues by itself as soon as the permission lands -- or press Enter in the
terminal to check at once. Android offers no way around that tap (no app can
grant itself a camera or microphone permission), but after the tap nothing
more is needed. Nothing is recorded and no photo is taken. An installation
asks for both once, before it starts. Without Termux:API, `tx mic` can briefly open the built-in
OpenSL input if that source is active; captured audio is discarded. Both need
the `termux-api` package and the companion Android app from Termux's same
installation source. Without the companion, desktop mic remains available
through Termux's OpenSL bridge and Android Camera is the camera fallback.
Termux and Termux:API have separate Android permissions.

### One command for everything

Every operation is `tx COMMAND`; `ternux COMMAND` is the same. The command line,
`tx gui`, `tx tui` and `tx web` all run these commands, so there is one
implementation and one reply, whichever you use. Earlier releases wrote some of
them as `tx manager COMMAND`. That still works, for scripts, crontabs and boot
files that contain it, but nothing needs it.

Two names are worth knowing. `tx start`, `tx stop`, `tx restart` and `tx status`
are your desktops; the optional background service has its own command, `tx
service`. And `tx guest start|stop|restart|uninstall NAME`, typed by you, is the
same as `tx start`, `tx stop`, `tx restart` and `tx distro uninstall`. A program
adds the guest's plan ID, described below.

`tx guests`, `tx displays`, `tx capabilities` and `tx service status` start
nothing. They report installed PRoot guests, known desktop profiles,
and current/planned display assignments. `displays` reports socket/lock/server
occupancy and flags when a v2 display migration is needed. It never edits an
assignment or moves a live session. The schemas are documented under
`docs/next/architecture/schemas/manager-*.schema.json`. For a local Unix-socket API, run
`tx service serve`; it stays in the foreground until Ctrl-C, uses a private
socket and exposes no TCP listener. Python 3 is optional for this command.

**Availability:** the read-only commands and socket service are in current
source; they are not in the withdrawn v2.0.0 APT package. JSON payloads use
`schema_version` and `command` for compatibility. The display JSON uses schema
`1.3.0`; a reported active guest assignment is not OS-level socket-owner
proof.

```bash
tx service [status | start | stop | restart | serve] [--json]
tx guests [--json]
tx displays [--json]
tx capabilities [--json]
tx adb [--json]
tx doctor [--json]
tx backup [--json]
tx backup create
tx backup restore --apply sha256:MANIFEST_HASH [--idempotency-key KEY]
tx backup remove BACKUP_ID
tx cron [--json]
tx cron enable --job backup-create
tx cron disable --job backup-create
tx schedule list [--json]
tx schedule create --id ID --name NAME --operation OPERATION_ID --schedule "CRON" [--timezone TZ] [--enabled]
tx schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]
tx schedule enable --id ID
tx schedule disable --id ID
tx schedule remove --id ID
tx schedule run --id ID [--idempotency-key KEY]
tx schedule cancel --id ID
tx schedule history --id ID [--json]
tx schedule preview --schedule "CRON" [--json]
tx schedule scripts [approve NAME sha256:DIGEST | revoke NAME]
tx info | state | benchmark | verify | update check [--json]
tx repair | update run [--idempotency-key KEY] [--json]
tx distro list | distro search TEXT [--json]
tx distro image-install IMAGE [NAME] [--idempotency-key KEY]
tx extension list [--json]
tx extension install|repair|remove NAME [--idempotency-key KEY] [--json]
tx backend show | backend detect | backend set NAME | gpu show [--json]
tx backend update [--idempotency-key KEY] [--json]
tx theme show | theme list | theme set NAME [--json]
tx wallpaper list | wallpaper current | wallpaper refresh | wallpaper set NAME [--json]
tx profile show | profile list | profile load NAME | profile compare NAME [--json]
tx profile save NAME [--idempotency-key KEY] [--json]
tx logs list | logs show | logs clear [--idempotency-key KEY] [--json]
tx storage status | storage list [--json]
tx storage grant|revoke /sdcard/DIRECTORY [--idempotency-key KEY] [--json]
tx storage policy allow-all|deny-all|scoped-only [--idempotency-key KEY] [--json]
tx blender status [--json]
tx blender eevee-path [--idempotency-key KEY] [--json]
tx blender mcp-install [--idempotency-key KEY] [--json]
tx ssh [--json]
tx ssh enroll --key "ssh-ed25519 AAAA... [comment]"
tx ssh start
tx ssh stop
tx migrate --apply sha256:PLAN_ID [--idempotency-key KEY]
tx migrate --recover
tx guest start|stop|restart NAME sha256:PLAN_ID [--idempotency-key KEY] [--background]
tx guest uninstall NAME sha256:PLAN_ID [--idempotency-key KEY]
tx guest install NAME [--workloads LIST|none] [--passwords-stdin] [--no-password|--with-password] [--idempotency-key KEY] [--background]
tx workload list [--json]
tx job status JOB_ID [--json]
tx job cancel JOB_ID
tx app list [--json]
tx app install NAME ... [--idempotency-key KEY]
tx app remove NAME [--idempotency-key KEY]
```

**Programs for the Termux desktop.** `tx app list` shows 41 programs that Termux
builds itself, for the native desktop that `tx gui` opens: Firefox and Chromium,
the Synaptic package manager, mail and chat, office, graphics, media, editors and
command-line tools. `tx app install firefox gimp` installs by name; if one cannot
be installed the others still are. They come from Termux's `x11-packages` and main
repositories and no other source is added. Chromium and a few others do not exist
for 32-bit processors. Removing keeps a program's settings. Software inside a
guest is separate: use that guest's own package manager.

`tx adb` is a bounded, read-only diagnostic: it opens a loopback TCP
connection to `127.0.0.1:5037` and sends only the ADB `host:version` protocol
frame, then closes it. It never invokes the `adb` executable (which can
auto-start a server as a side effect), lists no devices, and sends no device
command. Status is `available` (with the server's protocol version),
`protocol_error` (something is listening on that port but didn't speak the
expected protocol), or `not_observed` (nothing reachable there).

`tx doctor` is offered to the clients in its full form only. A category, a guest
name, `--quick` and `--strict` are for the typed command.

`tx backup` is a read-only inventory of ternux's own small,
allowlisted configuration files (`state`, `phases`, `storage-allowlist`,
`storage-policy`,
saved device profiles, and each installed guest's `distros/NAME/profile`) —
never a guest's actual PRoot filesystem. It reports each item's presence,
size, and a SHA-256 hash, plus whether a configuration backup already exists.
`tx backup create` copies every present allowlisted item into a new,
timestamped backup directory under `state/config-backups/` and prints the
new backup's manifest hash. `tx backup restore --apply
sha256:MANIFEST_HASH` restores one — the hash must match a backup shown by
`tx backup --json`'s `backups` list exactly (a wrong or stale hash
is refused); every file about to be overwritten is journaled first so a
failure partway can roll back; and restore refuses entirely if any
installed guest whose `distros/NAME/profile` it would overwrite isn't
stopped (or no longer installed, in which case that one item is skipped
rather than recreating a removed guest). `tx backup remove
BACKUP_ID` permanently deletes one backup archive by its exact ID (the
`backups[].id` from `tx backup --json`, not the manifest hash);
it never touches any other backup.

`tx ssh` is ternux's first SSH-related command. The bare form is a
read-only diagnostic: it reports whether Termux's OpenSSH is installed and
running, the effective port and listen addresses (from `sshd -T`, which
validates and dumps the resolved configuration without binding a socket),
host-key presence by type, and an authorized_keys entry count, without ever
opening a private key or printing key material. **Termux's `sshd` listens on
all interfaces by default (not loopback-only)** — the diagnostic warns about
this in its plain-text output.

`tx ssh enroll --key "ssh-ed25519 AAAA... [comment]"` appends a
public key to `~/.ssh/authorized_keys` (creating it with `700`/`600`
permissions if needed) after validating it's a single-line, recognized key
format; enrolling the same key twice is a no-op, not a duplicate line. It
never reads or touches a private key.

`tx ssh start` launches Termux's `sshd` detached, tracked the same
identity-verified way `tx service start` tracks the optional manager
daemon — **but unlike a bare `sshd`, it always overrides the listen
address to `127.0.0.1`, loopback-only, regardless of what `sshd_config`
says** (verified on-device: starting it this way, another process could
still bind the device's real LAN address on the same port, proving
nothing outside loopback was exposed). Ternux never widens this on its
own; a user who wants LAN-reachable SSH can still run `sshd` themselves
outside ternux's management. `tx ssh stop` stops only the
instance ternux itself started.

`tx cron` is ternux's first scheduling-related command. The bare
form is a read-only diagnostic: it reports whether Termux's optional
`cronie` package is installed and running, how many jobs ternux's own job
registry has, and whether the user has a personal crontab at all, without
ever reading that crontab's actual job content — a user's own unrelated
automation is not ternux's to inventory.

`tx cron enable --job backup-create` / `disable --job
backup-create` remain the legacy single-job entry point — periodic `tx
backup create`, the one cron use case with no destructive risk.
`tx schedule create|update|enable|disable|remove` generalize the
same durable record and crontab-marker convention to any number of named
jobs, still restricted to an explicit allowlist of schedulable operations
(`manager.backup.create`, `manager.doctor`, `manager.update.check`) and scripts
you approved yourself (`script:NAME.sh`, below) — never a command line taken
from the request. `create` takes
`--id`, `--name`, `--operation`, `--schedule` (a five-field cron
expression, range-validated per field) and optional `--timezone` (an IANA
zone, defaulting to the device's current zone) and `--enabled` (a job is
created disabled unless given). `cronie` runs every job on the device's own
clock: a different `--timezone` is recorded but **not** applied, and the
command says so (`timezone_applied` is `false` in JSON); `update` changes name/schedule/timezone on
an existing job without touching which operation it runs; `enable`/
`disable` toggle a job's crontab trigger, each paired with a `# ternux:cron:
<id>` marker comment so it can be found and removed without ever touching
any of the user's own unrelated crontab entries; `remove` deletes both the
crontab trigger and the durable record. Every one of these writes the same
durable, schema-validated job record format. `tx schedule list
[--json]` is a read-only view of every job, created through either CLI
surface.

`tx schedule run --id ID` runs a job now, whether or not it is enabled.
Every run, by hand or from cron, is recorded; `tx schedule history --id
ID` lists the newest 50 with their state: `RUNNING`, `SUCCEEDED`, `FAILED`,
`SKIPPED` (the previous run was still going, so this one did nothing) or
`INTERRUPTED` (Termux died during the run). Runs missed while the device was off
are not made up. At most two jobs run at a time; a third is `QUEUED` for up to
30 minutes and then skipped. `tx schedule cancel --id ID` ends the run
that is going, or takes back a queued one, and records it as `CANCELLED`. A job
cannot be removed while it runs.

`tx schedule preview --schedule "CRON"` shows the next five times an
expression matches on the device's clock, across a clock change too. It saves
nothing.

**Your own scripts.** Put a script in `~/.config/ternux/job-scripts/NAME.sh`,
owned by you and writable by nobody else, then approve exactly what is in it:

```bash
tx schedule scripts                              # lists each script and its digest
tx schedule scripts approve NAME.sh sha256:DIGEST
tx schedule create --id nightly --name Nightly --operation script:NAME.sh --schedule "0 3 * * *" --enabled
```

The approval holds for that content only: after any edit the job refuses to run
and is disabled until you approve the script again. A script has all the access
your Termux user has. It gets a clean environment, no terminal and at most six
hours, and it never runs as root. Its output is in the job's log. `schedule
scripts revoke NAME.sh` withdraws the approval.

**One operation list for every client.** The commands above are the Management
API. `tx capabilities --json` lists each operation with its access class,
its argument kind and the clients that may call it, and the GTK window, the
terminal UI and the browser all run these same operations. A client names itself
in `TERNUX_MANAGER_CLIENT` and is refused an operation not listed for it. That
name is a declaration, not a login: anyone who can run commands in Termux can use
the CLI directly.

These stay outside the Management API, in the CLI only: `tx uninstall`, `tx
password` and `tx auth`, `tx mic` and `tx cam`, `tx logs tail` and `tx logs view`,
and the interactive `tx distro shell`, `root` and `exec`.

`tx displays --json` includes a per-guest migration preview. It labels
assignments as `initialize`, `keep`, or `move` and reports active-session, other-active-session,
target-conflict, invalid-registry, or registry-mismatch blockers. The preview itself is read-only and includes a state-bound `plan_id`. Apply only
a ready plan copied from the current snapshot with `tx migrate --apply
sha256:PLAN_ID`. Apply refuses stale plans, active sessions, occupied targets,
malformed or mismatched registries, and guests whose lifecycle is not stopped.
Profile and registry files are journaled before the write; a failed write rolls
both back. If the process is interrupted, guest starts are blocked until
`tx migrate --recover` restores the prior files. No desktop is stopped
or restarted by migration. Apply also accepts the same optional trailing
`--idempotency-key KEY` described below for guest lifecycle commands:
replaying the same key and plan after a successful apply returns that
result instead of a fresh staleness error, since the apply itself changes
the plan it would otherwise re-check.

`tx guests --json` includes a per-guest `plan_id` bound to that
guest's current name and running state. `tx guest start|stop|restart`
requires that plan_id as its second argument and refuses with `PLAN_STALE` if
the guest's state changed since it was read — re-run `tx guests
--json` and retry with the fresh value. An optional trailing
`--idempotency-key KEY` (16-128 characters of letters, digits, `.`, `_`,
`:` or `-`) makes the call replay-safe: calling again with the exact same
key, guest and plan returns the first call's result without running it a
second time; reusing the key with a different guest or plan fails closed
with `IDEMPOTENCY_CONFLICT`. Omitting the key keeps today's behavior — it
is never required for interactive use.

Adding a trailing `--background` to `tx guest start|stop|restart`
makes the call non-blocking: it creates a durable job in the same store
Control Center uses, prints that job's ID immediately, and runs the actual
guest action in a detached process — the command returns right away rather
than waiting for the guest action to finish. Poll the result with `tx
job status JOB_ID`. Without `--background`, the command blocks and
returns the guest action's own result as before; `--background` is purely
additive.

`tx guest uninstall NAME sha256:PLAN_ID [--idempotency-key KEY]`
(GUI-002 Phase D's first slice) is the typed form of `tx distro uninstall
NAME --yes`: it stops the guest if it's running, removes its PRoot
container, and marks Ternux's own state for it uninstalled. It takes the
same `plan_id`/`PLAN_STALE`/idempotency-key contract as start/stop/restart
above, since the plan/confirmation layer here — the native GUI's own
confirmation dialog, or the caller's own judgment on the CLI — is what
makes this safe to automate, not the now-redundant interactive prompt
`--yes` bypasses underneath it. It does not support `--background`: unlike
install, removing an already-stopped container is a single bounded call,
not a multi-minute operation that needs a durable job to poll.

`tx guest install NAME [--idempotency-key KEY] [--background]`
(GUI-002 Phase D's install wizard) is the typed form of `tx install
--distro NAME --resume --yes`. Unlike start/stop/restart/uninstall, it
takes no `PLAN_ID`: there is no prior guest state to go stale over, since
the guest doesn't exist yet. `--resume` is always passed, so a retried or
`--background`-relaunched call is safe against a partially completed
earlier attempt.

`--workloads` takes a comma-separated list of the names `tx workload
list` prints, or `none`; Alpine offers only some of them. A new guest needs a
sudo password, unless the install is without passwords: pass `--no-password`
(the native window, `tx tui` and `tx web` offer the same choice) and send two
empty lines, or none at all; sending an actual password together with
`--no-password` is an error. In a terminal the command asks for it. Anywhere
else, send two lines on standard input with `--passwords-stdin`: first the
shell startup password (an empty line keeps the one this device has), then the
guest's sudo password. Passwords are never accepted as arguments, where other
processes could read them; without one the command ends with
`PASSWORD_REQUIRED` before anything is installed.

```bash
printf '%s\n%s\n' "$startup" "$sudo" | tx guest install debian --workloads git,python --passwords-stdin --background
```

With `--background` the job reports each install phase (`preflight`, `packages`,
`debian`, ... `verify`). If only optional software failed, the guest is ready and
the job succeeds with a warning. The native window, `tx tui` and `tx web` use this
same command and offer the same choices: distribution, software and passwords.

`tx job status JOB_ID` reports the durable state
(`QUEUED|RUNNING|SUCCEEDED|FAILED|CANCELLED|INTERRUPTED` and phase) of a job
by its ID — including a job the Control Center browser dashboard started, or
one the CLI itself created with `--background`, since all three read and
write the one durable job store Control Center owns. An unknown or expired
job ID reports as not found, not an error. A job whose process was killed is
reported as `INTERRUPTED`.

`tx job cancel JOB_ID` ends a queued or running job together with the
processes it started. A cancelled install continues from the same phase when you
install that guest again. A job that already ended is refused with
`JOB_NOT_CANCELABLE`.

**Configuration backup and restore.** `tx backup --json` inventories
and lists backups. `tx backup create` captures only Ternux's allowlisted
small configuration files; it never copies guest root filesystems. Restore is an
explicit operation and requires the exact `sha256:...` manifest identifier
shown by the backup list:

```bash
tx backup [--json]
tx backup create [--json]
tx backup restore --apply sha256:MANIFEST_HASH [--idempotency-key KEY]
tx backup remove BACKUP_ID
tx backup recover
```

Restore refuses unapproved manifest paths, symlinks, malformed or tampered
manifests, payload hash mismatches, non-regular destination files, and guest
profiles whose manager lifecycle is not stopped. Python 3 is required for the
hardened restore helper. A transaction journal records existing files and absent
targets before applying changes; a failed restore rolls back both replaced and
newly created files. If rollback itself fails, the
journal is retained and the command reports incomplete recovery instead of
claiming success. An interrupted transaction is recovered before a subsequent
restore attempt; `tx start` also recovers pending journals before starting a guest.
Use `tx backup recover` to recover one explicitly. Recovery refuses to
rewrite a guest profile while its manager lifecycle is active. Restore also
accepts the same optional trailing `--idempotency-key KEY` described above
for guest lifecycle commands: replaying the same key and manifest hash
returns the first restore's result instead of running it again. Backups are local
user data, not an off-device or public-host backup; copy and verify them
separately for disaster recovery.

**Optional supervision and Termux:Boot autostart.** `tx service start`
launches the service detached under a small bash supervisor that respawns it
if it crashes, bounded to five restarts per rolling 60-second window before
giving up; `tx service stop` cleanly stops both the supervisor and the
service; `tx service restart` is stop then start. The service still never
runs unless explicitly started — this layer stays opt-in, matching the
service's own always-optional design. `tx boot enable` writes a
script to `~/.termux/boot/` that runs `tx service start` after the device
reboots, requiring the separate Termux:Boot app; `tx boot disable`
removes it; `tx boot status` reports whether it is currently enabled.
That script also starts cronie's `crond` on reboot if it is already
installed, before starting the manager service -- so any job enabled
through `cron enable`/`schedule enable` (SCHED-001) keeps firing after a
reboot too. It never installs cronie; a device without it installed sees
no change.

```bash
tx service start [--json]
tx service stop [--json]
tx service restart [--json]
tx boot enable|disable|status [--json]
```

### `tx gui`

Opens the native GTK3 "Ternux Manager" window on the reserved native display
(`:0`, see ADR-0005) — a local front-end over the same `tx` commands
you could type yourself, with no network listener. GUI
use is entirely optional: every manager and guest operation above works fully
from the CLI alone. `tx install` offers to add the native GUI's packages
(`--with-native-gui` adds them without asking); if you skip that, `tx gui` offers
the same packages when you first run it. Both also bring a web browser (Firefox,
or Chromium if you choose it) and the Synaptic package manager, unless you already
have them. During `tx install` a checklist then offers more programs, the same as
`tx app list`; `--native-apps gimp,vlc-qt` answers it in advance. A program that
cannot be installed is named at the end and does not stop the guest.

The window has three pages: Services, System and Operations. Operations holds
every operation by group; it asks for each value, confirms a change
first and shows the reply.

```bash
tx gui
```

The first run starts a full XFCE session on `:0` (window manager, panel,
desktop, Thunar, File Roller, and a bundled `xterm`-based terminal menu
entry), matching the window-managed desktop guests get rather than a single
bare window, so other native apps can run alongside the Manager. It applies
the same GPU route a guest would get for that display. On an Adreno device
(KGSL present) that route is always Zink/Turnip: the saved backend is the
guest launcher's last resolution, not a native-side choice, so it is not
inherited here, and no host-probe result downgrades it — Mesa falls back
internally if this chip's Turnip build cannot enumerate. If
[`mfac-mesa`](https://github.com/lfdevs/mesa-for-android-container)
(an unofficial but Termux-native Mesa build from the `tur-repo`, not a
dependency `tx gui` installs or requires) is already installed and its own
probe finds real hardware, Zink runs through it instead. On other devices
the stored/auto-detected choice from `tx backend`/`tx install --backend`
stands, with the host Vulkan probe `tx doctor`/`tx gpu` already trust
(`tnx_vulkan_probe_host`) allowed to drop a stored Zink to the VirGL
render-server route when it enumerates no hardware, and an automatic Mesa
software-rendering (llvmpipe) fallback if the VirGL server does not come up.
Logging out of the desktop closes the Manager window and the native display
with the session — the Manager does not outlive the desktop that hosts it —
and `tx gui stop` stops the Manager, the desktop and the display together. Re-running `tx gui` while a desktop is
already up reuses it instead of restarting it, and reuses the already-open
Manager window instead of opening a second one. The desktop's About dialog
is Ternux's own: the upstream `xfce4-about` cannot name the GPU under
Termux:X11 (its GL probe comes back empty) and would show "GPU: Unknown", so
`tx gui` shadows that binary with a Ternux dialog that reads the same
fields from the live system — GPU included, from `glxinfo` when installed
(the host package set and the native-GUI offer both include `mesa-demos`
now — Termux's name for the `glxinfo` tools; `mesa-utils` is the guest's) and then `vulkaninfo`. The upstream binary is kept as
`xfce4-about.real`; set `TERNUX_XFCE_ABOUT_REAL=1` to run it instead.

Bengali typing works on the native desktop the same way it does on the
guests: `Ctrl+Space` toggles between English and Avro phonetic, and once
Avro is active you type Bengali words in Latin letters and they come out
Bengali, dictionary-corrected. Termux ships `ibus` but no Avro engine
package, so the native-GUI offer also installs `cjs` (the JavaScript
interpreter the engine runs on), and Ternux installs the pinned
[sarim/ibus-avro](https://github.com/sarim/ibus-avro) snapshot by file
copy with this device's real paths. If you declined that offer, the
desktop still starts — in English only — and running `tx gui` again and
accepting the offer adds Bengali typing. The session also registers an
XFCE autostart entry, so the daemon — and the panel's IBus tray icon, the
same one the guest desktops show — comes up at login whichever way the
desktop was started.

Requires Python 3, GTK3 Python bindings (`pkg install pygobject gtk3`), the
Termux:X11 client (`pkg install termux-x11-nightly`), a native XFCE session
(`pkg install xfce4-session xfwm4 xfdesktop xfce4-panel xfce4-settings`), and a
terminal emulator (`pkg install xterm`). All but Python and `pygobject` come from
`x11-repo` (`pkg install x11-repo`). When something is missing, `tx gui` offers to
install the whole set, or prints the install command when it cannot ask. The
native desktop's Terminal menu entry launches `xfce4-terminal` — the same
terminal the guest desktops use — whenever it is installed, and falls back to
`xterm` (provided by `aterm`) when it is not; the entry rewrites itself at the
next `tx gui` launch when that preference changes. Bengali typing's session
startup now runs alongside the desktop instead of in front of it, and its
output is kept at `~/.cache/ternux/ibus-session-init.log`; the About dialog's
errors are kept at `~/.cache/ternux/ternux-about-error.log`. The panel's
application menu also gets a "Ternux Manager" entry (running `tx gui` again),
so closing the Manager window doesn't strand you at a terminal to reopen it.

```bash
tx gui stop
```

Stops the native desktop entirely: the Manager window, the native XFCE
session (`:0`), the VirGL render server (if that backend was used), and the
Termux:X11 display itself, in that order — each tracked by its own
identity-verified pidfile, the same discipline `tx ssh stop` uses, so
it never signals a stale or reused PID. `tx stop`/`tx distro stop` only
manage guest desktops (`:1`-`:4`); they do not touch the native `:0` session,
so `tx gui stop` is the only way to close it from the CLI.

### `tx tui`

Open the Ternux Manager in the terminal. It offers what `tx gui` (native GTK
window) and `tx web` (browser Control Center) offer, drawn with curses, so it
needs no X11 display and no browser and works over a plain SSH session. It needs
Python 3 (`pkg install python`); curses ships with it.

| Tab | What it holds |
|---|---|
| 1 Desktops | Installed guests and their state, installing and removing guests, displays |
| 2 Apps | Programs for the Termux desktop |
| 3 Backups | Saved backups, creating and restoring one |
| 4 Jobs | Scheduled jobs, scripts, the daily backup |
| 5 Services | SSH, the optional local service, start after a reboot |
| 6 Setup | Theme, wallpaper, graphics, extensions, storage, device profiles |
| 7 Health | Device information, diagnostics, repair, logs, updates |
| 8 All | Every operation; `/` searches them |

The screen opens at once and never waits for a command. Only the open tab is
read, in the background, again every ten seconds and after a change; the reads
pause when no key was pressed for three minutes. An operation shows its progress.
`q` leaves it running and the top line keeps track of it, `c` stops it where that
is safe, and `o` shows the last reply.

Each line shows, above the status bar, the `tx` command it stands for. What a line
says is checked again before anything runs, and a change that deserves it asks
first. The terminal UI can do nothing the command line cannot.

| Key | Action |
|---|---|
| left/right, `Tab`, `1` to `8` | change the tab |
| up/down, `j`/`k`, PageUp/PageDown, `g`/`G` | move |
| `enter` | open the actions of a line, or run it |
| `space` | mark an entry where several can be chosen |
| `/`, Escape | search all operations, clear the search |
| `s`, `r`, `u` | on a guest: start or stop, restart, uninstall |
| `R`, `o`, `?`, `q` | read again, last reply, help, quit |

```bash
tx tui
```

### `tx web`

Open the mobile-first Control Center in a browser on this device. It shows
manager health, installed guests, active desktops, display conflicts, a display
migration preview, and copyable host commands. For installed Ternux desktop
guests, it can request start, stop, or restart through a state-bound plan, explicit browser
confirmation, and a durable local job record. Operations lists every other
operation by group, from installing a guest to scheduled jobs, and asks
before any change; only starting and stopping the manager service is left out.
A run can be stopped, except a guest or update step that must not end halfway,
and it is picked up again when the page is reloaded. Runs are tracked in memory,
so closing the server ends the tracking. The
loopback-only server uses a one-hour
in-memory bearer token, same-origin and CSRF checks for actions, and fixed typed
CLI arguments. Press Ctrl-C in Termux to stop it; unfinished jobs are marked for
status reconciliation on the next launch. Python 3 is optional: `pkg install
python`. Use `--no-open` to print the local link without launching a browser.
`tx control` is the older name for this command and still works unchanged.

```bash
tx web
tx web --no-open
tx control          # older name, same command
```

### `tx guides`

Run `tx guides` in the Termux host or a guest for a color-organized quick start, common command examples, guest shell shortcuts, and direct installation, workload, graphics-persistence, and daily-use links. It performs no install or browser action.

### `tx storage`

Managed guests receive no Android shared-storage bind by default. The default mode is `deny-all`; existing explicit allowlist entries remain scoped when no policy file exists. Use `tx storage grant /sdcard/DIRECTORY` or `tx storage scoped-only` to expose only granted directories. `tx storage allow-all` explicitly exposes the complete `/sdcard` tree, while `tx storage deny-all` disables all storage binds without deleting saved grants. Run `termux-setup-storage` once if Android storage permission is not configured. An already-running desktop keeps its current mounts until that session exits. For a one-command override, use `tx distro exec NAME --no-shared-storage -- COMMAND [ARG ...]`; this skips every storage bind regardless of the saved policy.

```bash
ternux storage status
ternux storage list
ternux storage grant /sdcard/Llms
ternux storage scoped-only
ternux storage allow-all
ternux storage deny-all
ternux storage revoke /sdcard/Llms
```

### `tx blender`

Blender is an optional guest workload (`tx install --with-blender`). These
commands manage its established headless GPU route inside the selected guest —
Xvfb on `:9` plus `GALLIUM_DRIVER=zink`, the same path the Blender GPU MCP
server uses — so EEVEE Next renders on the Adreno GPU through Zink/Turnip
instead of failing with `EGL_BAD_MATCH` (no display) or `llvmpipe` (no Zink).
`status` is read-only. `eevee-path` installs Blender and Xvfb in the guest
when missing and writes `/usr/local/bin/ternux-blender-eevee`; render inside
the guest with `ternux-blender-eevee -b scene.blend -o out -f`.
`mcp-install` installs Ternux's custom Blender GPU MCP server in the guest
(`/usr/local/lib/ternux/blender-gpu-mcp/server.py`) and writes a client
registration snippet to the guest user's `~/.config/ternux/blender-gpu-mcp.json`;
register it in a guest agent client with
`claude mcp add --scope user blender-gpu -- python3 /usr/local/lib/ternux/blender-gpu-mcp/server.py`.
The same three operations appear in the GTK Manager, terminal UI and browser
Control Center under the Blender group. See [Blender GPU MCP](BLENDER-MCP.html).

```bash
tx blender status
tx blender eevee-path
tx blender mcp-install
```

### `tx install`

Install or reinstall the full ternux desktop environment.

```bash
tx install [options]
```

| Option | Description |
|--------|-------------|
| `--yes` | Defaults, no questions |
| `--user NAME` | Linux guest user name (default: `ternux`) |
| `--distro NAME` | Select one of 15 named recipes. The owner-confirmed v2 desktop baseline is Debian, Ubuntu, Kali Linux, and Alpine; verification depth differs by distro. |
| `--distros LIST` | Install multiple independent guests in sequence, e.g. `debian,ubuntu,kali,alpine`. |
| `--locale LANG` | Locale (default: `C.UTF-8`) |
| `--backend auto\|zink\|virgl` | GPU backend (default: auto) |
| `--zsh` | Use zsh instead of bash |
| `--with-dev` | Install development tools |
| `--with-llm` | Build llama.cpp with Vulkan |
| `--with-network` | Install network tools |
| `--with-media` | Install media tools |
| `--with-blender` | Install Blender, Xvfb, and Python modules needed by bundled asset add-ons; Alpine also gets `xvfb-run`, NumPy, and `py3-requests`; APT also installs `python3-cattr` and `python3-requests` for Blender asset add-ons |
| `--with-adt-build-tools` | Install Ternux ADT Android build tools on APT guests |
| `--native-apps LIST` | The same as `--with-native-gui`, plus these programs from `tx app list`, or `none` |
| `--no-native-gui` | Do not ask about the native Termux desktop |
| `--with-native-gui` | Install a web browser, Synaptic and the host-side dependencies (`x11-repo`, `pygobject`, `gtk3`, `termux-x11-nightly`, `xfce4-session`, `xfwm4`, `xfdesktop`, `xfce4-panel`, `xfce4-settings`, `xterm`, `xfce4-terminal`, `ibus`, `cjs`) for the native `tx gui` manager window; also offered as an interactive prompt when not passed explicitly |
| `--all` | Install all optional workloads |
| `--with-password` | Install with passwords: one shared startup password plus a guest sudo/root password (the default) |
| `--no-password` | Install without passwords: no startup password, and guest `sudo` is passwordless |
| `--password-mode required\|none` | The same choice spelled as a value |
| `--resume` | Skip completed phases and restore the interrupted run’s saved optional workload set |
| `--ui MODE` | Installer renderer: `auto` (default), `dashboard`, `plain` or `off` |
| `--plain` | Shorthand for `--ui plain`: plain scrolling output instead of the dashboard |
| `--no-anim` | Freeze the spinner and colour cycling |

An interactive install first asks whether to install **with passwords** at
all. Answering no — or passing `--no-password` — installs without any
password: native and guest shells open without the startup check, and guest
`sudo` is passwordless. The choice is saved on the device, so a resumed or
later install keeps it unless a flag says otherwise.

With passwords, an interactive install asks for a shared **startup** password
and a **sudo/root** password for each selected guest before installation
begins. Each guest's one sudo/root password is applied to both its selected
user and its root account; `sudo` still requires authentication. The sudo
password is stored as a normal `/etc/shadow` hash. The startup password is
checked when an interactive native Termux or managed guest Bash/Zsh shell
opens; managed Alpine `ash` shells use the same check. Change them with
`tx password sudo` and `tx password startup`.

`tx password on`, `tx password off` and `tx password status` switch the whole
device between the two modes after installation: `off` removes the startup
password verifier and makes guest sudo passwordless in every installed guest;
`on` sets a startup password (keeping an existing one) and a password-required
guest sudo/root password for every installed guest; `status` reports the
startup password and each guest's sudo mode. `tx password sudo` also turns
passwords on for its guest, because setting sudo's password only counts when
sudo asks for it.

New startup-password records use Argon2id v2 (PHC format) in the mode-0600
Termux config file. Existing salted SHA-256 records remain supported until
migration. Run `tx auth migrate` to verify the legacy password, prepare Argon2
and the updated verifier hook in every installed managed guest, then atomically
replace the host record. If any guest cannot be prepared, the legacy record is
preserved. `tx auth startup` verifies the password and automatically upgrades a
legacy record only when all installed guests are already ready. `tx password
startup` creates or replaces a v2 record after guest readiness is confirmed.
During `tx install`, the startup-password phase writes a v2 record when Argon2
and the verifier hook are already present in every installed managed guest;
otherwise it writes a legacy record that `tx auth startup` or `tx auth migrate`
upgrades once the guests are ready. Startup passwords are limited to 1024 bytes.
Guest hooks verify the bound record; they never write the host verifier. Host
and guest prompts disable terminal echo before displaying the password prompt;
cancellation and rejected over-limit input restore terminal settings.
`su -` uses the same password as that guest user's sudo account.

The startup check is a convenience gate, not a security boundary. The Termux app
owner can access guest files and can bypass shell startup files, including by
entering PRoot root mode or starting a non-interactive command.

The 15 named recipes follow this stable order: Debian (`debian`/`db`), Ubuntu (`ubuntu`/`ub`), Kali (`kali`), Alpine (`alpine`/`alp`), Arch Linux (`archlinux`/`archx`), Fedora (`fedora`/`fed`), openSUSE (`opensuse`/`suse`), Void (`void`/`vsh`), Artix (`artix`/`art`), Chimera (`chimera`/`chim`), Deepin (`deepin`/`deep`), Manjaro (`manjaro`/`manj`), Pardus (`pardus`/`par`), Rocky Linux (`rockylinux`/`rock`), and Adelie (`adelie`/`adel`). Kali uses the official `kalilinux/kali-rolling` OCI image because Termux's packaged PRoot-Distro does not include a Kali alias. The image is a weekly rolling snapshot; Ternux installs a curated command-line security set by default, while larger Kali metapackages remain an explicit user choice. **The owner-confirmed v2 desktop baseline is Debian, Ubuntu, Kali Linux, and Alpine.** The evidence depth differs: clean-container Firefox CI covers Debian, Ubuntu, and Alpine; the installed Kali guest passed the specific reference-device checks recorded in the [device verification record](audit/DEVICE-VERIFICATION.md#2026-11-15-kali-reference-device-desktop-qualification). That does not establish a clean Kali install or qualify other devices. The owner reports physical keyboard input switching in all installed distros; a focused live Alpine Xfce Terminal check on 2026-11-16 also switched Avro with synthetic Ctrl+Space. The live checks do not qualify every application. The other eleven named recipes are outside the v2 support promise. Use the checklist for interactive multi-select; for automation, pass comma-separated aliases to `--distros`. Each desktop profile gets independent state and a tagged Termux:X11 display. Separate Android windows require the [Termux:X11 nightly app](https://github.com/termux/termux-x11/releases/tag/nightly); older apps fall back to one shared window and cannot reliably switch between concurrently running guests. `xgo` lists installed guests and identifies shell-only images. The distro picker uses the same keyboard checklist as optional apps: Up/Down or `j`/`k` moves, Space or a number toggles, Enter confirms, and `q` keeps the current default profile. Multiple guests are selected in one pass; a numbered comma list is available when raw-key input is unavailable. Before changes, the installer shows the chosen guest, backend, user, workloads, and storage estimate for confirmation. If an optional workload fails after the base desktop verifies, the guest remains marked ready, the UI reports a warning, and `tx install --resume` retries the unfinished phase while the command returns nonzero.

### `tx distro`

Bare `tx distro` prints the management overview and the supported operations.
`tx distro list` shows the complete managed desktop catalog in install order,
including short name, default X11 display, package family, recommended graphics
route, and whether each profile is installed and verified. Generic OCI guests
appear in a separate section because they do not receive a desktop recipe.

Use the installed `tx` command as the short interface; `ternux` remains available for compatibility. `tx distro search QUERY` searches PRoot-Distro OCI images. `tx distro shell NAME` opens the configured regular user for Ternux profiles (generic images keep their image default); `tx distro exec NAME -- COMMAND` works with any installed guest. Add `--no-shared-storage` before `--` to run one command without any Android storage bind, regardless of the saved `tx storage` policy. Root remains explicit through the distro root shortcuts such as `alproot`. Use `tx distro image-install IMAGE[:TAG] [NAME]` to install a generic OCI image; such an image is shell-ready. Remove a registered Ternux guest with `tx distro uninstall NAME [--yes]`; the command refuses unregistered PRoot guests and clears the OCI registry entry after removal. Named aliases map to APT (Debian, Ubuntu, Kali, Deepin, Pardus), APK (Alpine, Adelie, Chimera), pacman (Arch Linux, Artix, Manjaro), DNF (Fedora, Rocky Linux), Zypper (openSUSE), or XBPS (Void). Arbitrary OCI images are shell-ready but do not receive a desktop automatically. Optional workload support is recipe-specific: APT guests support the APT catalog, while Alpine currently supports Blender through APK. The integrated ADT Android SDK build-tools binaries use the glibc runtime and are not supported on Alpine/musl. Desktop management is `tx start [NAME ...]`, `tx stop [NAME|--all]`, `tx restart NAME`, and `tx status [NAME]`; bare `tx status` reports every installed managed desktop guest, while a name narrows it to one. Bare `tx start` selects Debian when installed. Pass multiple full or short names to start several desktops sequentially, for example `tx start debian ubuntu kali alpine` or `tx start ub db kali alp`. A failed guest does not prevent later requested guests from starting; the command returns nonzero and reports each result. With `--json`, multi-start returns one JSON object with the requested guests and per-guest outcomes. The [Termux:X11 nightly app](https://github.com/termux/termux-x11/releases/tag/nightly) is required for separate tagged windows and reliable switching among concurrently running desktops. Interactive `tx stop` lists every running guest and display, then accepts one or more indexes, short names, or full names separated by spaces or commas; enter `0` to cancel. `tx stop --all` stops all Ternux desktop sessions. Explicit `tx stop db`, `tx stop ub`, `tx stop kali`, and `tx stop alp` target only the named guest. Debian, Ubuntu, and Alpine are device-qualified v2 profiles on the documented reference device; Alpine has a documented keyboard-event limitation. The remaining 12 profiles lack physical-device qualification. Short shells: `db`/`dbr`/`dbroot` Debian, `ub`/`ubr`/`ubroot` Ubuntu, `kali` for a Kali user shell and `kalir`/`kaliroot` for root, `alp`/`alpr`/`alproot` Alpine, `archx`/`archroot` Arch, `fed`/`fedr` Fedora, `suse`/`suser` openSUSE, and `vsh`/`vroot` Void. The previous `ubroot` and `alproot` root aliases remain available.

With no workload flags, an interactive install opens the categorized checklist.
Use Up/Down or `j`/`k` to move, Space or an item's number to select multiple
items, Enter to review the plan, and `q` for the base desktop. Individual
managed extension choices include llama.cpp CPU + Vulkan, the Stable Diffusion
CPU + Vulkan preview, and experimental SM8735/V73 HTP. The `--with-llm` flag
remains a separate llama.cpp source build. The suggestion uses the detected GPU
route and reports RAM and free storage limits. `--yes` skips the chooser and
keeps the base profile.

### `tx start`

Start the Xfce4 desktop session in its own detached session so it survives the launching shell closing. The command returns only after Termux:X11 and the XFCE session, window manager, and desktop are ready, then brings the Termux:X11 app to the foreground. New profile defaults reserve `:0` for the future native Termux workspace, then assign Debian `:1`, Ubuntu `:2`, Kali `:3`, Alpine `:4`, and the remaining named profiles `:5` through `:15`. Existing profiles keep their saved display IDs until an explicit migration; use `tx displays` and its state-bound migration before starting a newly added profile if an old assignment overlaps. Startup refuses an occupied socket or matching Termux:X11 server and never removes an unproven socket. Re-running it focuses the existing desktop instead of starting a duplicate, including when its supervisor marker is missing but the live XFCE session remains. If startup fails, it returns an error and points to `~/.local/share/ternux/session/desktop.log`. Use `tx status` or `tx logs desktop tail` to inspect the session. Each guest has its own launcher under `~/.local/share/ternux/distros/NAME/launcher.sh`; legacy `~/x.sh` launchers are migrated on use and then removed. After a CLI update, the selected launcher is refreshed when needed. The launcher:
1. Cleans up any previous session
2. Starts PulseAudio with TCP bridge
3. Launches Termux:X11 display
4. Starts the VirGL server if needed
5. Enters the selected PRoot guest and starts Xfce4

```bash
tx start                         # saved guest profile
tx start ubuntu                  # explicitly start Ubuntu
tx start debian ubuntu kali alpine # start all four sequentially
tx start ub db kali alp            # same, using short names
```

### `tx stop`

Interactive stop lists running guests and displays, then lets you choose one or
more by number or name. Separate choices with spaces or commas; enter `0` to
cancel. Use `--all` to close every managed Ternux desktop, including the
native one (`:0`) if `tx gui` has it open. Each stop targets only that
guest's launcher and tagged X11 window.

```bash
tx stop                      # choose one/many running sessions
tx stop --all               # stop every managed desktop, guest and native
tx stop db                   # stop Debian only
tx stop ub                   # stop Ubuntu only
tx stop alp                  # stop Alpine only
tx stop native                # stop the native desktop (:0) -- same as tx gui stop
```

The stop operation signals only the selected guest's verified launcher process
group and removes that guest's state markers. Other displays and shared audio
services remain available. `tx stop native` is identical to `tx gui stop`
(see `tx gui` above) -- it's offered here too because `tx stop`/`tx stop
--all` are the commands that already manage every other desktop session, and
the native one deserves the same treatment rather than needing a separate
command to remember. If a guest desktop is currently running, `tx stop
native`/`tx gui stop` leave the VirGL render server running rather than
stopping it, since a VirGL-backed guest launcher binds that same shared
server with no reference count of its own -- killing it would disrupt the
guest even though only the native session was asked to stop. `--json`
reports this as `"native_virgl":"skipped_shared_with_guest"` (alongside
`"stopped"`/`"not_running"` otherwise, and boolean `gui_stopped`/
`native_xfce_stopped`/`native_x11_stopped`). If a native-desktop piece has
no tracked pidfile at all -- started by a ternux version from before this
tracking existed, or a termux-x11/XFCE process Android kept alive after its
parent session already died -- `tx gui stop`/`tx stop native` still find and
stop it by matching its process pattern on the host side (the same
assumption `tx gui` already relies on to detect "is a native desktop
already up": a guest's own window manager/X server runs inside its own
PRoot/network namespace and never shows up in a plain host process list).

### `tx restart`

Restart the desktop session (stop + 1 second delay + start).

```bash
tx restart
tx restart ubuntu
```

### `tx doctor`

Run categorized diagnostics. Each check is reported as `ok`, `warn`, `fail` or
`info` with a fix hint. A bare command checks host/system state, every installed
managed guest, graphics and Debian extension health. Pass one guest name or
short name to scope guest and graphics checks, or pass `gpu` to run graphics
checks only.

| Category | Checks |
|---|---|
| `system` | architecture, storage, memory, battery temperature, state directory |
| `host` | proot-distro, installed guests, Termux:X11, PulseAudio, curl, Android child-process setting |
| `guest` | OS and architecture, glibc when available, sudo, desktop commands, package database, free space for each installed managed guest |
| `graphics` / `gpu` | Vulkan, GPU, per-guest backend, KGSL node, Turnip layout, renderer, launcher, VirGL |
| `extensions` | Debian extension packages, versions, runtime libraries and launcher files |

Guest checks run through a read-only probe in each guest. An unreachable guest
is reported as `info`, not as a fault. `gpu` is an alias for the `graphics`
category; `tx doctor db gpu` narrows it to Debian.

```bash
tx doctor [CATEGORY|DISTRO ...] [--quick] [--strict] [--json]
tx doc gpu
tx doctor kali
tx doctor db gpu
```

| Option | Effect |
|---|---|
| `CATEGORY` | run one or more categories, for example `tx doctor extensions` |
| `DISTRO` | inspect one guest by full name or short name, e.g. `kali`, `db`, or `ub` |
| `gpu` | run GPU and graphics checks only |
| `--quick` | skip guest login probes |
| `--strict` | exit `1` when a warning exists and `2` when a check fails; the default exit status stays `0` |
| `--json` | machine-readable output with one check row per guest |

**JSON output example** (abridged; `schema_version` 2 keeps the original
`issues` and `recommended_actions` arrays and adds `summary` and `checks`):
```json
{
  "command": "doctor",
  "status": "warning",
  "gpu": "Adreno (730)",
  "backend": "zink",
  "renderer": "zink Vulkan (Adreno ... (MESA_TURNIP))",
  "vulkan": "yes",
  "schema_version": 2,
  "summary": {"ok": 30, "warn": 1, "fail": 0, "info": 3},
  "checks": [
    {"id": "ext_llama-vulkan", "category": "extensions", "status": "ok",
     "title": "llama-vulkan: ternux-llama-vulkan-linux-arm64-b11582",
     "detail": "", "fix": ""}
  ],
  "issues": ["phantom_process_killer_enabled"],
  "recommended_actions": ["Review Android process restrictions and other Signal 9 causes (see docs)"]
}
```

### `tx repair`

Inspect and repair common issues in 6 steps:
1. Repair a broken curl/OpenSSL toolchain
2. Install a missing `termux-x11-nightly` host package
3. Validate/apply the configured GPU backend, reinstall missing validated
   Turnip targets when needed, and align the launcher with that backend
4. Regenerate a still-missing or syntactically broken launcher
5. Clear a populated Mesa shader cache
6. Add a missing PulseAudio TCP bridge

A successful health check is not counted as a performed repair. A partial
failure returns non-zero; restart the desktop and verify the renderer after a
backend or launcher repair.

```bash
ternux repair
```

### `tx verify`

Verify installation completeness for the active guest, or select a guest by
full name or its short command. Without an active guest, verification uses the
saved installed profile, then Debian, then another installed Ternux profile. It
checks host binaries, the selected launcher, guest services, and GPU driver
files. A failed verification returns a nonzero exit status in both human and
`--json` modes.

```bash
ternux verify [DISTRO] [--json]
tx verify db --json
tx verify ub --json
tx verify alp --json
```

### `tx benchmark`

Run GPU benchmarks inside the Debian container (requires active desktop).

```bash
ternux benchmark [--json]
```

Benchmarks:
- **glmark2** — OpenGL 2.0 performance score
- **vkmark** — Vulkan performance score
- **Renderer inspection** — identifies Zink/Turnip, VirGL/virpipe, or software
  rendering; a VirGL name alone does not prove a hardware-backed path

### `tx profile`

Device hardware profiling and management.

```bash
ternux profile <subcommand> [name]
```

| Subcommand | Description |
|------------|-------------|
| `show` | Display current device profile |
| `save [name]` | Save current profile (default: `default`) |
| `load [name]` | Load and display a saved profile |
| `list` | List all saved profiles |
| `compare [a] [b]` | Compare two profiles (b defaults to `current`) |

**JSON output** (`tx profile --json`):
```json
{
  "command": "profile",
  "status": "complete",
  "android_version": "14",
  "architecture": "aarch64",
  "gpu": "Adreno (730)",
  "backend": "zink",
  "vulkan": "yes (Adreno)"
}
```

### `tx backend`

GPU backend management.

```bash
ternux backend <subcommand> [backend]
```

| Subcommand | Description |
|------------|-------------|
| `show` | Display current backend configuration |
| `set auto\|zink\|virgl` | Change GPU backend |
| `detect` | Auto-detect the correct backend |
| `update` | Reinstall Ternux's checksum-validated Debian Turnip driver for the configured Zink route; restart the desktop afterward. It does not update Android's vendor driver. |

**JSON output** (`tx backend --json`):
```json
{
  "command": "backend",
  "status": "ok",
  "gpu": "Adreno (730)",
  "backend": "zink",
  "renderer": "zink Vulkan (Adreno ... (MESA_TURNIP))",
  "vulkan": "yes (Adreno)",
  "available_backends": "zink,virgl"
}
```

### `tx gpu`

Manage the guest GPU userspace driver. `update` refreshes Ternux's pinned,
SHA-256-validated Debian Turnip driver on the Zink route; restart the desktop
afterward. It does not update Android's vendor/kernel driver. On VirGL, `update`
reports that no guest Turnip driver is used.

```bash
ternux gpu show
ternux gpu update
ternux gpu update --json
```

`tx backend update` remains an equivalent command.

### `tx info`

Show Android SDK, device and CPU details, total and available memory, free
storage, load average when Android exposes it, GPU/backend, active OpenGL
renderer, Vulkan state, and whether the phantom process setting is readable.
`Renderer: not running` means Termux:X11 is stopped; `unknown` means neither
the guest query nor the host `glxinfo` fallback (used when no guest is live
but the native desktop is running) returned a name. Graphics
state reports `DISPLAY_STOPPED` while no desktop display is active. On Android
builds that deny Termux access to the Settings provider, the phantom setting is
reported as unreadable rather than implying that it is enabled or disabled. A
Companions section reports whether the Termux:API, Termux:Boot and
Termux:Styling companion apps are installed, plus whether the `termux-api`
package (the `termux-camera-photo`/`termux-microphone-record` CLI tools) and
the `termux-x11` package are installed -- an app being installed does not
imply its matching Termux package is. The apps are looked up first by their data
directory, which Termux may see because they share its user ID, and then in
Android's package list. When Android gives no usable answer the app is listed as
"could not be checked" (`unknown` in JSON), not as missing.

The checks run side by side. The two graphics probes start a program inside the
guest and take the longest, so their answer is kept for a day and used again as
long as the guest's packages, its GPU route, the Android build and the display
server are the same. `tx info --refresh` repeats them. Use `tx status [DISTRO]` for the live
desktop lifecycle and `tx doctor --quick` for host readiness.

GPU detection uses Android graphics properties and available kernel interfaces.
Adreno devices with KGSL use Zink/Turnip only for profiles with pinned Mesa
assets: Debian, Ubuntu, Kali, Alpine, Arch Linux, Fedora, openSUSE, Void and
Deepin. Kali Rolling uses the pinned Debian Testing Mesa overlay. On
2026-11-15, Vulkan enumeration and Zink GLX were observed on all four installed
guests (Debian :1, Ubuntu :2, Kali :3, Alpine :4). Full profile qualification
remains limited to Debian, Ubuntu and Alpine. Other profiles and GPU families
select VirGL; when VirGL cannot render, the launcher selects llvmpipe as the
last software route.
The selected backend is configuration, not proof that the desktop is currently
using hardware acceleration: check the active renderer and `Graphics state`.

```bash
tx info [--refresh] [--json]
```

### `tx state`

Show completed installer phases, saved user/distro/locale configuration,
installed managed profiles with their display IDs and setup state, plus recent
benchmark and repair history. JSON output includes `installed_profiles`.

```bash
ternux state [--json]
```

### `terfetch`

`terfetch` is a standalone system summary installed on the Termux host and in
each managed guest. Ternux suppresses Termux's stock login banner with the
supported `~/.hushlogin` switch; interactive Bash and Zsh shells then show
Terfetch instead. Alpine's Ash login shell uses its profile hook. The native
Termux host always shows the Android logo, with a centered `Presented by
@soobujmiah` credit below the logo and system facts. PRoot guests still use a
stable official ASCII logo for their own distro from Terfetch's built-in
catalog, including the managed distro profiles. Their creator credit is
centered below the logo and facts. Daily-use host commands or guest and
distro package-manager commands appear as a separate colorful footer below
the credit. The logo and facts stay side by side: the logo uses about
one-third of the terminal width and facts use the rest. Each fact stays on
one row. Terfetch hides a fact when its complete label and value do not fit,
then shows it again after a wider resize and the next prompt refresh. On a
terminal too narrow even for the logo's compact bracket tag, Terfetch
switches to a 3-line stacked summary instead: the bracket tag is always
shown in full (never truncated to one letter), followed by one line of
packed facts and one command. Values are never wrapped or shortened. Terfetch does
not require Fastfetch at runtime. It reports environment, architecture, user,
locale, init, privilege level, package manager and count, kernel, uptime, shell,
terminal, CPU/GPU model, memory and storage, plus device and display details
when available. A terminal shell shows it once at startup; the exported guard
prevents child interactive shells and terminal integrations from showing it
again. Use `TERFETCH_NO_AUTORUN=1` to hide the automatic summary in one shell.
Run `terfetch` whenever you want to display it again, or `terfetch --json` for structured output, or `terfetch --help` for its
standalone options. The implementation lives in `share/terfetch/` so it can be
extracted into its own repository later.

```bash
terfetch
terfetch --json
```

### `tx status`

With no guest name, report every installed managed desktop guest in a single
workspace overview. Pass a full or short guest name for one session. `running`
requires the guest to complete a bounded X11 query; a stale socket and surviving
process names do not qualify. `pulseaudio` reports whether the host daemon process exists, while
`pulseaudio_ready` independently verifies the configured loopback TCP route
used by Debian applications.

```bash
tx status [--json]
tx status kali --json
```

A one-guest JSON object includes `lifecycle`, `x11_running`, `pulseaudio`,
`pulseaudio_ready`, `virgl`, `launcher`, `display`, `desktop_log`, and
`desktop_pid`. A bare multi-guest query returns `guest_count` and a `guests`
array with those per-guest objects.

### `tx logs`

View and manage installer, host, and per-guest desktop log files. `list` shows
their paths and sizes; `desktop show` and `desktop tail` select the active or
last saved guest. Add a distro name to inspect one guest directly, for example
`tx logs desktop show kali`.

```bash
ternux logs <subcommand> [n]
```

| Subcommand | Description |
|------------|-------------|
| `show [n]` | Show last n log lines (default: 50) |
| `tail` | Follow log output in real time |
| `clear` | Clear the log file |
| `list` | List available log files |

### `tx extension`

List, install, repair, or remove optional release-based Linux ARM64 extensions.
The host CLI delegates these operations to the selected Debian guest.

```bash
ternux extension list
ternux extension install llama-vulkan
ternux extension install stable-diffusion
ternux extension install llama-htp-experimental
ternux extension repair stable-diffusion
ternux extension remove stable-diffusion
```

`llama-vulkan` is the CPU + Vulkan prerelease. `stable-diffusion` installs a pinned `sd-cli` preview; Adreno Vulkan generation has a bounded device test, while CPU image quality is unqualified. Model weights remain user-provided. Repair checksum-verifies and atomically replaces a recognized install, restoring the prior copy if replacement fails. Remove deletes only the recognized managed extension directory and leaves model weights alone. `llama-htp-experimental` is an
experimental SM8735/V73 route with known configuration limits; it is not a
supported release feature and has no automatic CPU/GPU fallback. See the
[CPU/Vulkan guide](https://github.com/soobujmiah/ternux/blob/main/guides/llama-vulkan-extension.md)
[Stable Diffusion guide](https://github.com/soobujmiah/ternux/blob/main/guides/stable-diffusion-vulkan-extension.md), and [HTP guide](https://github.com/soobujmiah/ternux/blob/main/guides/llama-htp-experimental.md).

### `tx update`

Update the CLI using its install source. APT-managed installations check and update through APT; other installations self-update from GitHub.

```bash
ternux update [check]
```

| Subcommand | Description |
|------------|-------------|
| *(none)* | Update from the configured APT repository when package-managed; otherwise fetch and install the latest GitHub version |
| `check` | Check for updates without installing; APT-managed installs use the configured package candidate |

### `tx uninstall`

Scoped removal of ternux components. With no action, an interactive menu is
shown. In a non-interactive shell, name the action explicitly.

```bash
ternux uninstall [session|launcher|state|container|host-cli|all] [--yes]
```

Options menu:
- 1 / `session` — stop the desktop and remove stale sockets
- 2 / `launcher` — remove `~/x.sh`, marked shell-alias blocks, and Terfetch startup hooks
- 3 / `state` — remove Ternux state, logs and stopped manager socket data (not the containers)
- 4 / `container` — delete the Debian container and everything inside it
- 5 / `all` — remove Ternux components, including host CLI and its update backups
- 6 / `host-cli` — remove only the Termux-side Ternux CLI
- 0 — cancel

`all` removes Ternux launcher and shell startup blocks, registered Ternux guest
containers, Termux packages recorded as newly installed by Ternux, Ternux state,
owned caches, the host CLI, and its update backups. It preserves Termux itself,
packages that were already installed before Ternux, unregistered PRoot guests
and non-empty capture folders. Existing installations without a package
ownership ledger keep their Termux packages because their ownership cannot be
proved. It does not revoke storage access, reset mirrors, or revert the Termux
PulseAudio configuration. Container deletion requires confirmation. `--yes` is
intended only for a caller that deliberately accepts irreversible data loss.
The separate `state` and `host-cli` actions retain the ownership ledger so a
later `all` run can still remove packages Ternux installed.

## Passwords and interactive shell startup

The installer asks for one shared startup password and a separate sudo/root
password for each selected guest. Each guest password is applied to its sudo
user and root account; `sudo` requires authentication and `su -` uses that same
guest password. The shared startup password is checked by interactive native Termux
shells and every managed guest's configured Bash, Zsh, or Alpine shell profile.
Change it with `tx password startup`; change the selected guest's sudo/root
password together with `tx password sudo`. `passwd` inside the guest changes
only that user's account password. The startup
password is stored as a salted digest in `~/.config/ternux/startup-password`.
This shell prompt is a convenience gate: PRoot root entry and alternate shells
can bypass it, and it does not protect private files from the Termux app owner.

## Shell completion

Bash completion is available in `share/ternux-completion.bash`:

```bash
source share/ternux-completion.bash
```

This provides tab-completion for all commands, subcommands, flags,
and saved profile names.

## Environment variables

Every variable below is read at startup; command-line flags always win.

| Variable | Used by | Effect |
|---|---|---|
| `TERNUX_UI` | `install` | Renderer selection: `auto`, `dashboard`, `plain`, `off` |
| `TERNUX_NO_ANIM` | `install` | `1` freezes the spinner and colour cycling |
| `TERNUX_YES` | `install` | `1` accepts the documented defaults without prompting |
| `TERNUX_QUIET` | all | Suppresses shared informational messages |
| `TERNUX_JSON` | documented commands | Requests structured output |
| `TERNUX_VERBOSE` | all | Enables debug messages where a command provides them |
| `TERNUX_USER` | all | Debian account the CLI targets; normally read from saved state |
| `TERNUX_STATE_DIR` | all | Phase state and saved choices (default `~/.local/share/ternux`) |
| `TERNUX_LOG_DIR` | all | Log directory (default `$TMPDIR/ternux`) |

Full descriptions: [Configuration → Installer output](CONFIGURATION.html#installer-output).

---

## Architecture

```
bin/ternux          ← Thin command/flag dispatcher
lib/core.sh         ← Shared I/O, JSON builder, state, logging
lib/help.sh         ← Central help system
lib/detect.sh       ← Device detection (GPU, Vulkan, Android, etc.)
lib/desktop.sh      ← Desktop lifecycle (start, stop, restart)
lib/doctor.sh       ← Diagnostics + verification
lib/info.sh         ← System information
lib/backend.sh      ← GPU backend management
lib/profile.sh      ← Device profiling
lib/benchmark.sh    ← GPU benchmarks and renderer classification
lib/repair.sh       ← Repair engine using validated phase implementations
lib/logs.sh         ← Log management
lib/update.sh       ← Self-update
lib/state.sh        ← Installation state
lib/uninstall.sh    ← Scoped, confirmed component removal
lib/phases.sh       ← 11-phase installation implementation
lib/ui.sh           ← Installer renderer: dashboard, plain frame, log stream
```

Adding a new command:
1. Create `lib/<name>.sh` with a `tnx_cmd_<name>()` function
2. Add help in `lib/help.sh` with `tnx_help_<name>()`
3. Done — auto-discovered by the dispatcher

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · GPL-3.0-or-later*
