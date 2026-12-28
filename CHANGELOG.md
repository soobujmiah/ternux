---
title: "Changelog"
description: "Version history of ternux — the one-command installer, the public documentation set and the site."
lang: "en"
alt_url: "/bn/CHANGELOG.html"

---

Notable changes to ternux. Dates are ISO 8601.

---

## [Unreleased]

## [3.7.0] — 2026-12-28

- `tx status` now reports the native desktop too. Human output for a single guest or the bare form gains a "Native Desktop (tx gui)" section (Termux:X11, Xfce session, Manager window, MFAC Mesa); the single-guest JSON adds `native_display`, `native_overall`, `native_x11`, `native_xfce`, `native_manager` and `mfac_mesa`, the aggregate JSON adds a `native` object, and the overall status can now be `running` on the native desktop alone. Identity-verified pidfiles are consulted first, then the same socket+server test the guest sections use, so a stale pidfile never reads as running.

- Documentation polish: the README and feature-index tables were re-verified against the code (89 manager operations, 41 `tx app` programs, 15 guest profiles — every count already correct), QUICK-START now introduces `tx gui`, and the README quick-use block shows the native desktop command.


## [3.6.13] — 2026-12-28

- Install MFAC Mesa with the host stack on Adreno devices. The 3.6.12 device recheck proved the remedy end-to-end (hand-installed `mfac-mesa` from TUR: the native desktop accelerates and About names the GPU), so a fresh Ternux install no longer leaves that as a manual step between installation and a working native desktop. The packages phase installs it beside the Freedreno ICD (same Adreno/non-VirGL gate, warn-and-continue if TUR is unavailable), and `tx gui`'s first-launch offer names it too for upgraded installs that never re-ran that phase. The plain (non-global) package is used on purpose: the native session already scopes the MFAC environment per-launch.

- Bring the IBus panel UI up through D-Bus activation. The tray button was still missing after 3.6.12's direct binary launch: this ibus build registers its panel as a D-Bus service (`org.freedesktop.IBus.Panel`, gtk3 or gtk4 variant by build), so the init now activates it through the session bus first (exactly one instance, bus-owned lifecycle), falling back to a layout-agnostic binary search (`command -v`, known libexec/lib paths, bounded `find`) and direct launch. The watchdog delegates to the init's new `--panel-ui-only` mode instead of duplicating discovery logic, and both gtk3 and gtk4 panel processes are reaped alongside the daemon on a respawn.


## [3.6.12] — 2026-12-28

- Bring up the IBus tray button on the native desktop. Switching itself works on device now (Ctrl+Space toggles Bangla Avro), but the panel button never appeared: a daemon alone does not start the gtk3 panel UI on every build, and without it there is no tray icon or language indicator. The session init now starts `ibus-ui-gtk3` when present (PATH, then the usual libexec/lib locations) exactly once per session and reaps it together with the daemon on a respawn; the watchdog likewise restarts it when it is missing while the daemon is healthy (it can be LMK-killed independently).

- Name the GPU in About the way `tx doctor` already could. The 3.6.11 device recheck: switching works, `tx doc` is genuinely green, yet About still says GPU Unknown on a phone whose stock Termux Turnip rejects the chip (44030000: host `glxinfo`/`vulkaninfo` answer nothing or llvmpipe). The dialog now mirrors doctor's proven sources: the KGSL `gpu_model` is re-read via `cat` when a plain open yields nothing, and named doctor-style (`Adreno (Adreno825)`); the `tx info` fallback runs in doctor's display-less context (the guest-display probe branch that names `zink Vulkan ... Adreno (TM) 825`) instead of inheriting the native session's `DISPLAY=:0`; getprop accepts the `qcom` vendor spelling and `ro.hardware.chipname`; the `/dev/kgsl-3d0` presence fallback also shell-tests. `tx gui` additionally warns once when stock Turnip cannot enumerate the GPU on an Adreno device, naming the TUR `mfac-mesa` install as the hardware-acceleration fix the native route already prefers automatically — previously that fallback to llvmpipe was completely silent.


## [3.6.11] — 2026-12-28

- Match the real `ibus list-engine` format and give the daemon a global engine. The 3.6.10 device log settled the remaining doubt: `list-engine` groups engines by language with two-space-indented lines (`  ibus-avro - Bangla ...`), so the anchored `^ibus-avro` greps added for health checks never matched a healthy daemon — the init kept clearing and respawning it, the watchdog kept restarting init, and `tx doctor` kept warning. The daemon log also showed `No engine is set`: a daemon can list every engine and still accept no input until a global engine is chosen, and nothing in the session ever chose one. All presence checks (init health and wait, watchdog, `tx doctor`) now match indent-aware, the init records `default-engine` and explicitly sets the global engine to English (US) whenever none is set, the systray key is written under whichever schema (`general` or `panel`) this ibus build keeps, and `tx doctor`'s live check requires Avro listed *and* a global engine set before it calls Bengali typing ready.


## [3.6.10] — 2026-12-28

- Fix the native desktop's split-brain IBus daemons. The 3.6.9 device recheck showed the session init reaching "ready" repeatedly while Bengali typing still never engaged and `tx doctor` claimed all-green: XFCE autostart children inherit `DISPLAY=:0.0` while the launcher wrapper uses `:0`, and IBus keys its socket by display spelling, so the session ran two daemons (the watchdog forever restarting init against the socket nobody types on), and each init killed the previous healthy daemon for inheriting a different session bus. The shared init, the watchdog, `tx doctor` and the guest session wrapper now strip the screen suffix (`:0.0` -> `:0`) so a session has exactly one daemon identity; the init checks daemon health (our engine actually loaded) before clearing anything, holds a single-flight lock so concurrent copies cannot fight, and treats anything short of Avro-in-the-list as unhealthy. `tx doctor` also probes the live daemon whenever a desktop session is running, even from a display-less shell, instead of reporting ready without asking.

- The installer's closing next-steps guide now includes the native desktop command (`tx gui`) beside the guest commands, so a finished install names both ways onto a desktop.


## [3.6.9] — 2026-12-28

- Un-hang the native IBus session init. The 3.6.8 device recheck (fresh install, `tx gui` clean) showed the daemon log file was never created — the init never reached its daemon-spawn line — while leaving the wrapper log empty: a pre-spawn hang, with unbounded `ibus list-engine` queries against a wedged predecessor daemon the prime suspect. Every IBus query in the shared init now runs under `timeout`, and the init logs a progress marker per step (starting, stale daemons cleared, applying settings, settings applied, ready) to the session log, so the next failure names its exact step instead of an empty file. Guest desktops gain only the timeouts and markers.

- The About dialog's `tx info` GPU fallback gets a longer budget (45s) and also parses the human-readable `Renderer:` field, so a slow guest probe or a non-JSON answer no longer loses the name.

## [3.6.8] — 2026-12-28

- Keep the native desktop's IBus daemon alive for the whole session. The 3.6.7 device recheck narrowed the failure to one link (`tx doctor`: packages, engine files and helpers all present; only "daemon not answering with Avro", wrapper log empty). The XFCE autostart entry now launches a small watchdog (`ternux-ibus-session-watch`) beside the launcher wrapper: while the XFCE session lives, it re-runs the scoped session init whenever the daemon stops answering with Avro loaded — Android's process killer taking the idle daemon mid-session no longer strands the desktop without its tray icon or `Ctrl+Space`. The init also scans this prefix's IBus component directory via `XDG_DATA_DIRS` and records a success line plus the loaded engine list in the daemon log, so an empty log can no longer hide a startup that believed it succeeded.

- The native About dialog can now name the GPU through `tx info`'s verified renderer when every host probe fails — on devices whose host Turnip build rejects the chip (the 3.6.7 recheck device), the guest probe behind `tx info --json` uses the guest's newer Mesa and answers `Adreno (TM) 825` where host `glxinfo`/`vulkaninfo` return nothing.

## [3.6.7] — 2026-12-28

- `tx doctor` now diagnoses native Bengali typing link by link, after the 3.6.6 device recheck still found no daemon/tray icon without saying which part was missing: the check names missing packages (`ibus`, `cjs`, `dbus`), missing Avro engine files, missing session helpers, or — with the desktop running — a daemon that is not answering with Avro loaded, each with its remedy; the session log path is named when the daemon stays down.

- The native About dialog's GPU probe no longer risks naming Mesa's software fallback as the GPU: when the real driver rejects a chip (the 3.6.6 device recheck shows stock Turnip answering `chip_id 44030000 is unsupported`, so `glxinfo`/`vulkaninfo` come back empty), `llvmpipe`-class renderers are skipped in favour of the remaining probes, and an "Unknown" result now logs every probe's answer to `~/.cache/ternux/ternux-about-error.log` for the next report.

## [3.6.6] — 2026-12-28

- Make native IBus startup session-native, after the 3.6.5 device recheck still found no daemon, no panel tray icon and no switching on `tx gui` (IBus Preferences showed an empty next-input-method field). Beside the launcher wrapper, the session now registers an XFCE autostart entry, so the daemon — and the tray icon the guest desktops show — comes up at login whichever path started the desktop; the init is idempotent and exits early when this session's daemon already answers. It also provides an `XDG_RUNTIME_DIR` fallback (Termux has no systemd runtime dir), waits up to 30s for the engine to load instead of restarting the daemon mid-load, logs its `gsettings` failures to `~/.cache/ternux/ibus-session-init.log` instead of discarding them, and asks for the systray icon explicitly. `dbus` joins the native-GUI package offer so the session bus the daemon needs is always present.

- The native About dialog opened on device after 3.6.5 but its GPU probe still answered "Unknown": a cold Mesa/Zink probe outlasts the old 6s budget. The worker thread now probes with a 20s budget and falls back to the KGSL `gpu_model` sysfs name and absolute-path `getprop`; the Distributor row also reads `$PREFIX/etc/os-release`.

## [3.6.5] — 2026-12-28

- Fix `tx gui` timing out on the native desktop and Bengali typing never starting there (found by the 3.6.4 device recheck): the per-session IBus startup ran in front of `startxfce4`, and its two socket waits could delay the desktop past the launch timeout; worse, the host has no directory for the IBus socket, so the daemon could not bind it at all and its log redirect failed too — no daemon, no panel indicator, no switching. The startup now creates its socket and log directories itself, runs alongside the desktop launch instead of before it (output kept at `~/.cache/ternux/ibus-session-init.log`), and the desktop wait budget doubled. Guest desktops are unchanged.

- The native desktop's Terminal entry now launches `xfce4-terminal` — the same terminal the guest desktops use — whenever it is installed, falling back to `xterm` (provided by `aterm`) when it is not. The entry rewrites itself whenever the preferred terminal changes, and `xfce4-terminal` joins the native-GUI package offer.

- Harden the native About dialog chain after the 3.6.4 device recheck still found the click opening nothing there: the wrapper now keeps python's stderr at `~/.cache/ternux/ternux-about-error.log`, falls back to the upstream `xfce4-about.real` when the dialog script cannot be reached instead of dead-clicking, refreshes first-release wrappers in place, and a missing dialog script is named at install time with the upstream binary left working. The python fallback likewise guards its upstream exec and logs the rows it prints.

## [3.6.4] — 2026-12-28

- Bengali typing now works on the native desktop (`tx gui`), not only on the guests: `Ctrl+Space` toggles English and Avro phonetic, and typing Bengali words in Latin letters comes out dictionary-corrected Bengali. Termux ships `ibus` but no Avro engine package, so the native-GUI offer installs `ibus` and `cjs` (the JavaScript interpreter the engine runs on), and the installer file-copies a checksum-pinned snapshot of the maintained sarim/ibus-avro engine with this device's real `$PREFIX`, the same per-session IBus startup and XFCE `Ctrl+Space` shortcut the guest desktops use. Declining the offer still starts the desktop in English, and `tx gui` says so at launch.

- Fix the native desktop's About dialog opening nothing: a field-name typo in its system rows (`platform.uname` has no `sysname`) raised before the window was ever shown, indistinguishable from a dead click. The dialog now builds its rows correctly, shows its window at once — the `glxinfo`/`vulkaninfo` GPU probe fills the System tab after the first show instead of delaying it by seconds — and, if GTK construction ever fails, logs the traceback under `~/.cache/ternux/ternux-about-error.log` and still shows an About window (the upstream `xfce4-about.real`, or the text rows) instead of nothing.

- The native desktop's program list was re-verified against Termux's repositories: all 41 offered packages exist and none is excluded on aarch64 (Chromium and Code-OSS exclude only `i686`). The terminal entry's `xterm` is satisfied by `aterm`, which provides `xterm` and installs the `$PREFIX/bin/xterm` launcher the desktop menu uses.

## [3.6.3] — 2026-12-28

- The host `glxinfo` package is `mesa-demos`, not `mesa-utils`: Termux does not publish `mesa-utils` (that is the Debian guest's name), so every mirror failed that name identically, mirror-switch retries burned time on it, and the transactions around it aborted — the native GUI phase failed and `tx gui` re-asked for its packages at launch. Host package installs now check index availability first (including virtual Provides) and skip unavailable names by name; the native GUI install falls back package by package, and its phase judges by the session binaries it needs.

- One unfetchable package no longer sinks the whole core install: when the bulk Termux transaction aborts, the installer falls back to installing packages one by one (essentials first, failures retried across mirrors, unavailable optionals named), and the packages phase's final verification installs exactly the missing required tools (`proot-distro`, `pulseaudio`, `termux-x11`, `setsid`) before it may fail. `tx info`'s renderer also falls back to the host `vulkaninfo` device name when no X server is live, so the GPU report no longer depends on `glxinfo` alone.

- A Termux mirror that answers the speed probe but rate-limits the real update (HTTP 429, "repository is not signed") no longer stops the installation: the packages phase remembers every mirror that fails during the run, switches to the next measured mirror, backs off briefly, and retries — for the repository refresh, the upgrade, the X11 repository, the apt-get repair path and the core package fallback alike. No VPN or manual `termux-change-repo` is needed; see the troubleshooting entry.

- The native desktop's About dialog now names the real GPU. The upstream `xfce4-about` cannot identify the renderer under Termux:X11 and showed "GPU: Unknown" while `tx info` reported the Zink route; `tx gui` now shadows it with a Ternux dialog (`lib/ternux-about.py`) reading the same fields from the live system, GPU from `glxinfo`/`vulkaninfo` included. The upstream binary stays as `xfce4-about.real` (`TERNUX_XFCE_ABOUT_REAL=1` bypasses the shadow) and host-cli uninstall restores it.
- `tx info`/`tx doctor` renderer answers no longer depend on a live guest: when the guest probe cannot name a renderer but the native Termux:X11 desktop is running, the host asks its own `glxinfo` over the native display on the session's route. `mesa-utils` joined the host core packages and the native-GUI package offer so the host has that `glxinfo`.

- The packages phase no longer fails silently or on a healed step's status: the X11 and TUR repositories install separately (`tur-repo` is optional and only warns), an interrupted dpkg configuration is finished before the core retry, and the phase is judged by its final verification -- every required binary present and the download tools starting. Any step that still failed is named in the warning or failure instead of a bare status.
- Camera/microphone permission during installation no longer waits quietly for Enter: the installer says plainly that Android's dialog is up, and tapping Allow there continues the install by itself (the permission is re-checked until the wait bound). Pressing Enter in the terminal still re-checks at once. Android cannot be bypassed -- no app can grant itself a runtime permission -- so the tap remains the person's, but nothing else is.

- Fix `tx gui` still setting VirGL on Adreno phones: the saved backend state is the guest launcher's last resolution, and a guest VirGL resolution both forced the native desktop onto VirGL and suppressed the host Freedreno ICD offer. The native desktop now always takes Zink on a KGSL device (mfac-mesa still opportunistically), with the probe downgrade kept only for non-Adreno devices.
- Logging out of the native XFCE desktop now closes the Ternux Manager window and the native Termux:X11 display with the session, instead of leaving the Manager open on `:0` after the desktop that hosts it has ended. `tx gui stop` is unchanged.

- Fix a no-password install stopping at the guest root-password phase on Debian: `pam_unix` refuses an empty root password ("No password has been supplied"), so clearing now falls back to locking the account (`usermod -L`) when PAM refuses. `tx password off` uses the same per-account clearing.
- An install now first asks whether to use passwords at all. Answering no — or passing `--no-password` / `--password-mode none` — installs with no startup password and passwordless guest `sudo`; the choice is saved and kept by later installs. `tx password on`, `off` and `status` switch or report the whole device's mode after installation, `tx password sudo` also turns passwords back on for its guest, and `tx guest install` (the window, `tx tui` and `tx web`) offers the same `--no-password` choice.
- Fix the native desktop (`tx gui`) falling back to VirGL on Adreno devices: the host Freedreno Vulkan ICD (`mesa-vulkan-icd-freedreno` plus `vulkan-tools`) is now installed or named when missing, the packages phase installs it for every non-VirGL route on such a device, and the Vulkan probe recognizes the Freedreno/Turnip driver names Termux reports.
- Retire the stale duplicate manager schemas under `docs/next/schemas` and the duplicate short APT feasibility note; the tests now use the canonical schemas in `docs/next/architecture/schemas` (published under `public/schemas`), aligned with what the manager actually emits (`features`, `clients`, `argument_kind`).

## [3.6.0] — 2026-12-23

- An installation asks everything before it starts and nothing afterwards. The microphone and camera permission questions came near the end and waited there for an answer; they now come right after "Plan ready", wait at most two minutes each and never stop the installation. `--yes` and runs without a terminal are not asked.
- `tx mic` and `tx cam` only ask Termux:API for a status: nothing is recorded and no photo is taken. They also no longer report a refused permission as granted.
- Optional software no longer stops for the guest's sudo password. Celestia and the Stable Diffusion libraries are installed as the guest's root, OpenClaw and Hermes get the packages they need first, and third-party installers run without a terminal to ask on. A Termux package with a changed configuration file keeps the existing one instead of asking.
- Every operation is now `tx COMMAND`, without `manager` in between: `tx guests`, `tx backup create`, `tx schedule list`, `tx app list`. The native window, the terminal UI and the browser run and show the same commands. `tx start`, `tx stop` and `tx status` stay your desktops; the optional background service is `tx service`. `tx manager COMMAND` still works for existing scripts, crontabs and boot files.
- `tx tui` is rebuilt. It opens at once, reads only the open tab in the background, and keeps answering while a command runs. Seven tabs for desktops, programs, backups, jobs, services, setup and health, an eighth with every operation and a search, and the `tx` command behind each line.
- `tx info` is faster: its checks run side by side, and the two graphics probes are remembered for a day unless something they depend on changed (`--refresh` repeats them).
- Fix `tx info` and `tx doctor` listing Termux:API, Termux:Boot and Termux:Styling as not installed when Android gave no answer. They are now also found by their data directory, and an app that cannot be checked is reported as such.
- Installing the native Termux desktop also installs a web browser and the Synaptic package manager, and offers a list of useful programs from Termux's own repositories. `--native-apps` and `--no-native-gui` answer in advance, and several guests are asked about it once.
- Add `tx app list`, `install` and `remove` for those 41 programs, in every client. 89 operations in total.
- A program or package that cannot be installed for the Termux desktop no longer stops the guest from being installed.
- `tx -h` is grouped by task, every command has its own `-h`, `tx guides` covers everyday management, and tab completion knows every command.
- A guest can be installed from the native window, `tx tui`, `tx web` and scripts with the software and passwords you choose. `tx guest install` takes `--workloads` and `--passwords-stdin`, `tx workload list` shows the choices, and a missing password is reported before anything is installed. Passwords are never passed as arguments.
- Add `tx job cancel`, which ends a background job and the processes it started. The three clients can stop most running operations, and a job whose process was killed is reported as `INTERRUPTED` instead of running for ever.
- Scheduled jobs can run your own scripts (SCHED-001). `tx schedule scripts` lists and approves them; an edited script does not run until you approve it again. Add `schedule cancel` and `schedule preview`, run at most two jobs at a time, and refuse to remove a job that is running.
- Fix `tx guest install` failing with "tnx_install: command not found", which also broke the install wizard.
- Fix `tx install --yes` replacing the startup password the device already had.
- Fix the install progress total, and a resumed install ignoring `--workloads` and `--with-native-gui`. A manager install whose optional software failed is reported as ready with a warning.
- Fix `schedule list` or `schedule history` making a job that starts at the same moment skip its run, `cron enable`/`disable` resetting a changed name or schedule, and `5/10` being accepted although cron refuses it.
- Fix unfinished backup folders being left behind after a backup was interrupted.
- Every shared operation is now available in the native window, the terminal UI and the browser (GUI-005). `tx gui` has an Operations page, `tx tui` an ALL OPERATIONS list and `tx web` an Operations section. All three use one table, `lib/manager_actions.py`, which the tests compare with the CLI's own registry and parser. Each asks before a change and shows the reply. The browser cannot start or stop the manager service.
- Add 16 operations, 79 in total: `manager.backend.detect`/`.update`, `manager.distro.list`/`.search`/`.image_install`, `manager.extension.install`/`.remove`/`.repair`, `manager.logs.show`, `manager.profile.compare`, `manager.schedule.run`/`.history`, `manager.storage.policy`, `manager.update.run` and `manager.wallpaper.current`/`.refresh`. `tx distro list --json` and `tx profile compare --json` now return real data.
- Add `tx schedule run` and `schedule history`. Runs are recorded, an overlapping run is skipped, and a run cut short by Termux closing is marked as interrupted. Scheduled jobs can also run a health check or an update check.
- Refuse an operation the calling client is not listed for, instead of only hiding it.
- Fix a clean install missing the files `tx gui`, `tx tui`, `tx web` and `tx service serve` need: the installer copied only shell modules, and the APT package list lacked the window, the terminal UI and the retry-safety module.
- Fix `tx gui` failing on a clean Termux because `xfdesktop`, the panel and the settings daemon were never installed, `x11-repo` was not enabled first, and accepting its offer to install packages did nothing.
- `tx -h` now lists every command and every manager operation, and a test keeps it that way.
- Register nine more operations in the Management API (GUI-005): `manager.extension.list`, `manager.update.check`, `manager.repair`, `manager.logs.clear`, `manager.storage.grant`/`.revoke` and `manager.profile.list`/`.load`/`.save`. Storage paths and profile names are validated before any handler runs, and the mutating ones accept `--idempotency-key`. `tx extension list`, `tx logs clear`, `tx update check` and the `tx storage` changes gained real JSON output.
- Fix the browser Control Center failing to load its state: `manager.info` and `manager.state` had been listed for its snapshot, but reply in the plain command shape the snapshot reader rejects.
- Fix `--json` failures printing nothing on stdout. Any failed command now returns one JSON document with the reason: `manager.error` for `tx ...`, `error` elsewhere. `tx logs show --json` no longer escapes its content twice.
- Fix the GTK install wizard closing its progress view as soon as the install started, and never recognizing a finished job. It now polls off the GTK thread and can be closed while the install carries on.
- Fix `--json`, `-h`, `-y` and similar flags after `--` being taken by Ternux instead of the guest command, as in `tx distro exec debian -- node --version`.
- Fix scheduled jobs being recorded as enabled when `crontab` is missing or refuses the change, and `schedule create --id` without a value hanging. A `--timezone` other than the device's is not applied by cron; the commands now say so.
- Fix `tx tui` keeping a "Could not read manager state" message after the manager had recovered, `manager.backend.set` accepting `llvmpipe` (which it cannot set), and `tx extension install` never printing its post-install notes.
- Override `domutils` to 4.1.2 for the site build, which clears the four high-severity advisories `npm audit` reported through `svgo`. The phone CLI has no npm dependency and was never affected. CI no longer reformats the site source before checking its formatting, so an unformatted page now fails.

- Begin bringing the remaining CLI-only commands under the one typed Management API (GUI-005), so the GTK, terminal and browser clients can reach them instead of each shelling out to a different top-level command. This batch registers nine read-only operations -- `manager.info`, `manager.state`, `manager.benchmark`, `manager.backend.show`, `manager.gpu.show`, `manager.theme.show`, `manager.wallpaper.list`, `manager.profile.show` and `manager.logs.list` -- each delegating to the exact function its `tx <command>` spelling already runs, so there is one implementation and one JSON shape per command. `tx storage status`, `tx extension list` and `tx update check` were left out of this batch on purpose: they emit no JSON at all today, so registering them would hand clients unparseable text; they need JSON output before they can join the registry. Also adds JSON output to `tx storage status`/`tx storage list` (which had none at all) and registers them as `manager.storage.status`/`manager.storage.list`; the human-readable text output is unchanged. A second batch adds `manager.verify`, `manager.theme.list`/`.set`, `manager.backend.set` and `manager.wallpaper.set`, each with a real argument-kind contract (backend names are checked against the supported set; theme and wallpaper names must be short identifiers), so a bad value is rejected before any handler runs.
- Add `tx tui`, a terminal client of the same typed Management API the CLI, the native GTK window and the browser Control Center use. Built on Python's stdlib `curses`, so it adds no dependency and works over a plain SSH session where neither X11 client can run. It manages guests, the manager service and Termux:Boot autostart, SSH, backups, scheduled jobs and diagnostics, shows the installer's own TERNUX wordmark, and dims operations the manager does not expose to this client instead of hiding them. `tests/tui_cli.sh` drives it in a real PTY, asserts it reaches guest state only through `tx ...` (never proot-distro or the state directory), and asserts its wordmark has not drifted from the installer's.
- Add `tx web` as the browser Control Center's primary command name, and give `tx gui` its own `tx -h` tree row and `tx gui -h` help text. `tx gui` was a real, working command that appeared nowhere in `tx -h` and answered `tx gui -h` with "No help available", and `tx control`'s one-line entry never said it opens a web UI -- so neither client was discoverable from the help output. `tx control` keeps working as the older published name.
- Fix the native GTK Manager's "Install guest…" and "New job…" buttons doing nothing: both open a `Gtk.Dialog` subclass that assigned `self.window`, which collides with `GtkDialog`'s own read-only `window` struct field (its parent `GtkWindow`) and raises `RuntimeError: field is not writable`. Raised inside a GTK signal handler, PyGObject printed it and carried on, so the buttons simply looked dead. The `Gtk.Box`-based sections were unaffected, which is why only these two dialogs broke.
- Stop discarding the native GUI's stderr. `tx gui` launched the window with `>/dev/null 2>&1`, so the exception above left no evidence anywhere; output now goes to `$TERNUX_LOG_DIR/gui.log`.
- Fix the native GTK Manager becoming badly unresponsive: every section's periodic `refresh()` ran its `tx ...` subprocess calls synchronously on the GTK main thread, so once enough sections existed (status, displays, boot, ssh, schedule, backup) a single 5-second refresh tick blocked the UI for several seconds. All refreshes now run on a worker thread and apply results via `GLib.idle_add`, and `tests/gui_cli.sh` gained an AST-based regression guard that fails if any section's `refresh()` calls a CLI helper without handing off to a thread.
- Add `tx backup remove BACKUP_ID` (`manager.backup.remove`), the missing counterpart to `backup create`/`restore` -- there was previously no supported way to delete a backup archive at all. Validates the ID shape (rejecting path traversal), takes the same `flock` as `backup create`, never touches any other backup, and is surfaced as a per-backup Remove button (with a confirmation dialog) in the GTK Manager.
- Add a Backup section to the native GTK Manager (inventory, Create backup, Recover, and per-backup Restore/Remove), and tag `manager.backup`/`.create`/`.recover`/`.restore` for the `gtk` client so they are reachable there.
- Reorganize the GTK Manager behind a Services/System sidebar with a scrolled content area, instead of one long always-visible column that grew taller than many phone screens once Backup and Schedule were added.
- Order guest rows in the GTK Manager by assigned display number (debian :1, ubuntu :2, kali :3, alpine :4) instead of the CLI's alphabetical ordering, which made the display column look mis-numbered.
- WINDOWFIT-001: verify dynamic resize/constrain behavior directly on the reference device, driven through `xdotool`/`xwininfo`/ImageMagick `import` against a live desktop session -- forced a real terminal window off-bounds and oversized, confirmed via the daemon's own log that it was reactively reclamped back into the live work area, and confirmed via screenshots that the Green-themed borders/title bar render correctly throughout. Physical device rotation itself was not separately exercised (the daemon's code path for both is identical), so this remains the one open nuance.
- SECURITY-006: close two of the three reference-device evidence gaps named in `docs/project/KDF-MIGRATION-ADR.md` §7 -- a clean idle-baseline latency pass and a repeated-login stability pass (50/50 correct, 10/10 wrong-password rejections) through the real production `_tnx_argon2_hash`/`_tnx_argon2_verify` functions, plus a sustained higher-duty-cycle thermal check (717 runs/120s, +1.4°C, well under the throttle-warning threshold). An explicit memory-pressure run remains the one open evidence item.
- Add a native GTK Scheduled Jobs panel (SCHED-001) to the Manager window: lists every job `manager.schedule.list` reports, a "New job…" dialog wrapping `manager.schedule.create`, and per-job enable/disable/remove (remove confirmed through a modal dialog) -- mirroring the existing SSH panel's CLI-wrapping pattern.
- `tx boot enable`'s generated Termux:Boot script now also starts cronie's `crond` on reboot if it is already installed, before starting the manager service, so a scheduled job enabled through `cron enable`/`schedule enable` actually survives a reboot; it never installs cronie.
- Generalize Termux:API's companion-app detection (`cmd`/`pm package path` with a `list packages` fallback) into a shared `tnx_detect_android_app_installed()` helper in `lib/detect.sh`, and add Termux:Boot and Termux:Styling companion-app detection on top of it. `tx info` gains a Companions section reporting all three apps plus the `termux-api` and `termux-x11` packages.
- Add a typed, mutating `manager.guest.uninstall` operation (same guest-name-plan/idempotency-key/`PLAN_STALE` contract as start/stop/restart), wrapping `tx distro uninstall NAME --yes`; `lib/ternux-gui.py`'s native Manager window gains an uninstall button per guest, confirmed via a dialog before it runs (GUI-002 Phase D slice 1).
- Remove the Crimson theme entirely; Green is now the only theme (THEME-002, Crimson-removal half). Update `docs/project/THEME-ARCHITECTURE.md` and the public capabilities pages to match.
- Harden Termux:API companion-app detection with a `pm`/`cmd list packages` fallback and a longer timeout, for devices where the `path` subcommand's binder call was failing or timing out.
- Fix `tx info`'s CPU core count to read `/sys/devices/system/cpu/possible` (every core the kernel knows about) instead of `nproc`/`/proc/cpuinfo`'s online-only count, which under-reports on devices with power-gated big.LITTLE clusters.
- Replace the 30-wallpaper (15 concept × Green/Crimson) gallery with 5 new, Green-only concepts (WALLPAPER-002): Infinite Computing, Cosmic Perspective, Digital Nature, Workstation in Your Pocket, Connected World.
- Add a consistent keyboard-focus outline across all four Green theme CSS files and both native GTK apps' inline stylesheets (THEME-002 polish pass) — the one real, verifiable gap found in an otherwise already-thorough theme.
- Document all 31 registered `tx manager` operations in `tx -h`/`tx manager -h` (HELP-001) — 13 were previously missing (`boot`, `doctor`, `guest start/stop/restart/uninstall`, `job status`, `schedule list`, the `start/stop/restart` daemon trio), despite all working. `tests/manager_help.sh` now regression-guards every operation registered in `lib/manager.sh` against the help text, so this can't silently drift again.
- Fix `tx gui` failing by default on a fresh install (GUI-003): it now offers to install its missing native-GUI dependencies on the spot (one confirm, defaulting to yes) instead of only printing a `pkg install` hint and exiting. The base install phase stays opt-in, so install size is unaffected for everyone who never runs `tx gui`.
- Add a GTK SSH management panel to the native Manager window (GUI-004): status (installed/running/port/enrolled-key count), Start/Stop, and a key-entry field to enroll a new public key — wrapping the existing `tx ssh`/`.enroll`/`.start`/`.stop` CLI operations, now also tagged for GTK.
- Polish the native GTK Welcome Center (WELCOME-001): its subtitle now shows real live backend/renderer and installed-guest-count info instead of a hardcoded line, and section separators improve the visual layout.
- Camera/mic permission UX polish (PERM-001): Ternux Camera's permission-error message now comes with a one-click "Retry after granting permission" button instead of only a static instruction; Ternux Sound Recorder's existing retry path (its main action button) is now called out explicitly in its own hint text.
- Complete GUI-002 Phase D's remaining piece, the guest install wizard: a new typed `manager.guest.install` operation (no `plan_id`, since the guest doesn't exist yet) wraps `tx install --distro NAME --resume --yes`, threaded through the same durable-job machinery `--background` already uses for start/stop/restart, reporting each real install phase as `tnx_install`'s own resumable phase loop runs. The native GTK Manager gains an "Install guest…" button and wizard dialog (v1: the 4 maintained profiles, no workload picker yet).
- SCHED-001 second slice: general multi-job `tx schedule create|update|enable|disable|remove`, built on the same durable record and crontab-marker convention the single `backup-create` job already used, so either CLI surface can act on either job. Adds a real five-field cron grammar validator (per-field numeric range checks, `*`/list/range/step syntax) and zoneinfo-backed timezone validation where a zoneinfo database is present. Jobs remain restricted to an explicit allowlist of schedulable operations (today just `manager.backup.create`) — never an arbitrary command. Concurrency/missed-run policy, run-now/cancel, run history and script-job providers remain open; see SCHED-001 in `docs/project/REQUIREMENTS-TRACKER.md`.

## [3.5.0] — 2026-12-21

- Package Ternux's Binder/FastRPC broker and launcher (`tools/llama-htp/`) into the `llama-htp-experimental` release asset so the managed `tx extension install llama-htp-experimental` path works; the prior published asset lacked these files and installation was disabled. Known-answer re-verified on Redmi Turbo 4 Pro / SM8735 (HVX matmul, flash attention off, full HTP0 layer placement, clean broker shutdown). HMX matmul and flash-attention numerical correctness remain open and unqualified; see `docs/ACCELERATOR-QUALIFICATION.md`.
- Fix `tx distro_user` resolution in `lib/extension.sh` to respect a guest's own per-distro username instead of only the host's global default user.
- Consolidate ternuxx into ternux: native, read-only-first `tx manager adb/backup/ssh/cron` diagnostics, with mutating follow-ons for backup create/restore and SSH/cron enable-disable, each hardened against the security defects an owner review found in the source branch (PR #397).
- Add experimental Hexagon HTP and sustained Vulkan inference benchmark reports, including a 10-minute sustained-load thermal/throttling test and documented caveats about background-app confounds (PRs #412-#415).
- Rebuild the Ternux website from the information architecture up and redesign it as a rack-and-rule Linux workstation console UI, then rebrand to the product Green colorway (PRs #407-#411).
- Relicense Ternux's own source from Apache License 2.0 to GPL-3.0-or-later, keeping the core free and open source. Releases already published before this change remain under Apache-2.0; this applies going forward. See `docs/project/REQUIREMENTS-TRACKER.md` for the decision record and the closed proposal this supersedes (PR #35).
- Keep the installer wordmark stationary while its colors transition faster; center the full Ternux name in the completion screen.
- Bound the guest X11 readiness wait and add evidence-first black-screen guidance; the reported already-ready black screen remains under investigation.


- Remove the extra logo box; gently slide the FIGlet wordmark within the existing frame and highlight next-step commands.


- Replace the temporary badge with a full slanted FIGlet-style TERNUX wordmark inside a colour-cycling border.
- Wrap long optional-workload and guest-profile picker text on narrow screens; preserve the full selected-profile summary and controls, and use a scrolling prompt on very small terminals.
- Clarify installer branding: the terminal banner is a gradient ASCII block-letter wordmark; the graffiti/bubble-letter monogram and spray-stencil treatment refer to the brand assets, not the terminal renderer.


- Replace the installer wordmark with a bordered ASCII monogram and gentle color cycle; compact terminals retain the text header.
- Refresh both documentation scope inventories and add a tracked-path regression.


- Move the install recap out of the dashboard into scrollback, avoid duplicate
  single/multi-guest next steps, and show guest-specific user/root shortcuts.
- Animate the ASCII wordmark with a restrained terminal-color wave; no-anim
  freezes it. The phase bar counts completed phases rather than presenting a
  running final phase as finished.
- Make `tx guides` explain host-shell shortcuts and align the bilingual site
  GPU-stage label and roadmap link.


- Refresh the tall installer dashboard wordmark and report locale/font guest
  APT package progress when status-fd events are available, including
  multi-architecture package names. Other operations may not report progress.
- Native Terfetch now consistently displays the Android logo; guest logos remain unchanged.
- Locale/font APT attempts now log elapsed time and exit status. If a retry
  leaves packages unpacked, a bounded final dpkg recovery and dependency check
  run before reporting success or failure. The cause of device-specific slow
  libc transactions still requires device investigation.

## [3.0.0] — 2026-11-30

The next-generation platform release: live desktop theming, a wallpaper gallery, real
installer download progress, an advanced log viewer, a native Welcome
Center, a refreshed brand identity, and a CLI design-token foundation.
Debian, Ubuntu, Kali Linux, and Alpine remain the four verified desktop
profiles; no new distro support shipped in this release.

- Add live-switchable Green and Crimson desktop themes (`ternux theme
  show|list|set <Green|Crimson> [DISTRO]`), each with matching GTK2/3/4
  and xfwm4 asset sets, per-guest selection, and managed-section markers
  so switching never clobbers a user's own GTK CSS edits.
- Add a Wallpaper Generator, Apply Manager, and Gallery
  (`ternux wallpaper list|current|set|refresh [DISTRO]`): 15 named
  concepts in both Green and Crimson colorways (30 wallpapers total),
  reusing the existing versioned-migration pattern so re-runs never
  overwrite a user's chosen wallpaper.
- Add a progress-event bus and wire real APT download/install progress
  (byte/percent/package via `-o APT::Status-Fd`) into the installer
  dashboard's phase task row, replacing the previous plain
  task-started/done/failed state with a live `<phase> - <package> <percent>%`
  readout.
- Add the Advanced Log Viewer (`ternux logs view [FILE]`): live-follow,
  `/` search with `n`/`N` next/previous, scrollback paging, and export
  (search matches or the whole buffer), built on the existing
  geometry/SIGWINCH primitives.
- Add a native GTK Welcome Center that opens on first successful GUI
  launch, reads the live Green/Crimson theme to style itself, and lists
  the current command set including the new wallpaper/theme/log-viewer
  commands; fixed the GTK app being wrongly ordered behind a
  website/zenity fallback that could never actually trigger.
- Fix the first-boot XFCE theme/wallpaper flicker by moving theme asset
  preparation earlier in guest setup, and add timing instrumentation
  around the X11-ready/XFWM4-ready/panel-ready/desktop-ready boundaries.
- Redesign the native Terfetch Workstation mark and replace its
  managed-distro-logo rotation with eight new tech/science marks (atom,
  circuit, DNA, rocket, satellite, telescope, radar, flask) plus a
  redesigned, dense-filled-art version of Sobuj's personal monogram;
  PRoot guests are unaffected and keep showing their own distro logo.
  Add a 3-line stacked layout with a protected monogram region for
  terminals too narrow even for the compact bracket tag.
- Add a graffiti-style brand identity: a bubble-letter "T" monogram and
  full "TERNUX" wordmark with spray-stencil texture. Wire the monogram
  into the website's favicon set (SVG, ICO, PNG at standard sizes)
  replacing the generic placeholder icon, the wordmark into the
  README/bn README header, and an ASCII rendering of the monogram into
  the successful-install celebration banner.
- Extract a single canonical Green/Crimson color-token table
  (`tools/ternux_palette.py`) shared by the theme and wallpaper
  generators and the hand-maintained CSS/themerc/terminalrc files, with
  a drift-detection test so future color changes can't silently fall
  out of sync across the three.
- Fix a CLI status-tag spacing inconsistency across command output, and
  refresh `ternux guides` to document the new `ternux wallpaper`,
  `ternux theme`, and `ternux logs view` commands.
- Harden-test the existing adaptive terminal UI (SIGWINCH/resize
  handling, kernel-measured geometry) and desktop/window management
  (Window Fit) against real-device scenarios; both already worked
  correctly, so no rewrite was needed.
- Reconcile English/Bengali project status and the document-scope
  inventory with the completed release gate and current next-version
  boundary.
- Fix stale update-lock recovery status propagation and add regression
  coverage for stale locks with and without recovery journals. Add a
  ShellCheck error-level CI baseline for production shell sources.
- Add a branded wordmark banner to the standalone installer: a
  cyan-to-magenta gradient bubble-letter "TERNUX" mark with a tagline,
  printed once before the Install Plan summary, with a plain-text
  fallback on terminals too narrow for the full mark.
- Make the fixed-row installer dashboard's own header show the same
  gradient wordmark for the whole install on terminals wide enough to
  spare the rows, instead of a one-time flash beforehand; replace the
  dashboard's duplicate plain title with the tagline when the wordmark
  is shown.
- Give `tx -h`/`tx --help` a distinct "Command Reference" header
  instead of opening with the same wordmark/tagline/description lines
  as `tx guides`, so the two screens are no longer easy to confuse.

## [Historical source tag] — 2026-11-19

### Android diagnostics

- Add bilingual phantom-process guidance for native Termux ADB, Shizuku `rish`, and computer ADB, including shell identity checks, DeviceConfig sync scope, verification, rollback, and the current Android 16 device observation.

### Desktop reliability

- The published source release preserves a user's window position after resizing; the window is moved only when needed to keep it inside the X11 work area. Added geometry regression coverage and verified the behavior in a live Debian/XFCE session.
- Ctrl zoom shortcuts now reach the focused X11 application immediately; Ternux replays the key before XFCE Terminal preference I/O. A synchronous passive keyboard grab allows the event to be replayed safely; Ctrl+Shift+= and Ctrl+- were verified in a live Debian session, including a visual zoom-in/zoom-out comparison.

### Installer

- Keep each package-manager launcher under its native name: Synaptic Package Manager, APK, Pacman, DNF, Zypper, or XBPS. Non-APT entries use their distro's native tools for refresh, upgrade, search, install, remove, and package listing; duplicate Synaptic entries are hidden.
- Detect guest IPv6 default-route availability before APT work, prefer IPv4 when IPv6 has no route, and retry failed APT operations once with the alternate IP family; apply this to base bootstrap and optional package installs. Map Ubuntu's `godot` selection to its available `godot3` package.
- Resume now compares the requested optional workload set with the set recorded after a successful extras phase, so adding Blender or ADT to an existing guest reruns that phase. Noninteractive multi-distro installs also retain and require the supplied shared startup password instead of clearing it before guest setup.
- ADT selection now adds the SDK, command-line tools, platform-tools, and installed build-tools paths to the guest user's profile, Bash, and Zsh startup files. `doctor` resolves an `auto` GPU route before comparing it with the recommended route, avoiding a false mismatch warning when both select Zink.
- Fix interactive numeric multi-selection so Blender + Ternux ADT Build Tools are passed together without toggling a neighboring workload. Preinstall ADT prerequisites in the guest-root package phase. Add Alpine APK support for Blender with Xvfb, `xvfb-run`, NumPy, and `python3-requests`; include `python3-cattr` and `python3-requests` for the APT Blender package; Alpine's musl/PRoot runtime cannot execute the integrated glibc ADT tools, so the selector rejects ADT there. Live Blender/ADT checks pass on Debian, Ubuntu, and Kali; Alpine Blender passes.
- Use the full immutable commit SHA in codeload URLs so the requested archive root and verified SHA-256 match the pinned source snapshot. Termux:API detection now falls back to Termux `pm path` if Android's `cmd package path` query cannot confirm the installed companion; a regression test covers the false-negative case.
- The one-command installer now retries the script download with wget when curl cannot start or fetch it. The standalone bootstrap and CLI fallback share a checksum-verified source snapshot kept in sync with current installer and CLI code; regression tests verify the fallback and snapshot freshness.
- Large desktop setup scripts now stream into the guest over stdin instead of exceeding Linux's per-argument limit. Installation guidance explains how rerunning the current one-command installer resumes an interrupted guest.

### Terfetch

- Export the one-time startup guard so nested interactive shells and terminal integrations do not repeat the automatic Terfetch display; the explicit `terfetch` command still redraws it on demand.
- Native Termux now randomly selects Android, a compact Ternux Worklab mark, all 15 managed distro logos, or a large SOBUJ monogram. Guest logos remain fixed to each distro. Terfetch switches to a stacked layout in narrow terminals so logos stay clear of system details. Added environment, architecture, package-manager, locale, init, privilege and user details; values fit terminal width. The CLI help now centers the Ternux name, Workstation In Your Pocket tagline, description and version, and groups its color-coded command tree, aliases, options and examples. The quick guide and system information use matching section colors and aligned fields; distro help lists user/root shell shortcuts. Locale generation and font-cache refresh now have hard deadlines, so a slow post-APT font step cannot leave setup waiting indefinitely.

### Control Center

- Added loopback-only, confirmation-bound start/stop actions for installed Ternux desktop guests, with idempotent durable job records, restart reconciliation, a 30-day terminal-job retention window, and display-migration safety guards. The partial implementation is source-only and is not in the withdrawn earlier package; device-browser rendering remains unverified.

## [Withdrawn source-tag release] - 2026-11-13

### Guest profiles and installer

- Expanded named guest profiles across APT, APK, pacman, DNF, Zypper and XBPS families, with independent per-guest launchers/settings, sequential multi-guest installation and guarded `start/stop/restart DISTRO` commands. The installer profile picker now shares the optional-workload keyboard checklist (arrows or `j`/`k`, Space/number toggle, Enter confirm) and identifies supported profiles and their evidence. The standalone bootstrap now accepts `--distros LIST` for repeatable multi-guest installs, and its help documents the option. Debian, Ubuntu, and Alpine are the only desktop profiles qualified at that time on the documented device. Ubuntu uses its snapd-safe Mozilla ESR recipe and distro-matched graphics stack; other recipes were not qualified at that time. The English and Bengali homepage copy buttons both copy the exact one-line installer command.

### Release operations

- Production Pages deployment now requires an explicit `workflow_dispatch`; merging routine source or documentation changes no longer deploys the live site automatically.

### Desktop experience

- Added Celestia astronomy simulator as an optional ARM64 workload. Its publisher-signed package metadata and package hashes are verified before install; astronomy data is opt-in and the default desktop stays lean.
- Ternux Camera now corrects EXIF rotation and fits its capture actions into a compact two-row phone layout. The desktop theme adds original, larger touch targets for minimize/maximize/close and icon mappings for every audited base application with a hard-coded icon path. Fifteen original portrait-first wallpapers are available in the selector.
- Added an on-demand, low-resource GTK Sound Recorder to the base desktop and panel. Mic capture starts only after Start; save as AAC/M4A or locally encoded MP3 inside Debian at `~/Music/Ternux`.


### AI artifact delivery

- Added managed, checksum-verified llama.cpp CPU/Vulkan and Stable Diffusion CPU/Vulkan extensions, plus an experimental device-specific HTP artifact. Fresh installs can opt in to eligible workloads; model weights stay user-managed. These are preview/experimental paths, not production-qualified AI products; see the release plan for current limits.


### Storage privacy

- Android shared storage is no longer mounted or permission-requested during setup by default. `ternux storage grant /sdcard/Folder` exposes only a chosen existing directory to new guest sessions; list and revoke commands are available. Generated desktop and shell aliases validate the same private allowlist.

### CLI reliability

- Fixed state updates for stored URLs and paths; the GPU updater can now be rerun without `sed` replacement errors. Added a focused regression check.
- Pinned the standalone host-CLI fallback to the reviewed source commit and SHA-256 already used by the installer bootstrap; mismatched archives now fail before extraction or installation. Refreshed both pins when the interactive profile checklist landed so the one-command `curl | bash` path loads the current installer instead of a stale Debian/Ubuntu-only prompt.

### Desktop reliability

- `ternux start` now brings the Termux:X11 activity to the foreground and reuses a live XFCE session when launcher state is stale, preventing accidental duplicate launches and a missing desktop view.
- Fixed the GTK 4 theme's invalid built-in stylesheet resource path. On Debian Trixie GTK 4, the old Adwaita resource did not exist and caused a theme parser error; the theme now imports GTK's bundled dark stylesheet. The live pavucontrol launch no longer emitted that parser error, and its OpenSL ES Output controls rendered visibly. The release audit recorded a successful menu-entry launch with readable Playback and OpenSL input controls; repeated launch behavior is not part of the qualification claim at that time.
- Verified menu-entry-launched PulseAudio Volume Control on the connected Xfce desktop: Playback controls and the OpenSL input are readable in the shared dark theme. The microphone source returns to idle when the app closes.
- Fixed intermittent black PulseAudio Volume Control windows by keeping `GALLIUM_DRIVER=zink` scoped to GPU workloads instead of exporting it to every desktop app; the desktop still selects accelerated Zink through `MESA_LOADER_DRIVER_OVERRIDE=zink`.


### Performance

- Added the exact Mesa source-tag license overview and license texts to the Termux package; `ternux gpu update` now checksum-verifies and installs them beside the pinned Turnip driver. The live Debian update passed notice verification. The release includes the source-tag license overview and notices; exhaustive binary-to-source mapping and transitive-license review remain follow-up work, not a release gate at that time.

- Updated the pinned Turnip source to Mesa 27.0.0 after its checksum-verified archive passed staged Vulkan enumeration and Zink GLX checks on Adreno 825; a short interleaved small-model sample measured a 27.2 tok/s median versus 26.6 on the previous driver.
- Pinned the bundled JetBrainsMono Nerd Font to v3.5.1, verify its SHA-256 before extraction, and use the 7.3 MB xz archive instead of the unpinned 100+ MB ZIP.

- Removed Turnip's forced `sysmem` debug mode from the Zink desktop launcher so the driver can choose system-memory or tile-memory rendering per workload. A separate cool-device performance comparison was not part of that release evidence.

### Desktop welcome and media

- Added Ternux Camera and Photos one-click panel launchers and Ristretto as the default image viewer. Camera captures validate JPEG output in Termux app storage, then save inside Debian at `~/Pictures/Ternux`; the app previews photos after capture. Termux:API does not expose a continuous live preview stream. The selector now includes fifteen distinct portrait-first branded wallpapers.

- Made the first-GUI welcome flow one-time per guest user whether or not Firefox ESR is installed. On the first GUI run Firefox opens the project website, or a welcome guide appears without a browser; later boots do not redirect.
- Added Zenity to the Debian desktop base so the no-browser welcome dialog is available on fresh installs and upgrades. Raised the base installed-size estimate to about 4 GB to include the added fonts, IBus, themes and window-fit helper.
- Added Noto Bengali fonts and the Avro IBus phonetic keyboard by default (English-first, Ctrl+Space switch), Xfce Task Manager and Mousepad. The graphite-and-emerald Ternux theme now covers GTK apps, menus, panel and window frames, with branded app, folder, Thunar-action and panel icons; Adwaita remains a neutral fallback for unmapped apps. An event-driven Devilspie2 rule fits oversized windows to the live X11 screen. The first-run guide adapts to the display. VLC defaults to XCB output and a compact mobile layout. Added a minimal system D-Bus and correctly owned ICE socket to reduce PRoot desktop startup errors.

### Termux APT packaging and installation

- Made the install-time Termux:API microphone-permission probe use a private, unique temporary file, stop only the recording whose output path matches that probe, and leave an existing recording untouched. The API still records to files; live desktop input remains the separate on-demand PulseAudio OpenSL source.
- Fixed the doctor renderer probe to pass the active Termux:X11 display into the Debian guest instead of reporting unknown when the command starts outside Xfce.
- Added `ternux gpu update` (also `ternux backend update`) to refresh the pinned, SHA-256-validated Debian Turnip userspace driver on Zink devices; it explicitly leaves Android vendor drivers to the OS.
- Made the optional Firefox website welcome a first-GUI-run action per guest user; later desktop boots do not redirect. PulseAudio Volume Control now uses Debian’s stock menu entry without a per-app launcher environment override. Replaced detached session-bus startup with supervised `dbus-run-session` and IBus helper cleanup to prevent orphaned desktop processes from accumulating after restarts.

- Replaced the installer’s oversized duplicate wordmark and patterned frame with a compact mobile header and clean separators; expanded portrait log space, kept routine APT chatter in the full log instead of the dashboard, and added renderer assertions.
- Fixed black Termux:X11 screens with the documented legacy drawing mode; the managed XFCE launcher applies the shared Ternux GTK and icon theme after the session bus is ready.
- Fixed PulseAudio bridge port collisions: the desktop launcher now tries loopback ports 4713–4722 and passes the selected endpoint into Debian, instead of silently launching with an unrelated listener.
- Added a Termux `ternux` package manifest and reproducible local APT repository builder. It checks package identity and SHA-256, pins signing to the configured primary-key fingerprint, exports only the public key, refuses symlinked artifact roots, rejects stale packages, and removes stale signatures on unsigned rebuilds. CI builds unsigned review artifacts; a manual release workflow publishes only when package metadata and source version agree. `pkg install ternux` installs the host CLI; desktop provisioning remains an explicit `ternux install` step.
- Routed package-manager calls through a wrapper that clears inherited `LD_LIBRARY_PATH`, so external CLI-bundled C++ libraries cannot break Termux APT tools.
- Fixed lazy-loaded `doctor` associative-array scope under Bash 5.3.
- Updated the locked transitive `undici` dependency to 8.12.4; `npm audit` reports no known vulnerabilities.

### Installer dependency recovery

- Provisioned Debian Backports runtime libraries when the experimental HTP
  extension is selected.
- Run ADT command-line tools before SDK components so `sdkmanager` exists for
  version resolution.
- Provisioned a user-local Node.js 22 runtime when Claude Code is selected and
  added bounded retries for transient Hermes installer network failures.

### A deeper doctor

- Reworked `ternux doctor` into categorised checks (`system`, `host`, `guest`,
  `graphics`, `extensions`) with `--quick`, `--strict` and category filters. The
  JSON gains `schema_version`, `summary` and `checks[]` while keeping the
  original keys. It now inspects installed extensions, including the package,
  version, runtime libraries and launcher files.

### Website and CLI reliability

- Set the hero words to `LINUX` and `লিনাক্স` in their respective languages,
  with matching “Workstation In Your Pocket” taglines, and changed the falling
  background glyphs to repeat `TERNUX` instead of random characters.
- Kept the title letter shapes readable while `TERNUX` falls inside them,
  increased the ambient field at the page margins, and replaced the system
  map's vertical list with six softly animated open nodes.
- Reordered both homepages as host device → system map → first boot → Android
  development → compute paths → verified 3D output, and added a moving wireframe
  mesh to the render timeline.
- Fixed the mobile `LINUX` title clipping and canvas glyph misalignment, kept
  the phone illustration caption clear, and used bundled typefaces so Android's
  system font cannot alter the site typography.
- Kept homepage sections visible without JavaScript and made wide documentation
  tables scroll within the article on narrow screens.
- Made successful quiet `logs clear` return success, and isolated smoke-test logs
  from the workstation's own log directory.

### Installer chooser and terminal interface

- Reworked the install screen as an adaptive, animated terminal interface with a
  five-row TERNUX wordmark, device/resource details, and clearer progress and
  task status. Optional programs and available Ternux prerelease extensions can
  be selected individually; Android SDK and ADB setup points to ADT's own
  installer.

### Rendering from an agent

- Added `tools/blender-gpu-mcp/`, an MCP server over the tested headless route
  (`DISPLAY=:9 GALLIUM_DRIVER=zink blender -b --factory-startup`) with three
  tools: `gpu_check`, `render_script` and `render_blend`. Python standard library
  only, local stdio only, and `--factory-startup` is kept so the measured
  baseline does not change. It reports the two GPU-path failures by name —
  `EGL_BAD_MATCH` for a missing display, `Illegal instruction` for an llvmpipe
  selection — instead of leaving them to look like scene faults. Measured
  2026-10-14: renderer `zink Vulkan 1.4(Adreno (TM) 825 (MESA_TURNIP))`, one
  320x180 EEVEE Next frame in 2.49 s.

### Accelerator qualification update

- Repeated the Qwen2.5 1.5B Q4_0 arithmetic known-answer prompt on the pinned
  llama.cpp b11582 package: CPU and Vulkan on Adreno 825 both returned `4`.
  Vulkan device enumeration named Adreno 825.
- Rendered 600 consecutive 1280x720, 16-sample EEVEE frames in one Blender
  process. All frames completed; the median was 1.49 seconds, Android thermal
  status remained 0 and sampled skin temperature peaked at 44.5 C. This is a
  roughly 15-minute sample, not multi-hour qualification.
- Added a pinned Linux ARM64 llama.cpp CPU + Vulkan build workflow and a
  checksum-verified `ternux extension list/install llama-vulkan` path. The
  b11582 artifact is published as a prerelease; the command installs into the
  selected Debian guest and leaves model files untouched. Its installed build
  passed a CPU and Adreno Vulkan known-answer check on SM8735.
- Debian, Ubuntu, and Alpine were the device-qualified desktop profiles in that release. The
  qualification is limited to the documented reference device and recorded tests.
- Turnip source downloads are pinned to upstream release
  `mesa-26.3.0-devel-20260824` and rejected unless the archive SHA-256 matches
  the release manifest. The release evidence covers the documented reference device; broader clean-device
  coverage and exhaustive ABI/license review remain follow-up work.

### A workstation, not just a desktop

- Retitled the project around what it has become: a real Linux workstation on an
  ARM64 phone, with no PC in the loop. The evidence-led framing is unchanged.

### Keeping the GPU driver across package updates

- New guide, [Graphics persistence](docs/GRAPHICS-PERSISTENCE.md): on recent
  Adreno hardware the Vulkan driver Debian ships can fail to recognise the GPU at
  all, so a newer Turnip is what makes the Zink route work rather than an
  optimisation. Measured on an Adreno 825, Debian's `mesa-vulkan-drivers
  25.0.7-2+deb13u1` enumerated no Adreno device — only `llvmpipe`.
- The guide documents an apt-safe layout under `/usr/local`, outside dpkg's
  reach, plus a `dpkg-divert` step that stops the GPU being enumerated twice.
  Verified by reinstalling `mesa-vulkan-drivers` with the new layout in place:
  the driver survived and `dpkg -V` stayed quiet.
- Recorded a limit of the previous hold-based protection:
  `apt install --reinstall mesa-vulkan-drivers` resets that package's selection
  to `install`, dropping the hold without reporting it.
- `ternux verify` now separates `turnip:present` (apt-safe layout) from
  `turnip:fragile` (driver on a dpkg-owned path, which an upgrade will revert)
  instead of only reporting presence or absence.
- `ternux guides` and the installer's next-steps summary link the new guide.
- The GPU phase now installs the driver under `/usr/local` and generates its ICD
  manifest there, carrying the archive's own `api_version`, then diverts Debian's
  manifest. Until now the installer wrote over the dpkg-owned paths itself, so it
  produced exactly the layout the guide warns about.
- `ternux repair`, the install verification, renderer detection and the Vulkan
  benchmark accept either layout, so an installation made before this keeps
  validating instead of looking broken.
- Four tests in `tests/focused.sh` hold the layout contract, including that the
  generated ICD is valid JSON carrying the archive's `api_version`.

### The test suite now runs on the hardware it targets

- `tests/focused.sh` reported five failures on a real Adreno device while passing
  in CI. Four tests depended on the host **not** having `/dev/kgsl-3d0`, and one
  reached the installed host CLI through a hard-coded path. All forty-seven pass
  on-device now.
- GPU, Vulkan and backend detection read `TERNUX_KGSL_DEVICE`; `uninstall.sh`
  reads `TERNUX_HOST_PREFIX`. Both default to the paths they replaced, so
  production behaviour is unchanged, and the tests set them instead of guarding
  on the real device node. Documented in [Configuration](docs/CONFIGURATION.md).
- One of those tests previously made a device run `exec` the user's own installed
  CLI and call `uninstall state --yes` through it. Only the test's redirected
  `HOME` kept that away from a real installation.

### The installer asks which guest to use, and measures wide glyphs correctly

- An interactive install asked for the user name and the shell but never for the
  guest distribution, so `--distro` was reachable only as a flag. It now asks,
  alongside the other two, showing each profile’s support status. Unattended runs
  are unaffected.
- Fixed a width-measurement bug the renderer's own first invariant describes:
  middle dot, bullet and braille render two cells wide on many Android fonts and
  all three sit **below** the CJK range, so the single "wide above U+2E7F"
  threshold counted them as one cell and the right border was pushed out. A
  proper table now covers arrows, mathematical operators, enclosed alphanumerics,
  box drawing, shapes, dingbats and braille, biased to two cells when in doubt:
  over-estimating clips a log line a cell early, which is cosmetic, while
  under-estimating shreds the frame. ternux's own frame is pure ASCII, so nothing
  in the table can narrow it — it only applies to text coming out of apt, dpkg
  and curl.

### The installer frame is no longer flush against the screen edges

- The frame kept a single unused column on the right and nothing on the left,
  so it sat hard against both edges — cramped on a phone, and asymmetric. It now
  keeps one gutter column on each side, with the drawing origin in
  `_TNX_FRAME_X` rather than a hard-coded column 1 at twelve call sites.
- `tests/ui_render.py` asserts the gutter on both sides, in all three geometries
  it already exercised. Its frame detection no longer assumes the rule starts at
  column 0, which is what it had encoded.

### Every workload documented, automatically and by hand

- New guide, [Workloads](docs/WORKLOADS.md): the exact package set each
  `--with-*` flag installs, read from the installer itself, with the manual
  equivalent of every one of them. Both routes are presented as first-class, so
  a workload can be read before it runs and a failed one can be finished by
  hand instead of starting over.
- It also records what the automatic route does beyond installing: the set is
  saved, `--resume` restores it without repeating the flags, and a workload
  failure is deliberately not an install failure.
- States plainly that `--with-llm` builds llama.cpp from source, that this is
  the current source-build route. Checksum-verified CPU/Vulkan extensions are
  available through the preview extension workflow; model weights remain user-
  managed and are not installed, copied or managed by any workload.
- Linked from the installer options, `ternux guides` and the documentation
  navigation, which now has fifteen destinations per language.

### Named guest profiles have family-matched setup

- `--distro NAME` selects a named PRoot profile. Debian, Ubuntu, and Alpine are the desktop guests qualified at that time; other recipes remain available but are not covered by that release support promise.
- Package-manager and graphics setup follow each guest family. Ubuntu keeps its snapd-safe browser route and its own distro-matched Mesa/Freedreno stack.
- Debian, Ubuntu, and Alpine use independent displays `:0`, `:1`, and `:2`, with matching user/root shell shortcuts and guest-specific `start`, `stop`, `restart`, and `verify` commands.
- Generic OCI images remain shell guests unless a Ternux desktop recipe is available.

### The Termux shell is a choice, and zsh arrives themed

- An interactive install now asks for bash or zsh when neither a flag nor saved
  state has chosen one, with the same deadline-and-default behaviour as the
  username prompt. Unattended runs are unaffected.
- `--shell bash|zsh` chooses without being asked; `--zsh` still works.
- Choosing zsh installs **powerlevel10k**, which was never implemented before:
  zsh was installed and left with no theme at all. The configuration wizard is
  disabled so an unattended install cannot stop at a prompt — run
  `p10k configure` when you want to restyle it. `--no-theme` or
  `TERNUX_THEME=none` skips it.
- A missing `git`, no network or an incomplete clone now warns and leaves zsh
  working without the theme instead of failing the phase or losing the aliases.
- `chsh` is called with stdin closed, so a `chsh` that wants a password cannot
  stall an install.

### Groundwork for a second guest distribution

- The guest container is resolved through `tnx_distro` and entered through
  `tnx_guest_login` instead of 35 copies of `proot-distro login debian`, so
  adding a distribution means writing its profile rather than making another
  pass over every call site. Resolution order is `TERNUX_DISTRO`, then recorded
  state, then `debian`.
- `TERNUX_DISTRO_VERIFIED` records Debian, Ubuntu, and Alpine as the three
  device-qualified profiles qualified at that time. Alpine's inconsistent synthetic Ctrl+Space event
  result is disclosed in the release report; it is not generalized as a pass.
- The launcher and the shell aliases are standalone files that never source
  ternux's libraries, so they keep a literal `proot-distro login <distro>`
  resolved when they are generated. A test generates both and reads what came
  out, which is how a regression in exactly that place was caught.

### Site

- The landing page, its social metadata and the site description carry the
  workstation framing, and link the graphics-persistence guide.
- Fixed: every documentation button on the Bengali landing page pointed at the
  English page. All nine now address `/bn/`, and `tests/docs_check.py` fails if a
  Bengali landing link ever leaves the Bengali tree again.

### Fixed

- The install-complete summary dropped its "Install tool help" line and printed
  `command not found` at the end of a successful install, in both the framed and
  plain output paths: the next-steps argument list was missing a line
  continuation.

---

## [1.4.0] — 2026-08-17 · release tagged v1.4.0 on 2026-09-19

### Animated installer dashboard

- Rebuilt the one-command installer frame as a persistent dashboard: a live
  device panel (model, Android, GPU, backend, memory), a fixed step progress
  bar, a framed scrolling log, and an animated copyright footer with a spinner.
- Borders now auto-fit the terminal and repaint on resize — including font or
  zoom changes and the on-screen keyboard — so log lines never wrap past the
  frame.
- Replaced the thin single-line frame with thicker double-line borders and
  clipped, color-coded log lines; the identity, progress and footer text is
  ellipsized instead of overflowing on narrow viewports.


### Installer renderer rebuilt — stable frame, readable log

The installation dashboard is rendered by a new engine. On real devices the
previous one could wrap log lines through its own borders, repaint the whole
screen several times per second, and expand package-manager progress into
thousands of scrolling lines.

**Fixed**

- **Frame integrity.** The frame no longer writes into the terminal's last
  column, so the pending-wrap state is never armed and a log line can no longer
  shift every row that follows it.
- **Repaint storms.** The screen is cleared only when it opens, when the
  terminal genuinely changes size, and when it closes. Resize detection compares
  raw terminal measurements with the previous raw measurement — never with the
  clamped drawing size — and is polled at most once per second, with `SIGWINCH`
  short-circuiting the poll.
- **Size detection.** The window size is read from the kernel through
  `stty`/`tput` with descriptor fallbacks, so a phase running inside a pipeline
  can still measure the terminal. When no measurement is possible the frame
  stays fixed instead of thrashing.
- **Progress floods.** Carriage-return output from apt, dpkg, proot-distro and
  curl updates one row in place instead of scrolling the log window away.
- **Split lines.** Partial reads are buffered, so a slowly produced line is
  reassembled rather than printed in fragments.
- **Log window content.** The window is redrawn from a dedicated stream log, so
  timestamped diagnostic entries no longer appear between package lines.
- **Terminal state.** The scroll region and cursor are restored on every exit
  path, including `SIGINT` and `SIGTERM`.

**Changed**

- Output bursts are coalesced to a readable rate and the remainder is reported
  as `... +N more lines`. Errors, warnings and phase markers are never
  coalesced, and the complete stream is always written to the log file.
- Closing the installer reserves rows for a short recap — outcome, phase and log
  path — as ordinary scrollback text.
- A terminal that becomes too small drops cleanly to plain scrolling output
  instead of drawing a broken frame.
- The per-line render path no longer forks a subprocess; clipping, padding,
  colouring and the animated signature use shell builtins only.

**Added**

- `--ui auto|dashboard|plain|off`, `--plain`, and the `TERNUX_UI` environment
  variable. `--no-anim` now only freezes the animation instead of affecting
  layout, and `TERNUX_COLS`/`TERNUX_ROWS` force a geometry for reproducible
  transcripts.
- `tests/ui_render.py`, run in CI: the installer is executed inside a real
  pseudo-terminal and replayed through a VT100 emulator that asserts border
  integrity, bounded repaints, progress collapsing, and correct re-fitting after
  a resize.
- Documentation for the installer screen, its renderer modes and its logs in the
  installation guide, the CLI reference, the configuration reference and
  troubleshooting, in both languages.

### Professional bilingual documentation experience

- Rebuilt both landing pages in a refined terminal design with clearer hierarchy,
  responsive layouts, local fonts, stronger accessibility, concise installation
  choices, evidence boundaries, and workload cards that open upstream repositories.
- Replaced the flat documentation-chip shell with grouped sidebar navigation,
  filterable page index, breadcrumbs, generated local tables of contents,
  previous/next navigation, edit and feedback paths, mobile drawer behavior, print
  styles, and a consistent project footer.
- Added mirrored English/Bengali documentation hubs and the complete Bengali
  benchmark/evidence archive, including all 66 captured scene values and caveats.
- Centralized the bilingual information architecture in `_data/docs.yml`; added
  repository authoring maps, reciprocal language metadata, a complete sitemap,
  corrected canonical URL configuration, and professional contribution guidance.
- Preserved measured, observed, reported-build, and untested distinctions across
  both languages and all redesigned surfaces.

### Archival real-device guide and installer hardening

- Rebuilt the README as an evidence-led, archival guide: exact renderer,
  measured glmark2 scores and all observed FPS ranges, architecture and backend
  interpretation, verification/benchmark protocols, workloads, FAQ, thermal
  guidance, limitations, and explicit separation of measured, observed,
  build-only and untested claims.
- Added `docs/BENCHMARKS.md`, preserving all 66 captured OpenGL/OpenGL ES scene
  results, test conditions, anomalies, evidence matrix and reproduction steps.
- Added one-command and full download-review-run installation routes plus
  English and Bengali manual procedures. Review instructions now cover every
  executable installer component, not just the entry script.
- Hardened backend normalization/detection, Turnip archive selection and staged
  extraction, launcher argument/env handling, PulseAudio loopback configuration,
  locale/user persistence, repair aggregation, verification, resumability and
  scoped uninstall documentation.
- Standardized supported command JSON and shared fatal envelopes while
  documenting which lifecycle commands remain human-oriented.
- Expanded English/Bengali troubleshooting, configuration, architecture and CLI
  references; workload cards link directly to Blender, llama.cpp and
  stable-diffusion.cpp upstream repositories.

## [1.3.1] — 2026-08-17

### Real-device installer recovery

- Replaced fragile human-output matching with one shared Debian-container probe.
  It understands PRoot-Distro 5's `list --quiet` interface, both current and
  legacy rootfs layouts, and older Alias/Status output, so an existing Debian
  container is reused instead of passed to `proot-distro install` again.
- Changed standalone bootstrap and fallback host-CLI acquisition from many
  independent raw-file requests to one validated source archive with bounded
  retries. The one-click route reuses that same extracted snapshot for bootstrap,
  host CLI and Debian guest companion installation.
- Removed the full-screen `termux-change-repo` dialog from the persistent install
  frame. Package setup keeps the user's current apt source and temporarily
  disables `pkg`'s all-mirror sweep; an unreachable source fails normally and can
  be changed manually before `--resume`.
- Fixed failed dashboard closure so it retains the actual failed phase and title
  instead of rewriting every error as `FAILED [11/11]`; only success advances
  the counter to the total.
- Preserved line-streamed logs, required-phase failure propagation, resumability,
  host/guest CLI verification, the 3–4 GB base and 10–12 GB complete estimates,
  and the visible Sobuj Miah installer identity.
- Added regression coverage for current/legacy PRoot-Distro layouts, existing
  Debian reuse, noninteractive repository handling, and a transiently failed but
  successfully retried standalone source-bundle download.

---

## [1.3.0] — 2026-08-15

### ternux CLI v1.3.0 — production modular CLI with documented JSON output

**Complete CLI redesign.** The CLI has been rebuilt from the ground up as a
thin dispatcher with self-contained command modules, proper help system and
consistent UX. Machine-readable JSON is available for the reporting commands
whose schemas are documented; interactive/lifecycle commands remain
human-oriented.

**New architecture:**
- `bin/ternux` is now a **thin dispatcher** (~80 lines): discovers commands
  via `tnx_cmd_*` function naming convention, lazy-loads libraries, handles
  global flags properly
- Every command function lives in its own library file (`lib/<name>.sh`)
- New `lib/help.sh` — centralized help system with per-command help functions
- New `lib/info.sh` — dedicated system information command module
- Command dispatch is **extensible**: adding a new command = add a
  `tnx_cmd_<name>()` function in a new `lib/<name>.sh` file

**Fixed UX bugs:**
- `ternux doctor --help` now shows doctor-specific help (was showing main help)
- `ternux profile --help` now shows profile subcommands properly
- `--help` after any command correctly dispatches to `tnx_help_<command>`
- Unknown commands now produce clear error messages with correct exit codes

**Standardized subcommand pattern:**
- Every command that takes subcommands validates them and shows usage on error
- Consistent `--help` handling at every level
- All commands return proper exit codes (0=success, 1=error)

**JSON output improvements:**
- `tnx_json_add_array()` with proper item escaping
- All JSON output uses consistent field naming (`snake_case`)
- Error JSON objects include `command`, `status: "error"`, and `reason` field
- JSON schemas documented in `share/templates/json-schema.md`

**New features added:**
- `ternux backend detect` — auto-detect the correct GPU backend
- `ternux update check` — check for updates without installing
- Proper `--version` flag on all command paths
- `TERNUX_QUIET` suppresses non-critical messages everywhere
- `TERNUX_VERBOSE` enables debug output consistently

**Refactored libraries:**
| Library | Lines | Status |
|---------|-------|--------|
| `bin/ternux` | ~80 | Thin dispatcher (was 532) |
| `lib/core.sh` | 239 | Shared foundation |
| `lib/help.sh` | 130 | **New** — centralized help |
| `lib/desktop.sh` | 168 | Self-contained lifecycle |
| `lib/doctor.sh` | 250 | Clean diagnostics + verify |
| `lib/backend.sh` | 95 | Backend management |
| `lib/benchmark.sh` | 164 | GPU benchmarks |
| `lib/info.sh` | 86 | **New** — system info |
| `lib/profile.sh` | 180 | Profile management |
| `lib/repair.sh` | 184 | Auto-fix engine |
| `lib/logs.sh` | 97 | Log management |
| `lib/update.sh` | 150 | Self-update |
| `lib/state.sh` | 86 | State queries |
| `lib/phases.sh` | 704 | Installation phases |

**Extensibility (plugin readiness):**
- Add a new command: create `lib/mycommand.sh` with `tnx_cmd_mycommand()`
- Add help: create `tnx_help_mycommand()` in `lib/help.sh`
- Command functions are auto-discovered via `declare -F`

**New documentation:**
- `docs/CLI.md` — complete CLI reference (every command, flag, and JSON schema)
- `share/ternux-completion.bash` — bash tab-completion for all commands

**CI/CD pipeline (new):**
- `.github/workflows/ci.yml` — ShellCheck, syntax check, 43 smoke tests, doc link check
- `.github/workflows/release.yml` — auto-GitHub-Release on `v*` tag
- `.github/dependabot.yml` — weekly GitHub Actions dependency updates

**Contributor tooling (new):**
- `.github/stale.yml` — 90-day stale issue auto-management
- `.github/FUNDING.yml` — GitHub Sponsors support
- Repository topics set: 14 discoverable tags on GitHub

**Repository metadata:**
- GitHub topics added: `termux`, `android`, `linux-desktop`, `gpu-acceleration`, `vulkan`, `zink`, `turnip`, `adreno`, `proot`, `xfce4`, `debian`, `no-root`, `cli`, `shell-script`
- README badges updated: CI status, release version, GitHub stars
- `.gitattributes` with proper line-ending rules

---

## [1.0.10] — 2026-08-15

### Installer v1.2.2 — perfectly-aligned live dashboard with full details

**Geometry engine (the box now lines up on every terminal):**
- New `padline()` measures ANSI-coloured lines by their VISIBLE width —
  measuring by bytes made every box row shorter than its border and cut
  escape codes mid-sequence, leaking garbage glyphs.
- CSI stripping moved from globs to sed: a bash glob `[0-9;]*m` means
  "one digit/semicolon then ANYTHING then m" (`*` is a free wildcard,
  not a quantifier) and was swallowing whole lines; sed's regex does it
  correctly.
- A UTF-8 locale is bootstrapped at startup so '✓' counts as one column
  everywhere; `_vtrunc()` does locale-independent character truncation
  (cut -c ignores the locale on some systems).
- Boxes carry right borders and a 2-column safety margin so nothing
  touches the terminal's auto-wrap edge.

**More dashboard details:**
- Device row: Android version, arch, model and RAM, captured in preflight.
- Phase clock: current-phase and total elapsed timers on the progress row
  (wide terminals), per-phase durations recorded and shown with ✓/· in
  the final summary.
- Live log tail is sanitised (carriage returns/control codes stripped) so
  apt/curl progress can never jump the cursor inside the panel.
- Frozen finish frame is now the same height as the live frame (no stale
  border leftovers) and prints the full checklist, device and signature.

**Verification:** rendered the raw PTY output with a real terminal
emulator — every row of every box measured exactly equal to its border,
zero escape leaks, zero spam; full mock install green; narrow-terminal
fallback, pipe purity and regressions A–D all pass.

---

## [1.0.9] — 2026-08-15

### Installer v1.2.1 — the author's name rides the whole install

- **Flowing rainbow signature.** A new sig engine renders "Sobuj Miah"
  letter by letter, each letter cycling through the six theme colours
  with a per-tick phase offset, so the colours flow through the name
  continuously.
- The signature lives in **every stage** of the install: the banner
  byline shimmers on arrival, the HUD panel carries a "✦ ternux by
  Sobuj Miah" row on every frame, the frozen finish frame keeps it, the
  compact status line appends a cycling-colour name on wide terminals,
  the completion celebration prints "built with ♥ by Sobuj Miah" as an
  animated flourish, and the final summary box signs off with it.
- All signature output degrades to plain text when piped or with
  NO_COLOR; compact view skips it on narrow terminals.

---

## [1.0.8] — 2026-08-15

### Installer v1.2.0 — HUD dashboard, glitch banner, summary panel

- **Glitch-in banner:** the ASCII wordmark now resolves from random
  glyphs in three animated passes (matrix-style reveal), each row in the
  green→cyan gradient; plain banner when piped.
- **Live HUD dashboard on every task:** a bordered panel redrawn in place
  — spinner, `[3/9]` counter, task name and elapsed time, an eased phase
  bar with shimmer lead, a sliding activity track, a nine-phase checklist
  (`✓` done / `⟳` running / `·` pending) and the live last line of the
  install log. Finished tasks freeze the panel with a `✓`/`✗` frame.
- **Boxed summary panel** at the end: backend, user, elapsed, launcher,
  start command and log path — plain text on narrow terminals.
- **Narrow-terminal fallback:** below 46 columns (typical phone width)
  everything degrades to the compact single-line view automatically.
- Cursor hide/show is now stateful (no stray escape codes in piped
  output); banner gradient is suppressed when piped; eased percent resets
  on fresh installs.
- Tested under a real PTY: boxed HUD frames, frozen finish box, summary
  panel, full mock install, narrow fallback, pipe purity, and all prior
  regressions (conffile cascade, sleep-breaking upgrade, broken dpkg).

---

## [1.0.7] — 2026-08-15

### Installer v1.1.4 — the whole toolchain, not just curl

- Real device follow-up: curl was upgraded (8.12.1 → 8.21.0) yet still
  failed to link — the missing symbol comes from **openssl**, so repairing
  curl alone can never fix it. repair_curl now upgrades the entire chain
  (`curl openssl openssl-tool libngtcp2 libnghttp3`) and, if curl still
  cannot link, points the user at a full `pkg upgrade -y`.
- Troubleshooting (EN + BN) documents the "already upgraded curl and it
  still fails" case with the deterministic fix.

---

## [1.0.6] — 2026-08-15

### Installer v1.1.3 + site: copy-safe commands and curl resilience

- **Copy can no longer include the `$` prompt.** On the landing page the
  prompt and blinking cursor are now drawn with CSS pseudo-elements, so
  selecting or copying the install line yields exactly the command. Copy
  buttons on guide blocks also strip display-only `$ ` prefixes per line.
  Fixes the reported `No command $ found` after pasting.
- **Broken curl no longer blocks anything.** After a partial upgrade curl
  can fail to link (`SSL_set_quic_tls_transport_params`). The installer now
  detects this in preflight and repairs it (`pkg install curl openssl`),
  checks the network with a wget fallback, and downloads the Turnip driver
  through a `download()` helper that falls back to wget. The site and every
  doc (README, Quick start, Installation, Manual — EN + BN) now show the
  `wget -qO- … | bash` one-liner as the curl-free path.
- Troubleshooting gains both sections: pasted-command `$` and curl
  CANNOT LINK (EN + BN), with table entries.

---

## [1.0.5] — 2026-08-15

### Installer v1.1.2 — animation through the whole install

- **Live status line during every task:** one persistent animated line —
  braille spinner, overall phase bar `[2/9] ██░░…`, sliding activity
  track and elapsed timer — redrawn on every tick for ALL wrapped tasks.
- **Every long task is now animated:** the Debian package install, user
  creation, Turnip driver staging, locale/fonts setup and all optional
  workloads (dev, llama.cpp, network, media, Blender) previously ran as
  plain text; they now run through the spinner with their output logged.
- **Animated phase headers:** each of the nine phases opens with two
  sweeping rules and a `[N/9]` title instead of a static `==>`.
- **Growing progress bars:** the per-phase bar now animates its fill from
  the previous phase to the current one (▓ shimmer lead, percent, count
  and elapsed time) instead of printing once.
- **Typed next steps** and a two-line completion celebration.
- All timings use bsleep(); `--no-anim`, `NO_COLOR=1` and piped runs stay
  plain text. Full-flow regression: mock end-to-end install under a real
  PTY passes with the celebration, launcher and aliases written; prior
  failure scenarios (conffile cascade, sleep-breaking upgrade, broken
  dpkg) still pass.

---

## [1.0.4] — 2026-08-15

### Installer v1.1.1 — spinner hardened against prefix replacement

- **Fixed upgrade-time error spam and hang risk.** While `pkg upgrade`
  replaces the Termux prefix, the spinner's `sleep` could fail mid-run
  (`CANNOT LINK EXECUTABLE "sleep": library "libpcre2-8.so" not found`,
  `/usr/bin/sleep: No such file or directory`), spamming the terminal and
  risking a busy loop. The installer now uses `bsleep()`: the real `sleep`
  with stderr silenced, falling back to a pure-bash `read -t` timeout on a
  self-owned FIFO — the spinner needs no binary the upgrade can remove.
- The FIFO is created lazily before any prefix-modifying step and removed
  on exit; every installer sleep now goes through `bsleep`.
- Regression-tested by replaying the exact failure (mock sleep breaking
  CANNOT-LINK then missing mid-upgrade under a real PTY): spinner kept
  animating, zero error spam, install completed green. Fallback pacing
  verified (1.5 s ±0.1 s) with `sleep` permanently broken.

---

## [1.0.3] — 2026-08-15

### Installer v1.1.0 — fixes and a real terminal theme

- **Fixed the openssl/conffile cascade.** `pkg upgrade` could hit a dpkg
  conffile prompt; with stdin closed it errors and leaves the package
  system broken, failing every later install. All apt operations now run
  non-interactively with force-confold/force-confdef, broken dpkg state is
  repaired before and after upgrades, and the same hardening is applied to
  every apt step inside the Debian container.
- **Fixed run() exit-code reporting.** Failures previously printed
  `rc=0`; the real exit code is now captured and shown.
- **Termux-X11 fallback.** If a mirror lacks `termux-x11-nightly`, the
  installer falls back to stable `termux-x11` instead of failing.
- **Terminal theme:** gradient banner, animated typed intro, braille
  spinner on long tasks, a custom `█▓░` progress bar with percentage and
  phase counter, success celebration, and a themed uninstaller banner.
  Disable with `--no-anim` / `TERNUX_NO_ANIM=1`; `NO_COLOR=1` still
  produces plain output.
- Regression-tested against the exact reported failure (mock pkg/dpkg
  replay): upgrade crash, repair, nightly-missing fallback, clean run,
  pre-broken state.

---

## [1.0.2] — 2026-08-15

### Copy-to-clipboard everywhere

- Every code block on the site now carries a terminal-style header bar with
  a copy button — documentation pages and landing-page command blocks alike.
- Inline `code` is now click-to-copy with a flash confirmation.
- New shared `assets/js/codecopy.js` (clipboard API + fallback for older
  webviews); runs on every page with no dependencies.

### Installer spotlight

- The one-command install box is now an animated centrepiece: rotating
  gradient ring, breathing glow, shine sweep, live pulse dot, version tag
  and a blinking cursor — all disabled under `prefers-reduced-motion`.
- The whole command line is click-to-copy, not just the button.

### Guide cross-links

- The landing guide banner and hero CTA now point to the Manual
  installation page; Installation and Quick start reference it as
  "Method 3 / পদ্ধতি ৩".

---

## [1.0.1] — 2026-08-15

### New: Manual installation page (EN + BN)

- **Manual installation** — every step by hand, command by command: apps,
  base packages, Debian, user + sudo, GPU driver (Zink/VirGL), audio/locale/
  fonts, the complete launcher file for both routes, shortcuts,
  phantom-killer, verification and uninstall.
- Linked from Installation and Quick start; added to doc-nav, sitemap and
  the landing docs cards.

### Responsiveness overhaul (all pages)

- **Inline commands now wrap** — a long inline command no longer stretches
  its paragraph (pages measured 1100+ px wide on a 360 px screen before).
- **Tables wrap naturally on desktop**; degrade to a scroll box on phones
  only when they must.
- **Sticky nav is a single row** — scrolls sideways on phones instead of
  stacking into 2–3 rows.
- **Landing guide cards fixed** — long commands no longer blow cards out to
  640 px; hero, buttons, step cards and switch tuned for mobile.
- All pages verified with Playwright at 360/768/1280/1920 px: zero
  horizontal overflow.

---

## [1.0.0] — 2026-08-15

### First public release — free and open

- **One-command installer released.** `install.sh` is now a public Apache-2.0-licensed,
  single-file installer: preflight → base packages → Debian + Xfce4 → GPU driver
  (Zink/Turnip or VirGL) → audio/locale/fonts → launcher → shortcuts → optional
  workloads → phantom-killer advisory → verification.
- **Installer tooling:** `--yes`, `--user`, `--locale`, `--backend`, `--zsh`,
  workload flags (`--with-dev`, `--with-llm`, `--with-network`, `--with-media`,
  `--with-blender`, `--all`), `--doctor [--fix]`, `--resume`, `--status`,
  `--uninstall`, `--version`, `--help`.
- **Safety hardening:** driver archive validation (no links, no path
  traversal, whitelisted extraction only), SHA-256 recorded in install state,
  `visudo`-validated sudoers drop-in, idempotent phases, verified binaries.
- **Standalone `uninstall.sh`** with session stop, launcher/shortcut removal
  and container deletion.
- **Documentation rewritten from scratch, EN + BN:** Quick start, Installation
  (with the why of every phase), Usage, Configuration, Troubleshooting
  (symptom → cause → fix), Architecture and FAQ. Bangla mirrors for every
  page, including this changelog.
- **Site rebuilt:** landing page with a copyable one-command install box, GPU
  route switch, phase and design-decision sections; the "Pro coming soon"
  framing and private-installer language are gone — ternux is free software.
- **Removed:** the Pro page and the public/private documentation boundary.

---

## [0.x] — 2026-08-13 and earlier

Pre-release era: documentation-only site describing the private installer.
Superseded by 1.0.0, which publishes the installer itself under MIT.

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · Apache-2.0*
