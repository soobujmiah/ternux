# =============================================================================
#  ternux — help system and command registry
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

# shellcheck source=lib/core.sh
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"

# ---------------------------------------------------------------------------
# Help text registry: each command provides its own sub-function.
# Adding a new command = add a tnx_cmd_<name> function + tnx_help_<name>().
# ---------------------------------------------------------------------------

tnx_help() {
  local cmd="${1:-}"

  if [ -n "$cmd" ]; then
    if declare -F "tnx_help_${cmd}" >/dev/null 2>&1; then
      "tnx_help_${cmd}"
    else
      echo "No help available for '${cmd}'."
      echo "Run 'tx --help' for command list."
    fi
    return 0
  fi

  tnx_print_centered 'Ternux — Command Reference' "$TNX_CG"
  tnx_print_centered "v${TERNUX_VERSION} · ${TERNUX_REPO}" "$TNX_CD"
  tnx_print_centered "New here? Run 'tx guides' for a friendlier quick start." "$TNX_CD"
  printf '\n%sUsage:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col 'tx' '<command> [options] [subcommand]' "$TNX_CC"

  printf '\n%sComplete command tree:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_centered '(use "tx COMMAND -h" for flags and details)' "$TNX_CD"
  _tnx_help_tree_heading 'Set up'
  tnx_help_tree_row install '[--distro NAME|--distros LIST|--resume|--yes|--native-apps LIST|--all|--with-*]'
  tnx_help_tree_row distro '[list|search|find|install|uninstall|remove|image-install|shell|root|exec]'
  tnx_help_tree_row app '[list|install NAME ...|remove NAME] · programs for the native Termux desktop'
  tnx_help_tree_row workload '[list] · optional software a new guest can be installed with'
  tnx_help_tree_row extension '[list|ls|install NAME|repair NAME|remove NAME|uninstall NAME]'
  tnx_help_tree_row storage '[status|list|grant DIRECTORY|revoke DIRECTORY|allow-all|deny-all|scoped-only|policy MODE]'
  tnx_help_tree_row blender '[status|eevee-path|mcp-install] · guest Blender EEVEE GPU path and Blender GPU MCP'
  tnx_help_tree_row auth '[startup|migrate]'
  tnx_help_tree_row password '[startup|sudo|on|off|status]'
  tnx_print_two_col mic 'Request Android microphone permission'
  tnx_print_two_col cam 'Request Android camera permission'
  tnx_print_two_col update '[run|check]'
  tnx_help_tree_row uninstall '[session|launcher|state|container|host-cli|all] [--yes]'

  _tnx_help_tree_heading 'Desktops and guests'
  tnx_print_two_col start '[DISTRO ...]'
  tnx_print_two_col stop '[DISTRO ...|--all]'
  tnx_print_two_col restart '[DISTRO]'
  tnx_print_two_col status '[DISTRO]'
  tnx_help_tree_row guest '[list|install|start|stop|restart|uninstall] NAME · also for programs: plan ID, retry key, --background'
  tnx_print_two_col guests 'Installed guests with their state and display'
  tnx_help_tree_row displays '· display of every guest, conflicts and migration preview'
  tnx_help_tree_row migrate '[--apply PLAN_ID|--recover] · move saved displays to their planned numbers'
  tnx_help_tree_row job '[status|cancel] JOB_ID · a guest operation started with --background'

  _tnx_help_tree_heading 'One manager, four ways in'
  tnx_help_tree_row tui '· terminal UI (works over SSH)'
  tnx_help_tree_row gui '[stop] · native GTK window on the Termux desktop'
  tnx_help_tree_row web '[--no-open] · browser Control Center (local web UI, 127.0.0.1 only)'
  tnx_help_tree_row control '[--no-open] · older name for `tx web`, still supported'

  _tnx_help_tree_heading 'Check and repair'
  tnx_help_tree_row info '[--refresh] · Android, device, graphics and companion apps'
  tnx_help_tree_row doctor '[CATEGORY|DISTRO ...|--quick|--strict]'
  tnx_print_two_col repair 'Apply safe repairs for detected host or guest problems'
  tnx_print_two_col verify '[DISTRO]'
  tnx_print_two_col benchmark '[--json]'
  tnx_print_two_col state '[--json]'
  tnx_print_two_col profile '[show|save|load|list|compare]'
  tnx_help_tree_row logs '[show|tail|view [FILE]|clear|list|desktop [show|tail]|session [show|tail]]'

  _tnx_help_tree_heading 'Graphics and look'
  tnx_help_tree_row backend '[show|set|detect|update]'
  tnx_help_tree_row gpu '[show|update]'
  tnx_help_tree_row wallpaper '[list|current|set NAME|refresh] [DISTRO]'
  tnx_help_tree_row theme '[show|list|set Green] [DISTRO]'

  _tnx_help_tree_heading 'Automate and connect'
  tnx_help_tree_row backup '[list|create|restore --apply HASH|recover|remove ID]'
  tnx_help_tree_row schedule '[list|preview|create|update|enable|disable|run|cancel|history|remove|scripts [approve|revoke]]'
  tnx_help_tree_row cron '[status|enable|disable] · the ready-made daily backup job'
  tnx_help_tree_row ssh '[status|start|stop|enroll --key KEY]'
  tnx_help_tree_row adb '· read-only ADB state'
  tnx_help_tree_row service '[status|start|stop|restart|serve] · optional local API service; start and stop of a desktop are tx start and tx stop'
  tnx_help_tree_row boot '[status|enable|disable] · start that service after a reboot'
  tnx_print_two_col capabilities 'Every operation of the common API and who may call it'
  tnx_print_two_col guides '[alias: guide]'
  tnx_print_two_col manager 'Older spelling: `tx manager COMMAND` is `tx COMMAND`; `tx manager -h` lists every operation'

  printf '\n%sCommand aliases:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col 'Command names' 'guide → guides · ext → extension · doc → doctor · apps → app · mng/manage → manager' "$TNX_CD"
  tnx_print_two_col 'Distro names' 'db → debian · ub → ubuntu · alp → alpine · archx → archlinux · fed → fedora · suse → opensuse · vsh → void · art → artix · chim → chimera · deep → deepin · manj → manjaro · par → pardus · rock → rockylinux · adel → adelie' "$TNX_CD"
  tnx_print_two_col 'Guest shells' 'db/dbr/dbroot · ub/ubr/ubroot · kali/kalir/kaliroot · alp/alpr/alproot' "$TNX_CD"
  tnx_print_two_col 'Other shells' 'archx/archroot · fed/fedr · suse/suser · vsh/vroot' "$TNX_CD"
  tnx_print_two_col 'Full catalog' 'tx distro list'
  tnx_print_two_col 'Ternux host tools' 'xgo (choose desktops) · killx (stop desktop sessions) · sysmon (CPU/memory/GPU)'
  tnx_print_two_col 'Guest utility' 'clean-mesa (clear the selected guest Mesa shader cache)'
  tnx_print_two_col 'Standalone summary' 'terfetch [--json|--version|--help]'

  printf '\n%sGlobal options:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col '--help, -h' 'Show help for any command' "$TNX_CC"
  tnx_print_two_col '--version, -V' 'Show version information' "$TNX_CC"
  tnx_print_two_col '--json' 'Machine-readable JSON output' "$TNX_CC"
  tnx_print_two_col '--verbose' 'Show detailed debug output' "$TNX_CC"
  tnx_print_two_col '--quiet' 'Suppress non-critical messages' "$TNX_CC"

  printf '\n%sExamples:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col 'tx doctor --json' 'Machine-readable diagnostics' "$TNX_CC"
  tnx_print_two_col 'tx start db ub kali alp' 'Launch several guest desktops' "$TNX_CC"
  tnx_print_two_col 'tx guest install kali' 'Add another guest' "$TNX_CC"
  tnx_print_two_col 'tx app install gimp' 'Add a program to the Termux desktop' "$TNX_CC"
  tnx_print_two_col 'tx backup create' 'Save the Ternux configuration' "$TNX_CC"
  tnx_print_two_col 'db / dbr / dbroot' 'Open Debian user or root shell' "$TNX_CC"
  tnx_print_two_col 'ub / ubr / ubroot' 'Open Ubuntu user or root shell' "$TNX_CC"
  tnx_print_two_col 'tx backend set zink' 'Switch GPU backend' "$TNX_CC"
  printf '\n'
  tnx_print_centered "Run 'tx <command> -h' for detailed help." "$TNX_CD"
  tnx_print_centered "The compatibility command 'ternux' accepts the same commands, aliases and options." "$TNX_CD"
}

_tnx_help_tree_heading() { printf '\n  %s%s%s\n' "$TNX_CG" "$1" "$TNX_C0"; }

tnx_help_tree_row() {
  local right="${2:-}"
  right="${right//|/ | }"
  tnx_print_two_col "${1:-}" "$right"
}

tnx_help_gui() {
  cat <<'HELP'
Usage: tx gui
       tx gui stop

Open the native GTK Ternux Manager window on the Termux desktop (display :0).
This is the desktop app, not a web page -- for the browser interface use
`tx web` instead.

It manages installed guests (start, stop, restart, uninstall, and installing
one with the software and passwords you choose), the optional manager service and its Termux:Boot autostart, SSH,
configuration backups, scheduled jobs, the GPU backend, and diagnostics; the
Operations page holds every other manager operation, by group. Every action
goes through the same `tx` commands you can
run yourself, so nothing here can do more than the CLI already allows.

`tx gui stop` closes a window Ternux started and stops the native desktop
session it opened. If the native GUI dependencies are missing, `tx gui`
offers to install them on the spot. Window output is logged to
$PREFIX/tmp/ternux/gui.log.
HELP
}

tnx_help_tui() {
  cat <<'HELP'
Usage: tx tui

Open the Ternux Manager in the terminal. It is the same manager interface
`tx gui` (native GTK window) and `tx web` (browser Control Center) provide,
drawn with curses instead -- so it needs no X11 display and no browser, and
works over a plain SSH session.

Keys:
  up/down, j/k   move between entries (PageUp/PageDown: ten at a time)
  enter          run the highlighted action
  r              restart the highlighted guest
  u              uninstall the highlighted guest (asks first)
  space          mark an entry in a list that takes several
  c              cancel the operation that is running
  R              refresh now
  q              quit

It manages installed guests, the optional manager service and its
Termux:Boot autostart, SSH, configuration backups, scheduled jobs and
diagnostics. ALL OPERATIONS below them holds the rest, by group: press enter on
a group to open it. It asks for each value, shows the exact command before a
change, and shows the reply. Every action runs the same `tx` command you
could type yourself, so the terminal UI can never do more than the CLI
already allows; entries the manager does not expose to this client are shown
dimmed rather than hidden.

Needs Python 3 (`pkg install python`); curses ships with it.
HELP
}

tnx_help_web() {
  cat <<'HELP'
Usage: tx web [--no-open]
       (tx control is the older name for this command and still works)

Open the local Ternux Control Center in a browser. It binds only to 127.0.0.1
and uses a temporary session key. It starts, stops and restarts installed
desktop guests after showing a state-bound plan and asking for confirmation;
those jobs are journaled locally, and an interrupted one needs a status check
before retrying. Operations lists everything else `tx` can do except
starting and stopping the manager service, and asks before any change.
Press Ctrl-C in Termux to close it. Python 3 is optional and can be installed
with `pkg install python`.
Use --no-open to print the local URL without launching a browser.
HELP
}

tnx_help_control() { tnx_help_web; }

tnx_help_manager() {
  cat <<'HELP'
Every command is `tx COMMAND`. `tx manager COMMAND` is the spelling of earlier
releases and still works. This page lists the operations that `tx gui`, `tx tui`,
`tx web` and scripts share; add --json for one JSON document.

Usage: tx guests | displays | capabilities | adb | backup | ssh | cron | doctor
       tx service status
       tx backup create
       tx backup recover
       tx backup restore --apply sha256:MANIFEST_HASH
       tx backup remove BACKUP_ID
       tx ssh enroll --key "ssh-ed25519 PUBLIC_KEY [comment]"
       tx ssh start | stop
       tx cron enable|disable --job backup-create
       tx migrate --apply sha256:PLAN_ID | --recover
       tx service serve
       tx service start | stop | restart
       tx boot enable | disable | status
       tx guest start|stop|restart|uninstall NAME PLAN_ID [--idempotency-key KEY] [--background]
       tx guest install NAME [--workloads LIST|none] [--passwords-stdin] [--idempotency-key KEY] [--background]
       tx workload list
       tx job status|cancel JOB_ID
       tx schedule list
       tx schedule preview --schedule "CRON"
       tx schedule create --id ID --name NAME --operation OPERATION_ID --schedule "CRON" [--timezone TZ] [--enabled]
       tx schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]
       tx schedule enable|disable --id ID
       tx schedule run --id ID [--idempotency-key KEY]
       tx schedule cancel|history|remove --id ID
       tx schedule scripts [approve NAME sha256:DIGEST | revoke NAME]
       tx app list | install NAME ... | remove NAME [--idempotency-key KEY]
       tx info | state | benchmark | verify | update check
       tx repair | update run [--idempotency-key KEY]
       tx distro list | distro search TEXT
       tx distro image-install IMAGE [NAME] [--idempotency-key KEY]
       tx extension list
       tx extension install|repair|remove NAME [--idempotency-key KEY]
       tx backend show | backend detect | backend set NAME | gpu show
       tx backend update [--idempotency-key KEY]
       tx theme show | theme list | theme set NAME
       tx wallpaper list | wallpaper current | wallpaper refresh | wallpaper set NAME
       tx profile show | profile list | profile load NAME | profile compare NAME
       tx profile save NAME [--idempotency-key KEY]
       tx logs list | logs show | logs clear [--idempotency-key KEY]
       tx storage status | storage list
       tx storage grant|revoke /sdcard/DIRECTORY [--idempotency-key KEY]
       tx storage policy allow-all|deny-all|scoped-only [--idempotency-key KEY]
       tx blender status
       tx blender eevee-path [--idempotency-key KEY]
       tx blender mcp-install [--idempotency-key KEY]

Status, guest, display, and capability snapshots are read-only. Direct commands
work without the optional socket service. Migration apply is an explicit,
state-bound transaction that never starts or stops a desktop.

  tx service status --json   Manager availability and active desktop names
  tx guests --json           Installed guests, desktop profile and display
  tx displays --json         Current/target, conflicts, migration preview
  tx capabilities            List the operations implemented by this CLI core
  tx service serve           Run the optional read-only local API in foreground

Status, guest, and capability payloads use schema version 1.0.0; display
payloads use schema version 1.3.0 and include a read-only migration preview.
Apply only a ready plan copied from the current snapshot; stale plans and active,
occupied, malformed, mismatched, or non-stopped guests are refused. Recover an
interrupted migration journal with `migrate --recover`; interrupted backup
restore journals are recovered with `backup recover` and automatically checked
before a managed guest starts.

`backup` inventories allowlisted Ternux configuration only; `create` saves a
new archive; `restore --apply` requires the exact manifest hash from the current
backup listing and refuses to rewrite a running guest profile; `remove`
permanently deletes one backup archive by its exact ID (from the current
backup listing, not the manifest hash). `ssh` is
loopback-only when started by Ternux; `enroll` accepts a public key, never a
private key. `cron` supports only the fixed `backup-create` job, not arbitrary
commands. These operations are opt-in; none starts automatically.

A missing proot-distro command is reported as unavailable, not as an empty guest
list. Unknown operations and arguments are rejected. The capability list is
built from the same operation registry used by dispatch.
The service listens only on a private Termux Unix socket and exits on Ctrl-C.
It needs the optional Termux Python package (`pkg install python`). It does not
auto-start, expose a network port, or mutate guests.

`tx service start|stop|restart` supervises the optional managerd.py daemon
itself (crash auto-respawn, bounded restarts) -- distinct from `serve`, which
runs it once in the foreground. `tx boot enable|disable|status`
manages the paired Termux:Boot autostart script, so the daemon can optionally
start after a device reboot; it never starts the daemon immediately. The
generated script also starts cronie's `crond` on reboot if it is already
installed, so any scheduled job enabled through `cron enable`/`schedule
enable` keeps running after a reboot too -- it never installs cronie, only
starts it if present.

`tx guest start|stop|restart|uninstall NAME`, typed by a person, is `tx start`,
`tx stop`, `tx restart` and `tx distro uninstall`.
`tx guest start|stop|restart|uninstall NAME PLAN_ID` are the typed,
plan-bound guest-lifecycle operations (PLAN_ID comes from `tx guests
--json`; a stale plan is refused). An optional `--idempotency-key KEY` makes a
retried call safe to repeat without double-acting. `--background` (start/stop/
restart/install, not uninstall, since uninstall is a single bounded call) creates
a durable job and returns immediately; poll it with `tx job status
JOB_ID`, or end it with `tx job cancel JOB_ID`. A cancelled install
goes on from the same step when you install that guest again. A job whose
process was killed is reported as INTERRUPTED. `tx guest install NAME` installs a new Ternux-managed guest
by distro name, equivalent to `tx install --distro NAME --resume --yes`; it
takes no PLAN_ID (there is no prior guest state to go stale over) and is the
typed, job-backed entrypoint multi-minute installs need `--background` for.
`--workloads` takes the names from `tx workload list`. Without a
terminal to ask in, a new guest needs `--passwords-stdin`: two lines on standard
input, first the shell startup password (empty keeps the one you have), then
the sudo password of the new guest. Passwords are never taken as arguments.
`tx schedule list` reports every scheduled job, created either
through the legacy `cron enable|disable` path or the general `schedule`
commands below. `schedule create` defines a new named job against an
explicit allowlisted operation (`manager.backup.create`, `manager.doctor`,
`manager.update.check` or an approved script, `script:NAME.sh`); the schedule is a five-field cron expression and the timezone defaults to the
device's current zone. A job created without `--enabled` is a disabled
draft until explicitly enabled. `schedule update` changes name, schedule or
timezone on an existing job; it never changes which operation a job runs.
`schedule enable|disable` toggles a job's crontab trigger without deleting
its record; `schedule remove` deletes both the crontab trigger and the
record permanently. Every unrelated line already in your personal crontab
is preserved byte-for-byte across all of these.
`schedule run` runs a job now and `schedule history` lists its last 50 runs;
a run that finds the previous one still going is recorded as SKIPPED. At most
two jobs run at a time and a third waits up to 30 minutes. `schedule cancel`
ends a job's current run. `schedule preview` shows the next five times an
expression matches on this device, before you save it.

Your own scripts can be scheduled too. Put NAME.sh in
~/.config/ternux/job-scripts, list it with `schedule scripts`, read it, and
approve the digest shown there. Only that exact content runs: after any edit
the job is disabled until you approve the script again. A script runs with
everything your Termux user may do, a clean environment, no terminal, a six
hour limit, and never as root.

A command has one implementation and one JSON shape, whoever calls it. The GTK window (`tx gui`), the terminal UI (`tx tui`) and the
browser Control Center (`tx web`) offer every operation above through this
same registry, except that starting and stopping the manager service is not
open to the browser. A client names itself with TERNUX_MANAGER_CLIENT and is
refused an operation that `capabilities` does not list for it.
HELP
}

# The families whose reference is the page above, in short.
_tnx_help_family() {
  local line
  printf 'Usage: %s\n' "$1"; shift
  for line in "$@"; do printf '%s\n' "$line"; done
  printf '\nAll options and the rules behind them: tx manager -h\n'
}
tnx_help_guest() {
  _tnx_help_family 'tx guest [list | install NAME | start NAME | stop NAME | restart NAME | uninstall NAME]' \
    '       tx guest install NAME [--workloads LIST|none] [--passwords-stdin] [--idempotency-key KEY] [--background]' \
    '       tx guest start|stop|restart|uninstall NAME PLAN_ID [--idempotency-key KEY] [--background]' '' \
    'Install, run and remove Linux guests. The names come from `tx distro list`, the' \
    'software from `tx workload list`. The form with a plan ID (from `tx guests --json`)' \
    'is for programs: it is refused when the guest changed since it was read.'
}
tnx_help_guests() { tnx_help_guest; }
tnx_help_workload() { tnx_help_guest; }
tnx_help_job() {
  _tnx_help_family 'tx job status JOB_ID' '       tx job cancel JOB_ID' '' \
    'Follow or end a guest operation that was started with --background.'
}
tnx_help_app() {
  _tnx_help_family 'tx app [list | install NAME ... | remove NAME]' '' \
    'Programs for the native Termux desktop (`tx gui`): browsers, Synaptic, office,' \
    'graphics, media, editors. They are packages of the repositories Termux itself' \
    'maintains; no other source is added. Not every program exists for every CPU.' \
    'Software inside a guest is separate: use that guest'"'"'s own package manager.'
}
tnx_help_displays() {
  _tnx_help_family 'tx displays [--json]' '       tx migrate --apply sha256:PLAN_ID | --recover' '' \
    'Show which display each guest uses and, when a saved number is outdated, the' \
    'plan that moves it. Applying a plan changes saved numbers of stopped guests only.'
}
tnx_help_migrate() { tnx_help_displays; }
tnx_help_backup() {
  _tnx_help_family 'tx backup [list | create | recover | remove BACKUP_ID]' \
    '       tx backup restore --apply sha256:MANIFEST_HASH [--idempotency-key KEY]' '' \
    'Save and restore the Ternux configuration. Guest files, passwords and keys are' \
    'not part of a backup. The hash and the ID are shown by `tx backup list`.'
}
tnx_help_schedule() {
  _tnx_help_family 'tx schedule [list]' \
    '       tx schedule create --id ID --name NAME --operation OPERATION --schedule "CRON" [--timezone TZ] [--enabled]' \
    '       tx schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]' \
    '       tx schedule enable|disable|run|cancel|history|remove --id ID' \
    '       tx schedule preview --schedule "CRON"' \
    '       tx schedule scripts [approve NAME sha256:DIGEST | revoke NAME]' '' \
    'Run a backup, a diagnosis, an update check or an approved script of your own at' \
    'fixed times. Needs cronie (`pkg install cronie`). `tx cron enable --job' \
    'backup-create` is the ready-made daily backup.'
}
tnx_help_cron() { tnx_help_schedule; }
tnx_help_ssh() {
  _tnx_help_family 'tx ssh [status | start | stop]' \
    '       tx ssh enroll --key "ssh-ed25519 PUBLIC_KEY [comment]"' '' \
    'Run Termux'"'"'s SSH server for this device only (127.0.0.1) and allow public keys.'
}
tnx_help_adb() { _tnx_help_family 'tx adb [--json]' '' 'Show the ADB client and its connections. Changes nothing.'; }
tnx_help_service() {
  _tnx_help_family 'tx service [status | start | stop | restart | serve]' \
    '       tx boot [status | enable | disable]' '' \
    'The optional local service: a private, read-only socket for other programs of' \
    'your Termux user. Nothing in Ternux needs it. `tx boot enable` starts it after' \
    'a reboot through the Termux:Boot app. Desktops are `tx start` and `tx stop`.'
}
tnx_help_boot() { tnx_help_service; }
tnx_help_capabilities() { _tnx_help_family 'tx capabilities [--json]' '' 'List every operation of the common API, what it takes and which client may call it.'; }

# --- Command-specific help -------------------------------------------------
tnx_help_extension() {
  cat <<'HELP'
Usage: tx extension [list|install|repair|remove NAME]

Install or repair a checksum-verified Ternux Linux ARM64 extension release, or
remove one managed extension from your Debian user's
~/.local/opt/ternux-extensions directory.

Available names:
  llama-vulkan             llama.cpp CPU + Vulkan package (b11582)
  stable-diffusion         Stable Diffusion Vulkan preview; CPU quality unqualified
  llama-htp-experimental   llama.cpp Hexagon HTP for SM8735 (experimental)

Stable Diffusion models remain user-provided; install a compatible GGUF model
separately and pass its path to sd-cli.

Run it from the Termux host CLI; installation is delegated to the selected
Debian guest. Model weights are never downloaded. During fresh setup, selecting
Stable Diffusion provisions its Debian runtime libraries; the extension command
itself only installs extension files. Repair uses a verified same-artifact
manifest and rolls back if replacement fails. Remove deletes only a recognized
managed extension directory; model weights and other files are left alone. ADT
remains managed by its own installer.
HELP
}

tnx_help_install() {
  cat << HELP
Usage: tx install [options]

Install or reinstall the full ternux desktop environment.

Options:
  --yes                Defaults, no questions
  --user NAME          Guest user name (default: ternux)
  --locale LANG        Locale (default: C.UTF-8)
  --backend zink|virgl|auto  GPU backend (default: auto)
  --zsh                Use zsh instead of bash (installs powerlevel10k)
  --shell bash|zsh     Choose the Termux shell without being asked
  --no-theme           Skip powerlevel10k when zsh is chosen
  --distro NAME        One of 15 named profiles (Debian/Ubuntu/Kali/Alpine qualified on reference device)
  --distros LIST       Install multiple profiles, e.g. debian,ubuntu,kali,alpine
  --with-dev           Install development tools
  --with-llm           Build llama.cpp with Vulkan
  --with-network       Install network tools
  --with-media         Install media tools
  --with-blender       Install Blender and headless Xvfb support
  --with-native-gui    Native Termux desktop: \`tx gui\`, a web browser and Synaptic
  --native-apps LIST   The same with extra Termux programs (\`tx app list\`), or none
  --no-native-gui      Do not ask about the native Termux desktop
  --with-password      Install with a startup password and guest sudo/root password (default)
  --no-password        Install WITHOUT passwords: no startup password, passwordless guest sudo
  --password-mode MODE required|none, same choice spelled as a value
  --all                Install all optional workloads
  --resume             Continue an interrupted install
  --ui MODE            Renderer: auto, dashboard, plain or off (default: auto)
  --plain              Plain scrolling output instead of the dashboard
  --no-anim            Freeze the spinner and colour cycling

Interactive install first shows a keyboard checklist in this order: Debian,
Ubuntu, Kali, Alpine, Arch Linux, Fedora, openSUSE, Void, Artix, Chimera,
Deepin, Manjaro, Pardus, Rocky Linux, Adelie. Use a profile's documented short
name in non-interactive commands. Kali uses Kali's official rolling OCI image.
The checklist supports:
Up/Down or j/k moves, Space or a number toggles, Enter confirms; multiple
profiles can be selected in one pass. Debian is the recommended default; Debian,
Ubuntu, and Alpine have device qualification, with a documented Alpine keyboard
input limitation. The remaining profiles are not device-qualified. Arbitrary OCI images are
shell-only. Optional workloads are available on APT-family guests; Alpine currently
supports Blender, while Android SDK build tools require the APT-family glibc runtime.
Workload checklist: Space or an item's number toggles; Enter reviews the plan;
q keeps the base desktop only. Use --yes for non-interactive defaults.
Run 'bash install.sh' for a fresh setup or 'ternux install' from the host CLI.
HELP
}

tnx_help_distro() {
  printf '%sUsage:%s tx distro [list|search|install|uninstall|image-install|shell|root|exec]\n\n' "$TNX_CW" "$TNX_C0"
  printf '%sGuest shell shortcuts:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col 'db / dbr / dbroot' 'Debian user / root shell' "$TNX_CC"
  tnx_print_two_col 'ub / ubr / ubroot' 'Ubuntu user / root shell' "$TNX_CC"
  tnx_print_two_col 'kali / kalir / kaliroot' 'Kali user / root shell' "$TNX_CC"
  tnx_print_two_col 'alp / alpr / alproot' 'Alpine user / root shell' "$TNX_CC"
  printf '\nFull managed catalog, short names, display IDs and install state: tx distro list\n'
}
tnx_help_start() {
  echo "Usage: tx start [DISTRO ...]"
  tnx_print_two_col Behavior 'Starts Debian when installed, otherwise the saved distro. Pass multiple full or short names to start several desktops.'
  tnx_print_two_col Catalog 'debian/db · ubuntu/ub · kali · alpine/alp · archlinux/archx · fedora/fed · opensuse/suse · void/vsh · artix/art · chimera/chim · deepin/deep · manjaro/manj · pardus/par · rockylinux/rock · adelie/adel'
  tnx_print_two_col Example 'tx start db ub kali alp' "$TNX_CC"
}
tnx_help_guides() {
  echo "Usage: tx guide | tx guides"
  tnx_print_two_col Purpose 'Print the quick guide and links to the complete documentation.'
}
tnx_help_mic() { cat <<'HELP'
Usage: tx mic

Check whether Termux:API may use the microphone, and let Android ask if it may
not. Answer Android's dialog; the command continues by itself once allowed
(or press Enter to check now). Android cannot be bypassed, but no tap is
needed twice. Nothing is recorded. If Termux:API is not installed, it briefly opens the
built-in OpenSL microphone path; audio is discarded and Android may ask for
Termux's microphone permission. A missing companion does not block desktop use.
An installation asks for this once, before it starts.
Supports --json for a machine-readable result.
HELP
}
tnx_help_cam() { cat <<'HELP'
Usage: tx cam

Check whether Termux:API may use the camera, and let Android ask if it may not.
Answer Android's dialog; the command continues by itself once allowed (or press
Enter to check now). No photo is taken. Run it from an interactive Termux
session so you can answer Android. An installation asks for this once, before
it starts.
Without the Termux:API app and package, use Android Camera and browse its saved
photos from the guest file manager. The Ternux desktop remains usable.
Supports --json for a machine-readable result.
HELP
}
tnx_help_stop() {
  echo "Usage: tx stop [DISTRO|--all]"
  tnx_print_two_col Behavior 'Interactive mode lists running guests. Choose one or more by number or name, or 0 to cancel.'
  tnx_print_two_col '--all' 'Stop every Ternux desktop'
}
tnx_help_restart() {
  echo "Usage: tx restart [DISTRO]"
  tnx_print_two_col Behavior 'Restart the named guest desktop session.'
}
tnx_help_status() {
  echo "Usage: tx status [DISTRO] [--json]"
  tnx_print_two_col Behavior 'Without DISTRO, show lifecycle, display, audio and log location for every installed guest. Add a name to inspect one guest.'
}
tnx_help_doctor() {
  cat << HELP
Usage: tx doctor [CATEGORY|DISTRO ...] [--quick] [--strict] [--json]

Run categorised diagnostics. Every check is reported as ok, warn, fail or info
with a fix hint; info is context and never counts as an issue.

Categories (default: host, system, all installed guests and graphics):
  system       architecture, storage, memory, battery temperature, state directory
  host         proot-distro, Debian container, Termux:X11, PulseAudio, curl,
               Android child-process monitoring
  guest        Debian glibc, sudo policy (password-required or passwordless), desktop commands, dpkg state, disk
  graphics     Vulkan, GPU, backend, KGSL node, Turnip layout, renderer, launcher
  gpu          alias for graphics; checks the GPU route and renderer
  extensions   health of installed extensions (llama-vulkan, stable-diffusion, llama-htp-experimental)

Options:
  --quick      skip the Debian guest probe (guest and extension checks)
  --strict     exit 1 on warnings and 2 on failures (default exit status is 0)
  --json       machine-readable output (schema_version 2: summary and checks[]
               plus the original issues and recommended_actions arrays)

Examples:
  ternux doctor extensions         ${TNX_CD}only the extension checks${TNX_C0}
  ternux doctor graphics --json    ${TNX_CD}graphics checks for scripts${TNX_C0}
  tx doctor db                     ${TNX_CD}Debian guest and graphics checks${TNX_C0}
  tx doc kali                      ${TNX_CD}Kali guest and graphics checks${TNX_C0}
  tx doctor gpu                    ${TNX_CD}GPU diagnostics only${TNX_C0}
  ternux doctor --quick --strict   ${TNX_CD}fast host-only gate for automation${TNX_C0}
HELP
}
tnx_help_repair()    { echo "Usage: tx repair"; echo "Auto-fix common issues: broken curl, missing X11, backend mismatch, stale cache."; }
tnx_help_verify()    { echo "Usage: tx verify [DISTRO] [--json]"; echo "Verify the active guest by default, or select one with db, ub, kali, alp, or its distro name. Checks host binaries, launcher, guest services, and GPU driver."; }
tnx_help_benchmark() { echo "Usage: tx benchmark [--json]"; echo "Run GPU benchmarks (glmark2, vkmark) and renderer verification."; }

tnx_help_profile() {
  cat << HELP
Usage: tx profile <subcommand> [name]

Subcommands:
  show          Display current device profile
  save [name]   Save current profile (default: 'default')
  load [name]   Load and display a saved profile
  list          List all saved profiles
  compare [a] [b]  Compare two profiles (b defaults to 'current')

Supports --json for machine-readable output.
HELP
}

tnx_help_backend() {
  cat << HELP
Usage: tx backend <subcommand> [backend]

Subcommands:
  show             Display current backend configuration
  set auto|zink|virgl  Change GPU backend
  detect           Auto-detect the correct backend
  update           Refresh the validated Debian Turnip driver (Zink only)

Supports --json for machine-readable output.
HELP
}

tnx_help_wallpaper() {
  cat << HELP
Usage: tx wallpaper <subcommand> [DISTRO]

Subcommands:
  list [DISTRO]     Show the wallpaper gallery (id, concept, description, colorways)
  current [DISTRO]  Show the currently selected wallpaper and active theme/colorway
  set <id> [DISTRO] Apply a wallpaper, picking the colorway that matches the active theme
  refresh [DISTRO]  Re-apply the current selection's colorway for the active theme

Selection is manual only — nothing is applied automatically, and your own
custom wallpaper (if any) is never overwritten unless you run 'set'.
Supports --json for machine-readable output.
HELP
}

tnx_help_theme() {
  cat << HELP
Usage: tx theme <subcommand> [DISTRO]

Subcommands:
  show [DISTRO]            Show the active theme
  list [DISTRO]            List available themes, marking the active one
  set <Green> [DISTRO]  Switch themes live and follow the active wallpaper's colorway

System theme and window decorations switch live. Already-open GTK apps
keep their previous accent styling until reopened (a GTK limitation,
not something a restart-free switch can avoid); the icon theme is
intentionally unaffected by this command.
Supports --json for machine-readable output.
HELP
}

tnx_help_info() {
  cat <<'HELP'
Usage: tx info [--refresh] [--json]

Show Android/Termux versions, device, CPU, memory/storage, GPU/Vulkan/backend,
active renderer, phantom-process setting readability and the companion apps.

The slow checks run side by side. The two graphics probes start a program in the
guest, so their answer is kept for a day and used again while the guest's
packages, driver files, GPU route, Android build and X server are the same;
--refresh repeats them. A companion app that Android would not answer about is
reported as "could not be checked" (JSON: "unknown"), not as missing.
HELP
}
tnx_help_state()     { echo "Usage: tx state [--json]"; echo "Show completed installer phases, saved configuration, installed managed profiles and displays, plus recent repair/benchmark history."; }

tnx_help_logs() {
  cat << HELP
Usage: tx logs <subcommand>

Subcommands:
  show [n]     Show last n log lines (default: 50)
  tail         Follow log output in real time
  view [FILE]  Advanced live log viewer (default: the CLI/install log)
  clear        Clear the CLI/install log file
  list         List available log files
  desktop [show|tail] [DISTRO]  Read/follow one guest's desktop log
  session [show|tail] [DISTRO]  Alias for desktop logs

view opens an interactive, live-following pager (falls back to a plain
'show' dump when there is no interactive terminal to drive it from):
  j/k, up/down   scroll one line
  space, b       page down / page up
  g, G           jump to the top / bottom
  /              search; n/N jump to the next/previous match
  e              export (the current search's matches, or the whole
                 loaded buffer if no search is active) to a file
  f              resume live-follow (any scroll/search pauses it)
  q              quit
HELP
}

tnx_help_update()    { echo "Usage: tx update [check]"; echo "check — inspect the latest stable release without installing. APT installs use pkg upgrade; other installs fetch the exact stable tag commit, stage and verify all CLI modules, and preserve the previous version for rollback."; }
tnx_help_uninstall() {
  echo "Usage: tx uninstall [session|launcher|state|container|host-cli|all] [--yes]"
  echo "launcher removes ~/x.sh, marked shell aliases, and Terfetch startup hooks."
  echo "all removes registered guests and newly installed Termux packages recorded by Ternux; pre-existing packages are kept."
  echo "Interactive by default; destructive container removal requires confirmation."
}

tnx_help_gpu() {
  cat << HELP
Usage: tx gpu <subcommand>

Subcommands:
  show       Show GPU/backend status
  update     Refresh the validated Debian Turnip driver (Zink only)

This updates the guest userspace driver, not Android's vendor driver.
Supports --json for machine-readable output.
HELP
}


tnx_help_blender() {
  cat <<'EOF'
Usage: tx blender [status | eevee-path | mcp-install]

Blender is an optional guest workload (tx install --with-blender). These
commands manage its established headless GPU render route inside the selected
guest: Xvfb on :9 plus GALLIUM_DRIVER=zink, so EEVEE Next renders on the
Adreno GPU through Zink/Turnip instead of failing with EGL_BAD_MATCH or
llvmpipe. status is read-only. eevee-path installs Blender and Xvfb when
missing and writes /usr/local/bin/ternux-blender-eevee in the guest; render
headlessly with ternux-blender-eevee -b scene.blend -o out -f.
mcp-install installs Ternux's custom Blender GPU MCP server in the guest
(/usr/local/lib/ternux/blender-gpu-mcp/server.py) and writes a client
registration snippet under ~/.config/ternux/. Register it in a guest agent
client with:
  claude mcp add --scope user blender-gpu -- python3 /usr/local/lib/ternux/blender-gpu-mcp/server.py

Examples:
  tx blender status
  tx blender eevee-path
  tx blender mcp-install
EOF
}

tnx_help_storage() {
  cat <<'EOF'
Usage: tx storage [status | list | grant DIRECTORY | revoke DIRECTORY | allow-all | deny-all | scoped-only]

Android shared storage is denied by default. Use grant to expose one existing
subdirectory to managed guests. Use scoped-only to allow only saved grants,
allow-all to expose the complete /sdcard tree, or deny-all to disable every
storage bind while retaining saved grants. A grant switches deny-all to
scoped-only; full storage is never enabled implicitly. The storage root itself
cannot be granted. Granting may invoke termux-setup-storage if Android storage
permission is not configured.

Examples:
  ternux storage status
  ternux storage grant /sdcard/Documents
  ternux storage scoped-only
  ternux storage allow-all
  ternux storage deny-all
  ternux storage list
  ternux storage revoke /sdcard/Documents
EOF
}

tnx_help_auth() {
  echo "Usage: tx auth startup | migrate"
  echo "startup — verify the current startup password; upgrade a legacy record only when all managed guests are ready."
  echo "migrate — prepare Argon2 in installed guests and atomically migrate the legacy verifier on the Termux host."
}

tnx_help_password() {
  echo "Usage: tx password startup | sudo | on | off | status"
  echo "startup — set or replace the shared Argon2id v2 startup password."
  echo "sudo — change the selected guest user's and root account's password."
  echo "on — turn passwords on: set a startup password (if none) and a password-required guest sudo/root password for every installed guest."
  echo "off — turn passwords off: remove the startup password and make guest sudo passwordless in every installed guest."
  echo "status — show whether the startup password and each guest's sudo password are on or off."
}
