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
  tnx_help_tree_row install '[--distro NAME|--distros LIST|--resume|--yes|--all|--with-*]'
  tnx_help_tree_row distro '[list|search|find|install|uninstall|remove|image-install|shell|root|exec]'
  tnx_help_tree_row manager '[status|guests|displays|capabilities|info|state|doctor|verify|repair|benchmark|adb]'
  tnx_help_tree_row '' 'guest [install|start|stop|restart|uninstall] · workload list · job [status|cancel] · distro [list|search|image-install] · migrate [apply|recover]'
  tnx_help_tree_row '' 'backend [show|set|detect|update] · gpu show · theme [show|list|set] · wallpaper [list|current|set|refresh]'
  tnx_help_tree_row '' 'extension [list|install|repair|remove] · storage [status|list|grant|revoke|policy] · profile [show|list|load|save|compare]'
  tnx_help_tree_row '' 'backup [create|restore|recover|remove] · schedule [list|preview|create|update|enable|disable|run|cancel|history|remove|scripts [approve|revoke]] · cron [enable|disable]'
  tnx_help_tree_row '' 'ssh [start|stop|enroll] · logs [list|show|clear] · update [check|run] · boot [enable|disable|status] · start|stop|restart|serve'
  tnx_help_tree_row auth '[startup|migrate]'
  tnx_help_tree_row password '[startup|sudo]'
  tnx_print_two_col 'Manager recovery' 'tx manager backup recover · runs before managed guest start when needed' "$TNX_CD"
  tnx_help_tree_row gui '[stop] · native GTK Manager window on the Termux desktop'
  tnx_help_tree_row tui '· terminal UI over the same manager API (works over SSH)'
  tnx_help_tree_row web '[--no-open] · browser Control Center (local web UI, 127.0.0.1 only)'
  tnx_help_tree_row control '[--no-open] · older name for `tx web`, still supported'
  tnx_help_tree_row extension '[list|ls|install NAME|repair NAME|remove NAME|uninstall NAME]'
  tnx_help_tree_row storage '[status|list|grant DIRECTORY|revoke DIRECTORY|allow-all|deny-all|scoped-only]'
  tnx_print_two_col guides '[alias: guide]'
  tnx_print_two_col start '[DISTRO ...]'
  tnx_print_two_col stop '[DISTRO ...|--all]'
  tnx_print_two_col restart '[DISTRO]'
  tnx_print_two_col status '[DISTRO]'
  tnx_help_tree_row logs '[show|tail|view [FILE]|clear|list|desktop [show|tail]|session [show|tail]]'
  tnx_help_tree_row doctor '[CATEGORY|DISTRO ...|--quick|--strict]'
  tnx_print_two_col repair 'Apply safe repairs for detected host or guest problems'
  tnx_print_two_col verify '[DISTRO]'
  tnx_print_two_col benchmark '[--json]'
  tnx_print_two_col profile '[show|save|load|list|compare]'
  tnx_print_two_col info '[--json]'
  tnx_print_two_col state '[--json]'
  tnx_help_tree_row backend '[show|set|detect|update]'
  tnx_help_tree_row gpu '[show|update]'
  tnx_help_tree_row wallpaper '[list|current|set NAME|refresh] [DISTRO]'
  tnx_help_tree_row theme '[show|list|set Green] [DISTRO]'
  tnx_print_two_col mic 'Request Android microphone permission'
  tnx_print_two_col cam 'Request Android camera permission'
  tnx_print_two_col update '[run|check]'
  tnx_help_tree_row uninstall '[session|launcher|state|container|host-cli|all] [--yes]'

  printf '\n%sCommand aliases:%s\n' "$TNX_CW" "$TNX_C0"
  tnx_print_two_col 'Command names' 'mng/manage → manager · guide → guides · ext → extension · doc → doctor' "$TNX_CD"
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
  tnx_print_two_col 'db / dbr / dbroot' 'Open Debian user or root shell' "$TNX_CC"
  tnx_print_two_col 'ub / ubr / ubroot' 'Open Ubuntu user or root shell' "$TNX_CC"
  tnx_print_two_col 'tx backend set zink' 'Switch GPU backend' "$TNX_CC"
  printf '\n'
  tnx_print_centered "Run 'tx <command> -h' for detailed help." "$TNX_CD"
  tnx_print_centered "The compatibility command 'ternux' accepts the same commands, aliases and options." "$TNX_CD"
}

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
goes through the same typed `tx manager ...` operations you can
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
change, and shows the reply. Every action runs the same typed `tx manager ...` operation you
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
before retrying. Operations lists everything else `tx manager` can do except
starting and stopping the manager service, and asks before any change.
Press Ctrl-C in Termux to close it. Python 3 is optional and can be installed
with `pkg install python`.
Use --no-open to print the local URL without launching a browser.
HELP
}

tnx_help_control() { tnx_help_web; }

tnx_help_manager() {
  cat <<'HELP'
Usage: tx manager status|guests|displays|capabilities|adb|backup|ssh|cron|doctor [--json]
       tx manager backup create
       tx manager backup recover
       tx manager backup restore --apply sha256:MANIFEST_HASH
       tx manager backup remove BACKUP_ID
       tx manager ssh enroll --key "ssh-ed25519 PUBLIC_KEY [comment]"
       tx manager ssh start | stop
       tx manager cron enable|disable --job backup-create
       tx manager migrate --apply sha256:PLAN_ID | --recover
       tx manager serve
       tx manager start | stop | restart
       tx manager boot enable | disable | status
       tx manager guest start|stop|restart|uninstall NAME PLAN_ID [--idempotency-key KEY] [--background]
       tx manager guest install NAME [--workloads LIST|none] [--passwords-stdin] [--idempotency-key KEY] [--background]
       tx manager workload list
       tx manager job status|cancel JOB_ID
       tx manager schedule list
       tx manager schedule preview --schedule "CRON"
       tx manager schedule create --id ID --name NAME --operation OPERATION_ID --schedule "CRON" [--timezone TZ] [--enabled]
       tx manager schedule update --id ID --name NAME --schedule "CRON" [--timezone TZ]
       tx manager schedule enable|disable --id ID
       tx manager schedule run --id ID [--idempotency-key KEY]
       tx manager schedule cancel|history|remove --id ID
       tx manager schedule scripts [approve NAME sha256:DIGEST | revoke NAME]
       tx manager info | state | benchmark | verify | update check
       tx manager repair | update run [--idempotency-key KEY]
       tx manager distro list | distro search TEXT
       tx manager distro image-install IMAGE [NAME] [--idempotency-key KEY]
       tx manager extension list
       tx manager extension install|repair|remove NAME [--idempotency-key KEY]
       tx manager backend show | backend detect | backend set NAME | gpu show
       tx manager backend update [--idempotency-key KEY]
       tx manager theme show | theme list | theme set NAME
       tx manager wallpaper list | wallpaper current | wallpaper refresh | wallpaper set NAME
       tx manager profile show | profile list | profile load NAME | profile compare NAME
       tx manager profile save NAME [--idempotency-key KEY]
       tx manager logs list | logs show | logs clear [--idempotency-key KEY]
       tx manager storage status | storage list
       tx manager storage grant|revoke /sdcard/DIRECTORY [--idempotency-key KEY]
       tx manager storage policy allow-all|deny-all|scoped-only [--idempotency-key KEY]

Status, guest, display, and capability snapshots are read-only. Direct commands
work without the optional socket service. Migration apply is an explicit,
state-bound transaction that never starts or stops a desktop.

  tx manager status --json   Manager availability and active desktop names
  tx manager guests --json   Installed guests, desktop profile and display
  tx manager displays --json Current/target, conflicts, migration preview
  tx manager capabilities   List the operations implemented by this CLI core
  tx manager serve          Run the optional read-only local API in foreground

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

`tx manager start|stop|restart` supervises the optional managerd.py daemon
itself (crash auto-respawn, bounded restarts) -- distinct from `serve`, which
runs it once in the foreground. `tx manager boot enable|disable|status`
manages the paired Termux:Boot autostart script, so the daemon can optionally
start after a device reboot; it never starts the daemon immediately. The
generated script also starts cronie's `crond` on reboot if it is already
installed, so any scheduled job enabled through `cron enable`/`schedule
enable` keeps running after a reboot too -- it never installs cronie, only
starts it if present.

`tx manager guest start|stop|restart|uninstall NAME PLAN_ID` are the typed,
plan-bound guest-lifecycle operations (PLAN_ID comes from `tx manager guests
--json`; a stale plan is refused). An optional `--idempotency-key KEY` makes a
retried call safe to repeat without double-acting. `--background` (start/stop/
restart/install, not uninstall, since uninstall is a single bounded call) creates
a durable job and returns immediately; poll it with `tx manager job status
JOB_ID`, or end it with `tx manager job cancel JOB_ID`. A cancelled install
goes on from the same step when you install that guest again. A job whose
process was killed is reported as INTERRUPTED. `tx manager guest install NAME` installs a new Ternux-managed guest
by distro name, equivalent to `tx install --distro NAME --resume --yes`; it
takes no PLAN_ID (there is no prior guest state to go stale over) and is the
typed, job-backed entrypoint multi-minute installs need `--background` for.
`--workloads` takes the names from `tx manager workload list`. Without a
terminal to ask in, a new guest needs `--passwords-stdin`: two lines on standard
input, first the shell startup password (empty keeps the one you have), then
the sudo password of the new guest. Passwords are never taken as arguments.
`tx manager schedule list` reports every scheduled job, created either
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

Commands that also exist without `manager` (`tx info`, `tx storage`, `tx
extension` and so on) run the same function here: one implementation, one
JSON shape. The GTK window (`tx gui`), the terminal UI (`tx tui`) and the
browser Control Center (`tx web`) offer every operation above through this
same registry, except that starting and stopping the manager service is not
open to the browser. A client names itself with TERNUX_MANAGER_CLIENT and is
refused an operation that `capabilities` does not list for it.
HELP
}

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
  --with-native-gui    Install host-side deps for the native `tx gui` manager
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

Request Android microphone access through Termux:API. The permission check
records for at most one second to a private temporary file, stops the recorder,
and deletes that file. If Termux:API is not installed, it briefly opens the
built-in OpenSL microphone path; audio is discarded and Android may ask for
Termux's microphone permission. A missing companion does not block desktop use.
Supports --json for a machine-readable result.
HELP
}
tnx_help_cam() { cat <<'HELP'
Usage: tx cam

Request Android camera access through Termux:API by taking one temporary
rear-camera photo in a private directory, then deleting it. Run from an
interactive Termux session so you can answer Android's permission prompt.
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
  guest        Debian glibc, password-required sudo, desktop commands, dpkg state, disk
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

tnx_help_info()      { echo "Usage: tx info [--json]"; echo "Show Android/Termux versions, device, CPU, memory/storage, GPU/Vulkan/backend, active renderer, and phantom-process setting readability."; }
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
  echo "Usage: tx password startup | sudo"
  echo "startup — set or replace the shared Argon2id v2 startup password."
  echo "sudo — change the selected guest user's and root account's password."
}
