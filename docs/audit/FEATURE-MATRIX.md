# Ternux feature and qualification matrix

**Audit snapshot:** 2026-11-13, 16:11 UTC. This matrix applies to Ternux
v2.0.0 on the documented Redmi Turbo 4 Pro reference device unless a row says
otherwise. “Installed”, “detected”, “initialized”, “executed correctly”, and
“measured” are separate evidence levels.

## Current repository audit update — 2026-11-20

The current source, website, release, automated checks, and local verification
were re-audited on 2026-11-20. v2.0.1 is the published source release; the
stable Termux APT channel remains withdrawn, and `pkg install ternux` is not
available. The current v3 and website scope, findings, command results, and
environment limits are recorded in the
[2026-11-20 repository audit](REPOSITORY-FULL-AUDIT-2026-11-20.md). The older
tables below remain dated snapshots and must not be read as today's installed
or release state.

## Current repository audit update — 2026-12-28

Owner-reported device state on 2026-12-28 (Xiaomi 25053RT47C, Android 16,
Adreno 825) supersedes the November evidence boundaries in these rows:

- `tx info` reports Backend `zink` on the native desktop, confirming the
  always-Zink-on-Adreno resolution (PR #538) on device. The same session
  showed the upstream XFCE About dialog at "GPU: Unknown" and `tx info`'s
  Renderer at "unknown": the host had no `glxinfo` and no live guest could
  name a renderer. Fixed in source — `mesa-demos` (the host `glxinfo` tools) joins the host packages
  and the native-GUI offer, `tx info`/`tx doctor` fall back to a host
  `glxinfo` probe of the live native display, and the native desktop's
  About dialog is Ternux's own (upstream kept as `xfce4-about.real`).
  A later device session found the About click opening nothing at all:
  a field-name typo in the dialog's system rows killed it before its
  window appeared, silently. Fixed in 3.6.4 — the rows build correctly,
  the window now appears at once (the GPU probe fills in after the
  first show instead of before it), and any construction failure is
  logged and falls back to the upstream dialog instead of a dead click.
  Device recheck of the renderer string and the About GPU field is still
  pending. The 3.6.4 device recheck found the About click still opening
  nothing there (the wrapper chain could dead-click when its dialog
  script was unreachable, with stderr discarded); 3.6.5 makes the
  wrapper log python's stderr, fall back to the upstream binary when
  the script is unreachable, and name a missing script at install time,
  so the next About failure — if any — arrives with a log attached.
- The silent packages-phase failure and the quiet permission wait from
  the same device session are fixed in source (PR #539): failed steps are
  named and judged by final verification, the TUR repository is optional
  and separate, and tapping Allow in Android's permission dialog now
  continues the installation by itself. Device recheck pending.
- A later device session hit a mirror answering the speed probe but
  returning HTTP 429 to the real `pkg update` ("repository is not
  signed"). The packages phase now remembers every mirror that fails it
  during the run, switches to the next measured mirror and retries with
  backoff — automatically, with no VPN or manual `termux-change-repo`
  needed. Device recheck pending.
- The next device session showed the other failure shape: one
  unfetchable `.deb` aborted the whole all-or-nothing core transaction,
  leaving `proot-distro`/`pulseaudio` missing ("Still missing after
  install") and dragging `mesa-utils` down with them, so the renderer
  report stayed unknown too. Core packages now fall back to one-by-one
  installs (essentials judged by their binaries, unavailable optionals
  named), the final verification re-installs exactly the missing
  required tools before failing, and `tx info`'s renderer falls back to
  the host `vulkaninfo` device name when no X server is live. Device
  recheck pending.
- The following device session showed why availability must be checked
  before mirror switching: the host core set and the native-GUI offer
  asked for `mesa-utils`, which Termux does not publish at all (the
  guest's Debian name; the host's `glxinfo` ships in `mesa-demos`).
  Every mirror failed identically, the retry logic burned mirror
  switches on it, the bulk transactions aborted around it, the
  native_gui phase failed at [4/15] and `tx gui` re-asked for its
  packages at launch. Host installs now resolve names against the
  index first (`apt-get --simulate`, virtual Provides included) and
  skip unavailable ones by name; the native_gui phase (already ordered
  before the guest) judges by the session binaries it needs. Device
  recheck pending.
- Implemented since the November snapshot (see IMPLEMENTATION-STATUS for
  boundaries): the GTK, terminal and browser manager clients over the
  shared 89-operation catalog with durable guest jobs; password mode with
  and without passwords, including the Debian root-lock handling; and the
  native desktop lifecycle, where logging out closes the Manager window
  with the session.
- Still documented but not implemented (roadmap, unchanged): the unified
  v3 Compute, AI, Device Bridge and Workspace orchestration and broker;
  the model registry, metadata/checksum lifecycle and local inference
  server management; workspace templates, the snapshot/recovery UI and
  the extension SDK; the native Android client adapter; and the
  service-owned HTTP adapter with authenticated sessions. The stable
  Termux APT channel remains unavailable; the pinned source installer is
  the supported installation route.

## Historical owner scope correction — 2026-11-18

The owner revoked the 2026-11-14 decision that moved the former v3 platform
scope into the next v2 release. Version 2 is frozen to the current
implementation; new architecture and capabilities remain v3 work. The proposed
next release is v2.0.1 because that version is unused in local and remote tag
history. It is a local candidate only, not a published release.

The owner confirms the v2 verified desktop baseline as **Debian, Ubuntu, Kali
Linux, and Alpine Linux**. Evidence depth differs: the clean-container Firefox
CI matrix covers Debian, Ubuntu, and Alpine; Kali has a detailed installed
reference-device desktop check but no clean Kali install in that CI matrix.
Kali evidence is limited to the existing Redmi Turbo 4 Pro guest and the
specific checks recorded in [device verification](DEVICE-VERIFICATION.md).
This baseline does not qualify other Android devices, GPUs, every application,
or every workload. The historical rows below are retained as dated evidence
and are not silently rewritten.

**Historical distribution decision (2026-11-14; superseded 2026-11-18):**
v2.0.0 GitHub release removed; its tag retained. Stable APT withdrawn in Pages
run `43532161200` (stable paths HTTP 404, opt-in signed RC HTTP 200). The
2026-11-14 direction that required former v3 scope for the next v2 release was
revoked by the owner on 2026-11-18. It is preserved here as history and is not a
current release requirement.

The 12:20 UTC read-only diagnostic recheck confirmed all three live guests
remain READY. Debian and Alpine probes used their session displays and reported
Zink/Turnip. Ubuntu also reported Zink/Turnip when queried with the running
session's environment; the default doctor path falsely reported software
fallback because its optional overlay library-path marker was absent. An older
saved `archlinux` selection also caused default doctor to report Debian
missing, despite the active Debian desktop. Regression fixes merged in PR #204
and are in current main; the released package remains unchanged.

## Source update after the 2026-11-13 audit snapshot

On 2026-11-14, the managed reference-device follow-up freshly installed Ubuntu
and Alpine, retained Debian, and verified all three with Turnip/Zink and
synthetic xdotool terminal input. The complete live evidence is in
[DEVICE-VERIFICATION.md](DEVICE-VERIFICATION.md). The current source branch also
adds `tx control`, a read-only loopback browser snapshot; its local security and
CLI integration tests pass. This does not add it to the withdrawn v2.0.0
package, and it does not qualify physical Android keyboard input.

## Local v2.0.1 window-fit correction — 2026-11-18

The local candidate now retains a user's moved window position when resizing;
it clamps the position only when needed to keep the resized window inside the
work area. The behavior was reproduced with the installed watcher and verified
with the local source watcher in one live Debian/XFCE `:1` session using
`xdotool`. The installed helper was not replaced, and this source change is not
published. See [device verification](DEVICE-VERIFICATION.md) for the geometry
values and test boundary.

## Implemented and verified

| Capability | Evidence | Scope |
|---|---|---|
| v2.0.0 release and signed Termux APT channel | Historical tag, `.deb`, checksum and signed-index evidence; stable distribution withdrawn 2026-11-14 | Not currently available from stable APT; existing installs remain intact |
| Debian, Ubuntu, Alpine provisioning and management | Clean-guest CI and release records; current live `tx status` and `tx verify` pass for all three | These are the only v2-supported desktop guests; Debian has deeper qualification evidence |
| Firefox package/runtime qualification | Clean CI browser matrix for exactly Debian, Ubuntu, Alpine; prior live desktop launches observed on all three | Does not qualify other guest recipes or every browser update indefinitely |
| Separate live desktop sessions | Current `tx status`: Debian `:0`, Ubuntu `:1`, Alpine `:2`, all `READY`; X11 and PulseAudio route checks report ready | Existing device sessions only; not a clean reinstall test |
| Kali reference-device desktop check | Existing Kali guest on `:3`: doctor 26 OK / 0 warnings / 0 failures; Zink Vulkan 1.4 on Turnip / Adreno 825; Firefox opened Example Domain; Avro Ctrl+Space cycled English → Bangla → English; PulseAudio loopback captured 242,536 bytes; tiny normal windows were constrained by the live window-fit helper | Current installed guest only; does not add Kali to the v2-supported clean-install/browser CI matrix or qualify other devices |
| Guest shared-storage behavior | Installer and release documentation preserve default Android shared-storage exposure; scoped grant/revoke commands are implemented | Does not expose Termux private application data; path grants remain explicit where used |

## Implemented but partially verified

| Capability | Evidence | Remaining limit |
|---|---|---|
| Adreno graphics stack | Current `tx verify` and per-guest `tx doctor` report Turnip present and Zink Vulkan 1.4 rendering in all four installed guests; Debian, Ubuntu, Kali, and Alpine were checked on the Xiaomi 25053RT47C / Adreno 825 reference device | This qualifies the installed profiles on this device; it does not qualify another Android or GPU family or establish workload performance |
| Audio integration | Fresh Ubuntu, Kali, and Alpine desktop routes resolved `tcp:127.0.0.1:4714`; 2-second `paplay` test tones exited 0 and the owner confirmed audibility. Existing Debian VLC playback was also owner-confirmed. | These named playback sessions only; capture, other apps/devices, process-kill recovery, and clean Termux reinstall are not verified. |
| IBus Bengali/English switching | On 2026-11-16, the owner confirmed physical-keyboard switching in all installed distros; a focused live Alpine terminal check also switched English → Avro Bengali → English through the IBus session. The native `tx gui` desktop gained the same `Ctrl+Space` switching in 3.6.4: `ibus` plus `cjs` join the native-GUI package offer, and the pinned sarim ibus-avro engine installs by file copy against this device's real `$PREFIX` (source-verified by `tests/native_avro.sh`) | Physical input evidence is owner-reported; the independent check exercised synthetic X11 input on the Xiaomi reference device. The 3.6.4 device recheck found native switching not working there: the host had no IBus socket directory, so the daemon never bound its socket, and the session init ran in front of the desktop long enough to time `tx gui` out. Fixed in 3.6.5 (init creates its directories and runs alongside the launch, logging to `~/.cache/ternux/ibus-session-init.log`). The next device recheck found the About dialog opening but its GPU probe still answering Unknown, and native switching still not running (no panel icon, empty hotkey in IBus Preferences). 3.6.6 adds an XFCE autostart trigger beside the launcher wrapper, an `XDG_RUNTIME_DIR` fallback, a 30s engine-load wait instead of mid-load daemon restarts, logged gsettings failures, `dbus` in the native-GUI offer, and a 20s GPU probe budget with KGSL model/getprop fallbacks in the About dialog. The panel-icon device recheck is still pending; the autostart/IBus
Preferences evidence in the recheck screenshots shows `tx doctor` gained
a link-by-link Bengali-typing check (3.6.7) so the next report names the
exact missing piece. The same recheck shows this device's stock Turnip
driver rejecting its chip (`chip_id 44030000` unsupported), which bounds
what any GL/Vulkan probe can name in About there; 3.6.7 never reports
Mesa's llvmpipe software fallback as the GPU and logs every probe's
answer when the name stays Unknown. The 3.6.7 recheck narrowed native
switching to exactly one link: `tx doctor` passes packages/files/helpers
and warns only that the daemon is not answering with Avro, with the
wrapper-level session log empty. 3.6.8 attacks that link directly: the
init scans this prefix's component directory via `XDG_DATA_DIRS`, leaves
a success record (engine list) in the daemon log, the autostart entry now
launches a session watchdog that restarts the init whenever the daemon
stops answering with Avro (Android kills idle daemons mid-session), and
About falls back to `tx info`'s verified renderer — which names this
device's GPU through the guest probe even though host Turnip rejects
the chip. Panel-icon device recheck still pending. The 3.6.8 recheck (fresh
install) added the decisive fact: the daemon log file
(`~/.runtime/ibus-:0.log`) was never even created, i.e. the init hung
or died *before* its daemon-spawn line while leaving the wrapper log
empty — consistent with an unbounded `ibus list-engine` against a
wedged predecessor. 3.6.9 bounds every IBus query in the init with
`timeout`, adds per-step progress markers to the session log, and
gives the About `tx info` fallback a longer budget plus the
human-readable output shape. The 3.6.9 device recheck then showed
the init reaching "ready" repeatedly while typing still never engaged
and `tx doctor` all-green: autostart children inherit `DISPLAY=:0.0`
while the launcher wrapper uses `:0`, and IBus keys its socket by
display spelling — two daemons in one session, the watchdog restarting
init against the socket nobody types on, each init killing the
previous healthy daemon over a differing session bus; and `tx doctor`
never queried the daemon at all from a display-less shell. 3.6.10
strips the screen suffix in the shared init, the watchdog, `tx doctor`
and the guest session wrapper (one daemon identity per session),
checks engine-loaded health before clearing any daemon, holds a
single-flight lock in the init, and makes `tx doctor` probe the live
daemon whenever a desktop session is running. The 3.6.10 device daemon
log then showed the real `list-engine` shape — language groups with
two-space-indented engine lines — so the anchored health greps never
matched a healthy daemon, and `No engine is set` on an otherwise
complete daemon (no global engine, no input accepted). 3.6.11 makes
every presence check indent-aware, records `default-engine`, sets a
global engine explicitly when none is set, writes the systray key
under whichever schema this ibus build keeps, removes the stale
socket before the respawn retry too, and requires Avro-listed *and*
global-engine-set in `tx doctor`'s live verdict. The 3.6.11 device
recheck confirmed switching works and doctor is honestly green, but
the panel tray button never appeared and About still said GPU
Unknown. 3.6.12 starts `ibus-ui-gtk3` from the init (once per
session, reaped with the daemon) and from the watchdog when missing;
names the GPU the way doctor already could (KGSL model via `cat`,
doctor-style `Adreno (Adreno825)`, the display-less guest-probe
branch of `tx info`, qcom/chipname getprop spellings, shell-tested
KGSL presence); and warns once at `tx gui` when stock Turnip cannot
enumerate the chip, naming TUR `mfac-mesa` as the acceleration fix
the native route already prefers when installed. The 3.6.12 device
recheck confirmed the mfac-mesa remedy by hand (About then names
Adreno; the `tx gui` warning fired as designed) while the tray
button was still missing in the panel. 3.6.13 installs mfac-mesa
during installation on Adreno devices (and offers it at first
`tx gui` for upgraded installs), and brings the panel UI up through
D-Bus activation (`org.freedesktop.IBus.Panel`) with a
layout-agnostic binary search as fallback, shared between the init
and the watchdog via its `--panel-ui-only` mode |
| Theme, window fit, and application UI | Earlier live evidence covers GTK/XFCE, titlebar, oversized-window fitting, and tested Firefox controls | Not every toolkit, custom titlebar, menu icon, or future third-party app is covered; not visually rechecked in this snapshot |
| Shared phone-display window handling | On 2026-11-15, Debian, Ubuntu, Kali, and Alpine live helpers constrained undersized normal windows to a centered 371×516 minimum outer frame on 640×1386 displays; XFCE Terminal Ctrl+plus/minus changed and persisted its font preference on Debian | Current installed guests and tested window types; zoom persistence was exercised in a live Debian X11 terminal |
| Terfetch host and guest startup | On 2026-11-16, native Termux and Debian, Ubuntu, Kali, and Alpine were refreshed from the repository source and passed live source parity; desktop output was screenshot-checked on all four guests, including compact Kali/Alpine monograms on phone-width terminals. Automated checks cover side-by-side logo/facts, single-line fields, and 24–160 columns | Resizing is picked up at the next prompt and refresh preserves scrollback; narrow logo labels are compact monograms rather than full artwork |
| Android camera still capture and microphone recording apps | Termux:API companion APK and `termux-api` package are installed; a local detector fix falls back from Android `cmd` to Termux `pm` | Detector verified; this audit did not capture a photo or test microphone permission/status. No continuous camera stream or guest webcam device is established |
| Native manager read-only JSON CLI | `main` has status, guest, capability, and display payloads; display reporting was source-device invoked | The installed v2.0.0 package returns `Unknown command: manager`; source evidence does not promote the released package |
| v3 workspace display allocation | `main` defaults target native `:0`, Debian `:1`, Ubuntu `:2`, Alpine `:3`; collision guards and read-only current/target report implemented and tested | Live v2 mapping remains `:0/:1/:2`; migration is required and intentionally not performed |
| Native Unix-socket manager service | Explicit foreground, read-only service implemented in current source; device and integration-tested | Not in released v2.0.0 package; no supervisor; the source dashboard is separate from this socket service |
| Local Control Center dashboard | `tx web`: confirmation-bound guest start/stop/restart with durable jobs, and every other browser-allowed manager operation | Loopback only; backend and headless-browser tests exist, a reference-device run of the Operations view does not |
| CPU/Vulkan LLM workload | Optional installer path and separate device evidence exist for the declared workload/model profile | Preview/optional scope; no broad model, memory, performance, or device guarantee |

## Documented but not implemented

| Capability | Current state |
|---|---|
| Full native Control Center | GTK, terminal and browser clients share one operation table; the native Android client is deferred (PR #400) |
| Manager-service authorization and service-owned HTTP adapter | Unix peer-UID authorization exists; the separate browser adapter has a one-hour session key, Host/Origin checks, and action-specific CSRF protection. Service-owned HTTP adapter and authenticated service sessions remain unimplemented |
| Guest lifecycle mutations through the broader manager API | Implemented: install, uninstall, start, stop and restart are typed operations in every client |
| Unified v3 Compute, AI, Device Bridge, and Workspace orchestration | Architecture exists; no v3 orchestrator or broker implementation |
| Model registry, metadata/checksum lifecycle, local inference server management | Future Ternux-owned architecture only; no unified v3 model manager/service. Unrelated product integration is out of scope. |
| Workspace templates, snapshot/recovery UI, and extension SDK | Roadmap/design only; no v3 implementation |

## Experimental

| Capability | Evidence and boundary |
|---|---|
| llama.cpp HTP/HMX | Experimental SM8735/V73 artifacts; known operator/numerical limitations exclude stable support |
| QNN image generation | Research-only artifact; production correctness and performance gates remain open |
| Stable Diffusion CPU/Vulkan | Preview extension; constrained successful runs do not qualify general image quality, stability, or performance |
| Additional AI artifacts | Prerelease status and per-artifact evidence are listed in release history; do not imply they ship as the stable base package |

## Deferred

| Capability | Disposition |
|---|---|
| Additional named PRoot distro recipes | Not part of frozen v2. Arch, Fedora, Void, openSUSE Tumbleweed, CentOS Stream, and Gentoo are v3 feasibility candidates; each needs its own qualification before a support claim |
| Other Android SoCs, GPUs, and Android versions | No compatibility claim follows from this device snapshot; state device-specific boundaries for each future release |
| Broader sustained thermal/resource qualification | Future v3 compute and performance work; use measured per-device workloads and make no synthetic thermal promises |
| Full third-party toolkit/theme coverage | Add targeted toolkit probes as real compatibility needs arise; no blanket promise |

## Unsupported

| Capability | Boundary |
|---|---|
| Direct `/dev/video*` webcam streaming from Android camera hardware into a PRoot guest | Ternux Camera uses on-demand Termux:API still capture; it does not create a V4L2 webcam or continuous preview stream |
| General Android NPU/QNN acceleration | Device presence or package installation does not establish an accessible, correct NPU backend; only isolated experimental artifacts are documented |
| Kernel-level containers or root privileges | PRoot is a userland compatibility environment inside Termux, not root or kernel-container isolation |

## Evidence index

- [Current v2 and post-release report](../release/V2-RELEASE-REPORT.md)
- [Release-time v2 report](../V2-RELEASE-REPORT.md)
- [Device verification](DEVICE-VERIFICATION.md)
- [Repository state](REPOSITORY-STATE.md)
- [v2 machine gate inventory](../release-gates.json)
- [v3 implementation status](../project/IMPLEMENTATION-STATUS.md)

## Current local candidate evidence update — 2026-11-19

The historical matrix above remains a dated snapshot. The following evidence
updates that snapshot for the local v2.0.1 candidate on the same Redmi Turbo 4
Pro / Android 16 / Adreno 825 device; it does not describe a published release.

| Capability | New evidence | Boundary |
|---|---|---|
| Fresh managed desktop install | Ubuntu Resolute, Kali rolling, and Alpine v3.24 were installed from the local candidate and reached Ternux `READY`; existing Debian was retained. | Existing Termux host only; not clean Android/Termux reinstall. Kali clean-container/browser CI remains absent. |
| Audio playback | Each fresh Ubuntu, Kali, and Alpine desktop resolved `tcp:127.0.0.1:4714` / `OpenSL_ES_sink`; `paplay` test tone exited 0 and the owner confirmed audibility. Existing Debian VLC playback was owner-confirmed separately. | Tested playback sessions only; capture, Android process-kill recovery, other devices, and all applications are not qualified. |
| Termux:API discovery | `cmd package path` and `pm path` returned the installed companion APK; `termux-api` package state is installed. The local candidate falls back to `pm` if `cmd` cannot confirm it; the live installed module hash matches this source. | Detection verified; camera capture and microphone permission request/status not tested. |
| Window-fit helper | Local source hash equals deployed helper hash in Debian, Ubuntu, Kali, and Alpine. | Interactive move/resize retention was directly tested only on Debian/XFCE. Hash equality is not behavioral qualification of the other guests. |
| Focused regression suite | `bash tests/focused.sh`: 212 passed, 0 failed. | `tests/bootstrap_source_sync.sh` still fails against the old immutable pin because it lacks the uncommitted local source correction; do not count it as passing. |

The local release reconciliation records the exact audio and bootstrap evidence.
No GitHub repository write, release tag, artifact publication, or remote release
change was performed during this update.

At the latest 2026-11-19 read-only status recheck, all four guests were READY
with X11 running and PulseAudio route-ready; individual `tx verify` passed for
Debian, Ubuntu, Kali, and Alpine. This point-in-time status does not rule out
intermittent X11 stalls or qualify all application behavior.
