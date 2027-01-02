---
title: "Troubleshooting"
description: "Common ternux failures classified by symptom, with evidence-led checks and safe repair paths for rendering, sessions, audio and networking."
lang: "en"
alt_url: "/bn/docs/TROUBLESHOOTING.html"
---

The table maps common symptoms to likely causes and checks. A symptom can have
more than one cause, so collect the named evidence before applying a repair.

| Symptom | Likely cause | Fix |
|---|---|---|
| Desktop dies silently, or `[Process completed (signal 9)]` | Android process policy, memory pressure, or OEM battery management | [The desktop dies silently](#the-desktop-dies-silently) |
| Xfce/X11 becomes slow or stops responding after opening Termux:X11 | Android may deprioritize Termux while its X11 companion app is in front | [X11 slows down or stalls](#x11-slows-down-or-stalls) |
| Black/empty Termux:X11 window | X11 app not opened, or stale socket | [Black screen in Termux:X11](#black-screen-in-termuxx11) |
| `renderer string: llvmpipe` | Software fallback — GPU route not active | [Renderer says llvmpipe](#renderer-says-llvmpipe) |
| `lost connection to rendering server` while starting XFCE | VirGL socket is unavailable to the isolated guest, or its Mesa VirGL preflight fails | [VirGL fails during XFCE startup](#virgl-fails-during-xfce-startup) |
| No sound in the desktop | PulseAudio bridge not running | [No audio](#no-audio) |
| No internet inside Debian | DNS not inherited over PRoot | [No network in the container](#no-network-in-the-container) |
| `Waiting for Termux-X11 display socket…` forever | Display :0 never appeared | [Display never appears](#display-never-appears) |
| `Error: unrecognized option: '-c'` when starting | Old launcher against newer proot-distro | [proot-distro says option -c is unrecognized](#proot-distro-says-option--c-is-unrecognized) |
| `proot-distro: Argument list too long` during Debian setup | The desktop asset payload exceeded Linux's per-argument limit | [proot-distro argument list is too long](#proot-distro-argument-list-is-too-long) |
| `apt` install fails on some packages | package/repository mismatch for the Debian release | [apt failures](#apt-failures) |
| `awk: cannot open "Manager"` during the Debian + Xfce phase | package-manager desktop-entry command lost quoting around the spaced Synaptic name | [Desktop package entry fails](#desktop-package-manager-entry-fails) |
| `ternux install --resume` skips a guest that was removed | stale per-guest phase metadata from an older install | [Resume after removing a guest](#resume-after-removing-a-guest) |
| `pkg upgrade` errors on `openssl.cnf`, then **every** install fails | dpkg conffile prompt with closed stdin | [openssl.cnf conffile cascade](#opensslcnf-conffile-cascade) |
| `No command $ found` after pasting the install command | copied text included the display-only `$` prompt | [Pasted command starts with $](#pasted-command-starts-with) |
| `curl: CANNOT LINK … SSL_set_quic_tls_transport_params` | partial upgrade — curl/libngtcp2 newer than openssl | [curl cannot link after an upgrade](#curl-cannot-link-after-an-upgrade) |
| Everything was fine, now it's broken after an upgrade | Mesa packages got replaced | [After an upgrade the GPU path is gone](#after-an-upgrade-the-gpu-path-is-gone) |
| Installer dashboard flickers, log lines overlap the frame | An installer older than the current renderer, or a terminal whose size cannot be measured | [The installer screen flickers or the frame is broken](#the-installer-screen-flickers-or-the-frame-is-broken) |

---

## proot-distro argument list is too long

**Symptom:** the Debian + Xfce phase stops with
`proot-distro: Argument list too long` after the guest has been created.

**Cause:** older installer code passed the compressed desktop asset bundle as
one `sh -c` argument, exceeding Linux's per-argument size limit.

**Fix:** rerun the one-command installer from the README. The current installer
streams that setup script into the guest over stdin and automatically resumes
the incomplete guest from the failed phase. Do not uninstall or remove Debian.

---

## Resume after removing a guest

**Symptom:** an interrupted install resumes against a guest that was removed,
or the selected distro still points at an absent container.

**Fix:** remove the stale Ternux registration through its managed command, then
start a fresh install. This also clears the old phase and workspace records:

```bash
ternux distro uninstall ubuntu --yes
ternux install --distro ubuntu
```

Ternux checks that the PRoot container still exists before it skips recorded
guest phases. Do not remove a managed guest with `proot-distro remove`; that
bypasses Ternux's profile and session cleanup.

---

## The desktop dies silently

**Symptom:** Xfce4 was running fine, then the session (or a long build) dies
with no error message. Termux may print
`[Process completed (signal 9) - press Enter]`.

**Cause:** Android 12+ monitors and limits app-spawned child processes. A PRoot
desktop can create many such processes (Xfce4, D-Bus, build workers and PRoot),
so Android may terminate part of the session. Exact thresholds and settings vary
by Android release and OEM; signal 9 can also come from memory pressure or vendor
battery management.

First set Termux and Termux:X11 battery use to **Unrestricted**, keep Termux in the
foreground while testing, avoid extreme build parallelism, and retry after a
cool reboot. If the termination persists and diagnostics point to child-process
restrictions, use the control available on your Android release:

- **Android 14+ (no PC needed):**
  Settings → About phone → tap *Build number* 7× → Developer options →
  enable **"Disable child process restrictions"** if the OS exposes it, then
  follow any reboot prompt.
- **ADB shell or Shizuku:** use the [Android phantom-process controls guide](ANDROID-PHANTOM-PROCESS.md)
  for native Termux ADB, Shizuku `rish`, computer USB/wireless ADB, exact
  version caveats, verification, and rollback. Shizuku's `rish` shell runs the
  system command directly; it does not create an ADB transport.
- **Rooted:**
  ```bash
  su -c "settings put global settings_enable_monitor_phantom_procs false"
  ```
These controls are advanced, may be renamed/blocked by an OEM, and change a
system-wide protection against runaway background work. Persistent DeviceConfig
sync mode also affects unrelated DeviceConfig settings; record and restore the
previous mode. Follow the guide's read-before-write, verification, and rollback
steps. `ternux doctor` reports the settings it can read, but it cannot
distinguish every OEM process killer.

---

## X11 slows down or stalls

**Symptom:** the desktop becomes sluggish or stops responding after Termux:X11
is brought to the foreground, especially while Termux itself is in the
background.

**Likely cause:** Android can give Termux less CPU time when another app is on
screen. The [Termux:X11 project documents this scheduling effect](https://github.com/termux/termux-x11#avoiding-slowdowns)
and provides a shared-UID APK variant to avoid it. That variant only works with
the GitHub-signed Termux app; do not install it over an F-Droid or Play Store
Termux installation.

**Checks and mitigations:**

1. Set battery use for both Termux and Termux:X11 to **Unrestricted**. On
   Xiaomi devices, also allow Termux background activity/autostart if those
   controls are available.
2. Keep the device awake during long sessions. Termux:Boot can run a startup
   script and `termux-wake-lock` can prevent sleep, but Boot does not fix a
   live X11/GPU hang or change Android's CPU scheduling between separate apps.
   See the [Termux:Boot instructions](https://github.com/termux/termux-boot#how-to-use).
3. Capture `tx status --json`, `tx info --json`, and `tx logs desktop show debian`
   while the issue is present. If the X11 activity is black or its server is
   unresponsive, `tx restart debian` restarts the managed session and closes
   its current windows.

If the renderer remains hardware accelerated and the X11 server responds while
the desktop still freezes, collect a Termux:X11 debug log using the [upstream
debug instructions](https://github.com/termux/termux-x11#logs). A short healthy
test does not rule out an intermittent Android scheduler or GPU-driver stall.

---

## Ctrl+plus/minus does not zoom window content

**Symptom:** pressing Ctrl+- or Ctrl+plus does not change text size in the
focused terminal or another X11 application.

**Cause:** Ternux watches these keys to keep the XFCE Terminal font preference
persistent. An asynchronous X11 keyboard grab can consume the shortcut before
the focused application receives it. This is corrected in the v2.0.1
release; older installed helpers need the matching release update and desktop
restart.

**Fix:** update Ternux, then restart the managed desktop with `tx restart
debian` (replace `debian` with the active guest). In XFCE Terminal, use Ctrl+-
to zoom out and Ctrl+Shift+= to zoom in; the plus sign shares the `=` key on
many keyboards. Other applications receive the shortcut and apply their own
zoom behavior if they support it. App-specific key bindings can differ.

---

## Bengali typing does not switch on the native desktop

`Ctrl+Space` should toggle English and Avro on `tx gui` exactly like on the
guest desktops. If nothing switches, the engine or its interpreter is
missing — usually because the first-launch install offer was declined:

```bash
pkg install ibus cjs
tx gui stop
tx gui
```

Accepting the offer installs the pinned Avro engine files; declining
leaves the desktop English-only, which `tx gui` says at launch. If
switching works in some apps but not others, the app was probably started
outside the desktop session (for example from a plain Termux terminal):
launch it from the desktop's application menu so it inherits the session's
input method. The guest desktops are unaffected either way.

## `tx gui` reports a timeout, or Bengali typing never starts

If `tx gui` ends with "Timed out waiting for the native XFCE desktop to
start" while the desktop still appears a little later, or `Ctrl+Space`
does nothing on the native desktop and the panel shows no IBus indicator,
run `tx doctor` first — its Bengali-typing check names each missing link
(packages, engine files, session helpers, live daemon) — then read
`~/.cache/ternux/ibus-session-init.log` in Termux: it holds the
Bengali-typing session startup that runs with the desktop. Two known
causes are fixed in 3.6.5 — the startup used to run in front of the desktop
(so its socket waits delayed the whole launch past the timeout), and the
host had no directory for the IBus socket, so the daemon could not bind it
at all. If the log shows the socket directory missing or IBus failing for
another reason, stop the desktop, update Ternux, and run `tx gui` again;
the startup creates its directories itself now. The same log family holds
the About dialog's errors (`~/.cache/ternux/ternux-about-error.log`).

## Black screen in Termux:X11

**Symptom:** `tx start` runs, but Termux:X11 shows a black or empty window.

A visible cursor means the X11 window opened, but it does not prove the guest
X11 connection or Xfce session is ready. Possible causes include an unresponsive
X11 query, an Xfce startup failure, a mismatched Termux:X11 companion, or a
rendering problem. `DPMS` extension and missing system-bus warnings can occur
without preventing the desktop; neither proves the cause. Do not assume one
without further evidence.

One specific `tx gui` failure is fixed in current ternux: if `tx gui` opened only the Ternux Manager window over a black screen (no panel, no wallpaper) while a guest desktop was running, the native-session check mistook the guest's window manager for the native one — both appear in the same host process list. Sessions are now told apart by their DISPLAY. Update ternux, then run `tx gui` again.

In the Termux host (replace `debian` if another guest was started), collect:

```bash
tx status debian
tx logs desktop show debian
tx doctor debian
```

The desktop log shows the last 100 lines. Review it for private paths before
sharing. A new launcher reports `Guest X11 query failed or timed out` if the
guest cannot connect after bounded retries; an earlier launcher may wait longer.
Also note whether `tx start debian` reports success or an error and whether the
cursor is visible. Opening the Termux:X11 app and matching its APK with the
Termux package can help, but do not reset other guests before collecting evidence.
`killx` stops X11 sessions globally, so avoid it when other desktops are in use.

The managed launcher now lets Termux:X11 choose its drawing mode instead of
forcing legacy drawing on every device. This is a compatibility change, not a
confirmed fix for every black screen. If automatic drawing does not work, the
previous mode can be tried for a single restart (save work first):

```bash
tx stop debian
TERNUX_X11_DRAWING=legacy tx start debian
```

Omit the environment variable on a later restart to return to automatic mode.
The launcher logs the selected mode; this setting does not change Zink/VirGL.

---

## VirGL fails during XFCE startup

**Symptom:** `tx start` fails with `lost connection to rendering server` and
`startxfce4` aborts. The `X server already running` line can appear because
Termux:X11 already owns that display; check the following VirGL and XFCE lines
for the actual failure.

**Cause:** VirGL's host socket must be visible inside the isolated guest. Some
Debian Mesa builds also fail the VirGL `glxinfo` preflight.

**Fix:** Update Ternux, then run `tx repair` to regenerate the managed launcher.
It binds only the VirGL socket into the guest and tests the renderer before
starting XFCE. If VirGL fails, the desktop starts with Mesa's `llvmpipe`
software renderer so the session remains usable; graphics-heavy apps will be
slower. This check is limited to VirGL (`virpipe`) sessions; it does not switch
a Zink/Turnip session to software. PowerVR and other non-Adreno devices use the
shared VirGL route here, but whether VirGL reaches the phone GPU depends on the
Android host renderer. Read the exact probe and XFCE output with
`tx logs desktop`.

---

## Renderer says llvmpipe

**Symptom:** the desktop works, but `glxinfo | grep "renderer string"` says
`llvmpipe`.

**Cause:** Mesa fell back to software rendering. The accelerated path is
missing or was replaced:

1. **Zink route:** the Turnip driver files were never installed, were removed,
   or an `apt upgrade` replaced the held Mesa packages.
2. **VirGL route:** `virgl_test_server_android` did not start (the launcher
   warns about exactly this).
3. The forced `--backend zink` on a device without `/dev/kgsl-3d0` — the
   preflight rejects this, so if you got here, check that the install state
   matches your hardware.

**Fix:**

```bash
# 1. Select the intended route. "auto" uses /dev/kgsl-3d0 detection.
ternux backend set auto
# or: ternux backend set zink    # Adreno with /dev/kgsl-3d0 only
# or: ternux backend set virgl

# 2. Apply it. Repair restores missing validated Turnip targets when needed
#    and regenerates a launcher that is missing, broken, or for another route.
ternux repair

# 3. If on Zink, inspect the installed targets and package holds:
db
ls -l /usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so
sudo apt-mark showhold
exit

# 4. Restart the session and re-check:
ternux stop && ternux start
#    inside desktop:  glxinfo -B
```

Do not use `bash install.sh --resume` to replace these artifacts: resume skips
GPU and launcher phases already recorded as complete. If the validated Turnip
download is unreachable or incompatible, fall back deliberately with
`ternux backend set virgl && ternux repair`, then verify what VirGL actually
provides on that device.

---

## Alpine 3.25 Zink install stops at GPU detection

Older Ternux builds had a pinned Turnip overlay only for Alpine 3.24. An Alpine
3.25 guest could therefore fall through to its native APK Mesa package stack;
if that stack's `vulkaninfo` could not enumerate the Android KGSL GPU, the GPU
phase stopped even though Alpine 3.25 now has a matching upstream Mesa overlay.
Current Ternux pins the Alpine 3.25 archive and verifies its published SHA-256
before extracting it. After updating Ternux, resume the incomplete Alpine setup
with Zink explicitly selected:

```bash
ternux install --distro alpine --resume --backend zink
```

This retries the failed GPU phase; it does not reinstall the Alpine rootfs or
switch to VirGL. For other Alpine versions, run `ternux doctor alpine graphics`
and `vulkaninfo --summary` inside the `alproot` shell; the pinned overlay must
match the guest version exactly.

---

## No audio

**Symptom:** desktop runs, but no sound. (Or: sound stopped after an update.)

**Fix, in order:**

```bash
# 1. Restart the audio bridge — the launcher rebuilds it every start:
killx && tx start

# 2. If still silent, check the host-side daemon in Termux:
pulseaudio --start --exit-idle-time=-1
pactl info | head -n 3

# 3. Check the Debian client config:
db
cat ~/.config/pulse/client.conf    # expect: default-server = tcp:127.0.0.1:4713
pactl info                          # should report the same server
```

*Why it breaks:* the bridge is a TCP connection between container and host.
If the host-side PulseAudio dies (killed, or never restarted after a crash),
the container keeps a config pointing at a port nobody listens on.

---

## No network in the container

**Symptom:** `apt update` works in Termux but fails inside Debian.

**Cause:** PRoot inherits the host's network but not always its resolver
configuration — DNS is the usual casualty.

First confirm the host can resolve names, then inspect the guest rather than
immediately replacing its configuration:

```bash
# Termux host
getent hosts deb.debian.org
getprop | grep -i '\[net\..*dns'

# Debian guest
db
cat /etc/resolv.conf
getent hosts deb.debian.org
```

If Android resolves names but the guest file is empty or invalid, stop and
restart the PRoot session first. As a temporary diagnostic only, set
`DNS_SERVER` to a resolver you trust (for example, one supplied by your
router/provider) and retry:

```bash
DNS_SERVER='REPLACE_WITH_A_TRUSTED_IP'
printf 'nameserver %s\n' "$DNS_SERVER" | sudo tee /etc/resolv.conf
getent hosts deb.debian.org
sudo apt update
```

The file may later be regenerated. A public resolver changes who receives
your DNS queries, so ternux does not silently force one.

---

## Firefox opens but no page loads

**Symptom:** the Firefox window opens, but every tab stays blank, crashes
("Gah. Your tab just crashed"), or never finishes loading — while other
guest programs can use the network.

**Cause:** Firefox's content sandbox creates a user/mount namespace with
`clone(CLONE_NEWUSER|CLONE_NEWNS)`. Android's seccomp policy denies
namespace creation to app processes, and PRoot runs the guest under Termux's
app UID, so the sandbox cannot start and every content process dies before
it can load a page.

**Fix:** current ternux disables only that inner sandbox layer for managed
guest Firefox (`MOZ_DISABLE_CONTENT_SANDBOX=1` in the desktop session and
the Ubuntu tarball wrapper) — the same setting the clean-container browser
CI probe uses when namespaces are blocked. Guest sessions also seed software-rendering prefs into the default Firefox profile and the tarball wrapper forces Mesa software GL, because hardware WebRender and video decoding die silently under Zink/Turnip in PRoot and leave blank pages while the browser UI still draws. Guest sessions therefore
also export `MOZ_DISABLE_GPU_SANDBOX=1`, `MOZ_ENABLE_WAYLAND=0` and the Mesa
software-GL variables (`LIBGL_ALWAYS_SOFTWARE=1`, `GALLIUM_DRIVER=llvmpipe`,
`MESA_LOADER_DRIVER_OVERRIDE=llvmpipe`) for every desktop app, and the Ubuntu
tarball wrapper sets the same block, so Firefox launched from the desktop menu
or a guest terminal renders with software GL either way. PRoot has no kernel isolation to
begin with (guest code already runs as the Termux app), so do not rely on
sandbox protection for untrusted downloads in guest Firefox. Update ternux
and restart the desktop (`tx stop`, then `tx start`); no reinstall is
needed. Manual check from a guest terminal:

```bash
MOZ_DISABLE_CONTENT_SANDBOX=1 firefox-esr
```

---

## Display never appears

**Symptom:** the launcher prints `Waiting for Termux-X11 display socket…`
then times out after 30 s.

**Cause:** the `termux-x11` binary exited before creating its socket — almost
always because the Termux:X11 app has never been opened, or was force-stopped
by Android.

**Fix:**

1. Open the Termux:X11 app, let it sit for a second, switch back to Termux.
2. `killx && tx start`
3. Still stuck? Reinstall the maintained Termux-side package:
   `pkg install x11-repo -y && pkg reinstall termux-x11-nightly -y`

---

<h2 id="proot-distro-says-option--c-is-unrecognized">proot-distro says option -c is unrecognized</h2>

**Symptom:** running `tx start` prints `Error: unrecognized option: '-c'.` followed
by the proot-distro usage screen.

**Cause:** proot-distro **5.x requires a `--` separator** between the
container name and the command it should run inside. The launcher script
from **older ternux installs** runs `proot-distro login debian … bash -c '…'`
without that `--`, so proot-distro tries to read `-c` as its own flag.

**Fix — regenerate the launcher with the current, fixed installer:**

```bash
# Regenerate the launcher with the persisted user, locale and backend:
ternux repair
```

`bash install.sh --resume` is not a launcher replacement mechanism when the
launcher phase is already recorded as complete.

Do not patch only the visible `-c`: current launchers also repeat each
`proot-distro --env VAR=VALUE` argument correctly. Regenerate the complete file,
then start the desktop again:

```bash
tx start
```

---

<h2 id="pasted-command-starts-with">Pasted command starts with $</h2>

**Symptom:** you paste the install command and the shell answers
`No command $ found, did you mean: …` — the paste begins with a `$`.

**Cause:** the `$` on the site is a *display* prompt. If you select the
command line by hand, the selection can include it (and the blinking cursor
block). The shell then tries to run a command literally named `$`.

**Fix:** use the **copy button** (or tap the command line) — the site copies
exactly the command, with the prompt drawn by CSS so it can never be
selected. If you still paste a `$`, just delete it — only the first character
— and press Enter again.

---

## curl cannot link after an upgrade

**Symptom:** running curl prints
`CANNOT LINK EXECUTABLE "curl": cannot locate symbol "SSL_set_quic_tls_transport_params" referenced by …/libngtcp2_crypto_ossl.so`.

**Cause:** a **partial upgrade** — `libngtcp2`/curl were upgraded while
`openssl` stayed older (typically right after an interrupted upgrade; on
older installer versions openssl was exactly the package that got stuck on
the conffile prompt above). curl then needs a symbol the installed openssl
does not export.

**Fix — two options:**

```bash
# Option A: finish the complete Termux package upgrade:
apt update && apt full-upgrade -y

# Option B: download and run the latest installer with curl/wget fallback:
pkg update -y && pkg upgrade -y && pkg install -y curl wget && bash -c '
  s=$(mktemp) &&
  (curl -fsSL https://raw.githubusercontent.com/soobujmiah/ternux/83c28fb18d25615bbed8a6c4bf4d5949d6dd30cf/install.sh -o "$s" ||
   wget -qO "$s" https://raw.githubusercontent.com/soobujmiah/ternux/83c28fb18d25615bbed8a6c4bf4d5949d6dd30cf/install.sh) &&
  bash "$s"; r=$?; rm -f "$s"; exit "$r"
'
```

`pkg update` refreshes package indexes; it does not finish an interrupted
package upgrade. If both curl and wget are unusable, run Option A directly in
Termux, then retry the installer. If curl still cannot start after the full
upgrade, reinstall the linked packages from the refreshed index:

```bash
apt install --reinstall curl libcurl openssl openssl-tool
```

If Termux setup succeeded but Debian desktop setup stopped, rerun the source
installer command above. It downloads current code and resumes the incomplete
guest from the failed phase; do not remove the Debian guest.

`ternux repair` uses the Termux `apt-get` wrapper to refresh indexes and run a
full upgrade when curl is missing or cannot start, then verifies curl again.
The standalone installer also checks that curl can start and falls back to
wget when curl is broken or cannot fetch its pinned source archive.

---

<h2 id="opensslcnf-conffile-cascade">openssl.cnf conffile cascade</h2>

**Symptom:** during `pkg upgrade` (or a piped install) you see
`*** openssl.cnf (Y/I/N/O/D/Z) [default=N] ?` followed by
`end of file on stdin at conffile prompt`, and afterwards **every** `pkg
install` fails with the same error — even for unrelated packages.

**Cause:** dpkg hit a conffile prompt while stdin was closed, so it could not
answer. The package was left unconfigured and the package system stayed
**broken**; every later apt/dpkg operation re-attempts the pending configure
and fails the same way. (`termux-x11: unable to locate` right after is
usually the same cascade: the x11-repo package never actually installed.)

**Fix:**

```bash
# 1. Repair the broken state — auto-keep the old conffile, no prompts:
dpkg --configure -a --force-confold --force-confdef

# 2. Verify it is clean (should print nothing):
dpkg --configure -a --force-confold --force-confdef

# 3. Continue the interrupted installer; recorded successful phases are skipped:
bash install.sh --resume

# For an installation that had already completed, repair managed artifacts instead:
ternux repair
```

*Why this happens at all:* Android shells are often piped/non-interactive, so
dpkg has no terminal to ask on. The ternux installer passes
`--force-confold --force-confdef` to every apt operation and repairs broken
state automatically, so this cascade no longer occurs — the fix above is for
manual installs or older versions.

---

## pkg update fails with 429 — "repository is not signed"

**Symptom:** `pkg update` (or the installer's packages phase) fails with
`429 Too Many Requests` on a mirror's `InRelease`, followed by
`E: The repository ... is not signed` and `repository is disabled now`.

**Cause:** the selected mirror is rate-limiting this device right now. A
small speed probe can still succeed on such a mirror, so selecting by
speed alone can pick it; the real index fetch is what gets refused. It is
a transient, per-mirror condition — not a broken device, keyring, or
installation.

**Fix:** none needed by hand during installation. The packages phase
treats a failed fetch as that mirror's failure, remembers it for the rest
of the run, switches to the next measured mirror, and retries with a
short backoff. Re-run `ternux install --resume` and let it switch. A VPN
would also change the rate-limit bucket, but it must never be required:
if indexes still cannot be refreshed after switching, run
`termux-change-repo`, pick a different mirror by hand, and resume.

## Still missing after install — proot-distro or pulseaudio

**Symptom:** the packages phase ends with
`[FAIL]  Still missing after install: proot-distro pulseaudio` and
`Installation phase 'packages' failed`, even though the log shows other
packages installing successfully around it.

**Cause:** `apt` installs the core Termux set as one all-or-nothing
transaction. When a single `.deb` cannot be fetched (a mirror hiccup, one
stale index entry), apt aborts the whole transaction, so bulky optional
tools and the essentials fail together — including `mesa-utils`, which is
why the GPU/renderer report then stays unknown as well.

**Fix:** none needed by hand on current installers. When the bulk
transaction fails, the core install now retries package by package
(essentials first), retries the failures across mirrors, and names any
package that still refuses; the phase's final verification likewise
installs exactly the missing required tools one by one before it may
fail. If a tool is *still* missing afterwards, check the named package
in the full log (`$TERNUX_LOG_FILE`), install it directly
(`pkg install proot-distro pulseaudio`), and resume with
`ternux install --resume`.

## E: Unable to locate package mesa-utils — on the Termux host

**Symptom:** installs repeatedly fail with
`E: Unable to locate package mesa-utils`, the installer keeps switching
mirrors, and afterwards `tx gui` asks to install packages that were
supposedly installed already.

**Cause:** there is no `mesa-utils` package in the Termux repositories —
that is the Debian guest's name for these tools. On the Termux host,
`glxinfo`/`glxgears`/`eglinfo` ship in `mesa-demos` from the x11
repository. A name missing from every index fails identically on every
mirror, so no mirror switch (and no VPN) can ever fix it; it only
burned time and aborted the bulk transactions around it.

**Fix:** current installers ask for `mesa-demos` on the host and check
index availability before installing: unavailable names are skipped
with a warning instead of aborting the transaction, and the native GUI
phase judges by the session binaries it actually needs. On an older
install, run `pkg install mesa-demos` by hand and resume.

## apt failures

**Symptom:** an `apt install` group fails because one package name is missing
or unavailable for the guest's Debian release.

**Cause:** package names and repository components change across Debian
releases. Adding a component to `/etc/apt/sources.list` with a blind `sed` is
also unreliable on systems that use deb822 `.sources` files.

**Fix:** identify the package that actually failed, inspect policy, and install
the maintained base alternatives used by ternux:

```bash
db
. /etc/os-release; printf '%s %s\n' "$ID" "$VERSION_CODENAME"
sudo apt update
apt-cache policy unrar-free 7zip polkitd
sudo apt install -y unrar-free 7zip polkitd
```

If a separate application specifically requires non-free software, review the
guest's files under `/etc/apt/sources.list*` and Debian's repository guidance
for that exact release before changing components. Do not replace sources just
to make an obsolete package name resolve.

---

<h2 id="desktop-package-manager-entry-fails">Desktop package entry fails during the Debian + Xfce phase</h2>

**Symptom:** Synaptic and its dependencies install successfully, then the
required Debian + Xfce phase fails with:

```text
awk: cannot open "Manager" (No such file or directory)
[FAIL] Desktop package installation failed.
```

**Cause:** the generated guest setup script rewrote the Synaptic desktop entry
with an unquoted `Synaptic Package Manager` value. The shell split the name into
separate `awk` arguments, so the phase stopped before registering the desktop
user and completing setup.

**Fix:** run the current pinned one-command installer in the README again. It
will rerun the incomplete Debian phase and reuse packages already installed;
do not remove the guest or start from a clean install. If the updated installer
has already installed the current host CLI, this also resumes the phase:

```bash
ternux install --resume
```

When the phase completes, check the guest and start it:

```bash
ternux verify db
tx start db
```

If the same error remains, capture `ternux logs show` and the exact installer
phase. Do not paste passwords or private tokens.

---

## After an upgrade the GPU path is gone

**Symptom:** renderer was `zink … Turnip`, then after `apt upgrade` it reads
`llvmpipe`.

**Cause:** the held Mesa packages were unheld (or the hold was applied after
an upgrade had already replaced them).

**Fix:** re-run `ternux repair` (re-applies the driver and the holds), then
verify with `glxinfo`. To upgrade Mesa deliberately and keep acceleration,
follow the unhold → upgrade → rehold → verify sequence in
[Configuration](CONFIGURATION.html#held-mesa-packages-zink-route).

A hold is not a permanent guarantee. `apt install --reinstall mesa-vulkan-drivers`
resets that package's selection to `install`, which drops the hold without
reporting it — measured on 2026-10-13, where the other four Mesa holds survived
because they were never named on the command line. For a layout that keeps the
driver even when the package is reinstalled, and needs no holds at all, see
[Graphics persistence](GRAPHICS-PERSISTENCE.html).

---

## Debian and Ubuntu locale setup stalls

The default locale is now glibc's built-in `C.UTF-8`. It provides UTF-8 without
installing Debian's `locales` package or running locale generation inside
PRoot, so the audio phase no longer enters the package-configuration path that
can stall on ARM64. PulseAudio and the desktop audio setup remain unchanged.
The default desktop still installs Noto core text fonts; optional emoji, symbol,
and Nerd fonts remain omitted.

A supplied log showed the APT indexes and all 4,671 kB of `libc-l10n` and
`locales` downloading in nine seconds, followed by 1,042 seconds in package
installation/configuration before status `124`. That points to package
configuration, not font or archive download. The new default avoids that
transaction rather than extending its timeout or attributing the failure to
fonts.

If you explicitly request a region-specific locale such as
`--locale bn_BD.UTF-8`, the installer still installs the locale package and
runs `locale-gen`; this remains subject to the distro and PRoot behavior. A
bare resume preserves the locale already saved for that install. To resume a
failed older install that saved the former default `en_US.UTF-8` and use the
fast path, pass the new default explicitly, for example:
`tx install --distro debian --locale C.UTF-8 --resume`. If that optional
region-specific path stalls, inspect `ternux logs show` before retrying. Do not
run another APT/dpkg operation while one is still running, and do not remove
libc or delete the guest to bypass the failure.

---

## The installer screen flickers or the frame is broken

**Symptom:** during `install.sh` the framed dashboard repaints over and over,
log lines overlap or wrap through the borders, and the window scrolls so fast
that nothing can be read.

**Cause:** three separate renderer faults, all fixed in the current installer.
The frame used the full terminal width, so writing the last column armed the
terminal's pending-wrap state and the following newline pushed every row one
cell out of place. Carriage-return progress output (`apt`, `dpkg`,
`proot-distro`, `curl`) was expanded into one new log line per update. And when
the terminal size could not be measured, the resize check compared a clamped
value against a raw one, decided the terminal had changed, and repainted the
whole screen several times per second.

**Fix — update, then pick a renderer if you still want a quieter screen:**

```bash
# 1. Re-run the current installer (completed phases are skipped).
bash install.sh --resume

# 2. Or choose the renderer explicitly.
bash install.sh --plain      # plain scrolling log, no full-screen dashboard
bash install.sh --no-anim    # keep the dashboard, freeze the spinner
TERNUX_UI=off bash install.sh   # no framing at all, raw command output
```

The renderer selects itself: the dashboard needs an interactive terminal with
colour, at least 22 frame columns (24 terminal columns including gutters) and 16 rows. Pipes, `curl | bash`
without a TTY, `TERM=dumb`, `--quiet` and `--json` all fall back to plain
scrolling output automatically. The complete reference is
[Installation → The installer screen](INSTALLATION.html#the-installer-screen).

Nothing is ever lost to the screen. Every line the phases produce is appended to
the log file, including the lines a burst summarises on screen as
`... +N more lines`:

```bash
ternux logs tail          # follow the live install log
ternux logs show          # read the whole log
```

---

## Nuclear option: clean reinstall

```bash
ternux uninstall all             # review and confirm irreversible deletion
# or interactively: ternux uninstall, then choose 5
bash install.sh                  # fresh install from a reviewed checkout
```

Deleting the container destroys **all data inside it** — pull anything
valuable out first (see [Usage → Backups](USAGE.html#backups)).

---

## Reporting a problem

When opening an [issue](https://github.com/soobujmiah/ternux/issues), include
read-only evidence — never paste licence keys, tokens, or private files:

```bash
uname -m
getprop ro.product.manufacturer; getprop ro.product.model
getprop ro.build.version.release
ternux doctor --json           # machine-readable diagnostics
ternux doctor extensions --json  # health of installed extensions only
ternux info --json             # full device profile
db -c 'glxinfo | grep "renderer string"; vulkaninfo --summary | grep -i driverName'
```

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · GPL-3.0-or-later*
