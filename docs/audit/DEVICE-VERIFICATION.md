# Device verification record

**Baseline date:** 2026-11-13; **follow-up:** 2026-11-14
**Device:** Xiaomi 25053RT47C (Redmi Turbo 4 Pro), Android 16, ARM64,
SM8735 / Adreno 825.

This record separates physical-device observation from source tests and CI.
It does not claim qualification on other GPUs, Android builds, or Termux:X11
versions.

## 2026-11-18 local release-candidate audit — read-only

**Device:** native Termux on Android 16, ARM64 / Adreno 825.
**Repository source before local candidate edits:** `6c398b439385bb8c5791a29fa87c9c8cf9ecc808`.

| Check | Result |
|---|---|
| Installed profiles | `proot-distro list --quiet` returned Debian only. No guest was installed, removed, or changed. |
| Host verification | Repository `bash bin/ternux verify --json` returned `passed` for Termux:X11, PRoot-Distro, PulseAudio, launcher, Debian services, and Turnip presence. |
| Desktop state | `bash bin/tx status --json` reported `stopped`, lifecycle `FAILED`, X11 `no`, PulseAudio route `no`, Debian display `:1`. No desktop was started or stopped. |
| Source regression suite | `bash tests/focused.sh` passed 211/211 on the Termux ARM64 host. Test fixtures used temporary directories. |
| Release tooling limits | Docker is not installed. The Termux `node` executable fails at startup with a dynamic-linker symbol error. Astro build, clean-container browser matrix, and package-artifact build were not locally run. |

This is not clean-install qualification for Debian or any other distro. The
owner-confirmed four-distro v2 baseline remains bounded by the historical
evidence below; in particular, Kali's clean-install/browser CI matrix has not
been run. This audit did not exercise camera, microphone, AI workloads, physical
keyboard input, graphics rendering, or a live desktop.

## 2026-11-18 window-fit regression follow-up — local candidate

At the owner's request, Debian's existing desktop was started after the
read-only audit above. The active `:1` X11 session reached `READY`. `xdotool`
and its `libxdo3` dependency were installed in the Debian guest for this check;
no guest data or packages were removed.

An XFCE terminal was moved and resized with `xdotool`. With the installed
watcher, move alone stayed in place, while resizing recentered the window. The
local candidate watcher was then run against that same live X11 session. After
moving the test window to `X=138,Y=218`, resizing it from `497x363` to
`425x314` retained `X=138,Y=218` after both the resize and a two-second settle.
The geometry unit test also verifies that an off-work-area position is clamped
only as needed. The test window was closed; the requested Debian desktop was
left open.

This verifies the local source candidate on one Debian/XFCE session. The
installed guest package was not replaced, and the local candidate has not been
published or synchronized. It is not evidence for other desktops or devices.

## 2026-11-14 main-source managed restart and GUI soak

**Repository code head:** `1128ba6843e5283fe356e151255cc7d9fbfa67dc`.
**Device:** Xiaomi 25053RT47C (Redmi Turbo 4 Pro), Android 16, ARM64,
SM8735 / Adreno 825. The restart and status commands used the Ternux source
at this exact main commit.

| Check | Result |
|---|---|
| Managed restart | Debian, Ubuntu, and Alpine were restarted serially with `ternux restart <guest>`. Each stop completed, then its desktop returned to `READY`; final displays were Debian `:0`, Ubuntu `:2`, Alpine `:3`. |
| GUI input | In each guest, a uniquely titled temporary XFCE terminal was opened on its active X11 display. `xdotool` focused the window and typed a guest-specific command; its marker output was observed. The temporary window and marker files were then removed. All three passed. |
| Post-restart soak | Six status/X11 samples over approximately four minutes checked all three guests. Every sample reported lifecycle `READY`, X11 running, PulseAudio route ready, and `xfce4-session`, `xfwm4`, and `xfdesktop` alive. Desktop PIDs remained Debian 21984, Ubuntu 19425, Alpine 7037. |

This establishes a managed restart followed by synthetic GUI input and a short
bounded soak on this device. No spontaneous close was observed in this interval.
It is not an Android reboot test, a long-duration soak, a physical keyboard test,
or qualification for other devices. Startup logs still included
`Failure: Module initialization failed` before the desktops became ready; the
warning's source and impact were not established, so this evidence does not
claim an error-free startup.

## 2026-11-14 managed three-distro qualification follow-up

**Device:** Xiaomi 25053RT47C (Redmi Turbo 4 Pro), Android 16, ARM64, Adreno 825.
**Code under test:** roadmap/device-evidence branch; managed lifecycle commands used for every guest removal and install.

| Check | Result |
|---|---|
| Debian | Retained guest verified; READY on `:0`; `doctor --json` reported 27 OK, 0 warnings, 0 failures. Zink/Turnip and Adreno 825 reported. |
| Ubuntu | Removed and freshly reinstalled through Ternux-managed commands; all 11 phases and verification passed. `doctor --json`: 27 OK, 0 warnings, 0 failures. Zink/Turnip and Adreno 825 reported. READY on `:2`; explicit stop/start passed and it stayed live for over 10 minutes while other guests were exercised. |
| Alpine | Removed and freshly reinstalled through Ternux-managed commands; all 11 phases and verification passed. AppStream was installed with scripts disabled before the desktop package batch, avoiding its unsupported PRoot cache hook. `doctor --json`: 26 OK, 0 warnings, 0 failures. Zink/Turnip and Adreno 825 reported. READY on `:3`. |
| Window input | Installed xdotool inside each guest via `ternux distro exec`; opened a terminal, typed a guest-specific marker command, verified its output, then closed the temporary window. Debian, Ubuntu, and Alpine passed. |
| Concurrent sessions | Debian `:0`, Ubuntu `:2`, and Alpine `:3` were concurrently READY with working X11 and PulseAudio routes. |

This follow-up supersedes earlier statements in this file that the Ubuntu window-input check was not established and that Alpine desktop install was unqualified. Those earlier paragraphs remain historical records of their respective runs. The current check covers synthetic X11 input only, not physical Android keyboard delivery. It does not qualify other devices or GPUs.

## 2026-11-14 managed Debian resume and GUI follow-up

**Device:** Xiaomi 25053RT47C (Redmi Turbo 4 Pro), Android 16, ARM64, Adreno 825.
**Repository code head at test time:** `0797d31130e73593183926b48244057815397dd4`.
**Installed CLI:** Ternux `2.0.0`; `dpkg-query -S "$PREFIX/bin/ternux"` found no package owner, so this was not a signed APT clean-install test.

| Check | Result |
|---|---|
| Resume command | `bash ./install.sh --resume --yes --ui plain` completed all 11 phases. Existing Debian was reused; no guest reset/removal occurred. |
| Guest | Debian 13.7 (Trixie), Xfce4, user `sbj`, locale `en_US.UTF-8`, backend `zink`. |
| Installer verification | Passed host tools, launcher, CLI library load, guest companion, Debian desktop core, and Turnip checks. All 23 installed shell modules matched the source checkout byte-for-byte. |
| Standalone bootstrap | A temporary copy of `install.sh` loaded the pinned codeload snapshot `30a109c6e412f6b0514592c8928adba650b064d5`; SHA-256 `27be90807e6f86f80f17ffdc41ac98ed346b09c4b6eaa8381b1a9901b85503da` matched and `--status` completed. No install phase ran. |
| Native host verification | `ternux verify --json` passed on Android 16 / Adreno 825. |
| Desktop startup | `ternux start debian` reached `READY` on display `:0`; X11 functional and PulseAudio route ready. |
| X11 application observation | Via the explicitly authorized xdotool test, `DISPLAY=:0` reported 312×640, a visible Firefox ESR window titled `Linux, beyond the desktop · Ternux — Mozilla Firefox`, and an Escape key event completed. This was a live window query, not a screenshot or a test of physical Android touch/keyboard input. |
| Later status | `ternux status --json` reported `READY`, X11 yes, PulseAudio ready yes, managed desktop PID 21290. No spontaneous close was observed during this run; it was not a controlled long-duration soak. |
| Clean stop | `ternux stop debian` returned STOPPED; subsequent host `ternux verify --json` passed. |

The first start attempt correctly refused to replace a display socket created
by a manually launched Termux:X11 process that did not pass Ternux readiness.
After that process exited, the managed start removed the now-proven stale socket
and started XFCE successfully. This supports the lifecycle safety behavior; it
does not identify the cause of the earlier cross-distro GUI closures.

During resume, Termux:API microphone permission was not confirmed, so its
optional microphone feature was skipped. Android's child-process setting could
not be read; the installer displayed its warning and did not claim that setting
was enabled. These remain device-side checks, not installer failures.

The live guest inventory before the disposable test contained Debian only. A
generic Alpine 3.24.4 OCI guest was then installed with
`ternux distro image-install alpine:latest ternux-test-disposable`, queried via
`ternux distro exec` (`id` returned root), and removed with
`ternux distro uninstall ternux-test-disposable --yes`. Follow-up checks found
neither its container nor Ternux registry entry. This tests generic guest
lifecycle only; it does **not** qualify the Alpine desktop recipe. Ubuntu and
fresh Ternux desktop installs for Ubuntu/Alpine remain unverified in this
follow-up.

## 2026-11-14 Ternux-managed Ubuntu and Alpine install lifecycle

**Repository code head at test time:** `f789097` on the roadmap/device-evidence branch.
**Installed host CLI:** Ternux `2.0.0`; existing Debian was retained throughout.

| Check | Result |
|---|---|
| Clean Ubuntu profile install | `ternux install --yes --user sbj --locale en_US.UTF-8 --backend zink --shell bash --distros ubuntu,alpine --ui plain` completed Ubuntu's 11 phases, including desktop packages, Firefox ESR, Zink overlay, companion, user, launcher, and final verification. The rootfs identified itself as Ubuntu Resolute ARM64. |
| Ubuntu desktop start/stop | `ternux start ubuntu` reached running XFCE on display `:2`; XFCE session, window manager, panel, and PulseAudio route were observed. `ternux stop ubuntu` returned cleanly. |
| Window-level input | `xdotool` was installed inside Ubuntu for the authorized smoke test. `ternux distro exec` did not expose the X11 socket to that transient command, so no window enumeration or input event was established. The temporary guest was later removed. |
| Alpine desktop install | Alpine 3.24.4 installed 546 packages, then failed extracting `usr/lib/libjavascriptcoregtk-4.1.so.0.8.10` from `webkit2gtk-4.1-2.48.7-r0` with `I/O error`. Ternux retried three times and stopped before desktop setup, companion, or launcher completion. Available host storage was ample; the specific extraction cause remains undetermined. |
| Recovery and cleanup | `ternux install --resume --distro debian --yes ...` restored Debian as the selected guest; `ternux verify --json` passed. The Ubuntu and partial Alpine test guests were removed with `ternux distro uninstall ubuntu --yes` and `ternux distro uninstall alpine --yes`. A final Debian verification passed. |

This run establishes Ubuntu profile installation and managed desktop start/stop on this device, but not window-level GUI input. Alpine's desktop recipe did not install successfully and is **not qualified** by this run. Both test guests were removed through Ternux-managed commands; Debian remains installed and verified.

## Live guest sessions

| Guest | Display | Lifecycle | Termux:X11 | PulseAudio route | Firefox executable |
|---|---:|---|---|---|---|
| Debian 13 (Trixie) | `:0` | READY | running | ready | `/usr/bin/firefox-esr` |
| Ubuntu 26.04.1 | `:1` | READY | running | ready | `/usr/local/bin/firefox-esr` |
| Alpine 3.24 | `:2` | READY | running | ready | `/usr/bin/firefox-esr` |

All three desktops were already running during these checks. No desktop, X11,
audio, or IBus service was restarted. The user was told to keep GUI sessions
available; the active sessions were preserved.

On 2026-11-13, the managed session records still reported READY with the same
Debian/Ubuntu/Alpine PIDs (18218/14129/26946). Read-only X11 queries connected
to each existing display and reported 640×1386 pixels. The XFCE runtime
configuration returned `Ternux` for GTK, icon and XFWM themes, with titlebar
layout `|HMC`; Ctrl+Space resolves to
`/usr/local/bin/ternux-ibus-next-engine` on all three sessions. The IBus daemon
answered on every display. Calling the assigned switch helper once and again
returned each guest to its original engine:

| Guest | Before | After one switch | After second switch |
|---|---|---|---|
| Debian | `ibus-avro` | `xkb:us::eng` | `ibus-avro` |
| Ubuntu | `ibus-avro` | `xkb:us::eng` | `ibus-avro` |
| Alpine | `xkb:us::eng` | `m17n:bn:avro-phonetic` | `xkb:us::eng` |

This validates the runtime command, its live XFCE binding, and both configured
engines. The command was invoked directly; this run does not prove a physical
Android keyboard delivers the Ctrl+Space event. Earlier per-display synthetic
XTest evidence is recorded below.

## Window fit and theme

The X11 helper's coordinate translation was reversed in source, and its old
event scan could inspect decoration windows instead of the managed application
list. The fix now translates the client origin into root coordinates, reads
`_NET_CLIENT_LIST` as WINDOW IDs, clamps stale work areas to the physical screen,
and preserves valid maximized dimensions while constraining off-screen windows.
The same helper SHA-256 is present in the source and all three active guests:

```text
a990edf3a929eb1633e70ad86d4d2044f841677531e770fdff953cc81aed4017
```

Ubuntu's already-open XFCE About window was observed beyond the right display
edge. The running helper moved that window into the available work area without
closing it. On this audit, source and live tests cover the existing applications
and known common GTK/Firefox titlebar behavior; they do not certify every
third-party toolkit or future desktop application.

On 2026-11-13, a temporary oversized normal X11 client (1800×1900) was mapped
on each existing display. The active helper constrained each to a 640×1339
client in the 640×1359 XFCE work area, accounting for the 20-pixel titlebar;
all outer frames remained within 640×1386. Only the temporary verification
windows were destroyed. No desktop process or existing application was
stopped. This qualifies the helper's live viewport behavior on all three
displays; it does not guarantee every toolkit's custom client-side decorations.

Debian, Ubuntu, and Alpine report the Ternux GTK, icon, and XFWM themes. The
common titlebar layout is `|HMC` (minimize, maximize, close). A live Firefox
window was opened on each guest and the close control was visible in the
captured frame. Only those temporary test windows were closed after inspection.

## IBus

| Guest | English engine | Bengali engine | Configured next-engine shortcut | Synthetic GTK/XTest result |
|---|---|---|---|---|
| Debian | `xkb:us::eng` | `ibus-avro` | `Control+space` | English → Avro → restored English |
| Ubuntu | `xkb:us::eng` | `ibus-avro` | `Control+space` | Avro → English → restored Avro |
| Alpine | `xkb:us::eng` | `m17n:bn:avro-phonetic` | `Control+space` | English → Bengali → restored English |

Ubuntu's engine order was reversed, so it began on Bengali. The active engine
order was normalized to English first, Bengali second. A focused GTK entry
received a synthetic XTest Control+Space and switched engines in each guest.
This verifies the X11/IBus path; it does not establish physical keyboard input
on every Android soft keyboard or hardware keyboard.

On a later 2026-11-13 recheck, the GTK/icon/XFWM theme values, XFCE shortcut
binding, IBus engine order, and daemon response still matched in all guests.
Calling the assigned helper directly switched Alpine from English to its m17n
Avro engine. A host-generated Ctrl+Space event switched Debian and Ubuntu in
the current focused window, but did not change Alpine's engine; a temporary
Alpine GTK entry probe also did not switch. The earlier Alpine GTK/XTest pass
and this recheck disagreed. This was an unresolved result at the time.

On 2026-11-16, the owner reported that physical keyboard input switching works
in all installed distros. In this session, the Alpine desktop was started on
display `:4`; a live Xfce Terminal was opened and focused, then `xdotool` sent
Ctrl+Space twice while the IBus engine was queried through that display's
session sockets. The observed sequence was `xkb:us::eng` →
`m17n:bn:avro-phonetic` → `xkb:us::eng`. The earlier event discrepancy did not
reproduce in this focused terminal check. The owner report covers physical
keyboard use; this session's independent check covers synthetic X11 input on
the Xiaomi reference device.

The repeatable check on this device is:

```bash
tx start alpine
runtime="$PREFIX/var/lib/ternux/runtime"
proot-distro login --isolated --shared-x11 \
  --bind "$runtime:$runtime" alpine --user sbj -- \
  env DISPLAY=:4 \
  DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/dbus-_4.sock" \
  IBUS_ADDRESS="unix:path=$runtime/ibus-_4.sock" \
  xfce4-terminal --disable-server
window="$(DISPLAY=:4 xdotool search --onlyvisible --class xfce4-terminal | head -n1)"
DISPLAY=:4 xdotool windowactivate --sync "$window"
DISPLAY=:4 xdotool key --clearmodifiers ctrl+space
proot-distro login --isolated --shared-x11 \
  --bind "$runtime:$runtime" alpine --user sbj -- \
  env DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/dbus-_4.sock" \
  IBUS_ADDRESS="unix:path=$runtime/ibus-_4.sock" ibus engine
```

Repeat the last two commands to observe the return to English; then run
`tx stop alpine` to restore the stopped desktop state.

## Graphics and browser

The documented device profile has observed Mesa Turnip Vulkan and Zink on the
three guest families. A read-only probe run with the wrong display number for
Ubuntu/Alpine emitted llvmpipe; that output is intentionally **not** used as
renderer evidence. Correct per-display probes must use Debian `:0`, Ubuntu `:1`,
and Alpine `:2`, and must record loader/device enumeration and renderer together.

Firefox ESR is installed on the three active guests. Live GUI launch checks on
all three displayed a Firefox window with the Ternux titlebar close control.
The clean Debian/Ubuntu/Alpine browser matrix passed in exact-main Validate run
`43359028809` on commit `db9fe4a70177641b1e1312d2db47462191daf582`. This is CI
evidence; it is distinct from the live existing-guest launches above.

## Evidence boundaries

- Existing desktop READY status is not a clean-install or upgrade test.
- Synthetic XTest is not physical-keyboard typing.
- One SM8735 device is not a universal Android/GPU qualification.
- The active live guests are owner data; they were not deleted or reinstalled.
- No full Android reboot or critical desktop/audio service restart was performed.

## Native Termux snapshot — 2026-11-13 10:49 UTC

This is a new read-only snapshot; it does not replace the earlier workload and
GUI evidence above. `termux-info` identified F-Droid Termux 0.119.0-beta.3,
Android 16, ARM64, Xiaomi model `25053RT47C`. Termux:API (1002), Termux:Boot
(1000), Termux:Styling (1000), and Termux:X11 (15) were installed. The Ternux
stable signed source was configured alongside the Termux main, X11, and TUR
sources.

`dpkg-query` reported `ternux 2.0.0 install ok installed`; read-only
`apt-cache policy ternux` reported version 2.0.0 installed and as the stable
repository candidate. The installed package's `tx manager status --json`
returned a structured fatal `Unknown command: manager` result. The newer
read-only manager CLI exists in the current source checkout and was invoked
there separately:

| Source command | Observed result |
|---|---|
| `TERNUX_LIB_DIR="$PWD/lib" bash ./bin/ternux manager status --json` | `available`, direct CLI mode, 3 installed guests and running desktops Debian/Ubuntu/Alpine |
| `TERNUX_LIB_DIR="$PWD/lib" bash ./bin/ternux manager guests --json` | 3 guests, displays 0/1/2, qualification field `device-qualified` |
| `TERNUX_LIB_DIR="$PWD/lib" bash ./bin/ternux manager capabilities --json` | 3 allowlisted read-only operations |

The checkout-source result does not imply that the released `.deb` contains the
new CLI, that a manager service runs, or that a Control Center exists. No
socket/service was started.

## 2026-11-15 Kali reference-device desktop qualification

**Device:** Xiaomi 25053RT47C / Android 16 / SM8735 / Adreno 825.
**Profile:** existing managed Kali Rolling guest, user `ternux`, display `:3`.
This qualifies the currently installed Kali desktop on this device; it is not a
fresh-install or cross-device support claim.

| Check | Result |
|---|---|
| Managed session | `tx status kali` reported READY on `:3`, with Termux:X11 and PulseAudio route ready. |
| Host verification | `tx verify kali` passed, including the Kali launcher, desktop services, and isolated Turnip overlay. |
| Guest diagnostics | `tx doctor kali` reported 26 OK, 0 warnings, 0 failures. |
| Graphics | Doctor enumerated Adreno 825 and Turnip; configured backend was Zink and renderer was `zink Vulkan 1.4 (Adreno (TM) 825 (MESA_TURNIP))`. |
| Browser and viewport | Firefox opened `https://example.com`; its live title was “Example Domain — Mozilla Firefox”. The X11 window frame was 510×561 at +65+426 on a 640×1386 display. |
| Bengali input | Noto Sans Bengali was installed; IBus offered `ibus-avro`. Synthetic Ctrl+Space switched `xkb:us::eng` → `ibus-avro` → `xkb:us::eng`. This is X11 synthetic input, not physical Android keyboard qualification. |
| Audio route | `paplay` played a generated 0.5-second tone to the guest PulseAudio route; `OpenSL_ES_sink.monitor` captured 242,536 bytes of PCM. This verifies digital routing, not that the sound was physically audible. |
| Security tools | `nmap`, `sqlmap`, `hydra`, `john`, `gobuster`, and `nikto` executables were present. |
| Window fit | The live window-fit helper fitted a deliberately tiny normal window to a centered 371×516 outer frame within the 640×1386 display. |

These checks promote Kali to reference-device-qualified in the local distro
catalog. The v2 release support promise remains Debian, Ubuntu, and Alpine:
Kali has not passed the clean-container browser CI/profile installation matrix
used for that support statement, and this run does not cover a fresh Kali
install, all desktop applications, Android physical keyboard input, or another
GPU/device family.

At 10:49 UTC, live commands `tx status db|ub|alp --json` reported lifecycle
`READY`, the expected display, X11 running, and PulseAudio running/route-ready.
`tx verify db|ub|alp --json` returned `passed` and included each guest's
service check and `turnip:present`. This verifies the CLI's current presence and
service probes only; it is not a fresh renderer, Vulkan workload, audio
playback, microphone, or camera test. The three sessions retained PIDs
18218/14129/26946. No GUI, X11, PulseAudio, IBus, or Android process was
restarted, and no guest or user data was changed.

## Diagnostic and renderer recheck — 2026-11-13 12:20 UTC

The installed stable APT package remained Ternux 2.0.0. All three existing
guest desktops remained running; `tx verify debian|ubuntu|alpine --json`
returned passed. No desktop, Termux:X11, PulseAudio, IBus, or Termux process
was restarted.

Per-display read-only GLX/Vulkan probes returned Zink Vulkan 1.4 on Adreno 825
through Mesa Turnip for Debian `:0`, Ubuntu `:1`, and Alpine `:2`. Ubuntu
required the exact environment of its already-running XFCE process; with that
environment its renderer was accelerated. The default host doctor path
incorrectly reported software fallback because Ubuntu's valid overlay directory
had no `mesa-overlay-libdir` marker. Its launcher already falls back to the
known `lib/aarch64-linux-gnu` directory; detection did not.

The global saved distro setting contained stale `archlinux`, while the active
session state selected Debian and all three managed desktop records were
READY. Consequently, the installed v2.0.0 doctor could incorrectly say the
Debian container was missing and fail Vulkan enumeration. The source fix
follows the active installed guest and recovers the isolated Mesa overlay
path; it merged in PR #204 and is covered by focused regression tests. It is
not installed in the released v2.0.0 package.

The v3 display proposal is separate from these live observations: native
Termux `:0`, Debian `:1`, Ubuntu `:2`, Alpine `:3`. The current v2
sessions remain Debian `:0`, Ubuntu `:1`, Alpine `:2` until a staged v3
migration is implemented and validated.

## Native manager socket service — 2026-11-13 14:07 UTC

From the current source checkout, `TERNUX_LIB_DIR="$PWD/lib" bash
./bin/ternux manager serve` started the explicit foreground service on the
Android Termux host. The socket was
`$PREFIX/var/lib/ternux/control/manager.sock`; its parent mode was `0700`,
startup lock `0600`, and socket `0600`. Requests from the Termux UID for `manager.status`,
`manager.guests`, and `manager.capabilities` each returned `status: ok`, the
matching request UUID, and the expected operation payload. Ctrl-C stopped the
service and removed the socket. The GUI guest sessions were not restarted or
modified. The installed signed package remained v2.0.0; this source test does
not represent package delivery or a graphical Control Center.

`python3 tests/manager_service.py` passed 7/7 integration cases on this device,
covering all three operations, malformed and oversized input, concurrent
clients, graceful shutdown, stale-socket recovery, and refusal to remove a
live service socket. A second source run on the real Termux prefix verified
the lock prevents a duplicate service start and leaves the active socket
intact. The request/response schema fixture suite passed 14/14, the focused
regression suite passed 186/186, and repository-knowledge verification found
zero findings. No guest data was changed.

## v3 workspace display snapshot — 2026-11-13 15:17 UTC (merged as PR #210)

The `codex/v3-display-registry` source branch, later merged as main commit
`7b7ea438b96ef11debfa3555852a6619b51be4d8`, ran
`TERNUX_LIB_DIR="$PWD/lib" env -u LD_LIBRARY_PATH bash ./bin/ternux manager displays --json`
on the Termux host. It reported native display `:0` occupied (socket, lock and
Termux:X11 server present), with Debian/Ubuntu/Alpine all still running on
their saved v2 assignments `:0`/`:1`/`:2`. The planned v3 targets were
`:1`/`:2`/`:3`; Debian and Ubuntu target conflicts were flagged, and migration
was required for all three guests. The command did not change assignments,
start or stop a guest, or launch the manager socket service. This is read-only
registry reporting evidence, not a migration or native-workspace readiness
test.

After both PR #210 and generated-state PR #211 merged, the same read-only
command was rerun from main `9a35bac2e9d47e5699de8bead4029c95bb16a0cf` at
15:56 UTC. It returned the same current/target displays and conflict flags.
`python3 -m tools.repo_knowledge verify` returned `VERIFY: 0 findings` for
the merged generated state.

Before merge, the focused shell suite passed 187/187, display registry,
manager API 5/5, manager protocol 16/16, manager service 7/7, and the
multi-guest lifecycle test. Exact-main CI passed again after merge. These
tests used isolated fixtures; no live guest session was changed.

At 15:52 UTC, installed `tx status db|ub|alp --json` still reported v2.0.0,
READY, X11 running and PulseAudio route-ready for the same guest PIDs
18218/14129/26946. No desktop or Android service was restarted. The website
deployment for main commit `7b7ea43` succeeded in run `43456239621`; the
homepage and `/docs/next/architecture/API-DESIGN.html` returned HTTP 200 and included the
updated manager/display status and schema link.


## V2 workspace migration recovery — 2026-11-14 12:42 UTC (working branch)

The live v2-to-target display migration preview initially reported Debian as
ready while Ubuntu and Alpine still held the shared workspace lock. The source
planner now blocks migration when another managed session is active. After
stopping all three guests, the exact fresh Debian migration plan applied
successfully and changed its saved display from `:0` to `:1`.

The first post-migration Debian start exposed a generated-launcher mismatch:
the profile said `:1`, but its launcher still invoked `:0`, so XFCE startup
failed safely and Ternux recorded the guest as `FAILED`. The start path now
regenerates a current launcher whenever its embedded display differs from the
saved guest assignment. Running the working source regenerated Debian's
launcher to `TNX_DISPLAY=":1"` and started the desktop successfully. Ubuntu
and Alpine were then restarted successfully on `:2` and `:3`.

A fresh `manager displays --json` at 12:42 UTC reported Debian, Ubuntu and
Alpine as `READY` and running on `:1`, `:2` and `:3`, with no target conflicts;
`ternux verify --json` passed on the Termux host. The focused suite passed
190/190, the Control Center suite 20/20, documentation checks 5,773 assertions
with 559 internal links and 23 bilingual pairs, website formatting passed, and
the static site built 79 pages. The migrated Debian display assertion required
a quoting correction in the nested-shell test fixture; live launcher behavior
was already correct. Browser rendering and physical UI confirmation remain
untested because this Termux runtime has no browser binary or `xdotool`.

## Control Center guest-action adapter — 2026-11-14 12:11 UTC (working branch)

A local Control Center server was started from the uncommitted checkout with
`TERNUX_LIB_DIR` pointing at the same source, so both its manager snapshots and
fixed-argument lifecycle invocations used this working tree. An authenticated
same-origin API harness fetched a state-bound plan, submitted the exact
one-use confirmation and idempotency key, then polled the durable job record.
Ubuntu and Alpine each completed `stop` and `start` with terminal job state
`SUCCEEDED`; after the final singleton-lock and concurrent-confirmation changes,
Ubuntu completed another `stop`/`start` cycle. A fresh manager display snapshot
confirmed all three desktops running afterward (Alpine `:3`, Debian's existing session `:0`, Ubuntu `:2`).
This verifies the local backend against the real Termux host and guests; it is
not a visual/browser interaction test.

The first Ubuntu restart attempt was refused because its stopped display left
a stale socket/lock. The source API initially blocked any displayed conflict;
that was too strict because the manager CLI can prove and remove a stale socket
safely. The API now delegates that final decision to the manager. Retrying
through the source CLI removed only the proven stale Ubuntu `:2` socket/lock
and restored the desktop; the subsequent Control Center API stop/start cycle
also passed. Debian remains intentionally blocked in the Control Center while
its saved display migration is pending; no Debian lifecycle action was issued.
The CLI remains the documented path to stop, apply its migration plan, and
start Debian on its target display.

`python3 -m unittest tests.control_center -v` passed 20/20 after adding
concurrent-confirmation and singleton-service coverage. The focused suite passed
190/190 before the final Control Center refinements; it is being rerun for the
current change set. `python3 tests/docs_check.py` passed 5,773 assertions, 559
internal links, and 23 bilingual page pairs. `node --check` and `git diff --check` passed. Android
`DISPLAY` was unset and no browser binary or `xdotool` was installed, so the
browser's rendered UI and physical confirmation dialog were not exercised.

## Terfetch guest startup and resize behavior — 2026-11-15

The native Termux host and each installed guest (Debian, Ubuntu, Kali, Alpine)
were started as interactive Bash sessions under a PTY. All printed the
Ternux-managed Terfetch summary and distro identity. Alpine's managed `sbj`
account had been using `/bin/sh`, which skipped its interactive Bash startup
file; the prompt configurator now selects `/bin/bash` for that managed Alpine
user and regenerates the Ternux prompt/Terfetch configuration.

The host PTY was first rendered at 115×77 and then 40×24. A later correction
keeps the logo and information side by side at every width: the logo uses about
one-third of the terminal, and each complete fact occupies one row in the
remaining space. Facts that do not fit are hidden, then return after widening
the terminal and reaching the next prompt refresh; values are not wrapped or
shortened. The updated script was installed on the native host and Debian,
Ubuntu, Kali, and Alpine. Live shell output at 36 and 60 columns stayed within
the requested width; a field hidden at 36 columns appeared at 60. Automated
checks also cover 40, 48, 100, and 160 columns. This verifies shell output, not
screenshots from every XFCE terminal.

The live Debian XFCE Terminal was also opened on display `:1`. Synthetic
Ctrl+plus changed its persistent Xfconf font preference from `Noto Sans Mono
10` to `Noto Sans Mono 12`, resized the terminal window, and Ctrl+minus restored
the preference to size 10. A second temporary XFCE Terminal was then opened and
reported the saved size 12, confirming that the setting carries into a later
terminal launch. The temporary windows were closed and the original Debian font
size was restored. The shared helper handles these shortcuts only while an
XFCE Terminal window is active; the live keypress and next-launch checks were
directly exercised on Debian.

## Post-migration Control Center cycle — 2026-11-14 12:56 UTC

From the same source checkout, the authenticated loopback API accepted a fresh
state-bound plan and one-use confirmation for Debian `stop`, then Debian
`start`. Both durable jobs reached terminal state `SUCCEEDED`. The subsequent
`manager displays --json` snapshot reported Debian `:1`, Ubuntu `:2`, and
Alpine `:3` all READY/running with no target conflicts. This closes the earlier
12:11 note that Debian actions were guarded pending migration; it exercises the
API/action path, not a rendered browser click or Android confirmation dialog.
The Control Center was stopped cleanly after the check.

## Window move and resize retention — 2026-11-18

The owner asked to start the Debian GUI and authorized direct X11 inspection
with `xdotool`. The managed Debian desktop was READY on display `:1`, at
640×1386. The candidate source helper was running from the local checkout; no
installed guest package or release artifact was replaced.

A temporary `xmessage` window was moved to the work area and inspected using
`xwininfo` (outer frame geometry). Before resizing, its top-left was `(144,
284)` and size was 510×360. After resizing to 430×320, and again two seconds
later, its top-left remained `(144, 284)`. The temporary window was closed.
`bash bin/tx status --json` then reported `READY`, X11 running on `:1`, and the
same desktop PID. The PulseAudio process was running but its readiness flag was
false during this session.

This is one live Debian/XFCE observation on this device. It does not qualify
other window managers, guests, display modes, or an installed/published v2.0.1
package. Automated geometry checks cover normal-size preservation and edge
clamping; the full focused suite passed 211/211 in the local candidate.

## Fresh managed-distro audio and Termux:API detector correction — 2026-11-19

**Device:** Xiaomi 25053RT47C / Redmi Turbo 4 Pro, Android 16, ARM64, Adreno 825.
**Source:** local v2.0.1 candidate working tree; no repository sync or publication.

Fresh Ubuntu Resolute, Kali rolling, and Alpine v3.24 managed guest installs
completed. Ubuntu and Kali desktop sessions were stopped after checks; Alpine
remained READY on display `:4` at the latest status check. Existing Debian was
retained. Each new desktop resolved the guest PulseAudio server at
`tcp:127.0.0.1:4714` with `OpenSL_ES_sink`; `paplay` returned 0 for a 2-second
test tone, and the owner confirmed hearing it in Ubuntu, Kali, and Alpine.
Existing Debian VLC playback was separately owner-confirmed. This is playback
evidence for these sessions on this Termux host, not clean Android/Termux
reinstall qualification, capture qualification, or proof of recovery after
Android kills PulseAudio.

The earlier installer message that Termux:API was absent was a false negative.
`pm path com.termux.api` and `cmd package path com.termux.api` returned the
installed APK; Termux dpkg state reports `termux-api` installed. The detector
now falls back from Android `cmd` to Termux `pm`. Its regression fixture forces
`cmd` failure and `pm` success. The live installed `phases.sh` hash matches the
local source, and the installed detector returns success. This verifies app
detection only: no camera capture or microphone permission prompt/status was
tested.

The full focused suite passed 212/212; Bash syntax, `git diff --check`, and the
documentation checker passed (6,638 assertions, 629 internal links, 24 bilingual
pairs). The bootstrap source-sync regression remains blocked by the immutable
old pinned snapshot, which does not contain the local full-commit URL correction;
its failure is recorded as an open source-pin gate, not a pass. Earlier device
sections remain dated evidence and should be interpreted within their stated
scope.

### Four-guest host status recheck — 2026-11-19

Read-only `tx status --json` reported Debian `:1`, Ubuntu `:2`, Kali `:3`, and
Alpine `:4` all `READY`, with X11 running and PulseAudio route-ready. Separate
`tx verify` runs for each of the four returned success, including guest desktop
services and managed Turnip presence. No guest lifecycle or audio service was
changed for this check. This is a point-in-time health check; it does not
reproduce or rule out intermittent X11 stalls.

### PR #397 (ternuxx consolidation) merge, manager.sh split, and manager.* real-CLI recheck — 2026-12-10

Same reference device. Repository source at commit `42bc61a10c3c6c642927699a0498d3bab2686d0d`
(`consolidation/ternuxx-retirement`, merged onto current `main`). All checks
in this entry are read-only against the live install; no guest was started,
stopped, backed up, or modified, and no SSH/cron state was changed.

- `tx status --json` on this host's real 4 installed guests (debian, ubuntu,
  kali, alpine) reports all four `lifecycle: STOPPED`, except alpine which
  reports `lifecycle: FAILED`. This is the state found at the start of this
  session, not something caused by it. Root-caused (read-only) during this
  session: `workspaces.tsv` still has alpine's display `:4` marked `READY`
  from `2026-12-08T22:15:19Z`, but no live desktop process/X11 is actually
  running now (`desktop_pid: none`, `x11_running: no`) -- `lib/desktop.sh`'s
  own stale-`READY`-downgrades-to-`FAILED` live-check (line ~681) is working
  as designed here, not malfunctioning; it's correctly flagging a registry
  entry whose desktop exited (or was killed) without going through `tx stop`.
  Running `tx stop alpine` or `tx start alpine` would normalize it; neither
  was run here to keep this recheck read-only.
- `tx manager capabilities --json` reports the expected 13 operations.
- `tx manager backup --json` against this host's real, live `TERNUX_STATE_DIR`
  (not a fixture) correctly inventories `state`, `phases`, and the four real
  installed guests' `distros/NAME/profile` files with real SHA-256 hashes;
  `storage-allowlist` correctly reports absent. No backup was created.
- `tx manager ssh --json` against this host's real, already-configured OpenSSH
  install reports `sshd_installed: true`, `sshd_running: false`, real host-key
  presence for all three types, and `authorized_keys_entry_count: 0` — matching
  the SSH increment's own verification note above. No key was read or enrolled.
- `tx manager cron --json` reports `cron_installed: false` (cronie remains not
  installed on this host, as previously noted) and an empty job registry.
- `tx manager adb --json` reports `not_observed` (no ADB server reachable on
  loopback:5037), the expected result with no ADB server running.
- These four `manager.*` operations were previously verified only against
  mocks in `tests/manager_api.sh` or smaller real-device spot checks recorded
  above; this is the first recheck of all four together, through the real
  `bin/ternux` CLI entry point, on this device, **after** `lib/manager.sh` was
  split into `lib/manager/{adb,backup,ssh,cron}.sh` — confirming the split
  didn't change real-device dispatch behavior, not just the test-mock results
  `tests/manager_api.sh` already covers.
- A separate real-device finding from this same session (not re-verified live
  here, since it requires deliberately corrupting a backup journal): the
  previously-merged `lib/manager/backup_restore.py` assumed `os.open()` on the
  filesystem root (`/`) succeeds; this Android app sandbox denies that with
  `PermissionError`, which would have made `tx manager backup restore` and
  `tx manager backup recover` fail on this exact device. Fixed to walk down to
  the deepest openable ancestor instead (commit `733857f`); covered by
  `tests/manager_api.sh`'s existing restore/recover cases, which now pass on
  this host where they previously could not reach a real restore path.
- Full `tests/focused.sh` and `tests/manager_api.sh` suites were run on this
  host as part of the same session (see the PR #397 branch's commit history
  for exact pass/fail counts); this entry only records the additional
  real-CLI-against-real-state spot checks above, which automated tests with
  mocked `TERNUX_STATE_DIR`/`HOME` cannot substitute for.
