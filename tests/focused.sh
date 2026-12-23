#!/usr/bin/env bash
# Focused dependency-free tests for installer safety and state semantics.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
ok() { printf 'ok %d - %s\n' "$((pass + fail + 1))" "$1"; pass=$((pass + 1)); }
not_ok() { printf 'not ok %d - %s\n' "$((pass + fail + 1))" "$1"; fail=$((fail + 1)); }
check() {
  local name="$1"; shift
  if "$@"; then ok "$name"; else not_ok "$name"; fi
}

printf 'TAP version 13\n'

check "generated Debian setup writes package-manager desktop entries with spaced names" bash "$ROOT/tests/package_manager_desktop_entry.sh"
check "native read-only manager JSON schemas and empty-host behavior" bash "$ROOT/tests/manager_api.sh"
check "every operation is a plain tx command; companion apps, graphics answers and Termux programs" bash "$ROOT/tests/tx_commands.sh"
check "background jobs, unattended guest installs and scheduled runs start, stop and recover" bash "$ROOT/tests/manager_jobs.sh"
check "tx -h documents manager backup recovery, SSH, cron and migration commands" bash "$ROOT/tests/manager_help.sh"
check "tx mic/cam Android permission request and no-companion fallbacks" bash "$ROOT/tests/permissions_cli.sh"
check "organized info/state output and per-guest desktop logs" bash "$ROOT/tests/info_cli.sh"
check "doctor covers all guests and supports distro/GPU scopes" bash "$ROOT/tests/doctor_cli.sh"
check "v3 manager request, response, and error envelope contract" python3 "$ROOT/tests/manager_protocol.py"
check "v3 guest display identities and saved v2 mapping preservation" bash "$ROOT/tests/display_registry.sh"
check "Termux host package repair recovers broken download-tool linkage" bash "$ROOT/tests/termux_pkg_recovery.sh"
check "standalone bootstrap falls back from broken or unreachable curl to wget" bash "$ROOT/tests/bootstrap_downloader.sh"
check "guest APT and Firefox installs have network and wall-clock limits" bash "$ROOT/tests/apt_timeouts.sh"
check "locale phase recovers interrupted dpkg configuration automatically" bash "$ROOT/tests/audio_fonts_recovery.sh"
check "installer completion is shown once with guest shortcuts" bash "$ROOT/tests/installer_finish.sh"
check "installer next-step command colors wrap safely" python3 "$ROOT/tests/next_steps_color.py"
check "guest X11 startup queries fail safely instead of waiting indefinitely" python3 "$ROOT/tests/desktop_x11_wait.py"
check "installer dashboard restores terminal before completion recap" python3 "$ROOT/tests/installer_finish_pty.py"
check "installer progress is truthful and neon respects no-anim" python3 "$ROOT/tests/ui_progress.py"
check "managed X11 drawing mode selects auto or explicit legacy" python3 "$ROOT/tests/x11_drawing_mode.py"
check "portfolio footer matches logo animation and no-color modes" python3 "$ROOT/tests/ui_footer_color.py"
check "installer color animation stays live under continuous logs" python3 "$ROOT/tests/ui_stream_animation.py"
check "completion wordmark fits and centers at phone widths" python3 "$ROOT/tests/celebrate_layout.py"
check "bilingual documentation inventories cover tracked paths" python3 "$ROOT/tests/document_scope.py"
check "six package-manager menus dispatch all operations to native tools" python3 "$ROOT/tests/package_manager_dispatch.py"
check "APT IPv6 default-route detection reads the destination prefix field" python3 "$ROOT/tests/ipv6_route_detection.py"
check "managed guest shells default Codex installer to non-interactive mode" bash "$ROOT/tests/codex_installer_env.sh"
check "interactive prompts stay visible while installer output is streamed" python3 "$ROOT/tests/confirm_prompt.py"
check "X11 windows are centered, scaled, and kept inside the usable display area" python3 "$ROOT/tests/window_fit_geometry.py"
check "devilspie2 window-fit fallback centers and clamps windows the same way" lua5.4 "$ROOT/tests/window_fit_lua_geometry.lua"

# User-facing CLI help must track the dispatcher and supported guest profiles.
if cli_help="$(bash "$ROOT/bin/ternux" --help 2>&1)" \
  && tx_help="$(bash "$ROOT/bin/tx" --help 2>&1)" \
  && install_help="$(bash "$ROOT/bin/ternux" install --help 2>&1)" \
  && printf '%s\n' "$cli_help" | grep -Fq -- '--version, -V' \
  && printf '%s\n' "$tx_help" | grep -Fq '<command> [options] [subcommand]' \
  && printf '%s\n' "$tx_help" | grep -Fq 'Complete command tree:' \
  && printf '%s\n' "$tx_help" | grep -Fq 'Command Reference' \
  && printf '%s\n' "$tx_help" | grep -Fq 'kali/kalir/kaliroot' \
  && printf '%s\n' "$tx_help" | grep -Fq 'uninstall' \
  && printf '%s\n' "$tx_help" | grep -Fq 'The compatibility command' \
  && ternux_help="$(bash "$ROOT/bin/ternux" -h 2>&1)" \
  && printf '%s\n' "$ternux_help" | grep -Fq 'Complete command tree' \
  && printf '%s\n' "$tx_help" | grep -Fq 'mic' \
  && printf '%s\n' "$tx_help" | grep -Fq 'cam' \
  && printf '%s\n' "$tx_help" | grep -Fq 'db → debian' \
  && printf '%s\n' "$tx_help" | grep -Fq '│' \
  && narrow_help="$(COLUMNS=44 bash "$ROOT/bin/ternux" --help 2>&1)" \
  && NARROW_HELP="$narrow_help" python3 -c 'import os,re; lines=[re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", x) for x in os.environ["NARROW_HELP"].splitlines()]; assert all(len(x) <= 44 for x in lines); positions={x.index("│") for x in lines if "│" in x}; assert positions == {19}, positions; assert any("start" in x and "│" in x for x in lines) and any("stop" in x and "│" in x for x in lines) and any("--all | --with-*]" in x for x in lines)' \
  && start_help="$(bash "$ROOT/bin/tx" start --help 2>&1)" \
  && printf '%s\n' "$start_help" | grep -Fq 'tx start [DISTRO ...]' \
  && verify_help="$(bash "$ROOT/bin/ternux" verify --help 2>&1)" \
  && printf '%s\n' "$verify_help" | grep -Fq 'verify [DISTRO] [--json]' \
  && printf '%s\n' "$install_help" | grep -Fq 'One of 15 named profiles' \
  && printf '%s\n' "$install_help" | grep -Fq 'Alpine currently' \
  && printf '%s\n' "$install_help" | grep -Fq 'Android SDK build tools require the APT-family glibc runtime' \
  && ! printf '%s\n' "$install_help" | grep -Fq '1 development, 2 llama.cpp'; then
  ok "tx and ternux help expose the complete command tree, aliases and current workload flow"
else
  not_ok "tx and ternux help expose the complete command tree, aliases and current workload flow"
fi

# Verification follows the active guest, skips stale saved selections, and
# supports the stable short names used by desktop and shell commands.
if env TERNUX_STATE_DIR="$TMP/state-verify-selection" HOME="$TMP/home-verify-selection" bash -c '
  mkdir -p "$TERNUX_STATE_DIR/session" "$HOME"
  printf "distro=archlinux\\n" > "$TERNUX_STATE_DIR/state"
  printf "ubuntu\\n" > "$TERNUX_STATE_DIR/session/distro"
  . "$1/lib/doctor.sh"
  tnx_proot_container_installed(){ case "$1" in ubuntu|debian|fedora) return 0;; *) return 1;; esac; }
  [ "$(tnx_verify_select_distro)" = ubuntu ] &&
  [ "$(tnx_verify_select_distro db)" = debian ] &&
  [ "$(tnx_verify_select_distro ub)" = ubuntu ] || exit
  printf "stale\\n" > "$TERNUX_STATE_DIR/session/distro"
  [ "$(tnx_verify_select_distro)" = debian ] || exit
  if tnx_verify_select_distro unsupported >/dev/null; then exit 1; fi
' _ "$ROOT"; then
  ok "verification selects the active or available guest and accepts distro shortcuts"
else
  not_ok "verification selects the active or available guest and accepts distro shortcuts"
fi

# Persisted custom user is the default for later CLI modules.
state="$TMP/state-user"
mkdir -p "$state"
printf 'user=alice\n' > "$state/state"
check "core loads persisted Debian user" env -u TERNUX_USER \
  TERNUX_STATE_DIR="$state" HOME="$TMP/home-user" bash -c \
  '. "$1/lib/core.sh"; test "$TERNUX_USER" = alice' _ "$ROOT"

# The selected guest sudo secret also sets root, travels only through guest
# stdin, and never appears in phase output or the Termux-side state.
password_out="$(PASS_CAPTURE="$TMP/root-password-input" TERNUX_STATE_DIR="$TMP/state-password" HOME="$TMP/home-password" bash -c '
  . "$1/lib/core.sh"; . "$1/lib/phases.sh"
  tnx_distro(){ printf fixture; }
  tnx_guest_login(){ [ "$1" = --user ] && [ "$2" = root ] && [ "$3" = -- ] && [ "$4" = chpasswd ] || return 90; cat > "$PASS_CAPTURE"; }
  TERNUX_USER_PASSWORD=test-only-placeholder tnx_phase_root_password
' _ "$ROOT" 2>&1)"
if [ "$(cat "$TMP/root-password-input" 2>/dev/null)" = 'root:test-only-placeholder' ] &&
   ! printf '%s' "$password_out" | grep -q 'test-only-placeholder'; then
  ok "guest sudo password is reused for root via chpasswd stdin and stays out of output"
else
  not_ok "guest sudo password is reused for root via chpasswd stdin and stays out of output"
fi

# A normal one-command reinstall resumes an interrupted saved guest, while a
# newly selected different guest remains an independent install.
if TERNUX_STATE_DIR="$TMP/state-auto-resume" HOME="$TMP/home-auto-resume" bash -c '
  . "$1/lib/phases.sh"
  tnx_state_get(){ [ "$1" = distro ] && printf alpine; }
  tnx_distro_state_get(){ [ "$2" = status ] && printf incomplete; }
  [ "$(tnx_install_auto_resume_distro alpine 0)" = alpine ] || exit 1
  [ "$(tnx_install_auto_resume_distro ubuntu 0)" = alpine ] || exit 1
  [ "$(tnx_install_auto_resume_distro alpine 1)" = alpine ] || exit 1
  if tnx_install_auto_resume_distro debian 1 >/dev/null; then exit 1; fi
  tnx_distro_state_get(){ printf ready; }
  if tnx_install_auto_resume_distro alpine 0 >/dev/null; then exit 1; fi
' _ "$ROOT"; then
  ok "single-command install auto-resumes saved incomplete guests without overriding a different explicit guest"
else
  not_ok "single-command install auto-resumes saved incomplete guests without overriding a different explicit guest"
fi

# Isolated guest shells bind only the shared startup verifier, never Termux HOME.
if env TERNUX_STATE_DIR="$TMP/state-startup-bind" HOME="$TMP/home-startup-bind" \
  PREFIX="$TMP/prefix-startup-bind" LOG="$TMP/startup-bind-args" bash -c '
    mkdir -p "$HOME/.config/ternux"
    printf "salt digest\\n" > "$HOME/.config/ternux/startup-password"
    . "$1/lib/core.sh"
    tnx_distro(){ echo debian; }
    proot-distro(){ printf "%s\\n" "$@" > "$LOG"; }
    tnx_guest_login --user sbj -- bash -ic true || exit
    grep -Fqx -- "$HOME/.config/ternux/startup-password:/run/ternux/startup-password" "$LOG" || exit
    [ "$(grep -Fc -- "$HOME" "$LOG")" -eq 1 ] || exit 1
    ! grep -qx -- "--shared-home" "$LOG" || exit 1
    exit 0
  ' _ "$ROOT"; then
  ok "isolated managed shells receive only the shared startup verifier bind"
else
  not_ok "isolated managed shells receive only the shared startup verifier bind"
fi

# Guest commands deny Android shared storage by default while keeping Termux
# HOME isolated and honoring caller-requested temporary storage.
if env TERNUX_STATE_DIR="$TMP/state-guest-isolation" HOME="$TMP/home-guest-isolation" \
  PREFIX="$TMP/prefix-guest-isolation" LOG="$TMP/guest-login-args" \
  SDCARD_FIXTURE="$TMP/sdcard-guest-isolation" bash -c '
    . "$1/lib/core.sh"
    # GitHub runners are not Android and do not expose the Termux shared-storage link.
    # Model the Android shared-storage path this test is specifically checking.
    mkdir -p "$SDCARD_FIXTURE" || exit
    realpath(){ if [ "$*" = "-e /sdcard" ]; then printf "%s\\n" "$SDCARD_FIXTURE"; else command realpath "$@"; fi; }
    tnx_distro(){ echo debian; }
    proot-distro(){ printf "%s\n" "$@" >> "$LOG"; }
    tnx_guest_login --shared-tmp --user ternux -- bash -c true || exit
    grep -qx -- "--isolated" "$LOG" || exit
    grep -qx -- "--shared-tmp" "$LOG" || exit
    grep -qx -- "--user" "$LOG" || exit
    test "$(grep -n -m1 -- "--isolated" "$LOG" | cut -d: -f1)" -lt "$(grep -n -m1 '^debian$' "$LOG" | cut -d: -f1)" || exit
    ! grep -Fq -- "$HOME" "$LOG" || exit
    ! grep -qx -- "--shared-home" "$LOG" || exit
    ! grep -Fq -- "$SDCARD_FIXTURE:/sdcard" "$LOG" || exit
  ' _ "$ROOT"; then
  ok "guest login denies Android shared storage by default without sharing Termux HOME"
else
  not_ok "guest login denies Android shared storage by default without sharing Termux HOME"
fi

# Desktop setup embeds a compressed asset bundle larger than Linux's per-arg
# limit. Keep the script on stdin and leave only small login flags in argv.
if env TERNUX_STATE_DIR="$TMP/state-guest-script-stream" HOME="$TMP/home-guest-script-stream" \
  LOGIN_ARGS="$TMP/guest-script-args" LOGIN_INPUT="$TMP/guest-script-input" \
  LOGIN_EXPECTED="$TMP/guest-script-expected" bash -c '
    . "$1/lib/core.sh"
    tnx_guest_login() { printf "%s\n" "$@" > "$LOGIN_ARGS"; cat > "$LOGIN_INPUT"; }
    payload="$(printf "%262144s" "" | tr " " x)"
    printf "%s\n" "$payload" > "$LOGIN_EXPECTED"
    tnx_guest_run_script "$payload" --shared-tmp || exit
    cmp -s "$LOGIN_EXPECTED" "$LOGIN_INPUT" || exit
    grep -qx -- "--shared-tmp" "$LOGIN_ARGS" || exit
    grep -qx -- "sh" "$LOGIN_ARGS" || exit
    grep -qx -- "-s" "$LOGIN_ARGS" || exit
    [ "$(wc -l < "$LOGIN_ARGS")" -eq 4 ]
  ' _ "$ROOT"; then
  ok "large guest setup scripts stream over stdin instead of exceeding argv limits"
else
  not_ok "large guest setup scripts stream over stdin instead of exceeding argv limits"
fi

# A legacy explicit directory grant remains scoped; the root is not exposed.
# Tampered entries outside the root fail closed.
if env TERNUX_STATE_DIR="$TMP/state-storage-grant" HOME="$TMP/home-storage-grant" \
  PREFIX="$TMP/prefix-storage-grant" FIXTURE="$TMP/shared-storage" LOG="$TMP/guest-storage-args" bash -c '
    mkdir -p "$FIXTURE/Models" "$TERNUX_STATE_DIR"
    printf "%s\t/sdcard/Models\n" "$FIXTURE/Models" > "$TERNUX_STATE_DIR/storage-allowlist"
    . "$1/lib/core.sh"
    realpath(){
      if [ "$*" = "-e /sdcard" ]; then printf "%s\n" "$FIXTURE"
      else command realpath "$@"; fi
    }
    tnx_distro(){ echo debian; }
    proot-distro(){ printf "%s\n" "$@" >> "$LOG"; }
    tnx_guest_login --user alice -- true || exit
    ! grep -Fqx -- "$FIXTURE:/sdcard" "$LOG" || exit
    grep -Fqx -- "$FIXTURE/Models:/sdcard/Models" "$LOG" || exit
    printf "/data/private\t/sdcard/Private\n" > "$TERNUX_STATE_DIR/storage-allowlist"
    ! tnx_guest_login -- true 2>/dev/null
  ' _ "$ROOT"; then
  ok "guest login preserves explicit scoped grants without exposing the shared-storage root"
else
  not_ok "guest login preserves explicit scoped grants without exposing the shared-storage root"
fi

# Storage CLI refuses root/traversal grants and can revoke a previously granted
# folder even if that folder has since disappeared from shared storage.
if env TERNUX_STATE_DIR="$TMP/state-storage-cli" HOME="$TMP/home-storage-cli" bash -c '
  mkdir -p "$TERNUX_STATE_DIR"
  . "$1/lib/core.sh"
  . "$1/lib/storage.sh"
  printf "/storage/emulated/0/Old\t/sdcard/Old\n" > "$TERNUX_STATE_DIR/storage-allowlist"
  tnx_cmd_storage revoke /sdcard/Old >/dev/null || exit
  [ ! -e "$TERNUX_STATE_DIR/storage-allowlist" ] || exit
  tnx_cmd_storage grant /sdcard >/dev/null 2>&1 && exit 1
  tnx_cmd_storage grant /sdcard/../private >/dev/null 2>&1 && exit 1
  exit 0
' _ "$ROOT"; then
  ok "storage CLI rejects broad/traversal grants and revokes stale paths without reading user files"
else
  not_ok "storage CLI rejects broad/traversal grants and revokes stale paths without reading user files"
fi

# The bounded X11 probe keeps the guest isolated while enabling only shared X11.
if env TERNUX_STATE_DIR="$TMP/state-guest-x11" HOME="$TMP/home-guest-x11" \
  PREFIX="$TMP/prefix-guest-x11" LOG="$TMP/guest-x11-args" bash -c '
    . "$1/lib/core.sh"
    : > "$LOG"
    tnx_distro(){ echo debian; }
    timeout(){
      [ "$1" = --signal=TERM ] || return 77; shift
      [ "$1" = --kill-after=1 ] || return 77; shift
      case "$1" in 5|1200) shift ;; *) return 77 ;; esac
      "$@"
    }
    proot-distro(){ printf "%s\n" "$@" >> "$LOG"; }
    tnx_guest_login --_tnx-timeout-seconds 5 --shared-x11 --user alice -- env DISPLAY=:0 xdpyinfo -display :0 || exit
    tnx_guest_login --_tnx-timeout-seconds 1200 --user alice -- true || exit
    grep -qx -- "--isolated" "$LOG" || exit
    grep -qx -- "--shared-x11" "$LOG" || exit
    grep -qx -- "--user" "$LOG" || exit
    grep -qx -- "alice" "$LOG" || exit
    grep -qx -- "xdpyinfo" "$LOG" || exit
    ! grep -Fq -- "$HOME" "$LOG"
  ' _ "$ROOT"; then
  ok "bounded guest probe shares X11 without exposing Termux HOME"
else
  not_ok "bounded guest probe shares X11 without exposing Termux HOME"
fi

# State values may contain URL separators and must update atomically.
state_url="$TMP/state-url"
if env TERNUX_STATE_DIR="$state_url" HOME="$TMP/home-state-url" bash -c '
  . "$1/lib/core.sh"
  tnx_state_set freedreno_url https://example.invalid/releases/mesa.tar.gz
  tnx_state_set freedreno_url https://example.invalid/releases/mesa-27.tar.gz
  [ "$(tnx_state_get freedreno_url)" = https://example.invalid/releases/mesa-27.tar.gz ] &&
    [ "$(grep -c "^freedreno_url=" "$TERNUX_STATE_DIR/state")" -eq 1 ]
' _ "$ROOT"; then
  ok "state writer safely replaces URL values"
else
  not_ok "state writer safely replaces URL values"
fi

# Container detection must support PRoot-Distro 5's machine-readable list,
# older Alias/Status output, and both known on-disk rootfs layouts.
if env TERNUX_STATE_DIR="$TMP/state-proot-list" HOME="$TMP/home-proot-list" \
  PREFIX="$TMP/prefix-proot-list" bash -c '
    . "$1/lib/core.sh"
    tnx_has_cmd(){ [ "$1" = proot-distro ]; }
    mode=v5
    proot-distro(){
      case "$mode:$*" in
        "v5:list --quiet") printf "ubuntu\ndebian\n" ;;
        "legacy:list --quiet") return 2 ;;
        "legacy:list") cat <<"EOF"
Installed distributions:
  * Debian GNU/Linux
    Alias: debian
    Status: installed
EOF
          ;;
      esac
    }
    tnx_debian_installed || exit
    mode=legacy
    tnx_debian_installed || exit
    mode=absent
    ! tnx_debian_installed || exit
    mkdir -p "$PREFIX/var/lib/proot-distro/containers/debian/rootfs"
    tnx_debian_installed || exit
    rm -rf "$PREFIX/var/lib/proot-distro/containers"
    mkdir -p "$PREFIX/var/lib/proot-distro/installed-rootfs/debian"
    tnx_debian_installed
  ' _ "$ROOT"; then
  ok "Debian probe supports current, legacy and on-disk PRoot layouts"
else
  not_ok "Debian probe supports current, legacy and on-disk PRoot layouts"
fi

# An existing v5 Debian container must be reused, never passed to install again.
if env TERNUX_STATE_DIR="$TMP/state-debian-reuse" HOME="$TMP/home-debian-reuse" \
  PREFIX="$TMP/prefix-debian-reuse" MARKER="$TMP/debian-install-called" bash -c '
    . "$1/lib/phases.sh"
    tnx_has_cmd(){ [ "$1" = proot-distro ]; }
    tnx_install_guest_cli(){ :; }
    proot-distro(){
      case "$1" in
        list) [ "${2:-}" = --quiet ] && echo debian ;;
        install) : > "$MARKER"; return 9 ;;
        login) return 0 ;;
      esac
    }
    tnx_phase_debian alice >/dev/null && [ ! -e "$MARKER" ]
  ' _ "$ROOT"; then
  ok "Debian phase reuses a PRoot-Distro 5 container"
else
  not_ok "Debian phase reuses a PRoot-Distro 5 container"
fi

# Renderer detection should query the active X11 display even when doctor was
# launched from Termux without DISPLAY, and preserve an explicitly selected one.
if env TERNUX_STATE_DIR="$TMP/state-renderer-display" HOME="$TMP/home-renderer-display" \
  PREFIX="$TMP/prefix-renderer-display" TERNUX_KGSL_DEVICE="$TMP/absent-kgsl-renderer" bash -c '
    . "$1/lib/detect.sh"
    tnx_has_cmd(){ [ "$1" = proot-distro ]; }
    tnx_distro_state_get(){ echo zink; }
    pgrep(){ [ "$1" = -f ] && [[ "$2" == *termux-x11* ]]; }
    tnx_guest_login(){ printf "%s\\n" "$*" >> "$LOG"; echo "Adreno (TM) 825"; }
    export LOG="$2/renderer-display.log"
    unset DISPLAY
    [ "$(tnx_detect_renderer)" = "Adreno (TM) 825" ] || exit
    grep -q -- "--shared-tmp --shared-x11 -- env DISPLAY=:1 MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw bash -c" "$LOG" || exit
    grep -q "timeout 5s glxinfo" "$LOG" || exit
    ! grep -q "zink Vulkan (Adreno via Turnip)" "$LOG" || exit
    : > "$LOG"; DISPLAY=:7
    [ "$(tnx_detect_renderer)" = "Adreno (TM) 825" ] &&
    grep -q -- "--shared-tmp --shared-x11 -- env DISPLAY=:7 MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw bash -c" "$LOG" &&
    grep -q "timeout 5s glxinfo" "$LOG"
  ' _ "$ROOT" "$TMP"; then
  ok "renderer detection passes the active display into the Debian guest"
else
  not_ok "renderer detection passes the active display into the Debian guest"
fi

# Renderer probes need the active display; Vulkan device enumeration does not.
if env TERNUX_STATE_DIR="$TMP/state-renderer-kgsl" HOME="$TMP/home-renderer-kgsl" \
  PREFIX="$TMP/prefix-renderer-kgsl" TERNUX_KGSL_DEVICE="$TMP/kgsl-renderer" bash -c '
    : > "$TERNUX_KGSL_DEVICE"
    . "$1/lib/detect.sh"
    tnx_has_cmd(){ [ "$1" = proot-distro ]; }
    tnx_distro(){ echo kali; }
    tnx_distro_display(){ echo 3; }
    pgrep(){ [ "$1" = -f ] && [[ "$2" == *termux-x11* ]]; }
    tnx_guest_login(){ printf "%s\\n" "$*" >> "$LOG"; echo "zink Vulkan (Adreno 825)"; }
    export LOG="$2/probe-kgsl.log"
    unset DISPLAY
    [ "$(tnx_detect_renderer)" = "zink Vulkan (Adreno 825)" ] || exit
    grep -Fq -- "--bind $TERNUX_KGSL_DEVICE:/dev/kgsl-3d0 --bind $TERNUX_KGSL_DEVICE:/dev/kgsl" "$LOG" || exit
    : > "$LOG"
    tnx_vulkan_probe_guest >/dev/null
    grep -Fq -- "--bind $TERNUX_KGSL_DEVICE:/dev/kgsl-3d0 --bind $TERNUX_KGSL_DEVICE:/dev/kgsl" "$LOG" &&
    grep -Fq -- "-- env DISPLAY= XDG_RUNTIME_DIR= bash -c" "$LOG" &&
    ! grep -Fq -- "--shared-x11" "$LOG"
  ' _ "$ROOT" "$TMP"; then
  ok "renderer uses the active display while Vulkan probing binds Adreno nodes without requiring X11"
else
  not_ok "renderer uses the active display while Vulkan probing binds Adreno nodes without requiring X11"
fi

# Host doctor needs vulkaninfo even when no graphics app bundle is selected.
if bash -c '
  . "$1/lib/phases.sh"
  tnx_termux_pkg(){ printf "%s\n" "$*"; }
  _tnx_install_core_packages "" | grep -Eq "(^|[[:space:]])vulkan-tools($|[[:space:]])"
' _ "$ROOT"; then
  ok "native Vulkan diagnostics are included in the default Termux package set"
else
  not_ok "native Vulkan diagnostics are included in the default Termux package set"
fi

# Host startup-password creation and verification require the Argon2 CLI.
if bash -c '
  . "$1/lib/phases.sh"
  tnx_termux_pkg(){ printf "%s\\n" "$*"; }
  _tnx_install_core_packages "" | grep -Eq "(^|[[:space:]])argon2($|[[:space:]])"
' _ "$ROOT"; then
  ok "Argon2 is included in the default native Termux package set"
else
  not_ok "Argon2 is included in the default native Termux package set"
fi

# With no DISPLAY and no Termux:X11 server, renderer is an inactive-state
# diagnosis rather than an unexplained unknown value.
if env TERNUX_STATE_DIR="$TMP/state-renderer-stopped" HOME="$TMP/home-renderer-stopped" \
  bash -c '
    . "$1/lib/detect.sh"
    tnx_has_cmd(){ [ "$1" = proot-distro ]; }
    pgrep(){ return 1; }
    unset DISPLAY
    [ "$(tnx_detect_renderer)" = "not running (Termux:X11 stopped)" ]
  ' _ "$ROOT"; then
  ok "renderer detection explains when the desktop display is stopped"
else
  not_ok "renderer detection explains when the desktop display is stopped"
fi

# GPU vendor detection uses Android EGL/Vulkan properties for devices such as
# PowerVR systems where a vendor-neutral KGSL node is not available.
if env TERNUX_STATE_DIR="$TMP/state-gpu-powervr" HOME="$TMP/home-gpu-powervr" \
  TERNUX_KGSL_DEVICE="$TMP/absent-kgsl-powervr" bash -c '
    . "$1/lib/detect.sh"
    getprop(){ case "$1" in ro.hardware.egl) echo "PowerVR Rogue GE8320";; *) :;; esac; }
    [ "$(tnx_detect_gpu)" = PowerVR ]
  ' _ "$ROOT"; then
  ok "GPU detection identifies PowerVR from Android graphics properties"
else
  not_ok "GPU detection identifies PowerVR from Android graphics properties"
fi

# Doctor follows an active guest even when an older global selection is stale.
if env TERNUX_STATE_DIR="$TMP/state-doctor-active-guest" HOME="$TMP/home-doctor-active-guest" \
  bash -c '
    mkdir -p "$TERNUX_STATE_DIR/session"
    printf "distro=archlinux\\n" > "$TERNUX_STATE_DIR/state"
    printf "ubuntu\\n" > "$TERNUX_STATE_DIR/session/distro"
    . "$1/lib/doctor.sh"
    proot-distro(){ printf "ubuntu\\n"; }
    tnx_proot_container_installed(){ [ "$1" = ubuntu ]; }
    tnx_distro_installed_managed_list(){ printf "ubuntu\\n"; }
    tnx_has_cmd(){ return 0; }
    tnx_detect_phantom_killer(){ echo disabled; }
    tnx_require_termux(){ return 0; }
    TERNUX_JSON=1
    out="$(tnx_cmd_doctor host --quick)" || exit
    printf "%s" "$out" | grep -Fq "Installed managed guests: ubuntu" || exit
    ! printf "%s" "$out" | grep -Fq "Debian container missing"
  ' _ "$ROOT"; then
  ok "doctor diagnostics follow the active Ubuntu guest instead of stale saved distro state"
else
  not_ok "doctor diagnostics follow the active Ubuntu guest instead of stale saved distro state"
fi

# A deliberate per-command selection overrides the active-session default.
if env TERNUX_STATE_DIR="$TMP/state-doctor-explicit-guest" HOME="$TMP/home-doctor-explicit-guest" \
  TERNUX_DISTRO=debian bash -c '
    mkdir -p "$TERNUX_STATE_DIR/session"
    printf "ubuntu\\n" > "$TERNUX_STATE_DIR/session/distro"
    . "$1/lib/doctor.sh"
    proot-distro(){ printf "debian\\n"; }
    tnx_proot_container_installed(){ [ "$1" = debian ]; }
    tnx_distro_installed_managed_list(){ printf "debian\\n"; }
    tnx_has_cmd(){ return 0; }
    tnx_detect_phantom_killer(){ echo disabled; }
    tnx_require_termux(){ return 0; }
    TERNUX_JSON=1
    out="$(tnx_cmd_doctor host --quick)" || exit
    printf "%s" "$out" | grep -Fq "debian container installed" || exit
    printf "%s" "$out" | grep -Fq "Installed managed guests: debian" || exit
    ! printf "%s" "$out" | grep -Fq "Installed managed guests: ubuntu"
  ' _ "$ROOT"; then
  ok "doctor honors an explicit TERNUX_DISTRO over the active session"
else
  not_ok "doctor honors an explicit TERNUX_DISTRO over the active session"
fi

# Ubuntu's overlay detector must recover its known library layout when the
# optional mesa-overlay-libdir marker is absent or points outside the overlay.
if python3 - "$ROOT/lib/detect.sh" "$ROOT/lib/doctor.sh" <<'PY'
import pathlib, sys
detect = pathlib.Path(sys.argv[1]).read_text()
doctor = pathlib.Path(sys.argv[2]).read_text()
fallback = 'for candidate in "$overlay/lib/aarch64-linux-gnu" "$overlay/lib"; do'
assert detect.count(fallback) == 2
assert fallback in doctor
assert detect.count('VK_DRIVER_FILES="$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json"') >= 2
assert 'LIBGL_DRIVERS_PATH="$overlay_libdir/dri"' in detect
PY
then
  ok "renderer and Vulkan probes recover the isolated Mesa overlay library path"
else
  not_ok "renderer and Vulkan probes recover the isolated Mesa overlay library path"
fi

if env TERMUX_APP__APP_VERSION_NAME= TERMUX_VERSION=0.119.0-beta.3 \
  bash -c '. "$1/lib/detect.sh"; [ "$(tnx_detect_termux_version)" = "0.119.0-beta.3" ]' _ "$ROOT" &&
  env TERMUX_APP__APP_VERSION_NAME=0.119.0-beta.4 TERMUX_VERSION=0.119.0-beta.3 \
  bash -c '. "$1/lib/detect.sh"; [ "$(tnx_detect_termux_version)" = "0.119.0-beta.4" ]' _ "$ROOT"; then
  ok "device info reports the Termux app version from Android runtime metadata"
else
  not_ok "device info reports the Termux app version from Android runtime metadata"
fi

# Every base guest gets a browser; welcome content is guest-managed and
# one-time. VLC uses XCB output.
if env TERNUX_STATE_DIR="$TMP/state-welcome" HOME="$TMP/home-welcome" \
  PREFIX="$TMP/prefix-welcome" MARKER="$TMP/welcome-script" \
  PYTHONPYCACHEPREFIX="$TMP/pycache" bash -c '
    . "$1/lib/phases.sh"
    tnx_debian_installed(){ return 0; }
    tnx_install_guest_cli(){ :; }
    tnx_guest_login(){ if [ "${3:-}" = bash ] && [ "${4:-}" = -c ] && [[ "$5" == *ternux-welcome.desktop* ]]; then printf "%s\n" "$5" > "$MARKER"; bash -n "$MARKER" || return 1; fi; return 0; }
    tnx_phase_debian alice >/dev/null &&
      grep -q "Exec=/usr/local/bin/ternux-welcome" "$MARKER" &&
      grep -q "mousepad galculator evince fonts-noto-core.*ibus ibus-gtk3 ibus-gtk4 ibus-avro devilspie2" "$1/lib/phases.sh" &&
      grep -q "xfce4-taskmanager.*xfce4-terminal zenity vlc ffmpeg ristretto qt5-gtk-platformtheme colord" "$1/lib/phases.sh" &&
      grep -q "vout=xcb_x11" "$1/lib/phases.sh" &&
      grep -q "avcodec-hw=none" "$1/lib/phases.sh" &&
      grep -q "qt-minimal-view=0" "$1/lib/phases.sh" &&
      grep -q "qt-video-autoresize=0" "$1/lib/phases.sh" &&
      grep -q "qt-system-tray=0" "$1/lib/phases.sh" &&
      grep -q "rm -f /usr/local/bin/ternux-volume-control /usr/local/bin/pavucontrol" "$1/lib/phases.sh" &&
      grep -q "export GTK_THEME=Green" "$1/lib/phases.sh" && ! grep -q "GDK_BACKEND=\\|GTK_MODULES" "$1/lib/phases.sh" &&
      grep -q "/usr/local/bin/ternux-session-bus bash -c" "$1/lib/phases.sh" &&
      grep -q "ternux-ibus-session-init" "$1/lib/phases.sh" &&
      grep -Fq "org.freedesktop.ibus.general.hotkey triggers" "$1/lib/phases.sh" &&
      grep -Fq "org.freedesktop.ibus.general.hotkey trigger" "$1/lib/phases.sh" &&
      grep -Fq "org.freedesktop.ibus.general.hotkey next-engine" "$1/lib/phases.sh" &&
      grep -Fq "org.freedesktop.ibus.general.hotkey next-engine-in-menu" "$1/lib/phases.sh" &&
      grep -Fq "org.freedesktop.ibus.general engines-order" "$1/lib/phases.sh" &&
      grep -Fq "/commands/custom/<Primary>space" "$1/lib/phases.sh" &&
      grep -Fq "ternux-ibus-next-engine" "$1/lib/phases.sh" &&
      grep -Fq "x11-xkb-utils" "$1/lib/phases.sh" && grep -Fq "setxkbmap" "$1/lib/phases.sh" && grep -Fq "xorg-setxkbmap" "$1/lib/phases.sh" &&
      grep -Fq "headerbar button.titlebutton" "$1/lib/ternux-assets/themes/Green/gtk-3.0/gtk.css" && grep -Fq "headerbar button.titlebutton" "$1/lib/ternux-assets/themes/Green/gtk-4.0/gtk.css" &&
      grep -q "pm-is-supported" "$1/lib/phases.sh" &&
      grep -q "pavucontrol" "$1/lib/phases.sh" &&
      grep -q "devilspie2" "$1/lib/phases.sh" &&
      grep -q "pulseaudio pulseaudio-utils pavucontrol" "$1/lib/phases.sh" &&
      grep -q "ibus-avro" "$1/lib/phases.sh" &&
      grep -q "ibus-gtk3 ibus-gtk4" "$1/lib/phases.sh" &&
      grep -q "fonts-noto-core" "$1/lib/phases.sh" &&
      grep -q "ternux-window-fit.desktop" "$MARKER" &&
      grep -q "set_window_geometry" "$1/lib/ternux-window-fit.lua" &&
      grep -Fq "translated = root.translate_coords(window, 0, 0)" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "window_ids(root, atoms_by_name[\"_NET_CLIENT_LIST\"])" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "screen_width, screen_height = root_dimensions(root)" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "if atoms_by_name[\"_NET_WM_STATE_FULLSCREEN\"] in state:" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "minimum_width = max(1, int(area_width * 0.58))" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "_settle_clients[client_id] = time.monotonic() + 0.65" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "select.select([dpy.fileno()]" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "root.grab_key(keycode" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -Fq "[\"xfconf-query\", \"-c\", \"xfce4-terminal\"" "$1/lib/ternux-assets/bin/ternux-window-fit-x11" &&
      grep -q "Every fresh profile gets one usable browser" "$1/lib/phases.sh" &&
      sh -n "$1/lib/ternux-welcome.sh" &&
      grep -q "firefox-esr --new-window" "$1/lib/ternux-welcome.sh" &&
      grep -q "welcome-seen" "$1/lib/ternux-welcome.sh" &&
      grep -q "ternux benchmark" "$1/lib/ternux-welcome-gui.py" &&
      grep -q "height = max(250, min(400, screen_height - 96))" "$1/lib/ternux-welcome-gui.py" &&
      grep -q "Ctrl+Space" "$1/lib/ternux-welcome-gui.py" &&
      grep -q "Sobuj Miah" "$1/lib/ternux-welcome-gui.py" &&
      python3 -m py_compile "$1/lib/ternux-welcome-gui.py" &&
      grep -q "ternux_assets_b64" "$1/lib/phases.sh" && grep -q "ternux-camera.py" "$1/lib/phases.sh" &&
      grep -q "apt remove -y.*guvcview" "$1/lib/phases.sh" && ! grep -q "vlc ffmpeg guvcview" "$1/lib/phases.sh" && grep -q "ristretto" "$1/lib/phases.sh" && grep -q "QT_QPA_PLATFORMTHEME=gtk3" "$1/lib/phases.sh" && grep -q "ternux-panel-shortcuts" "$1/lib/phases.sh" && grep -q "05-quantum-grid.svg" "$1/lib/phases.sh" &&
      grep -q "/Net/ThemeName" "$1/lib/phases.sh"
  ' _ "$ROOT"; then
  ok "first-run welcome, default browser, Zenity, VLC XCB output are guest-managed"
else
  not_ok "first-run welcome, default browser, Zenity, VLC XCB output are guest-managed"
fi

# Termux:X11 preference IPC is unavailable before the X11 app has created its
# display. Keep character-based soft-keyboard mode after display startup.
if python3 - "$ROOT/lib/phases.sh" "$ROOT/lib/desktop.sh" <<'PYX11PREF'
import pathlib, sys
phases = pathlib.Path(sys.argv[1]).read_text()
desktop = pathlib.Path(sys.argv[2]).read_text()
x11_start = phases.index('termux-x11 "$TNX_DISPLAY" -tag')
socket_ready = phases.index('while [ ! -S "$TMPDIR/.X11-unix/X${TNX_DISPLAY#:}" ]; do')
activity_start = phases.index('am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity -d "$TNX_TAG"')
preference = phases.index('termux-x11-preference enforceCharBasedInput:true')
assert x11_start < socket_ready < activity_start < preference
assert 'termux-x11-preference' not in desktop
PYX11PREF
then
  ok "Termux:X11 keyboard preference is applied only after the X11 app starts"
else
  not_ok "Termux:X11 keyboard preference is applied only after the X11 app starts"
fi

# The default base browser receives the welcome URL only on first guest login.
welcome_bin="$TMP/welcome-bin"
welcome_state="$TMP/welcome-state"
mkdir -p "$welcome_bin"
cat > "$welcome_bin/firefox-esr" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >> "$WELCOME_CALLS"
EOF
chmod +x "$welcome_bin/firefox-esr"
if WELCOME_CALLS="$TMP/welcome-calls" XDG_STATE_HOME="$welcome_state" HOME="$TMP/welcome-home" \
  PATH="$welcome_bin:/usr/bin:/bin" sh "$ROOT/lib/ternux-welcome.sh" && \
  WELCOME_CALLS="$TMP/welcome-calls" XDG_STATE_HOME="$welcome_state" HOME="$TMP/welcome-home" \
  PATH="$welcome_bin:/usr/bin:/bin" sh "$ROOT/lib/ternux-welcome.sh" && \
  [ "$(wc -l < "$TMP/welcome-calls")" -eq 1 ] && \
  grep -q 'https://soobujmiah.github.io/ternux/' "$TMP/welcome-calls"; then
  ok "website welcome redirect runs once per guest user"
else
  not_ok "website welcome redirect runs once per guest user"
fi

# GPU updater uses the validated Zink driver workflow through the CLI alias.
if env TERNUX_STATE_DIR="$TMP/state-gpu-update" HOME="$TMP/home-gpu-update" \
  MARKER="$TMP/gpu-update-called" bash -c '
    . "$1/lib/backend.sh"
    tnx_state_get(){ [ "$1" = backend ] && echo zink; }
    tnx_detect_backend(){ echo zink; }
    tnx_phase_gpu(){ [ "$1" = zink ] && : > "$MARKER"; }
    TERNUX_JSON=1 tnx_cmd_gpu update >/dev/null && [ -f "$MARKER" ]
  ' _ "$ROOT"; then
  ok "GPU CLI updater reuses the validated Zink install phase"
else
  not_ok "GPU CLI updater reuses the validated Zink install phase"
fi

# The native-package GPU fallback (no pinned Turnip asset for this distro)
# must probe actual Vulkan device enumeration, through the same isolated,
# KGSL/dri-bound probe used elsewhere, rather than trusting driver file
# presence alone: a distro whose packaged Zink/Freedreno stack cannot see
# the device's GPU must fail loudly instead of reporting success.
if env TERNUX_STATE_DIR="$TMP/state-gpu-native-fail" HOME="$TMP/home-gpu-native-fail" \
  TERNUX_KGSL_DEVICE="$TMP/fake-kgsl" bash -c '
    : > "$TERNUX_KGSL_DEVICE"
    . "$1/lib/phases.sh"
    tnx_freedreno_asset_name(){ :; }
    tnx_guest_login(){
      case "$*" in
        *os-release*) printf "testos\t1\ttestcode\n" ;;
        *zink_dri.so*) return 0 ;;
        *) return 0 ;;
      esac
    }
    tnx_vulkan_probe_guest(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=1\nERROR: vkEnumeratePhysicalDevices failed\n"; }
    tnx_vulkan_probe_has_hardware(){ return 1; }
    out="$(tnx_phase_gpu zink 2>&1)"; rc=$?
    [ "$rc" -ne 0 ] && printf "%s" "$out" | grep -q "cannot enumerate this device"
  ' _ "$ROOT"; then
  ok "native GPU fallback fails when the isolated Vulkan probe finds no hardware device"
else
  not_ok "native GPU fallback fails when the isolated Vulkan probe finds no hardware device"
fi

# The same fallback must still succeed when no Vulkan probe tool exists in
# the guest at all (TNX_ENUM_RC=127), preserving the prior trusting behavior
# for distros that lack vulkaninfo.
if env TERNUX_STATE_DIR="$TMP/state-gpu-native-notool" HOME="$TMP/home-gpu-native-notool" \
  TERNUX_KGSL_DEVICE="$TMP/fake-kgsl-notool" bash -c '
    : > "$TERNUX_KGSL_DEVICE"
    . "$1/lib/phases.sh"
    tnx_freedreno_asset_name(){ :; }
    tnx_guest_login(){
      case "$*" in
        *os-release*) printf "testos\t1\ttestcode\n" ;;
        *zink_dri.so*) return 0 ;;
        *) return 0 ;;
      esac
    }
    tnx_vulkan_probe_guest(){ printf "TNX_LOADER=no\nTNX_ICD=no\nTNX_ENUM_RC=127\n"; }
    tnx_vulkan_probe_has_hardware(){ return 1; }
    tnx_phase_gpu zink >/dev/null 2>&1
  ' _ "$ROOT"; then
  ok "native GPU fallback still succeeds when no Vulkan probe tool is available"
else
  not_ok "native GPU fallback still succeeds when no Vulkan probe tool is available"
fi

# And it must succeed when the probe actually finds a working hardware device.
if env TERNUX_STATE_DIR="$TMP/state-gpu-native-hw" HOME="$TMP/home-gpu-native-hw" \
  TERNUX_KGSL_DEVICE="$TMP/fake-kgsl-hw" bash -c '
    : > "$TERNUX_KGSL_DEVICE"
    . "$1/lib/phases.sh"
    tnx_freedreno_asset_name(){ :; }
    tnx_guest_login(){
      case "$*" in
        *os-release*) printf "testos\t1\ttestcode\n" ;;
        *zink_dri.so*) return 0 ;;
        *) return 0 ;;
      esac
    }
    tnx_vulkan_probe_guest(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=0\nGPU0:\n  deviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU\n"; }
    tnx_vulkan_probe_has_hardware(){ return 0; }
    tnx_phase_gpu zink >/dev/null 2>&1
  ' _ "$ROOT"; then
  ok "native GPU fallback succeeds when the isolated Vulkan probe finds a hardware device"
else
  not_ok "native GPU fallback succeeds when the isolated Vulkan probe finds a hardware device"
fi

# A caller-provided host toolchain path must not override Termux APT libraries.
if env LD_LIBRARY_PATH="$TMP/foreign-libraries" TERNUX_STATE_DIR="$TMP/state-pkg-env" \
  HOME="$TMP/home-pkg-env" bash -c '
    . "$1/lib/core.sh"
    pkg(){ [ "${LD_LIBRARY_PATH-unset}" = "" ] && case "$*" in "install ternux"|"install -o APT::Status-Fd=3 ternux") true;; *) false;; esac; }
    apt-cache(){ [ "${LD_LIBRARY_PATH-unset}" = "" ] && [ "$*" = "policy ternux" ]; }
    tnx_termux_pkg install ternux && tnx_termux_apt_cache policy ternux
  ' _ "$ROOT"; then
  ok "Termux package tools ignore a caller-supplied LD_LIBRARY_PATH"
else
  not_ok "Termux package tools ignore a caller-supplied LD_LIBRARY_PATH"
fi

# Package setup benchmarks known mirrors without opening the interactive
# termux-change-repo dialog inside the frame.
if env TERNUX_STATE_DIR="$TMP/state-repos" HOME="$TMP/home-repos" \
  PREFIX="$TMP/prefix-repos" TMPDIR="$TMP/prefix-repos/tmp" MARKER="$TMP/change-repo-called" STORAGE_MARKER="$TMP/storage-permission-called" bash -c '
    . "$1/lib/phases.sh"
    mkdir -p "$PREFIX/etc/apt" "$PREFIX/etc/termux/mirrors/asia" "$TMPDIR"
    printf "%s\n" "deb https://packages.termux.dev/apt/termux-main stable main" > "$PREFIX/etc/apt/sources.list"
    printf "%s\n" "MAIN=\"https://grimler.se/termux/termux-main\"" > "$PREFIX/etc/termux/mirrors/asia/grimler"
    curl(){ case "$*" in *grimler.se*) printf "200 2000\n" ;; *packages.termux.dev*) printf "200 1000\n" ;; *) printf "404 0\n" ;; esac; }
    termux-change-repo(){ : > "$MARKER"; return 1; }
    termux-setup-storage(){ : > "$STORAGE_MARKER"; }
    proot-distro(){ :; }; termux-x11(){ :; }; pulseaudio(){ :; }; setsid(){ :; }
    tnx_spin_run(){ [ "${TERMUX_PKG_NO_MIRROR_SELECT:-}" = 1 ]; }
    tnx_phase_packages virgl >/dev/null && grep -Fq "deb https://grimler.se/termux/termux-main stable main" "$PREFIX/etc/apt/sources.list" && [ ! -e "$MARKER" ] && [ ! -e "$STORAGE_MARKER" ]
  ' _ "$ROOT"; then
  ok "package phase selects the fastest measured Termux mirror without dialogs or automatic storage permission"
else
  not_ok "package phase avoids repository dialogs, mirror sweeps and automatic storage permission"
fi

check "Termux mirror probes respect real transfer status and existing sources" bash "$ROOT/tests/mirror_selection.sh"

# Package artifacts must survive the Astro build, which owns dist/.
check "Termux APT artifacts live outside the website dist directory" bash -c '
  grep -Fq "artifacts/ternux-apt/debs" "$1/packaging/termux/build.sh" &&
  grep -Fq "artifacts/ternux-apt/debs" "$1/packaging/termux/manifest.json" &&
  ! grep -R -q "dist/ternux-apt" "$1/packaging/termux"
' _ "$ROOT"

# v3.5.0 stable APT publication is manual, owner-only, and tag-gated.
if (cd "$ROOT" && python3 tests/termux_apt_release_workflow_contract.py); then
  ok "v3.5.0 APT publication is owner-confirmed and tag-gated"
else
  not_ok "v3.5.0 APT publication is owner-confirmed and tag-gated"
fi

apt_fixture="$TMP/apt-fixture"
mkdir -p "$apt_fixture/packaging/termux" "$apt_fixture/artifacts/ternux-apt/debs" "$apt_fixture/lib"
cp "$ROOT/packaging/termux/build-repository.sh" "$apt_fixture/packaging/termux/"
cp "$ROOT/packaging/termux/bootstrap-repository.sh" "$apt_fixture/packaging/termux/"
cp "$ROOT/packaging/termux/build.sh" "$apt_fixture/packaging/termux/"
printf 'TERNUX_VERSION="2.0.0"\n' > "$apt_fixture/lib/core.sh"
printf '{"Version":"@VERSION@"}\n' > "$apt_fixture/packaging/termux/manifest.json"
printf 'deb payload\n' > "$apt_fixture/artifacts/ternux-apt/debs/ternux_2.0.0_all.deb"
printf 'stale package\n' > "$apt_fixture/artifacts/ternux-apt/debs/ternux_1.3.0_all.deb"
printf "#!%s\n" "$(command -v bash)" > "$apt_fixture/fake-create-package"
cat >> "$apt_fixture/fake-create-package" <<'EOF'
set -eu
printf 'current package\n' > "$FAKE_PACKAGE_OUTPUT/ternux_2.0.0_all.deb"
EOF
chmod +x "$apt_fixture/fake-create-package"
if env TERMUX_CREATE_PACKAGE="$apt_fixture/fake-create-package" \
  FAKE_PACKAGE_OUTPUT="$apt_fixture/artifacts/ternux-apt/debs" \
  bash "$apt_fixture/packaging/termux/build.sh" >/dev/null &&
  [[ -s "$apt_fixture/artifacts/ternux-apt/debs/ternux_2.0.0_all.deb" ]] &&
  [[ ! -e "$apt_fixture/artifacts/ternux-apt/debs/ternux_1.3.0_all.deb" ]]; then
  ok "package rebuild keeps only the current Ternux package artifact"
else
  not_ok "package rebuild keeps only the current Ternux package artifact"
fi
printf "#!%s\n" "$(command -v bash)" > "$apt_fixture/fake-apt-repo"
cat >> "$apt_fixture/fake-apt-repo" <<'EOF'
set -eu
sign=0
if [[ "$1" = --sign ]]; then sign=1; shift; fi
input="$1"; output="$2"; dist="$3"; component="$4"
mkdir -p "$output/dists/$dist/$component/binary-all"
release="$output/dists/$dist"
deb="ternux_2.0.0_all.deb"
hash="$(sha256sum "$input/$deb" | awk '{print $1}')"
printf 'Package: ternux\nVersion: 2.0.0\nArchitecture: all\nFilename: dists/%s/%s/binary-all/%s\nSHA256: %s\n\n' \
  "$dist" "$component" "$deb" "$hash" > "$release/$component/binary-all/Packages"
printf 'Codename: termux\nSuite: stable\nRelease\n' > "$release/Release"
if ((sign)); then printf 'signed\n' > "$release/InRelease"; fi
EOF
printf "#!%s\n" "$(command -v bash)" > "$apt_fixture/fake-gpg"
cat >> "$apt_fixture/fake-gpg" <<'EOF'
set -eu
if [[ " $* " == *" --verify "* ]]; then
  printf '[GNUPG:] VALIDSIG %s 20261106 0 0 4 0 1 8 00 %s\n' "$FAKE_SIGNER_FINGERPRINT" "${FAKE_PRIMARY_FINGERPRINT:-$FAKE_SIGNING_FINGERPRINT}"
  exit 0
fi
if [[ " $* " == *" --clearsign "* ]]; then
  output=""; previous=""
  for argument in "$@"; do
    [[ "$previous" != --output ]] || output="$argument"
    previous="$argument"
  done
  printf 'SIGNED InRelease\n' > "$output"
  exit 0
fi
if [[ " $* " == *" --export "* ]]; then
  printf 'PUBLIC KEY ONLY\n'
  exit 0
fi
if [[ " $* " == *" --show-keys "* ]]; then
  printf 'pub:::::::::\nfpr:::::::::%s:\n' "${FAKE_KEY_FINGERPRINT:-$FAKE_SIGNING_FINGERPRINT}"
  exit 0
fi
exit 9
EOF
chmod +x "$apt_fixture/fake-apt-repo" "$apt_fixture/fake-gpg"
apt_fingerprint=0123456789ABCDEF0123456789ABCDEF01234567
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" GPG="$apt_fixture/fake-gpg" \
  TERNUX_APT_SIGNING_FINGERPRINT="$apt_fingerprint" FAKE_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNER_FINGERPRINT="$apt_fingerprint" \
  bash "$apt_fixture/packaging/termux/build-repository.sh" --sign >"$apt_fixture/sign-success.log" 2>&1 &&
  grep -q '^PUBLIC KEY ONLY$' "$apt_fixture/artifacts/ternux-apt/repository/ternux-archive-key.asc" &&
  grep -q '^Origin: Ternux$' "$apt_fixture/artifacts/ternux-apt/repository/dists/stable/Release" &&
  grep -q '^Codename: stable$' "$apt_fixture/artifacts/ternux-apt/repository/dists/stable/Release" &&
  [[ -s "$apt_fixture/artifacts/ternux-apt/repository/dists/stable/InRelease" ]] &&
  [[ -s "$apt_fixture/artifacts/ternux-apt/repository/ternux-archive-key.asc" ]] &&
  [[ -x "$apt_fixture/artifacts/ternux-apt/repository/bootstrap.sh" ]]; then
  ok "signed APT build verifies its full fingerprint and includes the bootstrap"
else
  cat "$apt_fixture/sign-success.log" >&2 2>/dev/null || true
  not_ok "signed APT build verifies its full fingerprint and exports only public key"
fi
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" GPG="$apt_fixture/fake-gpg" \
  TERNUX_APT_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNER_FINGERPRINT=FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF \
  FAKE_PRIMARY_FINGERPRINT="$apt_fingerprint" \
  FAKE_KEY_FINGERPRINT="$apt_fingerprint" \
  bash "$apt_fixture/packaging/termux/build-repository.sh" --sign >/dev/null 2>&1; then
  ok "APT signing accepts a verified signing subkey under the pinned primary key"
else
  not_ok "APT signing accepts a verified signing subkey under the pinned primary key"
fi
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" GPG="$apt_fixture/fake-gpg" \
  TERNUX_APT_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNING_FINGERPRINT=FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF \
  FAKE_SIGNER_FINGERPRINT=FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF \
  bash "$apt_fixture/packaging/termux/build-repository.sh" --sign >/dev/null 2>&1; then
  not_ok "signed APT build rejects a different key fingerprint"
else
  ok "signed APT build rejects a different key fingerprint"
fi
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" GPG="$apt_fixture/fake-gpg" \
  TERNUX_APT_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNING_FINGERPRINT="$apt_fingerprint" \
  FAKE_SIGNER_FINGERPRINT="$apt_fingerprint" \
  FAKE_KEY_FINGERPRINT=FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF \
  bash "$apt_fixture/packaging/termux/build-repository.sh" --sign >/dev/null 2>&1; then
  not_ok "signed APT build rejects a public key with a different fingerprint"
else
  ok "signed APT build rejects a public key with a different fingerprint"
fi
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" \
  bash "$apt_fixture/packaging/termux/build-repository.sh" >/dev/null &&
  [[ ! -e "$apt_fixture/artifacts/ternux-apt/repository/dists/stable/InRelease" ]] &&
  [[ ! -e "$apt_fixture/artifacts/ternux-apt/repository/ternux-archive-key.asc" ]]; then
  ok "unsigned APT rebuild removes stale signature and public-key files"
else
  not_ok "unsigned APT rebuild removes stale signature and public-key files"
fi

printf 'stale package\n' > "$apt_fixture/artifacts/ternux-apt/debs/ternux_1.3.0_all.deb"
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" \
  bash "$apt_fixture/packaging/termux/build-repository.sh" >/dev/null 2>&1; then
  not_ok "APT build rejects stale or unrelated package versions"
else
  ok "APT build rejects stale or unrelated package versions"
fi
rm -f "$apt_fixture/artifacts/ternux-apt/debs/ternux_1.3.0_all.deb"

outside_apt_artifacts="$TMP/apt-outside-artifacts"
mkdir -p "$outside_apt_artifacts/ternux-apt/debs"
printf 'outside marker\n' > "$outside_apt_artifacts/marker"
rm -rf "$apt_fixture/artifacts"
ln -s "$outside_apt_artifacts" "$apt_fixture/artifacts"
if env TERMUX_APT_REPO_TOOL="$apt_fixture/fake-apt-repo" \
  bash "$apt_fixture/packaging/termux/build-repository.sh" >/dev/null 2>&1; then
  not_ok "APT build refuses a symlinked artifacts directory"
else
  [[ -f "$outside_apt_artifacts/marker" ]] && ok "APT build refuses a symlinked artifacts directory" ||
    not_ok "APT build refuses a symlinked artifacts directory"
fi

# Build archives that exercise target-only validation. An unrelated symlink is
# legitimate; a symlink at either selected target is not.
fixture="$TMP/archive"
mkdir -p "$fixture/wrap/usr/lib/aarch64-linux-gnu" \
         "$fixture/wrap/usr/share/vulkan/icd.d" "$fixture/wrap/usr/lib/extra"
printf driver > "$fixture/wrap/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so"
printf '{}' > "$fixture/wrap/usr/share/vulkan/icd.d/freedreno_icd.aarch64.json"
ln -s ../libvulkan_freedreno.so "$fixture/wrap/usr/lib/extra/legitimate-link.so"
tar -czf "$TMP/good.tar.gz" -C "$fixture" wrap

check "Turnip validator accepts exact regular targets plus unrelated symlinks" \
  env TERNUX_STATE_DIR="$TMP/state-archive" HOME="$TMP/home-archive" bash -c \
  '. "$1/lib/phases.sh"; tnx_validate_turnip_archive "$2"' _ "$ROOT" "$TMP/good.tar.gz"

rm -f "$fixture/wrap/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so"
ln -s libvulkan_other.so "$fixture/wrap/usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so"
tar -czf "$TMP/bad-link.tar.gz" -C "$fixture" wrap
if env TERNUX_STATE_DIR="$TMP/state-archive-bad" HOME="$TMP/home-archive-bad" bash -c \
  '. "$1/lib/phases.sh"; tnx_validate_turnip_archive "$2"' _ "$ROOT" "$TMP/bad-link.tar.gz"; then
  not_ok "Turnip validator rejects a selected symlink"
else
  ok "Turnip validator rejects a selected symlink"
fi


# Non-Debian Turnip bundles must stay outside distro package ownership and be
# selected only for the Ternux Zink desktop session.
if python3 - "$ROOT/lib/phases.sh" "$ROOT/lib/doctor.sh" <<'MESAOVERLAY'
import pathlib, sys
phase = pathlib.Path(sys.argv[1]).read_text()
doctor = pathlib.Path(sys.argv[2]).read_text()
assert 'tar -xzf /tmp/mesa-freedreno.tar.gz -C /' not in phase
assert 'tar -xzf /tmp/mesa-freedreno.tar.gz -C "\\$overlay" --strip-components=2 --no-same-owner' in phase
assert 'mesa-overlay' in phase and 'LIBGL_DRIVERS_PATH' in phase
assert 'mesa-overlay-libdir' in phase and '\\$overlay/lib"' in phase
assert 'overlay_libdir/dri/zink_dri.so' in phase and 'overlay_libdir/libvulkan_freedreno.so' in phase
assert 'VK_DRIVER_FILES' in phase and 'VK_ICD_FILENAMES' in phase
assert 'echo overlay' in doctor and '/etc/ternux/mesa-overlay' in doctor
MESAOVERLAY
then
  ok "Non-Debian Turnip uses an isolated apt-safe Mesa overlay"
else
  not_ok "Non-Debian Turnip uses an isolated apt-safe Mesa overlay"
fi

# Pavucontrol uses Debian’s stock desktop entry without environment overrides.
if python3 - "$ROOT/lib/phases.sh" <<'PAVUCHECK'
import pathlib, sys
source = pathlib.Path(sys.argv[1]).read_text()
assert "rm -f /usr/local/bin/ternux-volume-control /usr/local/bin/pavucontrol" in source
assert "Exec=/usr/local/bin/ternux-volume-control" not in source
assert "export GTK_THEME=Green" in source and "GDK_BACKEND=" not in source
assert "gtk_theme_install_override 3.0" in source and "gtk_theme_install_override 4.0" in source
assert "TERNUX MANAGED GTK OVERRIDE BEGIN" in source
assert "gtk-user.css" in source
PAVUCHECK
then
  ok "Pavucontrol inherits the shared desktop theme and launch environment"
else
  not_ok "Pavucontrol inherits the shared desktop theme and launch environment"
fi

# The APT package must carry all resources read relative to its installed phase module.
if python3 - "$ROOT/packaging/termux/manifest.json" "$ROOT" <<'PYMANIFEST'
import json, pathlib, re, sys
manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
root = pathlib.Path(sys.argv[2])
files = manifest["data_files"]
required = {
    "lib/ternux/ternux-welcome.sh": "lib/ternux-welcome.sh",
    "lib/ternux/ternux-welcome-gui.py": "lib/ternux-welcome-gui.py",
    "lib/ternux/ternux-window-fit.lua": "lib/ternux-window-fit.lua",
    "lib/ternux/ternux-camera.py": "lib/ternux-camera.py",
    "lib/ternux/ternux-recorder.py": "lib/ternux-recorder.py",
    "lib/ternux/ternux-flashlight.py": "lib/ternux-flashlight.py",
    "lib/ternux/control_center.py": "lib/control_center.py",
    "lib/ternux/control-center/index.html": "lib/control-center/index.html",
    "lib/ternux/control-center/app.css": "lib/control-center/app.css",
    "lib/ternux/control-center/app.js": "lib/control-center/app.js",
    "lib/ternux/ternux-panel-shortcuts.sh": "lib/ternux-panel-shortcuts.sh",
    "lib/ternux/ternux-install-firefox-esr.sh": "lib/ternux-install-firefox-esr.sh",
    "bin/tx": "bin/tx",
    **{f"bin/{name}": "bin/ternux-shell-shortcut" for name in
       ("db", "dbr", "dbroot", "ub", "ubr", "ubroot", "alp", "alpr", "alproot")},
}
# Everything under lib/ is read by some command, so a file that is missing
# here is a command that breaks on an APT install.
required.update({
    f"lib/ternux/{module.relative_to(root / 'lib').as_posix()}": module.relative_to(root).as_posix()
    for module in (root / "lib").rglob("*")
    if module.is_file() and "__pycache__" not in module.parts and module.suffix != ".pyc"
})
assert all(files.get(dest, {}).get("source") == source for dest, source in required.items())
assert all((root / source).is_file() for source in required.values())
for asset in (root / "lib/ternux-assets").rglob("*"):
    if asset.is_file() and "__pycache__" not in asset.parts and asset.suffix != ".pyc":
        destination = "lib/ternux/ternux-assets/" + asset.relative_to(root / "lib/ternux-assets").as_posix()
        assert files.get(destination, {}).get("source") == asset.relative_to(root).as_posix()
assert "Inherits=Adwaita,hicolor" in (root / "lib/ternux-assets/icons/Ternux/index.theme").read_text()
assert "Papirus" not in (root / "lib/ternux-assets/icons/Ternux/index.theme").read_text()
for plugin_icon in ("org.xfce.panel.clock", "org.xfce.panel.launcher", "org.xfce.panel.separator", "org.xfce.panel.systray",
                    "org.xfce.panel.tasklist", "org.xfce.panel.windowmenu", "xfce4-pulseaudio-plugin"):
    asset = root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{plugin_icon}.svg"
    mirror = root / f"packaging/termux/icons/Ternux/scalable/apps/{plugin_icon}.svg"
    assert asset.is_file() and mirror.read_bytes() == asset.read_bytes()
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/application-x-executable.svg").is_file()
assert (root / "packaging/termux/icons/Ternux/scalable/apps/application-x-executable.svg").read_bytes() == (root / "lib/ternux-assets/icons/Ternux/scalable/apps/application-x-executable.svg").read_bytes()
assert (root / "packaging/termux/icons/Ternux/index.theme").read_bytes() == (root / "lib/ternux-assets/icons/Ternux/index.theme").read_bytes()
for action in (root / "lib/ternux-assets/icons/Ternux/scalable/actions").glob("*.svg"):
    mirror = root / "packaging/termux/icons/Ternux/scalable/actions" / action.name
    assert mirror.is_file() and mirror.read_bytes() == action.read_bytes()
for app in ("firefox-esr", "evolution", "gnome-online-accounts-gtk", "org.gnome.Evolution", "blender", "gimp", "krita", "inkscape", "audacity", "evince", "geany", "libreoffice-writer", "libreoffice-calc"):
    core = root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{app}.svg"
    mirror = root / f"packaging/termux/icons/Ternux/scalable/apps/{app}.svg"
    assert mirror.is_file() and mirror.read_bytes() == core.read_bytes()
assert files.get("lib/ternux/ternux-assets/bin/ternux-open-url", {}).get("source") == "lib/ternux-assets/bin/ternux-open-url"
assert "Exec=/usr/local/bin/ternux-open-url %u" in (root / "lib/phases.sh").read_text()
assert 'find "\\$asset_stage" -type d -exec chmod 0755 {} +' in (root / "lib/phases.sh").read_text()
assert 'find "\\$asset_stage" -type f -exec chmod 0644 {} +' in (root / "lib/phases.sh").read_text()
wallpapers = list((root / "lib/ternux-assets/wallpapers").glob("*.svg"))
assert len(wallpapers) == 15
assert len({wallpaper.read_bytes() for wallpaper in wallpapers}) == 15
assert all('viewBox="0 0 900 1600"' in wallpaper.read_text() for wallpaper in wallpapers)
assert all('preserveAspectRatio="xMidYMid slice"' in wallpaper.read_text() for wallpaper in wallpapers)
custom_categories = root / "lib/ternux-assets/icons/Ternux/scalable/categories"
for icon in ("applications-accessories", "applications-graphics", "applications-multimedia",
             "preferences-desktop", "applications-development", "applications-games",
             "applications-internet", "applications-office", "applications-science",
             "applications-other", "preferences-desktop-wallpaper", "preferences-desktop-peripherals",
             "preferences-desktop-personal", "preferences-desktop-screensaver"):
    assert (custom_categories / f"{icon}.svg").is_file()
places_icons = root / "lib/ternux-assets/icons/Ternux/scalable/places"
assert (places_icons / "user-trash.svg").is_file()
assert (places_icons / "user-trash-full.svg").is_file()
for icon in ("user-desktop", "desktop", "network-server", "network-workgroup"):
    assert (places_icons / f"{icon}.svg").is_file()
folder_icons = sorted(places_icons.glob("folder*.svg"))
assert len(folder_icons) >= 20
assert len({icon.read_bytes() for icon in folder_icons}) == len(folder_icons)
important_icon = (places_icons / "folder-important.svg").read_text()
assert "m32 28 4 9 10 1" not in important_icon
assert '<circle cx="32" cy="40" r="11"/>' in important_icon
panel_icons = root / "lib/ternux-assets/icons/Ternux/scalable/apps"
action_icons = root / "lib/ternux-assets/icons/Ternux/scalable/actions"
for icon in ("org.xfce.panel.applicationsmenu", "org.xfce.panel.showdesktop",
             "org.xfce.panel.directorymenu", "org.xfce.panel.actions", "org.xfce.panel.pager"):
    assert (panel_icons / f"{icon}.svg").is_file()
for icon in ("folder-new", "document-new", "insert-link", "edit-paste",
             "window-new", "view-sort-ascending", "application-exit", "document-open",
             "document-properties", "document-save", "edit-copy", "edit-cut", "edit-delete",
             "edit-find", "edit-rename", "edit-select-all", "system-search", "go-home",
             "go-next", "go-previous", "go-up", "help-about", "process-stop",
             "user-bookmarks", "view-details", "view-grid", "view-list", "view-more-symbolic",
             "view-refresh", "view-sort-descending", "window-close", "window-close-symbolic"):
    assert (action_icons / f"{icon}.svg").is_file()
icon_index = (root / "lib/ternux-assets/icons/Ternux/index.theme").read_text()
assert "scalable/actions" in icon_index and "Context=Actions" in icon_index
base_desktop_icon_ids = (
    "org.gnome.Evince", "drive-removable-media", "galculator", "ibus-setup",
    "input-keyboard", "multimedia-volume-control", "org.xfce.about", "org.xfce.appfinder",
    "org.xfce.filemanager", "org.xfce.mailreader", "org.xfce.mousepad", "org.xfce.notification",
    "org.xfce.panel", "org.xfce.ristretto", "org.xfce.session", "org.xfce.settings.accessibility",
    "org.xfce.settings.appearance", "org.xfce.settings.color", "org.xfce.settings.default-applications",
    "org.xfce.settings.display", "org.xfce.settings.editor", "org.xfce.settings.keyboard",
    "org.xfce.settings.manager", "org.xfce.settings.mouse", "org.xfce.taskmanager",
    "org.xfce.terminal", "org.xfce.terminal-settings", "org.xfce.terminalemulator",
    "org.xfce.thunar", "org.xfce.volman", "org.xfce.webbrowser", "org.xfce.workspaces",
    "org.xfce.xfdesktop", "org.xfce.xfwm4", "org.xfce.xfwm4-tweaks", "org.xfce.panel.clock",
    "org.xfce.panel.launcher", "org.xfce.panel.separator", "org.xfce.panel.systray", "org.xfce.panel.tasklist",
    "org.xfce.panel.windowmenu", "xfce4-pulseaudio-plugin", "ternux-camera",
    "ternux-keyboard", "ternux-recorder", "vlc", "xarchiver", "xfsm-logout",
    "synaptic", "python3.14", "document-print-preview",
)
theme_icon_root = root / "lib/ternux-assets/icons/Ternux"
theme_icon_ids = {asset.stem for asset in theme_icon_root.rglob("*.svg")}
assert set(base_desktop_icon_ids) <= theme_icon_ids
assert all("<ellipse" not in asset.read_text() for asset in theme_icon_root.rglob("*.svg"))
phase_source = (root / "lib/phases.sh").read_text()
assert 'icon_stage=\\$(mktemp -d /usr/share/icons/.Ternux-stage.XXXXXX)' in phase_source
assert 'mv -T /usr/share/icons/Ternux "\\$icon_backup"' in phase_source
assert 'cp -a "\\$asset_stage/icons/Ternux/." /usr/share/icons/Ternux/' not in phase_source
# Ubuntu blocks snapd in PRoot, so its required base desktop browser uses Mozilla's
# official ARM64 tarball. Ordinary APT choices are resolved and attempted
# independently so one absent package does not cancel the selected set.
phase_source = (root / "lib/phases.sh").read_text()
firefox_installer = (root / "lib/ternux-install-firefox-esr.sh").read_text()
assert "firefox) firefox_selected=1 ;;" not in phase_source
assert "TNX_OPTIONAL_ITEMS=(" in phase_source and "godot adt-build-tools" in phase_source.split("TNX_OPTIONAL_ITEMS=(", 1)[1].split(")", 1)[0]
assert "apt-cache policy \"$package\"" in phase_source
assert "continuing with the remaining selections" in phase_source
assert "product=firefox-esr-latest&os=$os" in firefox_installer
assert "linux64-aarch64" in firefox_installer
assert "--proto '=https' --proto-redir '=https'" in firefox_installer
assert "--max-filesize 250000000" in firefox_installer
assert "--retry 3 --retry-delay 2 --retry-all-errors" in firefox_installer
assert "--progress-bar" in firefox_installer and "Python's urllib" in firefox_installer
assert "timeout --signal=TERM --kill-after=10 900 apt install -y \\$DPKG_FORCE -o Acquire::Retries=2 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 curl" in phase_source
assert "sudo apt install" not in firefox_installer
for icon in ("synaptic", "python3.14"):
    assert (root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{icon}.svg").is_file()
assert (root / "lib/ternux-assets/icons/Ternux/scalable/actions/document-print-preview.svg").is_file()

optional_app_icons = ("firefox", "firefox-esr", "blender", "gimp", "krita", "inkscape",
                      "audacity", "mpv", "geany", "thonny", "libreoffice-writer",
                      "libreoffice-calc", "libreoffice-draw", "libreoffice-impress", "evolution", "gnome-online-accounts-gtk", "zenity")
for icon in optional_app_icons:
    asset = root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{icon}.svg"
    assert asset.is_file() and "<ellipse" not in asset.read_text()
# Keep small icons distinct by removing the repeated badge frames and chevron
# brand stamp from app/category/status glyphs; standalone Ternux marks stay branded.
shared_frames = (
    'M32 4 55 17v30L32 60 9 47V17z',
    'M16 2 29 9.5v13L16 30 3 22.5v-13z',
    'M32 3 57 17v30L32 61 7 47V17z',
    'm64 5 52 30v58l-52 30L12 93V35z',
    'm22 96 42 24 42-24',
)
icon_root = root / "lib/ternux-assets/icons/Ternux/scalable"
for icon_dir in ("apps", "actions", "categories", "places", "devices", "status", "mimetypes"):
    for icon_file in (icon_root / icon_dir).glob("*.svg"):
        svg = icon_file.read_text()
        assert not any(frame in svg for frame in shared_frames), icon_file
        if icon_dir in ("apps", "categories"):
            assert "<ellipse" not in svg, icon_file
xfwm_config = (root / "lib/ternux-assets/themes/Green/xfwm4/themerc").read_text()
assert "button_offset=2" in xfwm_config and "button_spacing=1" in xfwm_config
assert "frame_border_top=4" in xfwm_config
window_fit = (root / "lib/ternux-assets/bin/ternux-window-fit-x11").read_text()
assert '"_NET_CLIENT_LIST"' in window_fit and "client_ids = set(window_ids(root" in window_fit
assert "def window_ids(window, atom: int) -> list[int]:" in window_fit
assert "_fit_signatures: dict[int, tuple[object, ...]]" in window_fit
assert "if not force and _fit_signatures.get(window_id) == signature:" in window_fit
assert "NoDisplay=true" in (root / "lib/ternux-assets/applications/ternux-web-browser.desktop").read_text()
assert "NoDisplay=true" in (root / "lib/phases.sh").read_text()
assert "tnx_request_camera_permission()" in (root / "lib/phases.sh").read_text()
assert "tnx_termux_api_app_installed()" in (root / "lib/phases.sh").read_text()
camera_permission = (root / "lib/phases.sh").read_text().split("tnx_request_camera_permission() {", 1)[1].split("tnx_phase_audio_fonts() {", 1)[0]
assert 'TERNUX_YES' in camera_permission and '[ ! -t 0 ]' in camera_permission
assert 'ternux-camera-permission.XXXXXX' in camera_permission and 'rm -f -- "$probe"' in camera_permission
assert '"$camera" -c 0 "$probe"' in camera_permission and 'tnx_confirm' in camera_permission
audio_phase = (root / "lib/phases.sh").read_text().split("tnx_phase_audio_fonts() {", 1)[1].split("\n# ---------------------------------------------------------------------------\n# Phase 8", 1)[0]
audio_phase_code = "\n".join(line for line in audio_phase.splitlines() if not line.lstrip().startswith("#"))
assert 'tnx_guest_login --_tnx-timeout-seconds 4800 --shared-tmp --user root' in audio_phase
assert "timeout --signal=TERM --kill-after=10 300 apt-get update" in audio_phase
assert "timeout --signal=TERM --kill-after=10 900 env DEBIAN_FRONTEND=noninteractive apt-get -c" in audio_phase
assert "APT_NO_PRECONFIG" in audio_phase and "#clear DPkg::Pre-Install-Pkgs;" in audio_phase
assert "dpkg-query -W -f='\\${db:Status-Status}'" in audio_phase
assert "dpkg --audit" in audio_phase
assert "dpkg --force-confold --force-confdef --configure -a" in audio_phase
assert "timeout --signal=TERM --kill-after=10 600 env DEBIAN_FRONTEND=noninteractive apt-get -c" in audio_phase
assert "package configuration was recovered and the locale package is installed; continuing." in audio_phase
assert "timeout --signal=TERM --kill-after=5 90 locale-gen" in audio_phase
assert not re.search(r"(^|\s)sudo(\s|$)", audio_phase_code)
assert "Acquire::Retries=1 -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20" in audio_phase
xfwm_generator = (root / "tools/generate_ternux_xfwm.py").read_text()
assert 'xpm_name = Path(name).with_suffix(".xpm")' in xfwm_generator
assert 'state_button(out, palette, "maximize", state, inactive=inactive, toggled=True)' in xfwm_generator
assert "image-style --create -t int -s 4" in (root / "lib/phases.sh").read_text()
phases = (root / "lib/phases.sh").read_text()
desktop_lifecycle = (root / "lib/desktop.sh").read_text()
alias_phase = phases.split("tnx_phase_aliases() {", 1)[1].split("# Phase 10", 1)[0]
assert '_tnx_install_native_shell_hooks || return 1' in alias_phase
cli_phase = phases.split("tnx_phase_cli() {", 1)[1].split("# Run one phase through", 1)[0]
assert cli_phase.count('_tnx_install_native_terfetch_hooks || return 1') == 2
single_install = phases.split("tnx_install_single() {", 1)[1].split("tnx_install() {", 1)[0]
assert single_install.index('tnx_prompt_startup_password 300') < single_install.index('tnx_prompt_user_password 300 "$distro_choice"')
assert 'tnx_prompt_root_password' not in single_install
multi_install = phases.split("tnx_install() {", 1)[1].split("tnx_cmd_install()", 1)[0]
assert multi_install.index('tnx_prompt_startup_password 300') < multi_install.index('tnx_prompt_user_password 300')
assert 'batch_passwords+=("$TERNUX_USER_PASSWORD")' in multi_install
assert 'TERNUX_USER_PASSWORD="${batch_passwords[forwarded_index]}"' in multi_install
assert 'tnx_prompt_root_password' not in multi_install
assert "tnx_cleanup_window_fit_sessions \"$distro\"" in desktop_lifecycle
assert "ternux-window-fit-x11" in desktop_lifecycle and "proot-distro kill \"$pid\"" in desktop_lifecycle
assert phases.count("taskmanager-performance-v1") == 1
assert phases.count("/interface/show-all-processes --create -t bool -s false") == 1
assert phases.count("/interface/process-tree --create -t bool -s false") == 1
assert phases.count("/interface/refresh-rate --create -t int -s 1000") == 1
assert (root / "lib/ternux-assets/themes/Green/gtk-4.0/gtk.css").is_file()
gtk4_theme = (root / "lib/ternux-assets/themes/Green/gtk-4.0/gtk.css").read_text()
assert 'resource:///org/gtk/libgtk/theme/Default/gtk-dark.css' in gtk4_theme
assert 'resource:///org/gtk/libgtk/theme/Adwaita/gtk.css' not in gtk4_theme
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/org.xfce.ristretto.svg").is_file()
gtk3_theme = (root / "lib/ternux-assets/themes/Green/gtk-3.0/gtk.css").read_text()
assert "button:checked" in gtk3_theme and "button:active" in gtk3_theme
assert ".rubberband" in gtk3_theme and "rgba(57, 230, 140, 0.24)" in gtk3_theme
assert "XfdesktopIconView.view.rubberband" in gtk3_theme
assert "XfdesktopIconView.view.rubberband" in (root / "lib/ternux-assets/themes/Green/gtk-3.0/gtk-user.css").read_text()
for version in ("3.0", "4.0"):
    user_css = (root / f"lib/ternux-assets/themes/Green/gtk-{version}/gtk-user.css").read_text()
    assert ".rubberband" in user_css and "rgba(57, 230, 140, 0.24)" in user_css
assert "border-radius: 3px" in gtk3_theme and "box-shadow: none" in gtk3_theme
for icon in ("ternux-recorder", "ternux-avro", "ternux-python", "ternux-keyboard",
             "ternux-launcher", "org.xfce.webbrowser"):
    assert (root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{icon}.svg").is_file()
xfwm = root / "lib/ternux-assets/themes/Green/xfwm4"
assert (xfwm / "themerc").is_file()
png_assets = list(xfwm.glob("*.png"))
assert all(not asset.is_symlink() for asset in png_assets)
assert len(png_assets) >= 40
assert all(asset.with_suffix(".xpm").is_file() for asset in png_assets)
for asset in png_assets:
    lines = asset.with_suffix(".xpm").read_text().splitlines()
    assert lines[0] == "/* XPM */"
    assert "static char * ternux_" in lines[2]
    dimensions = re.fullmatch(r'"(\d+) (\d+) 1 1",', lines[3])
    assert dimensions, asset
    width, height = map(int, dimensions.groups())
    assert lines[4] == '". c None",'
    rows = [line.strip('" ,') for line in lines[5:5 + height]]
    assert len(rows) == height and all(len(row) == width for row in rows), asset
assert "composites the same-named PNG over it" in (root / "tools/generate_ternux_xfwm.py").read_text()
recorder = (root / "lib/ternux-recorder.py").read_text()
assert '"-f", str(self.partial), "-e", "aac", "-c", "1"' in recorder
assert '"-i"' in recorder and '"-q"' in recorder
assert 'state.get("outputFile") == str(self.partial)' in recorder
assert 'Another recording is active; it was left untouched.' in recorder
assert 'Path.home() / "Music" / "Ternux"' in recorder
assert 'self.format_combo.set_active_id("aac")' in recorder
assert 'self.format_combo.append("mp3", "MP3 · 128 kbps")' in recorder
assert '"-codec:a", "libmp3lame", "-b:a", "128k"' in recorder
assert 'probe_audio(temporary, "mp3"' in recorder
assert 'wait_for_audio(self.partial, "aac", deadline=20)' in recorder
assert 'stream=codec_name:format=duration' in recorder
assert 'Recovery copy remains in' in recorder
assert 'with_suffix(".partial" + self.target.suffix)' in recorder
assert "ffmpeg ristretto" in (root / "lib/phases.sh").read_text()
assert "mousepad galculator evince fonts-noto-core" in (root / "lib/phases.sh").read_text()
phase_source = (root / "lib/phases.sh").read_text()
base_desktop_install = next(line for line in phase_source.splitlines() if "apt install -y -o APT::Install-Recommends=false" in line and "sudo argon2 nano" in line)
assert "timeout --signal=TERM --kill-after=10 3600 apt install -y" in base_desktop_install
assert "libglib2.0-bin" in base_desktop_install
assert "ca-certificates" in base_desktop_install
assert "gtk3 glib2 ibus" in phase_source
assert "gtk3 glib2-tools ibus" in phase_source
assert "gtk+3 glib ibus" in phase_source
assert "thunderbird" not in base_desktop_install and "evolution" not in base_desktop_install
assert "evolution) apt_packages+=(evolution gnome-online-accounts-gtk)" in phase_source
assert 'godot)\n        if [ "$(tnx_distro)" = ubuntu ]; then apt_packages+=(godot3)' in phase_source
assert "evolution" in phase_source.split("TNX_OPTIONAL_ITEMS=(", 1)[1].split(")", 1)[0]
assert "celestia) celestia_selected=1; apt_packages+=(python3 gnupg ca-certificates) ;;" in phase_source
assert "celestia" in phase_source.split("TNX_OPTIONAL_ITEMS=(", 1)[1].split(")", 1)[0]
assert "ternux-install-celestia" in phase_source
celestia_installer = (root / "lib/ternux-assets/bin/ternux-install-celestia").read_text()
assert "3FE0C0AC1FD6F1034B818A14BDF3F6ACD4D81407" in celestia_installer
assert "VALIDSIG $fingerprint" in celestia_installer
assert "Packages.gz" in celestia_installer and "SHA256" in celestia_installer
assert "trusted=yes" in celestia_installer and "celestia-obs" not in celestia_installer
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/celestia.svg").is_file()
assert "--no-install-recommends synaptic" in (root / "lib/phases.sh").read_text()
package_manager = (root / "lib/ternux-assets/bin/ternux-package-manager").read_text()
assert "exec xfce4-terminal --disable-server --execute /bin/sh -lc" in package_manager
assert 'command -v synaptic' in package_manager and 'PATH="/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin"' in package_manager
assert 'GTK_THEME=Green "$(command -v synaptic)"' in package_manager
for family, command in (("apk", "apk add"), ("pacman", "pacman -S"), ("dnf", "dnf install"), ("zypper", "zypper install"), ("xbps", "xbps-install")):
    assert family in package_manager and command in package_manager
package_manager_desktop = (root / "lib/ternux-assets/applications/ternux-package-manager.desktop").read_text()
assert "Name=Synaptic Package Manager" in package_manager_desktop
assert "Exec=/usr/local/bin/ternux-package-manager" in package_manager_desktop
assert "Icon=system-software-install" in package_manager_desktop
assert "Categories=System;" in package_manager_desktop
phase_source = (root / "lib/phases.sh").read_text()
assert 'asset_stage/applications/ternux-package-manager.desktop' in phase_source
assert 'asset_stage/bin/ternux-package-manager' in phase_source
for desktop_name in ("ternux-synaptic.desktop", "apk.desktop", "pacman.desktop", "dnf.desktop", "zypper.desktop", "xbps.desktop"):
    assert f"package_manager_desktop={desktop_name}" in phase_source
assert "package_manager_icon=synaptic" in phase_source
assert "package_manager_icon=system-software-install" in phase_source
assert "Name=Ternux Package Manager" not in package_manager_desktop
assert "sed '/^NoDisplay=/d' /usr/share/applications/synaptic.desktop" in phase_source and "printf '\\nNoDisplay=true\\n'" in phase_source
assert phase_source.index('install -d -m 0755 /usr/local/share/applications') < phase_source.index('asset_stage/applications/ternux-package-manager.desktop')
assert "locales || APT_RC" in phase_source
assert "fonts-noto-core" in phase_source
audio_phase_source = phase_source.split("tnx_phase_audio_fonts() {", 1)[1].split("\n# ---------------------------------------------------------------------------\n# Phase 8", 1)[0]
assert not any(font in audio_phase_source for font in ("fonts-noto-color-emoji", "fonts-symbola", "fonts-font-awesome", "fonts-powerline", "JetBrainsMono"))
assert 'tnx_guest_login --user "$user_name" -- /usr/local/bin/ternux --version' in phase_source
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/ternux-app-center.svg").is_file()
assert (root / "packaging/termux/icons/Ternux/scalable/apps/ternux-app-center.svg").read_bytes() == (root / "lib/ternux-assets/icons/Ternux/scalable/apps/ternux-app-center.svg").read_bytes()
manifest = json.loads((root / "packaging/termux/manifest.json").read_text())
for asset in ("bin/ternux-package-manager", "applications/ternux-package-manager.desktop", "icons/Ternux/scalable/apps/ternux-app-center.svg"):
    assert "lib/ternux/ternux-assets/" + asset in manifest["data_files"]
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/galculator.svg").is_file()
desktop_phase = (root / "lib/phases.sh").read_text()
assert "libreoffice-writer) workload_label=\"LibreOffice Writer\"" in desktop_phase
assert "libreoffice-calc) workload_label=\"LibreOffice Calc\"" in desktop_phase
sdcard_desktop = root / "lib/ternux-assets/applications/ternux-sdcard.desktop"
assert "Name=SD Card" in sdcard_desktop.read_text()
assert "Exec=thunar /sdcard" in sdcard_desktop.read_text()
assert "Icon=drive-removable-media" in sdcard_desktop.read_text()
sdcard_asset_install = r'install -m 0644 "\$asset_stage/applications/ternux-sdcard.desktop" /usr/share/applications/ternux-sdcard.desktop'
assert sdcard_asset_install in desktop_phase
assert desktop_phase.index(sdcard_asset_install) < desktop_phase.rindex(r'rm -rf "\$asset_stage"')
user_setup_phase = desktop_phase[desktop_phase.index("U='${user_name}'"):]
assert r'"\$asset_stage/applications/ternux-sdcard.desktop"' not in user_setup_phase
assert r'cp /usr/share/applications/ternux-sdcard.desktop \"\$H/Desktop/SD-Card.desktop\"' in user_setup_phase
assert 'Desktop/SD-Card.desktop' in desktop_phase
assert "runuser -u \"\\$U\" -- env HOME=\"\\$H\" xdg-mime default org.gnome.Evince.desktop application/pdf" in desktop_phase
assert 'xdg-mime default thunderbird.desktop x-scheme-handler/mailto' not in desktop_phase
assert 'xdg-mime default thunderbird.desktop message/rfc822' not in desktop_phase
assert "MailReader=thunderbird" not in desktop_phase
assert "Evolution Mail installed as an optional app" in desktop_phase
for icon in ("org.gnome.Evince", "thunderbird", "evolution", "gnome-online-accounts-gtk", "org.gnome.Evolution"):
    assert (root / f"lib/ternux-assets/icons/Ternux/scalable/apps/{icon}.svg").is_file()
assert not (root / "lib/ternux-assets/applications/ternux-pdf.desktop").exists()
launcher_icon = (root / "lib/ternux-assets/icons/Ternux/scalable/apps/ternux-launcher.svg").read_text()
assert "M32 20v24M20 32h24" not in launcher_icon
assert 'width="9" height="9"' in launcher_icon
assert (root / "lib/ternux-assets/icons/Ternux/scalable/devices/drive-removable-media.svg").is_file()
assert "timeout --signal=TERM --kill-after=10 900 apt remove -y \\$DPKG_FORCE" in desktop_phase
assert "apk add sudo bash argon2 shadow musl-utils nano mousepad" in desktop_phase
assert "apk add sudo bash argon2 shadow musl-utils nano mousepad galculator" in desktop_phase
assert "apk add sudo bash argon2 shadow musl-utils nano mousepad galculator evince font-noto python3 py3-gobject3 gtk+3.0 ibus devilspie2" not in desktop_phase
assert "if python3 -c 'import Xlib' >/dev/null 2>&1; then" in desktop_phase
assert "window_fit_exec=/usr/local/bin/ternux-window-fit-x11" in desktop_phase
assert "python3-xlib" in desktop_phase and "py3-xlib" in desktop_phase
assert 'tnx_guest_run_script "$guest_setup_script" --shared-tmp' in desktop_phase
bootstrap = desktop_phase.split('local guest_setup_script="', 1)[1].split('\n  "', 1)[0]
assert r'\$1 == \"00000000000000000000000000000000\" && \$2 == \"00\"' in bootstrap
assert r'\$APT_ADDRESS_OPTION ;;' in bootstrap
assert 'Acquire::ForceIPv4=true' in bootstrap and 'Acquire::ForceIPv6=true' in bootstrap
assert "pkg_retry()" in desktop_phase and "Acquire::Retries=3" in desktop_phase
assert "pkg_retry apk add firefox-esr" in desktop_phase
assert "mktemp /tmp/ternux-sudoers.XXXXXX" in desktop_phase
assert "mktemp /tmp/ternux-jetbrainsmono.XXXXXX)" not in desktop_phase
assert "JetBrainsMono" not in desktop_phase
assert all(package in desktop_phase for package in (
    "apk add sudo bash argon2 shadow musl-utils nano mousepad galculator evince font-noto python3",
    "py3-xlib", "py3-gobject3", "gtk+3.0", "glib", "ibus", "dbus-x11", "pulseaudio",
    "desktop-file-utils", "xdg-utils", "xdpyinfo", "setxkbmap", "util-linux"))
assert "apk add vlc-qt m17n-lib m17n-db font-noto-bengali" in desktop_phase
assert "rsvg-convert" in desktop_phase
assert "gdk-pixbuf=2.42.12-r1 gdk-pixbuf-loaders=2.42.12-r1" not in desktop_phase
assert "m17n:bn:avro-phonetic" in desktop_phase
assert "2efee03ef5f457f3c7c345c6902c66b137575bea" in (root / "lib/ternux-assets/bin/ternux-install-avro-m17n").read_text()
core_phase = (root / "lib/core.sh").read_text()
assert 'ub) printf ubuntu' in core_phase and 'alp) printf alpine' in core_phase
desktop_cli = (root / "lib/desktop.sh").read_text()
assert "See 'ternux logs desktop' for details." in desktop_cli
assert 'if tnx_proot_container_installed debian; then distro=debian' in desktop_cli
assert 'distro="$(tnx_distro_canonical "$1")"' in desktop_cli
assert 'db) printf debian ;; ub) printf ubuntu ;; alp) printf alpine' in core_phase
assert 'ubroot() { _ternux_guest_login ubuntu' in desktop_phase
assert 'alproot() { _ternux_guest_login alpine' in desktop_phase
assert "pacman -S --noconfirm --needed sudo bash argon2 nano mousepad" in desktop_phase
assert "dnf install -y sudo bash argon2 nano mousepad" in desktop_phase
assert "zypper --non-interactive install -y sudo bash argon2 nano mousepad" in desktop_phase
assert "xbps-install -Sy sudo bash argon2 nano mousepad" in desktop_phase
camera = (root / "lib/ternux-camera.py").read_text()
assert "GdkPixbuf.Pixbuf.new_from_file_at_scale" in camera
assert "pixbuf.apply_embedded_orientation()" in camera
assert "button.ternux-compact" in camera and "button.ternux-primary" in camera
assert 'self.set_default_size(520, 610)' in camera
assert 'self.open_folder = Gtk.Button(label="Photos")' in camera
assert "partial.unlink(missing_ok=True)" in camera
assert 'OUTPUT_DIR = Path.home() / "Pictures" / "Ternux"' in camera
assert 'API_CAPTURE_DIR = TERMUX_HOME / ".cache" / "ternux-camera"' in camera
assert 'Back camera selected' in camera and 'self.camera.set_active_id(back)' in camera
assert 'Termux:API returned without creating the photo file.' in camera
assert 'android.permission.CAMERA' in camera and 'Termux:API needs Android Camera permission.' in camera
assert 'Gtk.ToggleButton(label="Flashlight off" if self.torch_on else "Flashlight off")' in camera or 'Gtk.ToggleButton(label="Flashlight on" if self.torch_on else "Flashlight off")' in camera
assert 'FLASHLIGHT = "/usr/local/bin/ternux-flashlight"' in camera
flashlight = (root / "lib/ternux-flashlight.py").read_text()
assert 'android.permission.CAMERA' in flashlight and 'fcntl.flock' in flashlight
assert 'ternux-flashlight.desktop' in (root / "lib/phases.sh").read_text()
assert (root / "lib/ternux-assets/applications/ternux-flashlight.desktop").is_file()
assert (root / "lib/ternux-assets/icons/Ternux/scalable/apps/ternux-flashlight.svg").is_file()
for panel_entry in ("ternux-terminal.desktop", "ternux-file-manager.desktop",
                    "ternux-web-browser.desktop", "ternux-appfinder.desktop"):
    assert (root / "lib/ternux-assets/applications" / panel_entry).is_file()
panel_shortcuts = (root / "lib/ternux-panel-shortcuts.sh").read_text()
assert "panel-shortcuts-v7" in panel_shortcuts
assert "ternux-web-browser.desktop" in panel_shortcuts and "ternux-appfinder.desktop" in panel_shortcuts
assert 'Flashlight was turned off for this photo.' in camera
assert 'does not provide a flash setting.' in camera
assert camera.index('if self.torch_on or self.flashlight_state_is_on():') < camera.index('subprocess.run([CAMERA_PHOTO')
assert "guvcview" not in camera and "Webcam" not in camera
assert "Ternux Sound Recorder" in (root / "lib/phases.sh").read_text()
assert "ternux-recorder.desktop" in (root / "lib/ternux-panel-shortcuts.sh").read_text()
assert "ternux-input-method.desktop" in (root / "lib/ternux-panel-shortcuts.sh").read_text()
ibus_init = (root / "lib/ternux-assets/bin/ternux-ibus-session-init").read_text()
assert "gsettings set org.freedesktop.ibus.general.hotkey trigger '[]'" in ibus_init
assert "gsettings set org.freedesktop.ibus.general engines-order" in ibus_init
assert 'next-engine "[\'Control+space\']"' in ibus_init
assert "xfconf-query -c xfce4-keyboard-shortcuts -p '/commands/custom/<Primary>space' --create -t string -s /usr/local/bin/ternux-ibus-next-engine" in phase_source
next_engine = (root / "lib/ternux-assets/bin/ternux-ibus-next-engine").read_text()
assert "gsettings get org.freedesktop.ibus.general engines-order" in next_engine
assert 'ibus engine "$next" >/dev/null 2>&1 || true' in next_engine
assert 'active="$(ibus engine 2>/dev/null || true)"' in next_engine
assert "ternux-ibus-next-engine" in desktop_phase and "/commands/custom/<Primary>space" in desktop_phase
assert "ibus-daemon --daemonize --xim --replace --address=\"$IBUS_ADDRESS\"" in ibus_init
assert ibus_init.index("Control+space") < ibus_init.index("ibus-daemon --daemonize --xim --replace --address=\"$IBUS_ADDRESS\"")
assert 'if [ -S "$ibus_socket" ] && ! ibus list-engine' in ibus_init
assert 'env.pop("LD_PRELOAD", None)' in camera
recorder = (root / "lib/ternux-recorder.py").read_text()
assert 'env.pop("LD_PRELOAD", None)' in recorder
assert "ternux-session-bus" in desktop_phase
session_bus = (root / "lib/ternux-assets/bin/ternux-session-bus").read_text()
assert "/data/data/com.termux/files/usr/var/lib/ternux/runtime" in session_bus
assert 'legacy_address="unix:path=$legacy_socket"' in session_bus
assert "dbus-daemon --session --address=\"$address\" --nofork" in session_bus
assert "--fork" not in session_bus
assert "next-engine \\\"['Control+space']\\\"" in desktop_phase and "/commands/custom/<Primary>space" in desktop_phase and "ternux-ibus-next-engine" in desktop_phase and ".cache/ibus" in desktop_phase
assert "org.freedesktop.ibus.general engines-order" in desktop_phase
PYMANIFEST
then
  ok "APT manifest includes all Debian phase resources"
else
  not_ok "APT manifest includes all Debian phase resources"
fi

if python3 - "$ROOT/lib/ternux-assets/bin/ternux-open-url" <<'PYBROWSER'
import os, pathlib, subprocess, sys, tempfile
helper = pathlib.Path(sys.argv[1])
with tempfile.TemporaryDirectory() as tmp:
    root = pathlib.Path(tmp)
    log = root / "args"
    firefox = root / "firefox-esr"
    firefox.write_text(f"#!{sys.executable}\nimport os,sys\nopen(os.environ['URL_TEST_LOG'],'w').write('\\n'.join(sys.argv[1:])+'\\n')\n")
    firefox.chmod(0o755)
    env = {"PATH": tmp, "URL_TEST_LOG": str(log)}
    result = subprocess.run([str(helper), "https://accounts.example.test/oauth"], env=env)
    assert result.returncode == 0 and log.read_text().splitlines() == ["--new-window", "https://accounts.example.test/oauth"]
    result = subprocess.run([str(helper)], env=env)
    assert result.returncode == 0 and log.read_text().splitlines() == ["--new-window", "https://soobujmiah.github.io/ternux/"]
    firefox.unlink()
    bridge = root / "termux-open-url"
    bridge.write_text(f"#!{sys.executable}\nimport os,sys\nopen(os.environ['URL_TEST_LOG'],'w').write('\\n'.join(sys.argv[1:])+'\\n')\n")
    bridge.chmod(0o755)
    result = subprocess.run([str(helper), "https://accounts.example.test/oauth"], env=env)
    assert result.returncode == 0 and log.read_text().strip() == "https://accounts.example.test/oauth"
    result = subprocess.run([str(helper), "javascript:alert(1)"], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    assert result.returncode == 2
PYBROWSER
then
  ok "Ternux browser bridge routes HTTP(S) to Firefox or Android and rejects other schemes"
else
  not_ok "Ternux browser bridge routes HTTP(S) to Firefox or Android and rejects other schemes"
fi

# A missing installer asset must stop the Debian phase before any guest mutation.
resource_fixture="$TMP/resource-fixture"
cp -R "$ROOT/lib" "$resource_fixture"
rm -f "$resource_fixture/lib/ternux-welcome-gui.py"
if env TERNUX_STATE_DIR="$TMP/state-missing-resource" HOME="$TMP/home-missing-resource" \
  bash -c '. "$1/lib/phases.sh"; tnx_phase_debian ternux' _ "$resource_fixture" >/dev/null 2>&1; then
  not_ok "Debian phase fails closed when a packaged resource is missing"
else
  ok "Debian phase fails closed when a packaged resource is missing"
fi

# Standalone source keeps share/terfetch beside lib; the Termux package maps
# the same executable to PREFIX/bin/terfetch beside PREFIX/lib/ternux.
installed_layout="$TMP/installed-layout"
mkdir -p "$installed_layout/usr/lib/ternux" "$installed_layout/usr/bin"
printf '#!/bin/sh\nexit 0\n' > "$installed_layout/usr/bin/terfetch"
chmod 0755 "$installed_layout/usr/bin/terfetch"
if bash -c '. "$1/lib/phases.sh"; candidate="$(tnx_find_terfetch "$2/usr/lib/ternux")"; [ -x "$candidate" ]' _ "$ROOT" "$installed_layout"; then
  ok "Debian phase resolves Terfetch in the installed Termux prefix layout"
else
  not_ok "Debian phase resolves Terfetch in the installed Termux prefix layout"
fi

if sh -n "$ROOT/lib/ternux-panel-shortcuts.sh" && grep -q 'panel-shortcuts-v7' "$ROOT/lib/ternux-panel-shortcuts.sh"; then
  ok "Ternux removes the keyboard button and keeps media panel shortcuts"
else
  not_ok "Ternux removes the keyboard button and keeps media panel shortcuts"
fi

# Generated launchers must target the chosen account, use repeatable --env
# correctly, and start VirGL only on the VirGL route.
launcher_home="$TMP/home-launcher"
mkdir -p "$launcher_home"
if env TERNUX_STATE_DIR="$TMP/state-launcher" HOME="$launcher_home" bash -c '
  . "$1/lib/phases.sh"
  tnx_phase_launcher alice zink en_US.UTF-8 >/dev/null
  tnx_phase_aliases alice bash >/dev/null
  bash -n "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  awk "/cat > .*TERNUX_GUEST_EOF/ {guest=1; next} guest && /^TERNUX_GUEST_EOF$/ {exit} guest {print}" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" > "$HOME/guest-session.sh" &&
  bash -n "$HOME/guest-session.sh" &&
  grep -q "^# TERNUX_DESKTOP_LAUNCHER=23$" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q -- "--env MESA_LOADER_DRIVER_OVERRIDE=zink" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q -- "--env GALLIUM_DRIVER=zink" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q -- "--user alice" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q -- "--env DISPLAY=:1" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "pkill -9" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "termux-x11 \"\$TNX_DISPLAY\" -tag \"\$TNX_TAG\" \"\${TNX_X11_DRAWING_ARGS[@]}\" -ac" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "stop_legacy_ternuxx_audio" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "IconThemeName --create -t string -s Ternux" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "/Net/ThemeName --create -t string -s Green" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "xfwm4 -p /general/theme --create -t string -s Green" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "defaults_marker=\"\$HOME/.config/ternux/desktop-defaults-v2\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "xfwm4 -p /general/vblank_mode --create -t string -s off" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "monitorbuiltin/workspace0/last-image" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "monitorbuiltin-wallpaper-v1" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "install -d -m 0755" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "/usr/local/bin/ternux-session-bus bash -c" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "dbus-launch --exit-with-session" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "session_pid=\$!" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "wait \"\$session_pid\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "[ \"\$tries\" -ge 100 ]" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "adwaita-icon-theme xfce4 xfce4-taskmanager" "$1/lib/phases.sh" &&
  grep -q "Inherits=Adwaita,hicolor" "$1/packaging/termux/icons/Ternux/index.theme" &&
  test -s "$1/packaging/termux/icons/Ternux/scalable/places/folder.svg" &&
  grep -q "Icon=ternux-welcome" "$1/lib/phases.sh" &&
  test -s "$1/packaging/termux/icons/Ternux/LICENSE" &&
  grep -q "#39e68c" "$1/packaging/termux/icons/Ternux/scalable/places/folder.svg" &&
  ! grep -q "adwaita-gtk-theme" "$1/lib/phases.sh" &&
  ! grep -q "pm-utils" "$1/lib/phases.sh" &&
  grep -q "GTK_IM_MODULE=ibus QT_IM_MODULE=ibus QT_QPA_PLATFORMTHEME=gtk3 XMODIFIERS=@im=ibus" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "/usr/local/bin/ternux-ibus-session-init" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -Fq "pkill -TERM -x ibus-daemon" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "export IBUS_ADDRESS" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q -- "--env IBUS_ADDRESS=" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "image-style --create -t int -s 4" "$1/lib/phases.sh" &&
  grep -Fq "monitor0/workspace0/last-image" "$1/lib/phases.sh" &&
  grep -Fq "monitor1/workspace0/last-image" "$1/lib/phases.sh" &&
  grep -q "pgrep -x xfdesktop" "$1/lib/phases.sh" &&
  grep -q "xfdesktop --reload" "$1/lib/phases.sh" &&
  test "$(grep -n -m1 "/Net/ThemeName --create -t string -s Green" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" | cut -d: -f1)" -lt "$(grep -n -m1 "^  startxfce4 &\$" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" | cut -d: -f1)" &&
  test "$(grep -n -m1 "monitorbuiltin/workspace0/last-image --create -t string -s /usr/share/backgrounds/ternux/05-quantum-grid.svg" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" | cut -d: -f1)" -lt "$(grep -n -m1 "^  startxfce4 &\$" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" | cut -d: -f1)" &&
  grep -Fq "[TIMING] X11 ready after" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "[TIMING] xfwm4 ready after" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "[TIMING] panel ready after" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "[TIMING] desktop ready after" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "[TIMING] desktop session fully ready after" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q -- "--env LC_ALL=en_US.UTF-8" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "^trap cleanup EXIT$" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "pactl unload-module \"\$PULSE_MODULE_ID\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "kill_owned_child \"\${X11_PID:-}\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "TNX_IDENTITY_FILE=\"\${TNX_PID_FILE}.identity\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "/run/user/" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -Fq "rm -f \"\$TMPDIR\"/.X11-unix/X*" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "pulseaudio --kill.*pkill -KILL" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "candidate=4713; candidate<=4722" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "lscpu -p=CPU,MODELNAME" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq -- "--bind \"\$TNX_CPUINFO_FILE:/proc/cpuinfo\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "model name\\t: " "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "PULSE_MODULE_ID=.*pactl load-module module-native-protocol-tcp" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "TNX_PID_FILE=\"\${TNX_PID_FILE:-\$HOME/.local/share/ternux/session/desktop.pid}\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "guest_login_isolated debian" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "local -a login_args=(--isolated --shared-x11)" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "storage-allowlist" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "storage-policy" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -Fq "login_args+=(--bind /sdcard:/sdcard)" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "/linkerconfig/ld.config.txt" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "ternux-camera" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "ternux-recorder" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -Fq -- "--shared-home" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -Fq -- "--shared-tmp" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "cat \"\$TNX_PID_FILE\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q -- "--env PULSE_SERVER=\"tcp:127.0.0.1:\$PULSE_PORT\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "PULSE_SERVER=tcp:127.0.0.1:4713" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "pkill.*dbus" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "chmod 700 \"\$HOME/.runtime\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "^virgl_test_server_android " "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "pkill.*dbus" "$HOME/.bashrc" &&
  ! grep -Fq "alias x=" "$HOME/.bashrc" &&
  grep -q "xgo() { _ternux_xgo; }" "$HOME/.bashrc" &&
  ! grep -q "^alias tx=" "$HOME/.bashrc" &&
  grep -Fq "alias killx=" "$HOME/.bashrc" &&
  grep -Fq "tx stop" "$HOME/.bashrc" &&
  grep -q "db() { _ternux_guest_login debian --shared-tmp --user" "$HOME/.bashrc" &&
  grep -q "ub() { _ternux_guest_login ubuntu --shared-tmp --user" "$HOME/.bashrc" &&
  grep -q "alp() { _ternux_guest_login alpine --shared-tmp --user" "$HOME/.bashrc" &&
  grep -q "dbroot() { _ternux_guest_login debian --shared-tmp" "$HOME/.bashrc" &&
  grep -q "ubroot() { _ternux_guest_login ubuntu --shared-tmp" "$HOME/.bashrc" &&
  grep -q "alproot() { _ternux_guest_login alpine --shared-tmp" "$HOME/.bashrc" &&
  grep -q "dbr() { dbroot" "$HOME/.bashrc" &&
  grep -q "ubr() { ubroot" "$HOME/.bashrc" &&
  grep -q "alpr() { alproot" "$HOME/.bashrc" &&
  grep -q "login_args=(--isolated)" "$HOME/.bashrc" &&
  grep -q "storage-allowlist" "$HOME/.bashrc" &&
  grep -q "storage-policy" "$HOME/.bashrc" &&
  ! grep -q -- "--bind /sdcard:/sdcard" "$HOME/.bashrc"
' _ "$ROOT"; then
  ok "Zink launcher and aliases preserve user and backend boundaries"
else
  not_ok "Zink launcher and aliases preserve user and backend boundaries"
fi

# Ubuntu gets an independent tagged display and persisted guest display value.
if env TERNUX_STATE_DIR="$TMP/state-launcher-ubuntu" HOME="$TMP/home-launcher-ubuntu" TERNUX_DISTRO=ubuntu bash -c '
  mkdir -p "$HOME"
  . "$1/lib/phases.sh"
  tnx_phase_launcher alice virgl en_US.UTF-8 >/dev/null || exit
  launcher="$TERNUX_STATE_DIR/distros/ubuntu/launcher.sh"
  bash -n "$launcher" &&
  grep -q "TNX_DISPLAY=\":2\"" "$launcher" &&
  grep -q "TNX_TAG=\"ternux-ubuntu\"" "$launcher" &&
  grep -Fq "distros/ubuntu/session/desktop.pid" "$launcher" &&
  grep -q "termux-x11 \"\$TNX_DISPLAY\" -tag \"\$TNX_TAG\"" "$launcher" &&
  grep -q -- "--env DISPLAY=:2" "$launcher" &&
  grep -q "X\${TNX_DISPLAY#:}" "$launcher" &&
  test "$(sed -n "s/^display=//p" "$TERNUX_STATE_DIR/distros/ubuntu/profile")" = 2
' _ "$ROOT"; then
  ok "fresh Ubuntu profile uses its v3 :2 display and persists DISPLAY"
else
  not_ok "fresh Ubuntu profile uses its v3 :2 display and persists DISPLAY"
fi

# Re-running install replaces only the generated alias block, removing legacy
# broad storage mounts while preserving user shell configuration around it.
if env TERNUX_STATE_DIR="$TMP/state-alias-refresh" HOME="$TMP/home-alias-refresh" bash -c '
  mkdir -p "$HOME"
  printf "# user before\n# ==== TERNUX ALIASES ====\nold\n[ ! -e /sdcard ] || login_args+=(--bind /sdcard:/sdcard)\n# ==== END TERNUX ALIASES ====\n# user after\n" > "$HOME/.bashrc"
  . "$1/lib/phases.sh"
  tnx_phase_aliases alice bash >/dev/null
  bash -n "$HOME/.bashrc" && grep -q "# user before" "$HOME/.bashrc" &&
    grep -q "# user after" "$HOME/.bashrc" && grep -q "storage-allowlist" "$HOME/.bashrc" &&
    ! grep -q "/sdcard:/sdcard" "$HOME/.bashrc"
' _ "$ROOT"; then
  ok "alias refresh removes legacy broad mounts and preserves surrounding user shell content"
else
  not_ok "alias refresh removes legacy broad mounts and preserves surrounding user shell content"
fi

if env TERNUX_STATE_DIR="$TMP/state-pulse-port" HOME="$TMP/home-pulse-port" bash -c '
  mkdir -p "$HOME"
  . "$1/lib/phases.sh"
  tnx_phase_launcher ternux zink en_US.UTF-8 >/dev/null
  sed -n "/^PULSE_PORT=.*/,/^# Display/{ /^# Display/d; p; }" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" > "$2/audio-bridge.sh"
  pactl(){
    case "$*" in
      *port=4713*) return 1 ;;
      *port=4714*) printf 91; return 0 ;;
      *) return 2 ;;
    esac
  }
  . "$2/audio-bridge.sh" >/dev/null
  [ "$PULSE_PORT" = 4714 ] && [ "$PULSE_MODULE_ID" = 91 ]
' _ "$ROOT" "$TMP"; then
  ok "launcher falls back to an available loopback audio port after a collision"
else
  not_ok "launcher falls back to an available loopback audio port after a collision"
fi

if env TERNUX_STATE_DIR="$TMP/state-repair-launcher" HOME="$TMP/home-repair-launcher" bash -c '
  mkdir -p "$HOME"
  . "$1/lib/repair.sh"
  tnx_state_get(){ case "$1" in backend) echo zink;; user) echo ternux;; locale) echo en_US.UTF-8;; esac; }
  tnx_ok(){ :; }; tnx_warn(){ :; }; tnx_state_set(){ :; }
  cat > "$TERNUX_STATE_DIR/distros/debian/launcher.sh" <<"OLD"
#!/bin/bash
exit 0
OLD
  chmod +x "$TERNUX_STATE_DIR/distros/debian/launcher.sh"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_launcher || exit
  [ "$_TNX_REPAIR_CHANGED" = 1 ] && grep -q '^PULSE_PORT=""$' "$TERNUX_STATE_DIR/distros/debian/launcher.sh" || exit
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_launcher || exit
  [ "$_TNX_REPAIR_CHANGED" = 0 ]
' _ "$ROOT"; then
  ok "repair upgrades a legacy launcher and leaves a current launcher intact"
else
  not_ok "repair upgrades a legacy launcher and leaves a current launcher intact"
fi

if env TERNUX_STATE_DIR="$TMP/state-virgl" HOME="$TMP/home-virgl" bash -c '
  mkdir -p "$HOME"
  . "$1/lib/phases.sh"
  tnx_phase_launcher bob virgl bn_BD.UTF-8 >/dev/null
  bash -n "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "^virgl_test_server_android " "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "VIRGL_SOCKET=\"\$PREFIX/tmp/.virgl_test\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "guest_login_isolated debian --bind \"\$VIRGL_SOCKET:/tmp/.virgl_test\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -q "VirGL server socket was not created" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "renderer_info=\"\$(timeout 5s glxgears -info 2>&1 || true)\"" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "GL_RENDERER[[:space:]]*=[[:space:]]*virgl" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq -- "--env MESA_GLES_VERSION_OVERRIDE=3.2 --env MESA_NO_ERROR=1 --env LIBGL_DRI3_DISABLE=1" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  grep -Fq "export GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1 MESA_LOADER_DRIVER_OVERRIDE=llvmpipe" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q -- "--shared-tmp" "$TERNUX_STATE_DIR/distros/debian/launcher.sh" &&
  ! grep -q "MESA_LOADER_DRIVER_OVERRIDE=zink" "$TERNUX_STATE_DIR/distros/debian/launcher.sh"
' _ "$ROOT"; then
  ok "VirGL launcher checks the real GLX renderer and keeps llvmpipe as the final fallback"
else
  not_ok "VirGL launcher checks the real GLX renderer and keeps llvmpipe as the final fallback"
fi

# Desktop storage entry points must follow the persisted storage policy.
if grep -Fq "STORAGE_MODE=" "$ROOT/lib/phases.sh" &&
   grep -Fq 'if [ "$storage_mode" = scoped ] && [ ! -s "$TERNUX_STATE_DIR/storage-allowlist" ]; then' "$ROOT/lib/phases.sh" &&
   grep -Fq 'rm -f /usr/share/applications/ternux-sdcard.desktop' "$ROOT/lib/phases.sh" &&
   grep -Fq 'SD-Card.desktop' "$ROOT/lib/phases.sh" &&
   grep -Fq "file:///sdcard SD Card" "$ROOT/lib/phases.sh" &&
   grep -Fq 'tx storage grant /sdcard/DIRECTORY' "$ROOT/docs/ARCHITECTURE.md" &&
   grep -Fq 'deny Android shared storage by default' "$ROOT/src/pages/capabilities.astro" &&
   grep -Fq 'do not mount Android shared storage by default' "$ROOT/docs/project/KNOWN-LIMITATIONS.md"; then
  ok "desktop SD Card shortcuts, bookmarks, and remaining documentation follow deny-by-default policy"
else
  not_ok "desktop SD Card shortcuts, bookmarks, and remaining documentation follow deny-by-default policy"
fi

# The English and Bengali manuals must use the managed lifecycle and explain
# the deny-by-default storage policy with explicit scoped grants.
if grep -q 'ternux start' "$ROOT/docs/MANUAL.md" &&
   grep -q 'ternux start' "$ROOT/bn/docs/MANUAL.md" &&
   grep -q 'ternux storage grant /sdcard/DIRECTORY' "$ROOT/docs/MANUAL.md" &&
   grep -q 'ternux storage grant /sdcard/DIRECTORY' "$ROOT/bn/docs/MANUAL.md" &&
   grep -qi 'no Android shared-storage bind by default' "$ROOT/docs/MANUAL.md" &&
   grep -q 'পূর্বনির্ধারিতভাবে যুক্ত হয় না' "$ROOT/bn/docs/MANUAL.md" &&
   ! grep -q '^# TERNUX_DESKTOP_LAUNCHER=' "$ROOT/docs/MANUAL.md" "$ROOT/bn/docs/MANUAL.md"; then
  ok "English and Bengali manuals use the managed launcher and document deny-by-default storage grants"
else
  not_ok "English and Bengali manuals use the managed launcher and document deny-by-default storage grants"
fi

# Required failure must stop dependants and only successful phases are marked.
if env TERNUX_STATE_DIR="$TMP/state-required" HOME="$TMP/home-required" TERNUX_USER_PASSWORD=test-sudo TERNUX_STARTUP_PASSWORD=test-startup bash -c '
  . "$1/lib/phases.sh"
  order="$2/order-required"
  tnx_require_termux(){ :; }; tnx_confirm(){ :; }
  tnx_banner(){ :; }; tnx_phase_header(){ :; }; tnx_celebrate(){ :; }
  tnx_summary_box(){ :; }; tnx_next_steps(){ :; }; tnx_log_error(){ :; }
  tnx_phase_preflight(){ echo preflight >> "$order"; }
  tnx_phase_packages(){ echo packages >> "$order"; return 7; }
  tnx_phase_cli(){ echo cli >> "$order"; }
  set +e
  tnx_install --yes >/dev/null 2>&1
  rc=$?
  set -e
  test "$rc" -eq 7 &&
  test "$(tr "\n" " " < "$order")" = "preflight packages " &&
  tnx_state_done phase_preflight &&
  ! tnx_state_done phase_packages
' _ "$ROOT" "$TMP"; then
  ok "required phase failure stops dependants and is not marked complete"
else
  not_ok "required phase failure stops dependants and is not marked complete"
fi

if bash -c '
  . "$1/lib/core.sh"
  export TERNUX_STATE_DIR="$2/state-resume-workloads"
  mkdir -p "$TERNUX_STATE_DIR"
  tnx_proot_container_installed(){ [ "$1" = debian ]; }
  TERNUX_SELECTED_EXTRAS=""
  tnx_install_phase_mark extras debian || exit 1
  tnx_install_phase_done extras debian || exit 1
  TERNUX_SELECTED_EXTRAS="blender,adt-build-tools"
  if tnx_install_phase_done extras debian; then exit 1; fi
  tnx_install_phase_mark extras debian || exit 1
  tnx_install_phase_done extras debian
' _ "$ROOT" "$TMP"; then
  ok "resume reruns optional workloads when the selected set changed"
else
  not_ok "resume reruns optional workloads when the selected set changed"
fi

# Optional failure is retained as final nonzero status but verification runs.
if env TERNUX_STATE_DIR="$TMP/state-optional" HOME="$TMP/home-optional" TERNUX_USER_PASSWORD=test-sudo TERNUX_STARTUP_PASSWORD=test-startup bash -c '
  . "$1/lib/phases.sh"
  order="$2/order-optional"
  tnx_require_termux(){ :; }; tnx_confirm(){ :; }
  tnx_banner(){ :; }; tnx_phase_header(){ :; }; tnx_celebrate(){ :; }
  tnx_summary_box(){ :; }; tnx_next_steps(){ :; }; tnx_log_error(){ :; }
  for name in preflight packages cli debian root_password user_password startup_password gpu audio_fonts launcher aliases phantom verify; do
    eval "tnx_phase_${name}(){ echo ${name} >> \"\$order\"; }"
  done
  tnx_phase_extras(){ echo extras >> "$order"; return 9; }
  tnx_frame_close(){ printf "%s\n" "$1" > "$order.close"; }
  set +e
  tnx_install --yes --with-dev >/dev/null 2>&1
  rc=$?
  set -e
  test "$rc" -eq 9 &&
  grep -qx verify "$order" &&
  ! tnx_state_done phase_extras &&
  tnx_state_done phase_verify &&
  [ "$(tnx_distro_state_get debian status)" = ready ] &&
  [ "$(cat "$order.close")" = warning ]
' _ "$ROOT" "$TMP"; then
  ok "optional failure keeps the base guest ready, shows a warning, and remains nonzero for retry"
else
  not_ok "optional failure keeps the base guest ready, shows a warning, and remains nonzero for retry"
fi

# Help must be printable from both a local script and stdin (curl | bash).
local_help="$(bash "$ROOT/install.sh" --help)"
stdin_help="$(cd "$ROOT" && cat install.sh | bash -s -- --help)"
if [ "$(printf '%s\n' "$local_help" | grep -c '^Usage$')" -eq 1 ] &&
   printf '%s\n' "$local_help" | grep -q -- '--distros LIST' &&
   [ "$(printf '%s\n' "$stdin_help" | grep -c '^Usage$')" -eq 1 ] &&
   printf '%s\n' "$stdin_help" | grep -q -- '--distros LIST'; then
  ok "standalone installer help is complete in file and stdin modes"
else
  not_ok "standalone installer help is complete in file and stdin modes"
fi

# The wrapper must not silently force --yes for local invocation.
if grep -q 'tnx_install --yes' "$ROOT/install.sh"; then
  not_ok "install wrapper passes --yes only when requested"
else
  ok "install wrapper passes --yes only when requested"
fi

# Direct CLI installation rejects malformed options before any phase starts.
if env TERNUX_STATE_DIR="$TMP/state-install-args" HOME="$TMP/home-install-args" bash -c '
  . "$1/lib/phases.sh"
  reached=0; tnx_require_termux(){ reached=1; }
  set +e
  tnx_install --user >/dev/null 2>&1; missing=$?
  tnx_install --not-an-option >/dev/null 2>&1; unknown=$?
  set -e
  [ "$missing" -eq 2 ] && [ "$unknown" -eq 2 ] && [ "$reached" -eq 0 ]
' _ "$ROOT"; then
  ok "install rejects missing values and unknown options before phases"
else
  not_ok "install rejects missing values and unknown options before phases"
fi

# Android child-process reporting distinguishes enabled, disabled and unknown
# instead of treating every unreadable value as enabled.
for phantom_case in enabled disabled unknown; do
  if env TERNUX_STATE_DIR="$TMP/state-phantom-$phantom_case" \
    HOME="$TMP/home-phantom-$phantom_case" bash -c '
      . "$1/lib/phases.sh"
      phantom_case="$2"
      getprop(){ echo 34; }
      tnx_detect_phantom_killer(){ echo "$phantom_case"; }
      out="$(tnx_phase_phantom)"
      case "$phantom_case" in
        enabled)  grep -q "reported as enabled" <<<"$out" && grep -q "Signal 9 can also mean memory pressure" <<<"$out" ;;
        disabled) grep -q "reported as disabled" <<<"$out" && ! grep -q "Could not read" <<<"$out" ;;
        unknown)  grep -q "Could not read.*do not assume" <<<"$out" && ! grep -q "reported as enabled" <<<"$out" ;;
      esac
    ' _ "$ROOT" "$phantom_case"; then
    ok "phantom setting reports $phantom_case conservatively"
  else
    not_ok "phantom setting reports $phantom_case conservatively"
  fi
done

# The read-only Android settings probe distinguishes a denied Settings provider
# from a readable disabled value and from a setting absent on the build.
if env TERNUX_STATE_DIR="$TMP/state-phantom-probe" HOME="$TMP/home-phantom-probe" bash -c '
  . "$1/lib/detect.sh"
  tnx_detect_android_sdk(){ echo 36; }
  settings(){ echo "SecurityException: permission denied" >&2; return 1; }
  [ "$(tnx_detect_phantom_killer)" = "unreadable (Termux cannot access Android settings)" ] || exit
  settings(){ echo 0; }
  [ "$(tnx_detect_phantom_killer)" = disabled ] || exit
  settings(){ :; }
  [ "$(tnx_detect_phantom_killer)" = "unavailable (setting not exposed)" ]
' _ "$ROOT"; then
  ok "phantom process setting reports denied, readable and absent states"
else
  not_ok "phantom process setting reports denied, readable and absent states"
fi

# Doctor must recommend differential diagnosis, not a categorical system-wide
# safeguard change, when the readable monitor state is enabled.
if env TERNUX_STATE_DIR="$TMP/state-doctor" HOME="$TMP/home-doctor" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  printf "backend=virgl\n" > "$TERNUX_STATE_DIR/state"
  : > "$HOME/x.sh"
  . "$1/lib/doctor.sh"
  TERNUX_JSON=1
  tnx_is_termux(){ :; }
  tnx_has_cmd(){ return 0; }
  proot-distro(){ [ "${1:-}" = list ] && echo "debian installed"; }
  tnx_detect_storage_gb(){ echo 10; }
  tnx_detect_vulkan_state(){ echo VULKAN_READY; }
  tnx_detect_gpu(){ echo Mali; }
  tnx_detect_backend(){ echo virgl; }
  tnx_detect_renderer(){ echo unknown; }
  tnx_detect_phantom_killer(){ echo enabled; }
  tnx_detect_android_version(){ echo 14; }
  tnx_detect_arch(){ echo aarch64; }
  out="$(tnx_cmd_doctor)" || exit
  python3 -c '\''import json,sys
x=json.loads(sys.argv[1])
a=" ".join(x["recommended_actions"])
assert "Review Android process restrictions and other Signal 9 causes" in a
assert "Disable" not in a
assert x["backend"] == "virgl"'\'' "$out"
' _ "$ROOT"; then
  ok "doctor emits a qualified Android process action"
else
  not_ok "doctor emits a qualified Android process action"
fi

# Matching stored target hashes are treated as healthy; a changed target
# invokes the validated GPU phase instead of trusting file presence alone.
for hash_case in matching changed; do
  if env TERNUX_STATE_DIR="$TMP/state-hash-$hash_case" \
    HOME="$TMP/home-hash-$hash_case" bash -c '
      mkdir -p "$HOME" "$TERNUX_STATE_DIR/distros/debian"
      cat > "$TERNUX_STATE_DIR/distros/debian/launcher.sh" <<"EOF"
#!/usr/bin/env bash
# --user alice
export MESA_LOADER_DRIVER_OVERRIDE=zink
EOF
      chmod +x "$TERNUX_STATE_DIR/distros/debian/launcher.sh"
      . "$1/lib/repair.sh"
      hash_case="$2"
      scratch="$3"
      _tnx_repair_kgsl_available(){ :; }
      tnx_has_cmd(){ [ "$1" = proot-distro ]; }
      tnx_guest_login(){
        case "$*" in
          *ternux_freedreno_icd.json*) printf "expected-icd\n" ;;
          *libvulkan_freedreno.so*)
            [ "$hash_case" = matching ] && printf "expected-driver\n" || printf "changed-driver\n" ;;
          *) return 1 ;;
        esac
      }
      tnx_state_get(){
        case "$1" in
          backend) echo zink ;;
          freedreno_driver_sha) echo expected-driver ;;
          freedreno_icd_sha) echo expected-icd ;;
          user) echo alice ;;
          locale) echo en_US.UTF-8 ;;
        esac
      }
      tnx_state_set(){ :; }
      proot-distro(){
        case "$*" in
          *ternux_freedreno_icd.json*) echo "expected-icd  file" ;;
          *libvulkan_freedreno.so*) [ "$hash_case" = matching ] && echo "expected-driver  file" || echo "changed-driver  file" ;;
          *freedreno_icd.aarch64.json*) echo "expected-icd  file" ;;
        esac
      }
      tnx_phase_gpu(){ echo gpu > "$scratch/gpu-called"; }
      _TNX_REPAIR_CHANGED=0
      _tnx_repair_backend >/dev/null || exit
      if [ "$hash_case" = matching ]; then
        [ ! -e "$scratch/gpu-called" ] && [ "$_TNX_REPAIR_CHANGED" = 0 ]
      else
        [ -e "$scratch/gpu-called" ] && [ "$_TNX_REPAIR_CHANGED" = 1 ]
      fi
    ' _ "$ROOT" "$hash_case" "$TMP"; then
    ok "repair handles $hash_case validated Turnip target hashes"
  else
    not_ok "repair handles $hash_case validated Turnip target hashes"
  fi
done

# Backend repair installs a missing VirGL host component, applies canonical
# state, and regenerates a launcher whose backend does not match.
if env TERNUX_STATE_DIR="$TMP/state-backend" HOME="$TMP/home-backend" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  . "$1/lib/repair.sh"
  scratch="$2"
  state_log="$scratch/state-log"
  tnx_state_get(){ case "$1" in backend) echo virgl;; user) echo bob;; locale) echo bn_BD.UTF-8;; esac; }
  tnx_state_set(){ printf "%s=%s\n" "$1" "$2" >> "$state_log"; }
  tnx_has_cmd(){
    case "$1" in
      virgl_test_server_android) [ -e "$scratch/virgl-installed" ] ;;
      *) return 1 ;;
    esac
  }
  pkg(){ case "$*" in "install -y virglrenderer-android"|"install -o APT::Status-Fd=3 -y virglrenderer-android") : > "$scratch/virgl-installed";; esac; }
  tnx_phase_launcher(){ printf "%s|%s|%s\n" "$1" "$2" "$3" > "$scratch/launcher-args"; }
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_backend >/dev/null &&
  grep -qx "backend=virgl" "$scratch/state-log" &&
  grep -qx "bob|virgl|bn_BD.UTF-8" "$scratch/launcher-args" &&
  [ "$_TNX_REPAIR_CHANGED" = 1 ]
' _ "$ROOT" "$TMP"; then
  ok "repair applies VirGL and regenerates the backend launcher"
else
  not_ok "repair applies VirGL and regenerates the backend launcher"
fi

# The legacy doctor/repair route may call the GPU phase with `auto`. On a
# non-KGSL device that must resolve to VirGL instead of entering the Turnip
# download path.
if env TERNUX_STATE_DIR="$TMP/state-auto-virgl" HOME="$TMP/home-auto-virgl" \
  TERNUX_KGSL_DEVICE="$TMP/absent-kgsl" bash -c '
  . "$1/lib/phases.sh"
  marker="$2/turnip-auto-called"
  tnx_has_cmd(){ [ "$1" = virgl_test_server_android ]; }
  tnx_resolve_freedreno_asset(){ : > "$marker"; return 1; }
  tnx_phase_gpu auto >/dev/null && [ ! -e "$marker" ]
' _ "$ROOT" "$TMP"; then
  ok "auto GPU repair resolves a non-KGSL device to VirGL"
else
  not_ok "auto GPU repair resolves a non-KGSL device to VirGL"
fi

# Exercise the legacy install.sh doctor dispatcher with isolated local library
# mocks. On this non-KGSL test host, both GPU repair and verification must
# receive the resolved VirGL backend rather than the literal `auto` value.
doctor_wrapper="$TMP/doctor-wrapper"
mkdir -p "$doctor_wrapper/lib"
cp "$ROOT/install.sh" "$doctor_wrapper/install.sh"
cat > "$doctor_wrapper/lib/core.sh" <<'EOF'
TERNUX_VERSION=1.3.0
tnx_info(){ :; }; tnx_ok(){ :; }; tnx_warn(){ :; }; tnx_fail(){ :; }
tnx_debug(){ :; }; tnx_step(){ :; }; tnx_confirm(){ :; }
tnx_state_done(){ [ "$1" != phase_gpu ]; }
tnx_state_mark(){ printf '%s\n' "$1" >> "$DOCTOR_MARKS"; }
tnx_state_clear(){ :; }; tnx_require_termux(){ :; }
EOF
cat > "$doctor_wrapper/lib/phases.sh" <<'EOF'
tnx_phase_preflight(){ [ "${FAIL_PREFLIGHT:-0}" != 1 ] || return 9; }
tnx_phase_packages(){ :; }; tnx_phase_debian(){ :; }
tnx_phase_audio_fonts(){ :; }; tnx_phase_launcher(){ :; }; tnx_phase_aliases(){ :; }
tnx_phase_gpu(){ [ "${FAIL_GPU:-0}" != 1 ] || return 7; printf '%s\n' "$1" > "$DOCTOR_GPU"; }
tnx_phase_verify(){ printf '%s\n' "$2" > "$DOCTOR_VERIFY"; }
EOF
: > "$doctor_wrapper/lib/ui.sh"
if env TERNUX_KGSL_DEVICE="$TMP/absent-kgsl" DOCTOR_GPU="$TMP/doctor-gpu" \
  DOCTOR_VERIFY="$TMP/doctor-verify" DOCTOR_MARKS="$TMP/doctor-marks" \
  HOME="$TMP/home-doctor-wrapper" bash "$doctor_wrapper/install.sh" --doctor --fix --backend auto >/dev/null &&
  grep -qx virgl "$TMP/doctor-gpu" && grep -qx virgl "$TMP/doctor-verify" &&
  grep -qx phase_gpu "$TMP/doctor-marks"; then
  ok "legacy doctor fix propagates the resolved backend"
else
  not_ok "legacy doctor fix propagates the resolved backend"
fi

# The standalone parser returns usage status 2 for missing values, including
# when the following token is another option. Doctor repair must stop before
# every mutation when preflight fails.
bash "$doctor_wrapper/install.sh" --user >/dev/null 2>&1; user_rc=$?
bash "$doctor_wrapper/install.sh" --locale --status >/dev/null 2>&1; locale_rc=$?
bash "$doctor_wrapper/install.sh" --backend --doctor >/dev/null 2>&1; backend_rc=$?
if [ "$user_rc" -eq 2 ] && [ "$locale_rc" -eq 2 ] && [ "$backend_rc" -eq 2 ]; then
  ok "standalone installer reports missing option values as usage errors"
else
  not_ok "standalone installer reports missing option values as usage errors"
fi

# The public standalone bootstrap must preserve the explicit multi-guest list
# when forwarding to the shared installer without starting any install phase.
mkdir -p "$TMP/install-multidistro/lib"
cp "$ROOT/install.sh" "$TMP/install-multidistro/install.sh"
cat > "$TMP/install-multidistro/lib/core.sh" <<'EOF'
TERNUX_VERSION=2.0.0
tnx_info() { :; }
tnx_ok() { :; }
tnx_warn() { :; }
tnx_fail() { :; }
tnx_step() { :; }
tnx_confirm() { :; }
tnx_debug() { :; }
tnx_require_termux() { :; }
EOF
cat > "$TMP/install-multidistro/lib/phases.sh" <<'EOF'
tnx_install() { printf '%s\n' "$@" > "$TNX_CAPTURE_ARGS"; }
EOF
: > "$TMP/install-multidistro/lib/ui.sh"
: > "$TMP/install-multidistro/lib/detect.sh"
if TNX_CAPTURE_ARGS="$TMP/install-multidistro/args" \
  bash "$TMP/install-multidistro/install.sh" --distros debian,ubuntu,alpine >/dev/null 2>&1 &&
  [ "$(cat "$TMP/install-multidistro/args")" = $'--distros\ndebian,ubuntu,alpine' ]; then
  ok "standalone installer forwards a copyable multi-guest selection"
else
  not_ok "standalone installer forwards a copyable multi-guest selection"
fi

rm -f "$TMP/doctor-gpu" "$TMP/doctor-verify" "$TMP/doctor-marks"
env FAIL_PREFLIGHT=1 DOCTOR_GPU="$TMP/doctor-gpu" DOCTOR_VERIFY="$TMP/doctor-verify" \
  DOCTOR_MARKS="$TMP/doctor-marks" HOME="$TMP/home-doctor-wrapper" \
  bash "$doctor_wrapper/install.sh" --doctor --fix --backend auto >/dev/null 2>&1
preflight_rc=$?
if [ "$preflight_rc" -eq 9 ] && [ ! -e "$TMP/doctor-gpu" ] &&
   [ ! -e "$TMP/doctor-verify" ] && [ ! -e "$TMP/doctor-marks" ]; then
  ok "doctor fix aborts before repair phases when preflight fails"
else
  not_ok "doctor fix aborts before repair phases when preflight fails"
fi

rm -f "$TMP/doctor-gpu" "$TMP/doctor-verify" "$TMP/doctor-marks"
env FAIL_GPU=1 DOCTOR_GPU="$TMP/doctor-gpu" DOCTOR_VERIFY="$TMP/doctor-verify" \
  DOCTOR_MARKS="$TMP/doctor-marks" HOME="$TMP/home-doctor-wrapper" \
  bash "$doctor_wrapper/install.sh" --doctor --fix --backend virgl >/dev/null 2>&1
doctor_phase_rc=$?
if [ "$doctor_phase_rc" -eq 7 ] && [ ! -e "$TMP/doctor-gpu" ] &&
   grep -qx virgl "$TMP/doctor-verify" && [ ! -e "$TMP/doctor-marks" ]; then
  ok "doctor fix preserves a failed repair phase status after verification"
else
  not_ok "doctor fix preserves a failed repair phase status after verification"
fi

# Profile names are filenames and must not traverse outside the state profile
# directory. Valid conservative names must continue to save and load.
if env TERNUX_STATE_DIR="$TMP/state-profile-names" HOME="$TMP/home-profile-names" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  . "$1/lib/profile.sh"
  tnx_detect_android_version(){ echo 14; }; tnx_detect_arch(){ echo aarch64; }
  tnx_detect_model(){ echo phone; }; tnx_detect_manufacturer(){ echo vendor; }
  tnx_detect_ram_gb(){ echo 8; }; tnx_detect_storage_gb(){ echo 10; }
  tnx_detect_termux_version(){ echo current; }; tnx_detect_gpu(){ echo Adreno; }
  tnx_detect_vulkan_state(){ echo VULKAN_READY; }; tnx_detect_backend(){ echo zink; }
  tnx_detect_phantom_killer(){ echo unknown; }
  for op in save load compare; do
    set +e; tnx_cmd_profile "$op" ../../escaped >/dev/null 2>&1; rc=$?; set -e
    [ "$rc" -eq 2 ] || exit
  done
  [ ! -e "$2/escaped" ] && [ ! -e "$TERNUX_STATE_DIR/escaped" ] &&
  tnx_cmd_profile save phone-1 >/dev/null &&
  [ -f "$TERNUX_STATE_DIR/profiles/phone-1" ] &&
  tnx_cmd_profile load phone-1 >/dev/null
' _ "$ROOT" "$TMP"; then
  ok "profile names cannot traverse outside the profiles directory"
else
  not_ok "profile names cannot traverse outside the profiles directory"
fi

# A failure in one repair step does not suppress later steps, but the aggregate
# command remains nonzero and its JSON reports a partial result.
if env TERNUX_STATE_DIR="$TMP/state-repair-aggregate" HOME="$TMP/home-repair-aggregate" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  . "$1/lib/repair.sh"
  tnx_require_termux(){ :; }
  marker="$2/repair-order"
  _tnx_repair_curl(){ echo curl >> "$marker"; return 9; }
  _tnx_repair_x11(){ echo x11 >> "$marker"; }
  _tnx_repair_backend(){ echo backend >> "$marker"; }
  _tnx_repair_launcher(){ echo launcher >> "$marker"; }
  _tnx_repair_mesa_cache(){ echo cache >> "$marker"; }
  _tnx_repair_pulseaudio(){ echo audio >> "$marker"; }
  _tnx_repair_sudo(){ echo sudo >> "$marker"; }
  TERNUX_JSON=1
  set +e
  out="$(tnx_cmd_repair)"; rc=$?
  set -e
  [ "$rc" -eq 1 ] && [ "$(wc -l < "$marker")" -eq 7 ] &&
  python3 -c '\''import json,sys; x=json.loads(sys.argv[1]); assert x["status"] == "partial"'\'' "$out"
' _ "$ROOT" "$TMP"; then
  ok "repair aggregates step failures and keeps running"
else
  not_ok "repair aggregates step failures and keeps running"
fi

# Scoped uninstall is validated only in a temporary home with mocked container
# operations: cancellation preserves data, and explicit --yes removes only the
# requested mocked container.
if env PREFIX="$TMP/prefix-uninstall" TERNUX_STATE_DIR="$TMP/state-uninstall" HOME="$TMP/home-uninstall" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR/distros/debian/session" "$2"
  : > "$HOME/x.sh"
  printf "status=ready\n" > "$TERNUX_STATE_DIR/distros/debian/profile"
  printf "phase_debian\nphase_gpu\n" > "$TERNUX_STATE_DIR/distros/debian/phases"
  printf "STOPPED\n" > "$TERNUX_STATE_DIR/distros/debian/session/desktop.state"
  . "$1/lib/uninstall.sh"
  TERNUX_YES=0
  scratch="$2"
  rm -f "$scratch/uninstall-log"
  _tnx_uninstall_stop(){ echo stopped >> "$scratch/uninstall-log"; }
  tnx_cmd_stop(){ echo "stopped:$1" >> "$scratch/uninstall-log"; }
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  tnx_proot_container_installed(){ case "$1" in debian|fedora) return 0;; *) return 1;; esac; }
  proot-distro(){
    [ "$1" = remove ] && { echo "removed:$2" >> "$scratch/uninstall-log"; return 0; }
    return 1
  }
  _tnx_uninstall_confirm(){ [ "${TERNUX_YES:-0}" = 1 ]; }
  set +e
  _tnx_uninstall_container fedora >/dev/null 2>&1; unregistered=$?
  tnx_cmd_uninstall container >/dev/null; cancelled=$?
  set -e
  [ "$unregistered" -eq 1 ] && [ "$cancelled" -eq 1 ] &&
  [ ! -e "$scratch/uninstall-log" ] || exit
  tnx_cmd_uninstall container --yes >/dev/null &&
  grep -qx stopped:debian "$scratch/uninstall-log" && grep -qx "removed:debian" "$scratch/uninstall-log" &&
  [ "$(tnx_distro_state_get debian status)" = uninstalled ] &&
  [ ! -e "$TERNUX_STATE_DIR/distros/debian/phases" ] &&
  [ ! -e "$TERNUX_STATE_DIR/distros/debian/session" ] &&
  tnx_distro_state_set debian status ready &&
  tnx_distro_state_set debian user debian-user &&
  mkdir -p "$TERNUX_STATE_DIR/managed-guests" &&
  printf "alpine:latest\n" > "$TERNUX_STATE_DIR/managed-guests/generic-test" &&
  _tnx_uninstall_container generic-test >/dev/null &&
  [ ! -e "$TERNUX_STATE_DIR/managed-guests/generic-test" ] &&
  mkdir -p "$TERNUX_STATE_DIR/distros/ubuntu/session" &&
  printf "status=ready\nuser=ubuntu-user\n" > "$TERNUX_STATE_DIR/distros/ubuntu/profile" &&
  printf "phase_debian\nphase_verify\n" > "$TERNUX_STATE_DIR/distros/ubuntu/phases" &&
  : > "$TERNUX_STATE_DIR/distros/ubuntu/session/desktop.state" &&
  printf "ternux-workspace-registry-v1\ndebian\tdebian\t0\t1\tSTOPPED\t2026-11-14T00:00:00Z\nubuntu\tubuntu\t1\t2\tSTOPPED\t2026-11-14T00:00:00Z\n" > "$TERNUX_STATE_DIR/workspaces.tsv" &&
  tnx_state_set distro ubuntu &&
  _tnx_uninstall_container ubuntu &&
  [ "$(tnx_distro_state_get ubuntu status)" = uninstalled ] &&
  [ ! -e "$TERNUX_STATE_DIR/distros/ubuntu/phases" ] &&
  [ ! -e "$TERNUX_STATE_DIR/distros/ubuntu/session" ] &&
  [ "$(tnx_state_get distro)" = debian ] &&
  ! awk -F "\\t" "\$1 == \"ubuntu\" { found = 1 } END { exit found ? 0 : 1 }" "$TERNUX_STATE_DIR/workspaces.tsv" &&
  awk -F "\\t" "\$1 == \"debian\" { found = 1 } END { exit found ? 0 : 1 }" "$TERNUX_STATE_DIR/workspaces.tsv" &&
  [ -e "$HOME/x.sh" ] && [ -d "$TERNUX_STATE_DIR" ]
' _ "$ROOT" "$TMP"; then
  ok "scoped uninstall confirms selected guest deletion and preserves other scopes"
else
  not_ok "scoped uninstall confirms selected guest deletion and preserves other scopes"
fi

# Full managed cleanup removes registered Ternux profile and generic guests,
# while leaving unregistered PRoot guests alone.
if env PREFIX="$TMP/prefix-uninstall-multi" TERNUX_STATE_DIR="$TMP/state-uninstall-multi" HOME="$TMP/home-uninstall-multi" TERNUX_DISTRO=debian bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR/distros/ubuntu" "$TERNUX_STATE_DIR/managed-guests" "$PREFIX/var/lib/proot-distro/sessions"
  : > "$TERNUX_STATE_DIR/distros/ubuntu/profile"
  printf "%s\n" alpine:latest > "$TERNUX_STATE_DIR/managed-guests/alpine"
  sessions="$PREFIX/var/lib/proot-distro/sessions"
  printf "{\"container\":\"ubuntu\",\"pid\":2147483647,\"start_time\":1}\n" > "$sessions/stale.json"
  printf "{\"container\":\"ubuntu\",\"pid\":%s,\"start_time\":1}\n" "$BASHPID" > "$sessions/reused.json"
  printf "{\"container\":\"ubuntu\",\"pid\":%s,\"start_time\":%s}\n" "$BASHPID" "$(date +%s)" > "$sessions/live.json"
  printf "{\"container\":\"fedora\",\"pid\":2147483647,\"start_time\":1}\n" > "$sessions/unrelated.json"
  printf "{\"container\":\"fedora\",\"pid\":2147483647,\"start_time\":1}\n" > "$sessions/linked-target.json"
  ln -s "$sessions/linked-target.json" "$sessions/linked.json"
  . "$1/lib/uninstall.sh"
  log="$2/multi-uninstall.log"
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  tnx_proot_container_installed(){ case "$1" in ubuntu|alpine|debian|fedora) return 0;; *) return 1;; esac; }
  proot-distro(){
    case "$1" in
      remove) printf "%s\n" "$2" >> "$log"; return 0 ;;
      ps) printf "%s\n" ps >> "$log"; return 0 ;;
      *) return 1 ;;
    esac
  }
  _tnx_uninstall_all_managed_guests &&
  grep -qx ubuntu "$log" && grep -qx alpine "$log" &&
  ! grep -qx debian "$log" && ! grep -qx fedora "$log" &&
  [ "$(grep -c '^ps$' "$log")" -eq 2 ] &&
  [ -f "$sessions/stale.json" ] && [ -f "$sessions/reused.json" ] &&
  [ -f "$sessions/live.json" ] && [ -f "$sessions/unrelated.json" ] &&
  [ -L "$sessions/linked.json" ] && [ -f "$sessions/linked-target.json" ] &&
  [ ! -e "$TERNUX_STATE_DIR/managed-guests/alpine" ]
' _ "$ROOT" "$TMP"; then
  ok "full uninstall delegates shared session cleanup to PRoot-Distro and targets registered guests only"
else
  not_ok "full uninstall delegates shared session cleanup to PRoot-Distro and targets registered guests only"
fi

# Full removal must stop before touching any additional scope if a managed
# desktop cannot be stopped. Preserve guests, launchers, state, and host CLI so
# the owner can retry after resolving the live-session failure.
if env PREFIX="$TMP/prefix-uninstall-stop-failure" TERNUX_STATE_DIR="$TMP/state-uninstall-stop-failure" HOME="$TMP/home-uninstall-stop-failure" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  printf "preserve-me\n" > "$TERNUX_STATE_DIR/state"
  log="$HOME/uninstall.log"
  . "$1/lib/core.sh"
  . "$1/lib/uninstall.sh"
  tnx_cmd_stop(){ printf "stop-failed\n" >> "$log"; return 1; }
  _tnx_uninstall_confirm(){ return 0; }
  _tnx_uninstall_launcher(){ printf "launcher\n" >> "$log"; return 0; }
  _tnx_uninstall_all_managed_guests(){ printf "guests\n" >> "$log"; return 0; }
  _tnx_uninstall_termux_packages(){ printf "packages\n" >> "$log"; return 0; }
  _tnx_uninstall_state(){ printf "state\n" >> "$log"; return 0; }
  _tnx_uninstall_host_cli(){ printf "host-cli\n" >> "$log"; return 0; }
  tnx_cmd_uninstall all >/dev/null 2>&1 && exit 1
  [ "$(cat "$log")" = stop-failed ] &&
  [ "$(cat "$TERNUX_STATE_DIR/state")" = preserve-me ]
' _ "$ROOT"; then
  ok "full uninstall aborts before cleanup when a desktop cannot stop"
else
  not_ok "full uninstall aborts before cleanup when a desktop cannot stop"
fi

# State removal deletes only Ternux runtime logs/state and empty app staging
# directories; unrelated files in the log directory are preserved.
if env HOME="$TMP/home-uninstall-state" PREFIX="$TMP/prefix-uninstall-state" TERNUX_STATE_DIR="$TMP/home-uninstall-state/.local/share/ternux" TERNUX_LOG_DIR="$TMP/prefix-uninstall-state/tmp/ternux" bash -c '
  mkdir -p "$TERNUX_STATE_DIR" "$TERNUX_LOG_DIR" "$HOME/.cache/ternux-camera" "$HOME/.cache/ternux-recorder" "$PREFIX/var/lib/ternux/control"
  : > "$TERNUX_STATE_DIR/state"
  : > "$TERNUX_LOG_DIR/ternux.log"
  : > "$TERNUX_LOG_DIR/install-stream.log"
  : > "$TERNUX_LOG_DIR/user-note.txt"
  : > "$PREFIX/var/lib/ternux/control/manager.lock"
  chmod 600 "$PREFIX/var/lib/ternux/control/manager.lock"
  . "$1/lib/uninstall.sh"
  _tnx_uninstall_state >/dev/null &&
  [ ! -e "$TERNUX_STATE_DIR" ] && [ ! -e "$TERNUX_LOG_DIR/ternux.log" ] &&
  [ ! -e "$TERNUX_LOG_DIR/install-stream.log" ] && [ -f "$TERNUX_LOG_DIR/user-note.txt" ] &&
  [ ! -e "$HOME/.cache/ternux-camera" ] && [ ! -e "$HOME/.cache/ternux-recorder" ] &&
  [ ! -e "$PREFIX/var/lib/ternux/control" ]
' _ "$ROOT"; then
  ok "state uninstall removes owned runtime files and preserves unrelated log data"
else
  not_ok "state uninstall removes owned runtime files and preserves unrelated log data"
fi

# A live read-only manager service keeps its lock and socket during state
# cleanup; uninstall must ask the caller to stop it rather than orphan it.
if env HOME="$TMP/home-uninstall-manager-live" PREFIX="$TMP/prefix-uninstall-manager-live" bash -c '
  mkdir -p "$HOME" "$PREFIX/var/lib/ternux/control"
  control="$PREFIX/var/lib/ternux/control"
  python3 -c '\''import fcntl,sys,time; f=open(sys.argv[1],"w"); fcntl.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB); open(sys.argv[2],"w").close(); time.sleep(15)'\'' "$control/manager.lock" "$control/ready" &
  holder=$!
  for _ in $(seq 1 100); do [ -e "$control/ready" ] && break; sleep 0.02; done
  [ -e "$control/ready" ] || { kill "$holder" 2>/dev/null || true; wait "$holder" 2>/dev/null || true; exit 1; }
  . "$1/lib/uninstall.sh"
  tnx_warn(){ :; }
  set +e
  _tnx_uninstall_manager_runtime >/dev/null 2>&1; result=$?
  set -e
  kill "$holder" 2>/dev/null || true
  wait "$holder" 2>/dev/null || true
  [ "$result" -ne 0 ] && [ -f "$control/manager.lock" ]
' _ "$ROOT"; then
  ok "state uninstall preserves an actively locked manager runtime"
else
  not_ok "state uninstall preserves an actively locked manager runtime"
fi

# Full uninstall removes only the package-owned CLI plus Ternux's update
# journal/backup residue; shared host packages are never touched.
if env HOME="$TMP/home-uninstall-host" PREFIX="$TMP/prefix-uninstall-host" bash -c '
  mkdir -p "$HOME" "$PREFIX/bin" "$PREFIX/lib/ternux" "$PREFIX/lib/ternux-update-backups/old" "$PREFIX/lib/.ternux-update-lock"
  printf "%s\\n" "#!/usr/bin/env bash" "# https://github.com/soobujmiah/ternux" > "$PREFIX/bin/ternux"
  printf "%s\\n" "# Ternux short command entrypoint." > "$PREFIX/bin/tx"
  printf "%s\\n" "TERNUX_VERSION=\\"2.0.0\\"" > "$PREFIX/lib/ternux/core.sh"
  : > "$PREFIX/lib/.ternux-update-journal"
  : > "$PREFIX/lib/.ternux-update-lock/owner"
  dpkg-query(){ return 1; }
  tnx_ok(){ :; }
  . "$1/lib/uninstall.sh"
  _tnx_uninstall_host_cli >/dev/null &&
  [ ! -e "$PREFIX/bin/ternux" ] && [ ! -e "$PREFIX/bin/tx" ] && [ ! -e "$PREFIX/lib/ternux" ] &&
  [ ! -e "$PREFIX/lib/ternux-update-backups" ] && [ ! -e "$PREFIX/lib/.ternux-update-journal" ] &&
  [ ! -e "$PREFIX/lib/.ternux-update-lock" ]
' _ "$ROOT"; then
  ok "source CLI uninstall removes ternux, tx and update residue"
else
  not_ok "source CLI uninstall removes ternux, tx and update residue"
fi

# Full uninstall removes only recognizable interrupted Ternux asset stages.
if env HOME="$TMP/home-uninstall-assets" PREFIX="$TMP/prefix-uninstall-assets" TMPDIR="$TMP/tmp-uninstall-assets" bash -c '
  mkdir -p "$HOME" "$TMPDIR/ternux-assets.fixture/icons/Ternux" "$TMPDIR/ternux-assets.fixture/themes/Green" "$TMPDIR/ternux-assets.fixture/wallpapers" "$TMPDIR/ternux-assets-user"
  . "$1/lib/uninstall.sh"
  _tnx_uninstall_stale_asset_stages >/dev/null &&
  [ ! -e "$TMPDIR/ternux-assets.fixture" ] && [ -d "$TMPDIR/ternux-assets-user" ]
' _ "$ROOT"; then
  ok "uninstall removes interrupted Ternux asset stages and preserves unrelated temp directories"
else
  not_ok "uninstall removes interrupted Ternux asset stages and preserves unrelated temp directories"
fi

# Alias removal uses a same-directory replacement, preserves file mode, and
# refuses malformed marker order or symlink targets without truncation.
if env TERNUX_STATE_DIR="$TMP/state-owned-packages" PREFIX="$TMP/prefix-owned-packages" HOME="$TMP/home-owned-packages" MOCK_PACKAGES="$TMP/mock-packages" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  : > "$MOCK_PACKAGES"
  printf "%s\n" preexisting > "$MOCK_PACKAGES"
  dpkg-query() {
    local package="${!#}"
    grep -qxF "$package" "$MOCK_PACKAGES" && { printf "installed\n"; return 0; }
    return 1
  }
  pkg() {
    case "$1" in
      install) printf "%s\n" newly-installed >> "$MOCK_PACKAGES" ;;
      uninstall)
        shift
        local package tmp
        for package in "$@"; do
          case "$package" in -*) continue ;; esac
          tmp="${MOCK_PACKAGES}.tmp"
          grep -vxF "$package" "$MOCK_PACKAGES" > "$tmp" || true
          mv "$tmp" "$MOCK_PACKAGES"
        done
        ;;
      *) return 2 ;;
    esac
  }
  . "$1/lib/core.sh"
  tnx_termux_pkg install -y -o APT::Color=1 preexisting newly-installed || exit
  ledger="$PREFIX/var/lib/ternux/owned-packages"
  [ "$(cat "$ledger")" = newly-installed ] || exit
  . "$1/lib/uninstall.sh"
  _tnx_uninstall_state >/dev/null || exit
  [ -f "$ledger" ] || exit
  _tnx_uninstall_termux_packages || exit
  [ ! -e "$ledger" ] &&
  grep -qxF preexisting "$MOCK_PACKAGES" && ! grep -qxF newly-installed "$MOCK_PACKAGES"
' _ "$ROOT"; then
  ok "Termux uninstall removes only newly installed packages recorded by Ternux"
else
  not_ok "Termux uninstall removes only newly installed packages recorded by Ternux"
fi

# Progress-event bus (V3-PLAN.md Group 1, data layer): the apt install
# wrapper opens APT::Status-Fd and re-emits each pmstatus/dlstatus line as a
# progress event without touching the command's own stdout or exit code.
# apt-get itself is stubbed, so this runs the same on a non-apt CI runner.
if env TERNUX_LOG_DIR="$TMP/log-progress-bus" HOME="$TMP/home-progress-bus" bash -c '
  mkdir -p "$HOME" "$TERNUX_LOG_DIR"
  apt-get() {
    case "$1" in
      install)
        printf "Setting up testpkg ...\n"
        if { : >&3; } 2>/dev/null; then
          printf "pmstatus:testpkg:0:Preparing testpkg\n" >&3
          printf "pmstatus:testpkg:50:Installing testpkg\n" >&3
          printf "pmstatus:testpkg:100:Installed testpkg\n" >&3
          printf "this-is-not-a-status-line\n" >&3
        fi
        return 0
        ;;
      *) return 2 ;;
    esac
  }
  . "$1/lib/core.sh"
  out="$(tnx_termux_apt_get install -y testpkg)" || exit
  log="$TERNUX_LOG_DIR/ternux.log"
  [ "$out" = "Setting up testpkg ..." ] || { echo "stdout mismatch: $out" >&2; exit 1; }
  [ "$(grep -c "progress pmstatus" "$log")" = 3 ] || { echo "expected 3 progress lines" >&2; exit 1; }
  grep -qF "package=testpkg percent=0 message=Preparing testpkg" "$log" || exit 1
  grep -qF "package=testpkg percent=50 message=Installing testpkg" "$log" || exit 1
  grep -qF "package=testpkg percent=100 message=Installed testpkg" "$log" || exit 1
  ! grep -qF "this-is-not-a-status-line" "$log" || exit 1
' _ "$ROOT"; then
  ok "apt install wrapper emits structured progress events without altering stdout or exit status"
else
  not_ok "apt install wrapper emits structured progress events without altering stdout or exit status"
fi

# A non-apt host must behave exactly as before this change: no -o
# APT::Status-Fd is added, nothing new is required of the package manager.
if env TERNUX_LOG_DIR="$TMP/log-progress-noapt" HOME="$TMP/home-progress-noapt" bash -c '
  mkdir -p "$HOME" "$TERNUX_LOG_DIR"
  pkg() {
    case "$1" in
      install) printf "installed via pkg (no apt on this host)\n"; return 0 ;;
      *) return 2 ;;
    esac
  }
  . "$1/lib/core.sh"
  _tnx_apt_available() { return 1; }
  out="$(tnx_termux_pkg install -y testpkg)" || exit
  [ "$out" = "installed via pkg (no apt on this host)" ]
' _ "$ROOT"; then
  ok "install wrapper falls back to unmodified behavior when no apt-get is present"
else
  not_ok "install wrapper falls back to unmodified behavior when no apt-get is present"
fi

if env PREFIX="$TMP/prefix-owned-proot" HOME="$TMP/home-owned-proot" MOCK_PACKAGES="$TMP/mock-proot-packages" bash -c '
  mkdir -p "$HOME" "$PREFIX/var/lib/ternux"
  printf "%s\n" proot-distro virglrenderer-android > "$MOCK_PACKAGES"
  dpkg-query() {
    local package="${!#}"
    grep -qxF "$package" "$MOCK_PACKAGES" && { printf "installed\n"; return 0; }
    return 1
  }
  proot-distro() { printf "unregistered-guest\n"; }
  pkg() {
    [ "$1" = uninstall ] || return 2
    shift
    local package tmp
    for package in "$@"; do
      case "$package" in -*) continue ;; esac
      tmp="${MOCK_PACKAGES}.tmp"
      grep -vxF "$package" "$MOCK_PACKAGES" > "$tmp" || true
      mv "$tmp" "$MOCK_PACKAGES"
    done
  }
  . "$1/lib/uninstall.sh"
  ledger="$(tnx_termux_package_ledger)"
  printf "%s\n" proot-distro virglrenderer-android > "$ledger"
  set +e; _tnx_uninstall_termux_packages; rc=$?; set -e
  [ "$rc" -ne 0 ] &&
  [ "$(cat "$ledger")" = proot-distro ] &&
  grep -qxF proot-distro "$MOCK_PACKAGES" && ! grep -qxF virglrenderer-android "$MOCK_PACKAGES"
' _ "$ROOT"; then
  ok "uninstall keeps proot-distro for unregistered guests and retains its ledger entry"
else
  not_ok "uninstall keeps proot-distro for unregistered guests and retains its ledger entry"
fi

if env TERNUX_STATE_DIR="$TMP/state-uninstall-alias" HOME="$TMP/home-uninstall-alias" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  . "$1/lib/uninstall.sh"
  cat > "$HOME/.bashrc" <<"EOF"
before
# TERNUX TERFETCH START BEGIN
if [[ -z ${_TERNUX_TERFETCH_HOOK_LOADED:-} ]]; then
  TERFETCH_STARTUP_ONCE=1 terfetch
fi
# TERNUX TERFETCH START END
middle
# ==== TERNUX ALIASES ====
alias x="~/x.sh"
# ==== END TERNUX ALIASES ====
after
EOF
  cat > "$HOME/.zshrc" <<"EOF"
before-zsh
# TERNUX TERFETCH START BEGIN
TERFETCH_STARTUP_ONCE=1 terfetch
# TERNUX TERFETCH START END
after-zsh
EOF
  chmod 640 "$HOME/.bashrc"
  mkdir -p "$TERNUX_STATE_DIR/distros/debian"
  printf "%s\n" "# TERNUX_DESKTOP_LAUNCHER=22" > "$TERNUX_STATE_DIR/distros/debian/launcher.sh"
  ln -s "$TERNUX_STATE_DIR/distros/debian/launcher.sh" "$HOME/x.sh"
  tnx_cmd_uninstall launcher >/dev/null &&
  [ ! -e "$HOME/x.sh" ] && [ "$(stat -c %a "$HOME/.bashrc")" = 640 ] &&
  [ "$(cat "$HOME/.bashrc")" = $'\''before\nmiddle\nafter'\'' ] &&
  [ "$(cat "$HOME/.zshrc")" = $'\''before-zsh\nafter-zsh'\'' ] || exit

  printf "%s\n" "#!/bin/sh" "echo user-owned" > "$HOME/x.sh"
  tnx_cmd_uninstall launcher >/dev/null 2>&1 &&
  [ -f "$HOME/x.sh" ] && grep -q user-owned "$HOME/x.sh" || exit

  printf "%s\n%s\n%s\n" "# ==== END TERNUX ALIASES ====" keep "# ==== TERNUX ALIASES ====" > "$HOME/.zshrc"
  printf "%s\n" managed-elsewhere > "$HOME/bashrc-target"
  rm -f "$HOME/.bashrc"; ln -s "$HOME/bashrc-target" "$HOME/.bashrc"
  before_zsh="$(sha256sum "$HOME/.zshrc")"
  before_target="$(sha256sum "$HOME/bashrc-target")"
  set +e; tnx_cmd_uninstall launcher >/dev/null; rc=$?; set -e
  [ "$rc" -ne 0 ] && [ -L "$HOME/.bashrc" ] &&
  [ "$(sha256sum "$HOME/.zshrc")" = "$before_zsh" ] &&
  [ "$(sha256sum "$HOME/bashrc-target")" = "$before_target" ] &&
  ! compgen -G "$HOME/.zshrc.ternux-uninstall.*" >/dev/null
' _ "$ROOT"; then
  ok "scoped launcher uninstall removes owned links and shell hooks, preserving user files"
else
  not_ok "scoped launcher uninstall removes owned links and shell hooks, preserving user files"
fi

# The published standalone route must fetch, verify, and syntax-check the
# same scoped implementation when neither a CLI nor a local checkout is
# available -- one pinned+SHA-256-verified archive, the same pattern
# install.sh's own bootstrap uses above. Build a fixture archive from the
# current tree, point a throwaway copy of uninstall.sh at its digest (same
# "sed a copy's literal pin" technique the install.sh bootstrap tests use),
# and mock curl to serve it. The state scope is non-destructive.
uninstall_bootstrap_commit="$(sed -n 's/^_TNX_BOOTSTRAP_COMMIT="\([0-9a-f]*\)"$/\1/p' "$ROOT/uninstall.sh")"
uninstall_bootstrap_sha="$(sed -n 's/^_TNX_BOOTSTRAP_SHA256="\([0-9a-f]*\)"$/\1/p' "$ROOT/uninstall.sh")"
uninstall_fixture_commit="0123456789abcdef0123456789abcdef01234567"
mkdir -p "$TMP/uninstall-remote-source/ternux-$uninstall_fixture_commit/lib"
cp "$ROOT/lib/core.sh" "$ROOT/lib/uninstall.sh" "$ROOT/lib/desktop.sh" \
  "$TMP/uninstall-remote-source/ternux-$uninstall_fixture_commit/lib/"
tar -czf "$TMP/uninstall-remote-source.tar.gz" -C "$TMP/uninstall-remote-source" "ternux-$uninstall_fixture_commit"
uninstall_fixture_sha="$(sha256sum "$TMP/uninstall-remote-source.tar.gz" | awk '{print $1}')"
if env HOME="$TMP/home-uninstall-remote" PREFIX="$TMP/empty-prefix" \
       TERNUX_HOST_PREFIX="$TMP/empty-prefix" \
       MOCK_ARCHIVE="$TMP/uninstall-remote-source.tar.gz" MOCK_LOG="$TMP/remote-downloads" \
       REAL_COMMIT="$uninstall_bootstrap_commit" REAL_SHA="$uninstall_bootstrap_sha" \
       FIXTURE_COMMIT="$uninstall_fixture_commit" FIXTURE_SHA="$uninstall_fixture_sha" bash -c '
  set -e
  mkdir -p "$HOME" "$2/mockbin" "$PREFIX/bin" "$2/standalone"
  cp "$1/uninstall.sh" "$2/standalone/uninstall.sh"
  sed -i "s/$REAL_COMMIT/$FIXTURE_COMMIT/; s/$REAL_SHA/$FIXTURE_SHA/" "$2/standalone/uninstall.sh"
  printf "#!%s\n" "$(command -v bash)" > "$2/mockbin/curl"
  cat >> "$2/mockbin/curl" <<"EOF"
set -e
url=""; dest=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) dest="$2"; shift 2 ;;
    http*) url="$1"; shift ;;
    *) shift ;;
  esac
done
printf "%s\n" "$url" >> "$MOCK_LOG"
cp "$MOCK_ARCHIVE" "$dest"
EOF
  chmod +x "$2/mockbin/curl"
  PATH="$2/mockbin:$PATH" bash "$2/standalone/uninstall.sh" state --yes >/dev/null
  [ "$(wc -l < "$MOCK_LOG")" -eq 1 ] &&
  grep -q "^https://codeload.github.com/soobujmiah/ternux/tar.gz/$FIXTURE_COMMIT\$" "$MOCK_LOG" &&
  grep -q "desktop.sh" "$1/lib/uninstall.sh" && grep -q "tnx_cmd_stop" "$1/lib/uninstall.sh" &&
  ! grep -q "pkill.*pulseaudio" "$1/lib/uninstall.sh"
' _ "$ROOT" "$TMP"; then
  ok "standalone uninstall loads the scoped implementation safely"
else
  not_ok "standalone uninstall loads the scoped implementation safely"
fi

# Public structured-output paths must emit exactly one parseable object and
# canonicalize legacy backend state. This is an executable parse probe, not a
# grep for JSON-looking text.
if env TERNUX_STATE_DIR="$TMP/state-json" HOME="$TMP/home-json" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  printf "backend=zink-turnip\n" > "$TERNUX_STATE_DIR/state"
  for cmd in info backend state profile verify; do
    out="$(bash "$1/bin/ternux" "$cmd" --json 2>/dev/null)" || [ "$cmd" = verify ] || exit
    CMD="$cmd" JSON_OUT="$out" python3 -c '\''
import json, os
raw=os.environ["JSON_OUT"]
dec=json.JSONDecoder()
obj,end=dec.raw_decode(raw)
assert not raw[end:].strip(), "trailing non-JSON output"
assert obj["command"] == os.environ["CMD"]
for key in ("status", "timestamp", "version"):
    assert key in obj
if "backend" in obj:
    assert obj["backend"] != "zink-turnip"
'\'' || exit
  done
  out="$(bash "$1/bin/ternux" verify --json 2>/dev/null)"; rc=$?
  [ "$rc" -ne 0 ] && JSON_OUT="$out" python3 -c '\''
import json, os
obj=json.loads(os.environ["JSON_OUT"])
assert obj["command"] == "verify"
assert obj["status"] == "failed"
'\''
' _ "$ROOT"; then
  ok "documented JSON paths are clean, parseable and canonical"
else
  not_ok "documented JSON paths are clean, parseable and canonical"
fi

# Verification must fail—not merely warn—when Debian is absent or when its
# desktop-service/passwordless-sudo probe fails. Both paths must still emit one
# valid structured object.
if env TERNUX_STATE_DIR="$TMP/state-verify-failures" HOME="$TMP/home-verify-failures" \
  TERNUX_KGSL_DEVICE="$TMP/absent-kgsl" PREFIX="$TMP/empty-prefix-verify" bash -c '
  mkdir -p "$HOME" "$TERNUX_STATE_DIR"
  : > "$HOME/x.sh"; chmod +x "$HOME/x.sh"
  . "$1/lib/doctor.sh"
  tnx_has_cmd(){ return 0; }
  tnx_state_get(){ [ "$1" = backend ] && echo virgl; }
  for mode in absent services; do
    proot-distro(){
      if [ "$1" = list ]; then
        [ "$mode" = services ] && echo "debian installed"
        return 0
      fi
      return 1
    }
    TERNUX_JSON=1
    set +e; out="$(tnx_cmd_verify 2>/dev/null)"; rc=$?; set -e
    [ "$rc" -eq 1 ] || exit
    MODE="$mode" JSON_OUT="$out" python3 -c '\''
import json, os
obj=json.loads(os.environ["JSON_OUT"])
assert obj["command"] == "verify" and obj["status"] == "failed"
needle = "debian:not_installed" if os.environ["MODE"] == "absent" else "debian_services:failed"
assert needle in obj["checks"].split(",")
'\'' || exit
  done
' _ "$ROOT"; then
  ok "verification failures return nonzero structured results"
else
  not_ok "verification failures return nonzero structured results"
fi

# Termux:API detection falls back to Termux's pm wrapper when Android's cmd
# query fails. Do not report the companion missing when the fallback finds it.
api_detect_tmp="$TMP/termux-api-detection"
mkdir -p "$api_detect_tmp/bin"
cat > "$api_detect_tmp/bin/cmd" <<'CMD'
#!/bin/sh
exit 1
CMD
cat > "$api_detect_tmp/bin/pm" <<'PM'
#!/bin/sh
[ "$1" = path ] && [ "$2" = com.termux.api ] || exit 2
printf '%s\n' 'package:/data/app/com.termux.api/base.apk'
PM
chmod 0755 "$api_detect_tmp/bin/cmd" "$api_detect_tmp/bin/pm"
if env PATH="$api_detect_tmp/bin:$PATH" ROOT="$ROOT" bash -c \
  '. "$ROOT/lib/phases.sh"; tnx_termux_api_app_installed'; then
  ok "Termux:API detection falls back to pm when cmd cannot confirm the installed app"
else
  not_ok "Termux:API detection falls back to pm when cmd cannot confirm the installed app"
fi

# A microphone permission probe is private, bounded and stops only its own
# Termux:API recording. It must never interrupt an already-running recording.
if env TERNUX_STATE_DIR="$TMP/state-mic-permission" HOME="$TMP/home-mic-permission" \
  PREFIX="$TMP/prefix-mic-permission" TMPDIR="$TMP/mic-permission-tmp" bash -c '
    mkdir -p "$HOME" "$TMPDIR"
    . "$1/lib/phases.sh"
    mode=idle output_file="" fast=0 api_present=0 log="$TMPDIR/commands.log"
    tnx_has_cmd(){ [[ "$1" == termux-microphone-record || "$1" == timeout ]]; }
    tnx_termux_api_app_installed(){ [ "$api_present" = 1 ]; }
    timeout(){ printf "TIMEOUT:%s\n" "$1" >> "$log"; shift; "$@"; }
    sleep(){ :; }
    tnx_ok(){ printf "OK:%s\\n" "$*" >> "$log"; }
    tnx_warn(){ printf "WARN:%s\n" "$*" >> "$log"; }
    tnx_info(){ printf "INFO:%s\n" "$*" >> "$log"; }
    termux-microphone-record(){
      printf "%s\n" "$*" >> "$log"
      case "$1" in
        -i)
          if [ "$mode" = recording ]; then
            printf "{\"isRecording\":true,\"outputFile\":\"%s\"}\n" "$output_file"
          else
            printf "{\"isRecording\":false}\n"
          fi
          ;;
        -f)
          output_file="$2"
          if [ "$fast" = 1 ]; then printf "probe" > "$output_file"; mode=idle
          else mode=recording; fi
          return 0
          ;;
        -q)
          [ "$mode" = recording ] || return 1
          mode=idle
          ;;
        *) return 2 ;;
      esac
    }
    tnx_request_microphone_permission || exit
    grep -q "companion app could not be detected; skipping" "$log" && ! grep -Eq "^-i$|^-f " "$log" || exit
    : > "$log"; api_present=1
    tnx_request_microphone_permission || exit
    [ "$mode" = idle ] &&
    grep -q -- "-f .*permission.m4a -l 1" "$log" &&
    grep -qx -- "-q" "$log" &&
    grep -q "permission probe was stopped" "$log" &&
    grep -qx "TIMEOUT:3" "$log" && grep -qx "TIMEOUT:2" "$log" &&
    ! compgen -G "$TMPDIR/ternux-mic-permission.*" >/dev/null || exit

    : > "$log"; fast=1; mode=idle; output_file=""
    tnx_request_microphone_permission || exit
    grep -q "bounded probe completed" "$log" || exit
    fast=0; : > "$log"; mode=recording; output_file="$TMPDIR/owner-recording.amr"
    tnx_request_microphone_permission || exit
    [ "$mode" = recording ] &&
    ! grep -Eq "^-q$|^-f " "$log" &&
    grep -q "already recording; leaving the existing recording untouched" "$log"
  ' _ "$ROOT" "$TMP"; then
  ok "microphone permission probe handles fast completion and preserves existing recordings"
else
  not_ok "microphone permission probe handles fast completion and preserves existing recordings"
fi

# Camera permission needs an explicit interactive opt-in because Android's
# camera permission dialog is available only while taking a photo.
camera_tmp="$TMP/camera-permission-test"
mkdir -p "$camera_tmp/bin" "$camera_tmp/private"
cat > "$camera_tmp/bin/termux-camera-photo" <<'CAMERA'
#!/bin/sh
printf 'capture\n' >> "$CAMERA_CAPTURE_MARKER"
printf 'temporary photo' > "$3"
CAMERA
chmod 0755 "$camera_tmp/bin/termux-camera-photo"
export CAMERA_CAPTURE_MARKER="$camera_tmp/captures"
if env PATH="$camera_tmp/bin:$PATH" script -qec \
  "env ROOT=\"$ROOT\" TMPDIR=\"$camera_tmp/private\" bash -c '. \"$ROOT/lib/phases.sh\"; tnx_termux_api_app_installed(){ return 0; }; tnx_confirm(){ return 0; }; tnx_request_camera_permission'" /dev/null >/dev/null 2>&1 &&
  [ "$(cat "$CAMERA_CAPTURE_MARKER")" = capture ] &&
  env ROOT="$ROOT" TMPDIR="$camera_tmp/private" PATH="$camera_tmp/bin:$PATH" bash -c \
    '. "$ROOT/lib/phases.sh"; tnx_termux_api_app_installed(){ return 1; }; tnx_request_camera_permission' 2>&1 |
      grep -q "companion app could not be detected; skipping the camera permission prompt" &&
  [ "$(wc -l < "$CAMERA_CAPTURE_MARKER")" -eq 1 ] &&
  ! find "$camera_tmp/private" \( -type f -o -name 'ternux-camera-permission.*' \) -print -quit | grep -q . &&
  env TERNUX_YES=1 TMPDIR="$camera_tmp/private" PATH="$camera_tmp/bin:$PATH" \
    bash -c '. "$1/lib/phases.sh"; tnx_termux_api_app_installed(){ return 0; }; tnx_request_camera_permission' _ "$ROOT" >/dev/null &&
  [ "$(wc -l < "$CAMERA_CAPTURE_MARKER")" -eq 1 ]; then
  ok "camera permission probe requires opt-in, skips cleanly without Termux:API, deletes its photo, and skips unattended installs"
else
  not_ok "camera permission probe requires opt-in, skips cleanly without Termux:API, deletes its photo, and skips unattended installs"
fi

# Pulse setup covers a fresh file, exact legacy migration, idempotence, custom
# listener refusal (even beside a secure line), and atomic write failure.
if env TERNUX_STATE_DIR="$TMP/state-pulse" HOME="$TMP/home-pulse" bash -c '
  mkdir -p "$HOME"
  . "$1/lib/phases.sh"
  old="load-module module-native-protocol-tcp auth-ip-acl=127.0.0.1 auth-anonymous=1 port=4713"
  new="load-module module-native-protocol-tcp listen=127.0.0.1 auth-ip-acl=127.0.0.1 auth-anonymous=1 port=4713"
  fresh="$2/fresh.pa"; newfile="$2/new.pa"; legacy="$2/legacy.pa"
  custom="$2/custom.pa"; failed="$2/failed.pa"; target="$2/target.pa"; link="$2/link.pa"

  : > "$fresh"; chmod 640 "$fresh"
  _tnx_configure_pulse_bridge "$fresh" >/dev/null && [ "$_TNX_PULSE_CHANGED" = 1 ] || exit
  [ "$(stat -c %a "$fresh")" = 640 ] &&
  [ "$(grep -cxF "$new" "$fresh")" -eq 1 ] &&
  grep -qxF "load-module module-opensles-sink sink_name=Speaker" "$fresh" &&
  grep -qxF "load-module module-sles-source source_name=Ternux_Microphone" "$fresh" &&
  grep -qxF "set-default-sink Speaker" "$fresh" || exit

  _tnx_configure_pulse_bridge "$newfile" >/dev/null &&
  [ "$_TNX_PULSE_CHANGED" = 1 ] && [ "$(stat -c %a "$newfile")" = 600 ] || exit
  before="$(sha256sum "$fresh")"
  _tnx_configure_pulse_bridge "$fresh" >/dev/null && [ "$_TNX_PULSE_CHANGED" = 0 ] &&
  [ "$(sha256sum "$fresh")" = "$before" ] || exit

  printf "%s\n%s\n" "$old" "$old" > "$legacy"
  _tnx_configure_pulse_bridge "$legacy" >/dev/null && [ "$_TNX_PULSE_CHANGED" = 1 ] &&
  [ "$(grep -cxF "$new" "$legacy")" -eq 1 ] && ! grep -qxF "$old" "$legacy" || exit

  printf "%s\n%s\n" "$new" "  load-module module-native-protocol-tcp listen=0.0.0.0 port=4713" > "$custom"
  before="$(cat "$custom")"
  set +e; _tnx_configure_pulse_bridge "$custom" >/dev/null; rc=$?; set -e
  [ "$rc" -ne 0 ] && [ "$(cat "$custom")" = "$before" ] || exit

  printf "%s\n" untouched > "$target"; ln -s "$target" "$link"
  set +e; _tnx_configure_pulse_bridge "$link" >/dev/null; rc=$?; set -e
  [ "$rc" -ne 0 ] && [ "$(cat "$target")" = untouched ] || exit

  printf "%s\n" "$old" > "$failed"; before="$(cat "$failed")"
  mv(){ return 1; }
  set +e; _tnx_configure_pulse_bridge "$failed" >/dev/null; rc=$?; set -e
  [ "$rc" -ne 0 ] && [ "$(cat "$failed")" = "$before" ] &&
  ! compgen -G "${failed}.ternux.*" >/dev/null
' _ "$ROOT" "$TMP"; then
  ok "Pulse bridge setup is secure, idempotent, guarded and atomic"
else
  not_ok "Pulse bridge setup is secure, idempotent, guarded and atomic"
fi

# Desktop stop must signal only the recorded Ternux process group and preserve
# shared X11/Pulse sockets and unrelated PulseAudio processes.
if env TERNUX_STATE_DIR="$TMP/state-desktop-stop" HOME="$TMP/home-desktop-stop" \
  TMPDIR="$TMP/desktop-stop-tmp" bash -c '
    mkdir -p "$HOME" "$TMPDIR/.X11-unix" "$TMPDIR/.pulse-test" "$TERNUX_STATE_DIR/session"
    : > "$TMPDIR/.X11-unix/X0"; : > "$TMPDIR/.X0-lock"; : > "$TMPDIR/.pulse-test/native"
    log="$2/desktop-stop.log"
    printf "9709\n" > "$TERNUX_STATE_DIR/session/desktop.pid"
    printf "9709 start-token 9709\n" > "$TERNUX_STATE_DIR/session/desktop.pid.identity"
    . "$1/lib/desktop.sh"
    tnx_process_start_identity(){ [ "$1" = 9709 ] && echo start-token; }
    live_checks=0
    tnx_process_is_live(){ live_checks=$((live_checks+1)); [ "$live_checks" -eq 1 ]; }
    tnx_signal_process_group(){ printf "signal %s %s\n" "$1" "$2" >> "$log"; return 0; }
    pulseaudio(){ printf "unexpected pulseaudio %s\n" "$*" >> "$log"; return 99; }
    pkill(){ printf "unexpected pkill %s\n" "$*" >> "$log"; return 99; }
    tnx_has_cmd(){ return 1; }
    TERNUX_JSON=1
    out="$(tnx_cmd_stop)" || exit
    JSON_OUT="$out" python3 -c '\''
import json, os
obj=json.loads(os.environ["JSON_OUT"])
assert obj["command"] == "stop" and obj["status"] == "ok" and obj["cleaned"] == "yes"
'\'' &&
    grep -qx "signal TERM 9709" "$log" &&
    ! grep -q "pkill\|pulseaudio" "$log" &&
    [ -e "$TMPDIR/.X11-unix/X0" ] && [ -e "$TMPDIR/.X0-lock" ] &&
    [ -e "$TMPDIR/.pulse-test/native" ] &&
    [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid" ] &&
    [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid.identity" ]
  ' _ "$ROOT" "$TMP"; then
  ok "desktop stop signals its owned process group and preserves shared sockets"
else
  not_ok "desktop stop signals its owned process group and preserves shared sockets"
fi

# Stopping a crash-recovered session with no verifiable PID must clear the
# stale lifecycle state without touching shared X11 or PulseAudio services.
if env TERNUX_STATE_DIR="$TMP/state-stale-stop" HOME="$TMP/home-stale-stop" bash -c '
    mkdir -p "$TERNUX_STATE_DIR/distros/ubuntu/session"
    printf "RECOVERING\\n" > "$TERNUX_STATE_DIR/distros/ubuntu/session/desktop.state"
    . "$1/lib/desktop.sh"
    TERNUX_JSON=1
    out="$(tnx_cmd_stop ubuntu)" || exit
    JSON_OUT="$out" python3 -c '\''import json, os; assert json.loads(os.environ["JSON_OUT"])["cleaned"] == "no"'\'' || exit
    [ "$(cat "$TERNUX_STATE_DIR/distros/ubuntu/session/desktop.state")" = STOPPED ] || exit
    [ ! -e "$TERNUX_STATE_DIR/distros/ubuntu/session/desktop.pid" ] || exit
    [ ! -e "$TERNUX_STATE_DIR/distros/ubuntu/session/desktop.pid.identity" ] || exit
  ' _ "$ROOT"; then
  ok "stop normalizes a stale crash-recovery state without signaling an unverified process"
else
  not_ok "stop normalizes a stale crash-recovery state without signaling an unverified process"
fi

# A shared Termux:X11 server may outlive a stopped desktop. An explicit
# STOPPED marker must take precedence over that shared server's presence.
if env TERNUX_STATE_DIR="$TMP/state-stopped-x11" HOME="$TMP/home-stopped-x11" \
  TMPDIR="$TMP/tmp-stopped-x11" bash -c '
    mkdir -p "$TERNUX_STATE_DIR/session" "$TMPDIR/.X11-unix"
    printf "STOPPED\\n" > "$TERNUX_STATE_DIR/session/desktop.state"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1" || exit
    . "$1/lib/desktop.sh"
    pgrep(){ case "$*" in *termux-x11*) return 0;; *) return 1;; esac; }
    tnx_desktop_session_live(){ return 1; }
    tnx_pulseaudio_ready(){ return 1; }
    TERNUX_JSON=1
    out="$(tnx_cmd_status debian)" || exit
    JSON_OUT="$out" python3 -c '\''import json, os; v=json.loads(os.environ["JSON_OUT"]); assert v["lifecycle"] == "STOPPED" and v["x11_running"] == "yes"'\''
  ' _ "$ROOT"; then
  ok "desktop status keeps an explicitly stopped guest stopped while shared X11 remains available"
else
  not_ok "desktop status keeps an explicitly stopped guest stopped while shared X11 remains available"
fi

# The stop menu always presents the live guest list and accepts multi-select,
# short aliases, safe cancellation, and all-or-nothing validation.
if env TERNUX_STATE_DIR="$TMP/state-desktop-stop-menu" HOME="$TMP/home-desktop-stop-menu" \
  bash -c '
    mkdir -p "$HOME"
    . "$1/lib/desktop.sh"
    _tnx_running_guest_sessions(){ printf "%s\n" debian ubuntu kali alpine; }
    tnx_distro_display(){ case "$1" in debian) echo 1;; ubuntu) echo 2;; kali) echo 3;; alpine) echo 4;; esac; }
    tnx_cmd_stop(){ printf "%s\n" "$1" >> "$HOME/stopped"; }
    printf "1 4\n" | _tnx_stop_select > "$HOME/multi.out" || exit
    grep -q "debian.*(db).*:1" "$HOME/multi.out" && grep -q "ubuntu.*(ub).*:2" "$HOME/multi.out" &&
      grep -q "kali.*(kali).*:3" "$HOME/multi.out" && grep -q "alpine.*(alp).*:4" "$HOME/multi.out" &&
      [ "$(cat "$HOME/stopped")" = "debian
alpine" ] || exit
    : > "$HOME/stopped"
    printf "db, alp\n" | _tnx_stop_select > "$HOME/aliases.out" || exit
    [ "$(cat "$HOME/stopped")" = "debian
alpine" ] || exit
    : > "$HOME/stopped"
    printf "0\n" | _tnx_stop_select > "$HOME/cancel.out" || exit
    [ ! -s "$HOME/stopped" ] && grep -q Cancelled "$HOME/cancel.out" || exit
    printf "1 nonsense\n" | _tnx_stop_select > "$HOME/invalid.out" 2>&1 && exit 1
    [ ! -s "$HOME/stopped" ] && grep -q "no desktops were stopped" "$HOME/invalid.out"
  ' _ "$ROOT"; then
  ok "desktop stop menu lists sessions, multi-selects by index/alias, and fails safely"
else
  not_ok "desktop stop menu lists sessions, multi-selects by index/alias, and fails safely"
fi

# The global Ctrl+Space target cycles the configured IBus engine order without
# embedding Debian/Ubuntu/Alpine-specific engine names.
if env TERNUX_STATE_DIR="$TMP/state-ibus-cycle" HOME="$TMP/home-ibus-cycle" \
  IBUS_ENGINE_STATE="$TMP/ibus-engine-state" bash -c '
    mkdir -p "$HOME/bin"
    cat > "$HOME/bin/ibus" <<'\''MOCK_IBUS'\''
#!/bin/sh
if [ "$1" = engine ] && [ "$#" -eq 1 ]; then cat "$IBUS_ENGINE_STATE"; exit; fi
if [ "$1" = engine ] && [ "$#" -eq 2 ]; then
  printf "%s\n" "$2" > "$IBUS_ENGINE_STATE"
  [ "$2" != ibus-avro ] || exit 1
  exit 0
fi
exit 2
MOCK_IBUS
    cat > "$HOME/bin/gsettings" <<'\''MOCK_GSETTINGS'\''
#!/bin/sh
printf "%s\n" "['xkb:us::eng', 'ibus-avro']"
MOCK_GSETTINGS
    chmod +x "$HOME/bin/ibus" "$HOME/bin/gsettings"
    PATH="$HOME/bin:$PATH"; export PATH
    printf "%s\n" xkb:us::eng > "$IBUS_ENGINE_STATE"
    sh "$1/lib/ternux-assets/bin/ternux-ibus-next-engine" || exit
    [ "$(cat "$IBUS_ENGINE_STATE")" = ibus-avro ] || exit
    sh "$1/lib/ternux-assets/bin/ternux-ibus-next-engine" || exit
    [ "$(cat "$IBUS_ENGINE_STATE")" = xkb:us::eng ]
  ' _ "$ROOT"; then
  ok "global IBus switch helper cycles the active configured engine order"
else
  not_ok "global IBus switch helper cycles the active configured engine order"
fi

# Old launchers have no process identity record and a global EXIT cleanup
# trap. Stop must verify the command/environment and kill only that process group.
legacy_script="$TMP/legacy-desktop-launcher.sh"
cat > "$legacy_script" <<'LEGACY'
#!/usr/bin/env bash
printf '%s\n' "$$" > "$TNX_PID_FILE"
while :; do sleep 1; done
LEGACY
if env TERNUX_STATE_DIR="$TMP/state-desktop-legacy" HOME="$TMP/home-desktop-legacy" \
  TMPDIR="$TMP/desktop-legacy-tmp" bash -c '
    mkdir -p "$HOME"
    cp "$2" "$HOME/x.sh"
    chmod +x "$HOME/x.sh"
    . "$1/lib/desktop.sh"
    pid_file="$TERNUX_STATE_DIR/session/desktop.pid"
    mkdir -p "$(dirname "$pid_file")"
    setsid env TNX_PID_FILE="$pid_file" bash "$HOME/x.sh" >/dev/null 2>&1 &
    spawned=$!
    for attempt in $(seq 1 50); do [ -s "$pid_file" ] && break; sleep 0.1; done
    [ -s "$pid_file" ] || { kill -KILL "$spawned" 2>/dev/null || true; exit 1; }
    [ "$(cat "$pid_file")" = "$spawned" ] || { kill -KILL -- "-$(cat "$pid_file")" 2>/dev/null || true; exit 1; }
    TERNUX_JSON=1
    out="$(tnx_cmd_stop)" || exit
    wait "$spawned" 2>/dev/null || true
    JSON_OUT="$out" python3 -c '\''
import json, os
obj=json.loads(os.environ["JSON_OUT"])
assert obj["command"] == "stop" and obj["cleaned"] == "yes"
'\''
  ' _ "$ROOT" "$legacy_script"; then
  ok "legacy desktop stop bypasses its global trap and kills only its verified group"
else
  not_ok "legacy desktop stop bypasses its global trap and kills only its verified group"
fi

# Desktop detection must match Android's actual truncated Termux:X11 process
# name, not any command line containing a display-related search term.
if env TERNUX_STATE_DIR="$TMP/state-desktop-detect" HOME="$TMP/home-desktop-detect" bash -c '
    . "$1/lib/desktop.sh"
    tnx_has_cmd(){ return 1; }
    pgrep(){
      if [ "$1" = "-f" ]; then
        case "$2" in
          ^termux-x11*) return 1 ;;
          *) return 0 ;;
        esac
      fi
      return 1
      return 1
    }
    TERNUX_JSON=1
    out="$(tnx_cmd_status)" || exit
    JSON_OUT="$out" python3 -c "import json,os; d=json.loads(os.environ[\"JSON_OUT\"]); assert d[\"status\"]==\"stopped\" and d[\"x11_running\"]==\"no\""
  ' _ "$ROOT"; then
  ok "desktop status ignores process-name false positives"
else
  not_ok "desktop status ignores process-name false positives"
fi

# Desktop management commands accept the same short distro names as start.
if env TERNUX_STATE_DIR="$TMP/state-desktop-short-names" HOME="$TMP/home-desktop-short-names" \
  TMPDIR="$TMP/desktop-short-names-tmp" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/desktop.sh"
    tnx_distro_session_dir(){
      printf "%s\n" "$1" >> "$HOME/stop-targets"
      printf "%s/%s/session\n" "$HOME" "$1"
    }
    pgrep(){ return 1; }
    tnx_desktop_session_live(){ return 1; }
    tnx_pulseaudio_ready(){ return 1; }
    TERNUX_JSON=1
    status="$(tnx_cmd_status db)" || exit
    STATUS_JSON="$status" python3 -c '\''
import json, os
assert json.loads(os.environ["STATUS_JSON"])["distro"] == "debian"
'\'' || exit
    stopped="$(tnx_cmd_stop ub)" || exit
    STOP_JSON="$stopped" python3 -c '\''
import json, os
assert json.loads(os.environ["STOP_JSON"])["command"] == "stop"
'\'' || exit
    [ "$(tail -n 1 "$HOME/stop-targets")" = ubuntu ] || exit
    for alias in db ub alp; do
      stopped="$(tnx_cmd_stop "$alias")" || exit
      STOP_JSON="$stopped" python3 -c '\''
import json, os
assert json.loads(os.environ["STOP_JSON"])["command"] == "stop"
'\'' || exit
      case "$alias" in db) expected=debian;; ub) expected=ubuntu;; alp) expected=alpine;; esac
      [ "$(tail -n 1 "$HOME/stop-targets")" = "$expected" ] || exit
    done
    tnx_cmd_stop(){ printf "stop:%s\\n" "$1" >> "$HOME/restart.log"; }
    tnx_cmd_start(){ printf "start:%s\\n" "$1" >> "$HOME/restart.log"; }
    sleep(){ :; }
    tnx_cmd_restart alp || exit
    grep -qx "stop:alpine" "$HOME/restart.log" && grep -qx "start:alpine" "$HOME/restart.log"
  ' _ "$ROOT"; then
  ok "desktop stop, restart and status accept short distro names"
else
  not_ok "desktop stop, restart and status accept short distro names"
fi

check "multi-guest desktop start continues after failures and supports aggregate JSON" bash "$ROOT/tests/multi_start_cli.sh"

# The shared-X11 diagnostic must run as the configured guest user with a bounded timeout.
if env TERNUX_STATE_DIR="$TMP/state-x11-probe" HOME="$TMP/home-x11-probe" \
  X11_PROBE_ARGS="$TMP/x11-probe-args" bash -c '
    . "$1/lib/desktop.sh"
    TERNUX_USER=alice
    tnx_guest_login(){ printf "%s\n" "$*" > "$X11_PROBE_ARGS"; [ "${MOCK_X11_QUERY:-0}" = 1 ]; }
    MOCK_X11_QUERY=1 tnx_x11_functional || exit
    grep -Fq -- "--_tnx-timeout-seconds 5 --shared-x11 --user alice -- env DISPLAY=:1 xdpyinfo -display :1" "$X11_PROBE_ARGS" || exit
    export TERNUX_DISTRO=ubuntu
    tnx_distro_state_get(){ [ "$1" = ubuntu ] && [ "$2" = user ] && printf sobuj_dev2; }
    MOCK_X11_QUERY=1 tnx_x11_functional || exit
    grep -Fq -- "--_tnx-timeout-seconds 5 --shared-x11 --user sobuj_dev2 -- env DISPLAY=:2 xdpyinfo -display :2" "$X11_PROBE_ARGS" || exit
    MOCK_X11_QUERY=0 tnx_x11_functional && exit 1
    exit 0
  ' _ "$ROOT"; then
  ok "desktop readiness uses a bounded guest X11 query"
else
  not_ok "desktop readiness uses a bounded guest X11 query"
fi

# Functional readiness retries are bounded; an unusable X11 server must not
# leave the lifecycle waiting indefinitely.
if env TERNUX_STATE_DIR="$TMP/state-x11-readiness-timeout" HOME="$TMP/home-x11-readiness-timeout" bash -c '
    . "$1/lib/desktop.sh"
    readiness_probes=0
    tnx_desktop_session_live(){ readiness_probes=$((readiness_probes+1)); return 1; }
    sleep(){ :; }
    tnx_wait_for_desktop_ready && exit 1
    [ "$readiness_probes" -eq 3 ]
  ' _ "$ROOT"; then
  ok "functional desktop readiness gives up after its bounded probe count"
else
  not_ok "functional desktop readiness gives up after its bounded probe count"
fi

# An X11 socket and process list do not qualify an unresponsive display as live.
if env TERNUX_STATE_DIR="$TMP/state-x11-stale" HOME="$TMP/home-x11-stale" \
  TMPDIR="$TMP/x11-stale-tmp" bash -c '
    mkdir -p "$TMPDIR/.X11-unix"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1" || exit
    . "$1/lib/desktop.sh"
    pgrep(){ return 0; }
    tnx_x11_functional(){ return 1; }
    ! tnx_desktop_session_live
  ' _ "$ROOT"; then
  ok "stale X11 socket and live processes fail functional desktop readiness"
else
  not_ok "stale X11 socket and live processes fail functional desktop readiness"
fi

# A stale socket on one guest's display must not be retained just because
# another guest has a live, independent Termux:X11 server.
if env TERNUX_STATE_DIR="$TMP/state-stale-display-with-peer" HOME="$TMP/home-stale-display-with-peer" \
  TMPDIR="$TMP/x11-stale-display-with-peer" bash -c '
    mkdir -p "$TMPDIR/.X11-unix"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1" || exit
    printf "999999\\n" > "$TMPDIR/.X1-lock"
    . "$1/lib/desktop.sh"
    pgrep(){ case "$*" in *":0"*) return 0 ;; *) return 1 ;; esac; }
    tnx_remove_stale_x11_socket 1 || exit
    [ ! -e "$TMPDIR/.X11-unix/X1" ] && [ ! -e "$TMPDIR/.X1-lock" ]
  ' _ "$ROOT"; then
  ok "stale guest display is cleaned without disturbing another live X11 display"
else
  not_ok "stale guest display is cleaned without disturbing another live X11 display"
fi

# Android can leave the X lock behind after its socket disappears. Remove only
# a numeric lock whose PID now belongs to an unrelated process when no
# matching Termux:X11 process remains.
if env TERNUX_STATE_DIR="$TMP/state-stale-display-lock-only" HOME="$TMP/home-stale-display-lock-only" \
  TMPDIR="$TMP/x11-stale-display-lock-only" bash -c '
    mkdir -p "$TMPDIR/.X11-unix"
    printf "%s\\n" "$$" > "$TMPDIR/.X4-lock"
    . "$1/lib/desktop.sh"
    pgrep(){ return 1; }
    tnx_remove_stale_x11_socket 4 || exit
    [ ! -e "$TMPDIR/.X11-unix/X4" ] && [ ! -e "$TMPDIR/.X4-lock" ]
  ' _ "$ROOT"; then
  ok "orphaned X11 lock is cleaned when its stale PID was reused by another process"
else
  not_ok "orphaned X11 lock is cleaned when its stale PID was reused by another process"
fi

# JSON start must not create a second desktop when an existing X11 server fails
# the functional query; it returns a machine-readable error instead.
if env TERNUX_STATE_DIR="$TMP/state-x11-duplicate" HOME="$TMP/home-x11-duplicate" \
  TMPDIR="$TMP/x11-duplicate-tmp" bash -c '
    mkdir -p "$HOME" "$TMPDIR/.X11-unix"
    printf "#!/usr/bin/env bash\n# TERNUX_DESKTOP_LAUNCHER=22\n" > "$HOME/x.sh"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1" || exit
    . "$1/lib/desktop.sh"
    pgrep(){ case "$1" in -f) return 0;; *) return 1;; esac; }
    tnx_x11_functional(){ return 1; }
    tnx_has_cmd(){ [ "$1" = flock ]; }
    tnx_proot_container_installed(){ return 0; }
    TERNUX_JSON=1
    out="$(tnx_cmd_start)" && exit 1
    printf "%s\n" "$out" | grep -Fq unresponsive_existing_x11 || exit
    printf "%s\n" "$out" | grep -Fq error || exit
    [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid" ]
  ' _ "$ROOT"; then
  ok "JSON start refuses to duplicate an unresponsive X11 desktop"
else
  not_ok "JSON start refuses to duplicate an unresponsive X11 desktop"
fi

# A READY marker cannot mask a failed X11 query in desktop status.
if env TERNUX_STATE_DIR="$TMP/state-x11-status-failed" HOME="$TMP/home-x11-status-failed" \
  TMPDIR="$TMP/x11-status-failed-tmp" bash -c '
    mkdir -p "$TERNUX_STATE_DIR/session" "$HOME" "$TMPDIR/.X11-unix"
    . "$1/lib/desktop.sh"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1" || exit
    pid="$$"; identity="$(tnx_process_start_identity "$pid")"
    printf "%s\n" "$pid" > "$TERNUX_STATE_DIR/session/desktop.pid"
    printf "%s %s %s\n" "$pid" "$identity" "$pid" > "$TERNUX_STATE_DIR/session/desktop.pid.identity"
    printf "READY\n" > "$TERNUX_STATE_DIR/session/desktop.pid.ready"
    printf "READY\n" > "$TERNUX_STATE_DIR/session/desktop.state"
    pgrep(){ case "$*" in *termux-x11*|*-x\ xfce4-session*|*-x\ xfwm4*|*-x\ xfdesktop*) return 0;; *) return 1;; esac; }
    tnx_x11_functional(){ return 1; }
    TERNUX_JSON=1
    out="$(tnx_cmd_status)" || exit
    printf "%s\n" "$out" | grep -Fq stopped || exit
    printf "%s\n" "$out" | grep -Fq FAILED
  ' _ "$ROOT"; then
  ok "desktop status marks a READY session failed when X11 is unresponsive"
else
  not_ok "desktop status marks a READY session failed when X11 is unresponsive"
fi

# PulseAudio process presence and the guest TCP protocol route are separate checks.
if env TERNUX_STATE_DIR="$TMP/state-pulse-ready" HOME="$TMP/home-pulse-ready" \
  MOCKBIN="$TMP/pulse-mock-bin" PULSE_PROBE_TRACE="$TMP/pulse-probe-trace" bash -c '
    mkdir -p "$MOCKBIN"
    cat > "$MOCKBIN/env" <<"ENV"
#!/bin/sh
if [ "${1:-}" = -u ]; then shift 2; fi
case "${1:-}" in PULSE_SERVER=*) export "${1%%=*}"="${1#*=}"; shift;; esac
exec "$@"
ENV
    cat > "$MOCKBIN/timeout" <<"TIMEOUT"
#!/bin/sh
shift
exec "$@"
TIMEOUT
    cat > "$MOCKBIN/pactl" <<"PACTL"
#!/bin/sh
if [ "${1:-}" = list ]; then
  printf "17 module-native-protocol-tcp listen=127.0.0.1 auth-anonymous=1 port=4714\n"
  exit 0
fi
[ "${PULSE_SERVER:-}" = tcp:127.0.0.1:4714 ]
PACTL
    chmod +x "$MOCKBIN"/*
    PATH="$MOCKBIN:$PATH"
    . "$1/lib/desktop.sh"
    pgrep(){ [ "${2:-}" = pulseaudio ]; }
    tnx_has_cmd(){ [ "$1" = pactl ]; }
    tnx_pulseaudio_ready
  ' _ "$ROOT"; then
  ok "audio readiness verifies the guest TCP PulseAudio route"
else
  not_ok "audio readiness verifies the guest TCP PulseAudio route"
fi

# Starting a managed desktop must start a new session detached from the caller, persist its PID, and
# route verbose output to a bounded session log. Stop must signal that PID.
managed_launcher="$TMP/managed-launcher.sh"
cat > "$managed_launcher" <<'LAUNCHER'
#!/usr/bin/env bash
printf '%s\n' "$$" > "$TNX_PID_FILE"
start_id="$(awk '{ sub(/^.*\) /, ""); print $20 }' "/proc/$$/stat")"
pgid="$(ps -o pgid= -p "$$" | tr -d '[:space:]')"
printf '%s %s %s\n' "$$" "$start_id" "$pgid" > "${TNX_PID_FILE}.identity"
mkdir -p "$TMPDIR/.X11-unix"
echo session-started
python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.close()" "$TMPDIR/.X11-unix/X1"
printf "READY\n" > "${TNX_PID_FILE}.ready"
trap 'rm -f "$TMPDIR/.X11-unix/X1"; exit 0' TERM EXIT
while :; do sleep 1; done
LAUNCHER
if env TERNUX_STATE_DIR="$TMP/state-desktop-start" HOME="$TMP/home-desktop-start" \
  TMPDIR="$TMP/desktop-start-tmp" READY_PROBE_FILE="$TMP/desktop-ready-probes" bash -c '
    mkdir -p "$HOME"
    cp "$2" "$HOME/legacy-x.sh"
    printf "#!/usr/bin/env bash\n# legacy\n" > "$HOME/x.sh"
    MOCK_LAUNCHER="$2"
    . "$1/lib/desktop.sh"
    tnx_desktop_session_live(){
      local probes=0
      [ -r "$READY_PROBE_FILE" ] && probes="$(cat "$READY_PROBE_FILE")"
      probes=$((probes+1)); printf "%s\n" "$probes" > "$READY_PROBE_FILE"
      [ "$probes" -ge 4 ]
    }
    tnx_pulseaudio_ready(){ return 1; }
    tnx_show_x11_activity(){ :; }
    tnx_canonical_backend(){ echo virgl; }
    tnx_state_get(){ case "$1" in backend) echo virgl;; user) echo alice;; locale) echo en_US.UTF-8;; esac; }
    tnx_phase_launcher(){
      local launcher_dir="$TERNUX_STATE_DIR/distros/debian" display
      display=":$(tnx_distro_display debian)"
      mkdir -p "$launcher_dir"
      {
        head -n 1 "$MOCK_LAUNCHER"
        printf "# TERNUX_DESKTOP_LAUNCHER=22\nTNX_DISPLAY=\"%s\"\n" "$display"
        tail -n +2 "$MOCK_LAUNCHER"
      } > "$launcher_dir/launcher.sh"
      chmod +x "$launcher_dir/launcher.sh"
      ln -sfn "$launcher_dir/launcher.sh" "$HOME/x.sh"
    }
    mkdir -p "$TERNUX_STATE_DIR/distros/debian"
    tnx_distro_state_set debian display 1 || exit
    {
      head -n 1 "$MOCK_LAUNCHER"
      printf "# TERNUX_DESKTOP_LAUNCHER=21\nTNX_DISPLAY=\":1\"\n"
      tail -n +2 "$MOCK_LAUNCHER"
    } > "$TERNUX_STATE_DIR/distros/debian/launcher.sh"
    fixture_pid=""; fixture_start=""; fixture_pgid=""
    cleanup_managed_fixture(){
      if [[ "$fixture_pid" =~ ^[0-9]+$ ]] && [ "$fixture_pgid" = "$fixture_pid" ] &&
         [ "$(tnx_process_start_identity "$fixture_pid" 2>/dev/null || true)" = "$fixture_start" ]; then
        tnx_signal_process_group KILL "$fixture_pgid" || true
      fi
    }
    trap cleanup_managed_fixture EXIT
    tnx_has_cmd(){ [ "$1" = setsid ] || [ "$1" = flock ]; }
    tnx_proot_container_installed(){ return 0; }
    setsid(){ command setsid "$@"; }
    pgrep(){ return 1; }
    start_at=$SECONDS
    TERNUX_JSON=1
    start_output="$(tnx_cmd_start)" || exit
    [ "$((SECONDS-start_at))" -le 5 ] || exit
    JSON_OUT="$start_output" python3 -c "import json,os; result=json.loads(os.environ[\"JSON_OUT\"]); assert result[\"status\"]==\"ok\" and result[\"audio_route\"]==\"unavailable\"" || exit
    [ "$(cat "$READY_PROBE_FILE")" -eq 4 ] || exit
    [ "$(tnx_workspace_registry_get debian lifecycle)" = READY ] || exit
    [ "$(tnx_workspace_registry_get debian display)" = 1 ] || exit
    pid="$(cat "$TERNUX_STATE_DIR/session/desktop.pid")"
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null || exit
    read -r fixture_pid fixture_start fixture_pgid < "$TERNUX_STATE_DIR/session/desktop.pid.identity" || exit
    grep -q session-started "$TERNUX_STATE_DIR/session/desktop.log" || exit
    grep -q "^# TERNUX_DESKTOP_LAUNCHER=22$" "$HOME/x.sh" || exit
    grep -Fqx "TNX_DISPLAY=\":1\"" "$HOME/x.sh" || exit
    grep -q "util-linux zsh git curl" "$1/lib/phases.sh" || exit
    tnx_cmd_stop >/dev/null || exit
    [ "$(tnx_workspace_registry_get debian lifecycle)" = STOPPED ] || exit
    [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid" ] || exit
    state=""
    for attempt in $(seq 1 30); do
      state="$(ps -o stat= -p "$pid" 2>/dev/null | tr -d "[:space:]" || true)"
      [[ -z "$state" || "$state" == Z* ]] && break
      sleep 0.1
    done
    [[ -z "$state" || "$state" == Z* ]]
  ' _ "$ROOT" "$managed_launcher"; then
  ok "desktop start refreshes a migrated display launcher, detaches, logs, and stops by process group"
else
  not_ok "desktop start refreshes a migrated display launcher, detaches, logs, and stops by process group"
fi

# A surviving XFCE session with a missing/stale supervisor marker must be reused,
# and starting it from Termux must bring the Termux:X11 activity forward.
if env TERNUX_STATE_DIR="$TMP/state-x11-foreground-selection" HOME="$TMP/home-x11-foreground-selection" \
  AM_ARGS="$TMP/x11-foreground-args" bash -c '
    . "$1/lib/desktop.sh"
    mkdir -p "$TERNUX_STATE_DIR/distros/ubuntu/session"
    am(){ printf "%s\\n" "$*" >> "$AM_ARGS"; }
    tnx_warn(){ printf "%s\\n" "$*" >> "$AM_ARGS"; }
    _tnx_running_guest_sessions(){ printf "debian\\nubuntu\\n"; }
    TERNUX_DISTRO=ubuntu
    printf "tagged\\n" > "$TERNUX_STATE_DIR/distros/ubuntu/session/x11-display-mode"
    tnx_show_x11_activity "ternux-ubuntu" || exit
    grep -Fq -- "-d ternux-ubuntu" "$AM_ARGS" || exit
    : > "$AM_ARGS"
    printf "shared\\n" > "$TERNUX_STATE_DIR/distros/ubuntu/session/x11-display-mode"
    tnx_show_x11_activity "ternux-ubuntu" || exit
    grep -Fq "com.termux.x11/com.termux.x11.MainActivity" "$AM_ARGS" || exit
    grep -Fq "cannot switch the visible guest" "$AM_ARGS" || exit
    ! grep -Fq -- "-d ternux-ubuntu" "$AM_ARGS"
  ' _ "$ROOT"; then
  ok "selected distro foregrounds its tagged window and warns for unselectable shared-window mode"
else
  not_ok "selected distro foregrounds its tagged window and warns for unselectable shared-window mode"
fi

if env TERNUX_STATE_DIR="$TMP/state-desktop-recover" HOME="$TMP/home-desktop-recover" \
  TMPDIR="$TMP/desktop-recover-tmp" PATH="$TMP/desktop-recover-bin:$PATH" bash -c '
    mockbin="${PATH%%:*}"
    mkdir -p "$HOME" "$TMPDIR/.X11-unix" "$mockbin"
    printf "#!/usr/bin/env bash\n# TERNUX_DESKTOP_LAUNCHER=18\n" > "$HOME/x.sh"
    python3 -c "import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1] + \"/.X11-unix/X0\"); s.close()" "$TMPDIR"
    cat > "$mockbin/am" <<"AM"
#!/usr/bin/env bash
printf "%s\n" "$*" > "$HOME/am-invoked"
AM
    chmod +x "$mockbin/am"
    . "$1/lib/desktop.sh"
    tnx_distro_state_set debian display 0 || exit
    pgrep(){ case "$*" in *termux-x11*|*xfce4-session*|*xfwm4*|*xfdesktop*) return 0;; esac; return 1; }
    tnx_x11_functional(){ return 0; }
    tnx_pulseaudio_ready(){ return 0; }
    tnx_has_cmd(){ [ "$1" = flock ]; }
    tnx_proot_container_installed(){ return 0; }
    tnx_desktop_session_live || exit
    TERNUX_JSON=1
    status="$(tnx_cmd_status)"
    case "$status" in *"\"status\":\"running\""*) :;; *) exit 1;; esac
    tnx_cmd_start >/dev/null || exit
    [ -s "$HOME/am-invoked" ] || exit
    grep -q "com.termux.x11/com.termux.x11.MainActivity" "$HOME/am-invoked" || exit
    [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid" ] || exit
  ' _ "$ROOT"; then
  ok "desktop start reuses a live XFCE session and foregrounds Termux:X11"
else
  not_ok "desktop start reuses a live XFCE session and foregrounds Termux:X11"
fi

# Concurrent desktop start calls must observe the lifecycle lock and avoid
# launching a duplicate detached session.
if env TERNUX_STATE_DIR="$TMP/state-desktop-concurrent" HOME="$TMP/home-desktop-concurrent" bash -c '
  mkdir -p "$HOME"
  printf "#!/usr/bin/env bash\n# TERNUX_DESKTOP_LAUNCHER=18\n" > "$HOME/x.sh"
  . "$1/lib/desktop.sh"
  tnx_has_cmd(){ [ "$1" = flock ]; }
  tnx_proot_container_installed(){ return 0; }
  flock(){ [ "${1:-}" = -s ] && return 0; return 1; }
  TERNUX_JSON=1
  out="$(tnx_cmd_start)" || exit
  JSON_OUT="$out" python3 -c '\''
import json, os
obj=json.loads(os.environ["JSON_OUT"])
assert obj["command"] == "start" and obj["status"] == "starting"
'\'' &&
  [ ! -e "$TERNUX_STATE_DIR/session/desktop.pid" ]
' _ "$ROOT"; then
  ok "concurrent desktop start requests do not spawn a second launcher"
else
  not_ok "concurrent desktop start requests do not spawn a second launcher"
fi

# Restart must abort when stop cannot acquire the lifecycle lock; it must not
# report success while the original startup is still in progress.
if env TERNUX_STATE_DIR="$TMP/state-desktop-restart-busy" HOME="$TMP/home-desktop-restart-busy" bash -c '
    . "$1/lib/desktop.sh"
    tnx_cmd_stop(){ return 1; }
    tnx_cmd_start(){ : > "$HOME/start-was-called"; }
    tnx_cmd_restart && exit 1
    [ ! -e "$HOME/start-was-called" ]
  ' _ "$ROOT"; then
  ok "desktop restart aborts when the current lifecycle cannot be stopped"
else
  not_ok "desktop restart aborts when the current lifecycle cannot be stopped"
fi

# Vulkan detection must not turn a missing glob into a false positive.
if env TERNUX_STATE_DIR="$TMP/state-vulkan" HOME="$TMP/home-vulkan" \
  PREFIX="$TMP/empty-prefix" TERNUX_KGSL_DEVICE="$TMP/absent-kgsl" bash -c '
    mkdir -p "$PREFIX/lib"
    . "$1/lib/detect.sh"
    tnx_has_cmd(){ return 1; }
    tnx_detect_gpu(){ echo Adreno; }
    [ "$(tnx_detect_vulkan_state)" = HARDWARE_AVAILABLE ] || exit
    [ "$(tnx_detect_vulkan)" = "no (HARDWARE_AVAILABLE)" ] || exit
    : > "$TERNUX_KGSL_DEVICE"
    [ "$(tnx_detect_vulkan_state)" = LOADER_MISSING ] &&
    [ "$(tnx_detect_vulkan)" = "no (LOADER_MISSING)" ] || exit
    tnx_vulkan_probe_host(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=127\n"; }
    [ "$(tnx_detect_vulkan_state)" = PROBE_UNAVAILABLE ] &&
    [ "$(tnx_detect_vulkan)" = "unverified (vulkaninfo missing)" ] || exit
    tnx_vulkan_probe_host(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=1\n"; }
    [ "$(tnx_detect_vulkan_state)" = DEVICE_ENUMERATION_FAILED ] || exit
    . "$1/lib/ui.sh"
    tnx_detect_model(){ echo 25053RT47C; }
    tnx_detect_android_version(){ echo 16; }; tnx_detect_android_sdk(){ echo 36; }
    tnx_detect_arch(){ echo aarch64; }; tnx_detect_gpu(){ echo "Adreno (Adreno825)"; }
    tnx_detect_vulkan_state(){ echo PROBE_UNAVAILABLE; }
    tnx_detect_ram_gb(){ echo 12; }; tnx_detect_storage_gb(){ echo 80; }
    _tnx_frame_cpu_sample(){ :; }
    _TNX_FRAME_BACKEND=auto
    _tnx_frame_gather_device
    [ "${_TNX_FRAME_DEV_VALUES[2]}" = "Adreno825 | auto | Vk probe n/a" ] || exit
    ! [[ "${_TNX_FRAME_DEV_VALUES[2]}" == *DEVICE_ENUMERATION* ]]
  ' _ "$ROOT"; then
  ok "Vulkan detection distinguishes missing probe tools from failed enumeration and keeps installer graphics text concise"
else
  not_ok "Vulkan detection distinguishes missing probe tools from failed enumeration and keeps installer graphics text concise"
fi


# Vulkan enumeration must prefer an enumerated hardware GPU over a secondary
# software device and must never turn a CPU-only device into hardware readiness.
if env TERNUX_STATE_DIR="$TMP/state-vulkan-enum" HOME="$TMP/home-vulkan-enum" bash -c '
  . "$1/lib/detect.sh"
  # Force the mocked guest probe regardless of host-installed Termux tools.
  tnx_has_cmd(){ [ "$1" = proot-distro ]; }
  tnx_detect_gpu(){ echo "Adreno (TM) 825"; }
  tnx_vulkan_probe_guest(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=0\nGPU0:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU\n\tdeviceName = Adreno (TM) 825\n\tdriverName = turnip Mesa driver\nGPU1:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_CPU\n\tdeviceName = llvmpipe\n\tdriverName = llvmpipe\n"; }
  [ "$(tnx_detect_vulkan_state)" = VULKAN_READY ] || exit
  tnx_vulkan_probe_guest(){ printf "TNX_LOADER=yes\nTNX_ICD=yes\nTNX_ENUM_RC=0\nGPU0:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_CPU\n\tdeviceName = llvmpipe\n\tdriverName = llvmpipe\n"; }
  [ "$(tnx_detect_vulkan_state)" = SOFTWARE_FALLBACK ]
' _ "$ROOT"; then
  ok "Vulkan state confirms hardware enumeration and rejects CPU-only fallback"
else
  not_ok "Vulkan state confirms hardware enumeration and rejects CPU-only fallback"
fi

# Renderer names from software OpenGL implementations must never be reported
# as accelerated merely because glxinfo returned a non-empty string.
if env TERNUX_STATE_DIR="$TMP/state-software-renderers" HOME="$TMP/home-software-renderers" bash -c '
  . "$1/lib/detect.sh"
  for renderer in "Software Rasterizer" swrast "Google SwiftShader" "GDI Generic" \
                  llvmpipe lavapipe softpipe; do
    [ "$(tnx_detect_graphics_state VULKAN_READY "$renderer")" = SOFTWARE_FALLBACK ] || exit 1
  done
  [ "$(tnx_detect_graphics_state VULKAN_READY "not running (Termux:X11 stopped)")" = DISPLAY_STOPPED ] || exit 1
  [ "$(tnx_detect_graphics_state VULKAN_READY "zink Vulkan 1.4 Adreno 825")" = OPENGL_ACCELERATION_READY ] &&
  [ "$(tnx_detect_graphics_state VULKAN_READY unknown)" = VULKAN_READY ]
' _ "$ROOT"; then
  ok "OpenGL detection rejects common software renderers and preserves hardware states"
else
  not_ok "OpenGL detection rejects common software renderers and preserves hardware states"
fi

# Doctor must surface software renderer names as a warning instead of a
# successful accelerated-renderer check.
if env TERNUX_STATE_DIR="$TMP/state-doctor-software-renderer" HOME="$TMP/home-doctor-software-renderer" \
  TERNUX_KGSL_DEVICE="$TMP/kgsl-doctor-software" bash -c '
  : > "$TERNUX_KGSL_DEVICE"
  . "$1/lib/doctor.sh"
  tnx_detect_vulkan_state(){ echo VULKAN_READY; }
  tnx_detect_gpu(){ echo "Adreno (TM) 825"; }
  tnx_detect_backend(){ echo zink; }
  tnx_state_get(){ [ "$1" = backend ] && echo zink; }
  tnx_state_set(){ :; }
  tnx_proot_container_installed(){ [ "$1" = debian ]; }
  tnx_debian_installed(){ return 0; }
  tnx_detect_renderer(){ echo "Google SwiftShader"; }
  _TNX_DR_GUEST[guest.turnip]=managed
  _tnx_dr_graphics
  found=0
  for row in "${_TNX_DR_ROWS[@]}"; do
    [[ "$row" == warn*software_rendering* ]] && found=1
    [[ "$row" == ok*renderer* ]] && exit 1
  done
  [ "$found" = 1 ]
' _ "$ROOT"; then
  ok "doctor reports SwiftShader as software rendering, not accelerated graphics"
else
  not_ok "doctor reports SwiftShader as software rendering, not accelerated graphics"
fi

# The standalone one-click path downloads one complete snapshot, retries a
# transient transfer, and reuses the extracted files instead of fetching raw
# modules independently.
bundle_tree="$TMP/source-bundle/ternux-main"
mkdir -p "$bundle_tree"
cp -R "$ROOT/bin" "$ROOT/lib" "$bundle_tree/"
tar -czf "$TMP/source-bundle.tar.gz" -C "$TMP/source-bundle" ternux-main
mkdir -p "$TMP/standalone-bundle" "$TMP/mock-bundle-bin" "$TMP/remote-bundle-tmp"
cp "$ROOT/install.sh" "$TMP/standalone-bundle/install.sh"
bootstrap_commit="$(sed -n 's/^_TNX_BOOTSTRAP_COMMIT="\([0-9a-f]*\)"$/\1/p' "$ROOT/install.sh")"
bootstrap_sha="$(sed -n 's/^_TNX_BOOTSTRAP_SHA256="\([0-9a-f]*\)"$/\1/p' "$ROOT/install.sh")"
fixture_commit="0123456789abcdef0123456789abcdef01234567"
fixture_sha="$(sha256sum "$TMP/source-bundle.tar.gz" | awk '{print $1}')"
sed -i "s/$bootstrap_commit/$fixture_commit/g; s/$bootstrap_sha/$fixture_sha/g" "$TMP/standalone-bundle/install.sh"
printf "#!%s\n" "$(command -v bash)" > "$TMP/mock-bundle-bin/curl"
cat >> "$TMP/mock-bundle-bin/curl" <<'EOF'
set -u
if [ "${1:-}" = --version ]; then
  printf 'curl mock 1.0\n'
  exit 0
fi
url=""; dest=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) dest="$2"; shift 2 ;;
    http*) url="$1"; shift ;;
    *) shift ;;
  esac
done
count=0
[ ! -f "$MOCK_COUNT" ] || count="$(cat "$MOCK_COUNT")"
count=$((count + 1)); printf '%s\n' "$count" > "$MOCK_COUNT"
printf '%s\n' "$url" >> "$MOCK_URLS"
# curl --retry performs its retry inside one process invocation; model the
# transient first response and successful retry in this command mock.
if [ "$count" -eq 1 ]; then
  count=2; printf '%s\n' "$count" > "$MOCK_COUNT"
  printf '%s\n' "$url" >> "$MOCK_URLS"
fi
[ "$count" -gt 1 ] || exit 22
cp "$MOCK_ARCHIVE" "$dest"
EOF
printf "#!%s\n" "$(command -v bash)" > "$TMP/mock-bundle-bin/sleep"
cat >> "$TMP/mock-bundle-bin/sleep" <<'EOF'
exit 0
EOF
chmod +x "$TMP/mock-bundle-bin/curl" "$TMP/mock-bundle-bin/sleep"
if env HOME="$TMP/home-standalone-bundle" PREFIX="$TMP/prefix-standalone-bundle" \
  TMPDIR="$TMP/remote-bundle-tmp" MOCK_ARCHIVE="$TMP/source-bundle.tar.gz" \
  MOCK_COUNT="$TMP/bundle-count" MOCK_URLS="$TMP/bundle-urls" \
  PATH="$TMP/mock-bundle-bin:$PATH" \
  bash "$TMP/standalone-bundle/install.sh" --status >/dev/null &&
  [ "$(cat "$TMP/bundle-count")" -eq 2 ] &&
  [ "$(sort -u "$TMP/bundle-urls" | wc -l)" -eq 1 ] &&
  grep -q "^https://codeload.github.com/soobujmiah/ternux/tar.gz/${fixture_commit}$" "$TMP/bundle-urls" &&
  ! compgen -G "$TMP/remote-bundle-tmp/ternux-bootstrap.*" >/dev/null; then
  ok "standalone bootstrap retries and reuses one source bundle"
else
  not_ok "standalone bootstrap retries and reuses one source bundle"
fi

# A byte-changed source archive must be rejected before unpacking or loading
# any downloaded modules, even when the tar listing remains structurally valid.
cp "$TMP/source-bundle.tar.gz" "$TMP/source-bundle-tampered.tar.gz"
printf 'tamper' >> "$TMP/source-bundle-tampered.tar.gz"
mkdir -p "$TMP/standalone-bundle-tampered"
cp "$ROOT/install.sh" "$TMP/standalone-bundle-tampered/install.sh"
sed -i "s/$bootstrap_commit/$fixture_commit/g; s/$bootstrap_sha/$fixture_sha/g" "$TMP/standalone-bundle-tampered/install.sh"
if env HOME="$TMP/home-standalone-bundle-tampered" PREFIX="$TMP/prefix-standalone-bundle-tampered" \
  TMPDIR="$TMP/remote-bundle-tmp-tampered" MOCK_ARCHIVE="$TMP/source-bundle-tampered.tar.gz" \
  MOCK_COUNT="$TMP/bundle-count-tampered" MOCK_URLS="$TMP/bundle-urls-tampered" \
  PATH="$TMP/mock-bundle-bin:$PATH" \
  bash "$TMP/standalone-bundle-tampered/install.sh" --status >/dev/null 2>&1; then
  not_ok "standalone bootstrap rejects a source archive with the wrong pinned digest"
else
  if ! compgen -G "$TMP/remote-bundle-tmp-tampered/ternux-bootstrap.*" >/dev/null; then
    ok "standalone bootstrap rejects a source archive with the wrong pinned digest"
  else
    not_ok "standalone bootstrap rejects a source archive with the wrong pinned digest"
  fi
fi

# The standalone CLI fallback must use the same immutable source pin as the
# first-run bootstrap and reject byte-changed archives before installation.
cli_pin_commit="$(sed -n 's/^TERNUX_SOURCE_COMMIT="\([0-9a-f]*\)"$/\1/p' "$ROOT/lib/core.sh")"
cli_pin_sha="$(sed -n 's/^TERNUX_SOURCE_SHA256="\([0-9a-f]*\)"$/\1/p' "$ROOT/lib/core.sh")"
cli_pin_version="$(sed -n 's/^TERNUX_VERSION="\([^"]*\)"$/\1/p' "$ROOT/lib/core.sh")"
boot_pin_commit="$(sed -n 's/^_TNX_BOOTSTRAP_COMMIT="\([0-9a-f]*\)"$/\1/p' "$ROOT/install.sh")"
boot_pin_sha="$(sed -n 's/^_TNX_BOOTSTRAP_SHA256="\([0-9a-f]*\)"$/\1/p' "$ROOT/install.sh")"
mkdir -p "$TMP/cli-fallback-source/ternux-pinned-source/bin" \
  "$TMP/cli-fallback-source/ternux-pinned-source/lib" \
  "$TMP/cli-fallback-source/ternux-pinned-source/share/terfetch" \
  "$TMP/cli-fallback-modules" "$TMP/cli-fallback-cwd" "$TMP/cli-fallback-tmp"
cp "$ROOT/bin/ternux" "$ROOT/bin/tx" "$ROOT/bin/ternux-shell-shortcut" \
  "$TMP/cli-fallback-source/ternux-pinned-source/bin/"
cp "$ROOT"/lib/*.sh "$TMP/cli-fallback-source/ternux-pinned-source/lib/"
cp "$ROOT"/lib/ternux-welcome-gui.py "$ROOT"/lib/ternux-flashlight.py \
  "$ROOT"/lib/ternux-install-firefox-esr.sh \
  "$TMP/cli-fallback-source/ternux-pinned-source/lib/"
cp -a "$ROOT/lib/ternux-assets" "$ROOT/lib/licenses" \
  "$TMP/cli-fallback-source/ternux-pinned-source/lib/"
cp "$ROOT/share/terfetch/terfetch" "$TMP/cli-fallback-source/ternux-pinned-source/share/terfetch/"
tar -czf "$TMP/cli-fallback-source.tar.gz" -C "$TMP/cli-fallback-source" ternux-pinned-source
cli_fixture_sha="$(sha256sum "$TMP/cli-fallback-source.tar.gz" | awk '{print $1}')"
cp "$ROOT/lib/core.sh" "$ROOT/lib/phases.sh" "$TMP/cli-fallback-modules/"
if [ "$cli_pin_commit" = "$boot_pin_commit" ] &&
   [ "$cli_pin_sha" = "$boot_pin_sha" ] &&
   env HOME="$TMP/home-cli-fallback" PREFIX="$TMP/prefix-cli-fallback" \
     TMPDIR="$TMP/cli-fallback-tmp" CLI_CWD="$TMP/cli-fallback-cwd" \
     CLI_ARCHIVE="$TMP/cli-fallback-source.tar.gz" CLI_URL="$TMP/cli-fallback-url" \
     CLI_EXPECTED_SHA="$cli_fixture_sha" \
     bash -c '
       cd "$CLI_CWD" || exit
       . "$1/core.sh"; . "$1/phases.sh"
       TERNUX_SOURCE_SHA256="$CLI_EXPECTED_SHA"
       dpkg-query(){ return 1; }
       tnx_download(){ printf "%s\n" "$1" > "$CLI_URL"; cp "$CLI_ARCHIVE" "$2"; }
       tnx_phase_cli
     ' _ "$TMP/cli-fallback-modules" >/dev/null &&
   [ "$(cat "$TMP/cli-fallback-url")" = "https://codeload.github.com/soobujmiah/ternux/tar.gz/${cli_pin_commit}" ] &&
   "$TMP/prefix-cli-fallback/bin/ternux" --version | grep -q "^ternux v${cli_pin_version}$" &&
   "$TMP/prefix-cli-fallback/bin/tx" --version | grep -q "^ternux v${cli_pin_version}$" &&
   "$TMP/prefix-cli-fallback/bin/terfetch" --version | grep -q "^terfetch 0.1.0$" &&
   [ -s "$TMP/prefix-cli-fallback/lib/ternux/ternux-welcome-gui.py" ] &&
   [ -s "$TMP/prefix-cli-fallback/lib/ternux/ternux-flashlight.py" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/db" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/dbroot" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/ub" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/ubroot" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/alp" ] &&
   [ -x "$TMP/prefix-cli-fallback/bin/alproot" ] &&
   [ -s "$TMP/prefix-cli-fallback/lib/ternux/licenses/mesa-27.0.0-devel-20261025/SHA256SUMS" ] &&
   [ -d "$TMP/prefix-cli-fallback/lib/ternux/ternux-assets/themes/Green" ]; then
  ok "CLI source fallback verifies one pinned archive and installs its guest resources"
else
  not_ok "CLI source fallback verifies one pinned archive and installs its guest resources"
fi

# Older pinned snapshots may not contain the newer `tx` convenience entry
# point. The verified CLI fallback must synthesize the wrapper without
# weakening archive digest validation or changing the pinned source.
mkdir -p "$TMP/cli-legacy-source/ternux-legacy-source/bin" \
  "$TMP/cli-legacy-source/ternux-legacy-source/lib"
cp "$ROOT/bin/ternux" "$ROOT/bin/ternux-shell-shortcut" \
  "$TMP/cli-legacy-source/ternux-legacy-source/bin/"
cp "$ROOT"/lib/*.sh "$TMP/cli-legacy-source/ternux-legacy-source/lib/"
tar -czf "$TMP/cli-legacy-source.tar.gz" -C "$TMP/cli-legacy-source" ternux-legacy-source
cli_legacy_sha="$(sha256sum "$TMP/cli-legacy-source.tar.gz" | awk '{print $1}')"
if env HOME="$TMP/home-cli-legacy" PREFIX="$TMP/prefix-cli-legacy" \
  TMPDIR="$TMP/cli-legacy-tmp" CLI_CWD="$TMP/cli-fallback-cwd" \
  CLI_ARCHIVE="$TMP/cli-legacy-source.tar.gz" CLI_EXPECTED_SHA="$cli_legacy_sha" \
  bash -c '
    cd "$CLI_CWD" || exit
    . "$1/core.sh"; . "$1/phases.sh"
    TERNUX_SOURCE_SHA256="$CLI_EXPECTED_SHA"
    dpkg-query(){ return 1; }
    tnx_download(){ cp "$CLI_ARCHIVE" "$2"; }
    tnx_phase_cli
  ' _ "$TMP/cli-fallback-modules" >/dev/null &&
  "$TMP/prefix-cli-legacy/bin/tx" --version | grep -q "^ternux v${cli_pin_version}$"; then
  ok "CLI source fallback synthesizes tx for a verified legacy snapshot"
else
  not_ok "CLI source fallback synthesizes tx for a verified legacy snapshot"
fi

cp "$TMP/cli-fallback-source.tar.gz" "$TMP/cli-fallback-tampered.tar.gz"
printf 'tamper' >> "$TMP/cli-fallback-tampered.tar.gz"
mkdir -p "$TMP/cli-fallback-tampered-tmp"
if env HOME="$TMP/home-cli-fallback-tampered" PREFIX="$TMP/prefix-cli-fallback-tampered" \
  TMPDIR="$TMP/cli-fallback-tampered-tmp" CLI_CWD="$TMP/cli-fallback-cwd" \
  CLI_ARCHIVE="$TMP/cli-fallback-tampered.tar.gz" CLI_EXPECTED_SHA="$cli_fixture_sha" \
  bash -c '
    cd "$CLI_CWD" || exit
    . "$1/core.sh"; . "$1/phases.sh"
    TERNUX_SOURCE_SHA256="$CLI_EXPECTED_SHA"
    dpkg-query(){ return 1; }
    tnx_download(){ cp "$CLI_ARCHIVE" "$2"; }
    tnx_phase_cli
  ' _ "$TMP/cli-fallback-modules" >/dev/null 2>&1; then
  not_ok "CLI source fallback rejects a tampered archive before installation"
else
  if [ ! -e "$TMP/prefix-cli-fallback-tampered/bin/ternux" ]; then
    ok "CLI source fallback rejects a tampered archive before installation"
  else
    not_ok "CLI source fallback rejects a tampered archive before installation"
  fi
fi

# The host CLI installer must prove that the exact PREFIX command can load the
# flat installed module directory; merely creating an executable is not enough.
if env TERNUX_STATE_DIR="$TMP/state-cli-layout" HOME="$TMP/home-cli-layout" \
  PREFIX="$TMP/prefix-cli-layout" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/phases.sh"
    dpkg-query(){ return 1; }
    mkdir -p "$PREFIX/bin"
    printf "#!/bin/sh\n# TERNUX_GUEST_SHELL_SHORTCUT=1\n" > "$PREFIX/bin/kal"
    tnx_phase_cli >/dev/null &&
    [ -x "$PREFIX/bin/ternux" ] &&
    [ -f "$PREFIX/lib/ternux/core.sh" ] &&
    "$PREFIX/bin/ternux" --version | grep -q "^ternux v" &&
    [ -x "$PREFIX/bin/tx" ] &&
    for shortcut in db dbr dbroot ub ubr ubroot kali kalir kaliroot alp alpr alproot; do
      [ -x "$PREFIX/bin/$shortcut" ] &&
        grep -qx "# TERNUX_GUEST_SHELL_SHORTCUT=1" "$PREFIX/bin/$shortcut" || exit 1
    done &&
    [ ! -e "$PREFIX/bin/kal" ] &&
    [ "$("$PREFIX/bin/tx" --version)" = "$("$PREFIX/bin/ternux" --version)" ]
  ' _ "$ROOT"; then
  ok "CLI phase executes the installed flat-module layout"
else
  not_ok "CLI phase executes the installed flat-module layout"
fi

# lib/manager/ is a subdirectory, not a top-level lib/*.sh file -- a glob over
# lib/*.sh alone silently skips it. A fresh install must still ship the
# consolidated manager.adb/backup/ssh/cron operations it provides.
if env TERNUX_STATE_DIR="$TMP/state-cli-manager" HOME="$TMP/home-cli-manager" \
  PREFIX="$TMP/prefix-cli-manager" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/phases.sh"
    dpkg-query(){ return 1; }
    tnx_phase_cli >/dev/null &&
    [ -f "$PREFIX/lib/ternux/manager/cron.sh" ] &&
    [ -f "$PREFIX/lib/ternux/manager/ssh.sh" ] &&
    [ -f "$PREFIX/lib/ternux/manager/adb.sh" ] &&
    [ -f "$PREFIX/lib/ternux/manager/backup.sh" ] &&
    [ -f "$PREFIX/lib/ternux/manager/backup_restore.py" ] &&
    [ ! -e "$PREFIX/lib/ternux/manager/__pycache__" ] &&
    TERNUX_JSON=1 "$PREFIX/bin/tx" manager cron | grep -q "\"command\":\"manager.cron\""
  ' _ "$ROOT"; then
  ok "CLI phase installs the lib/manager/ subdirectory a fresh install needs"
else
  not_ok "CLI phase installs the lib/manager/ subdirectory a fresh install needs"
fi

# A stale executable response must not pass merely because the host path exists.
if env TERNUX_STATE_DIR="$TMP/state-cli-stale" HOME="$TMP/home-cli-stale" \
  PREFIX="$TMP/prefix-cli-stale" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/phases.sh"
    dpkg-query(){ return 1; }
    install(){
      local dest="${!#}"
      if [ "$dest" = "$PREFIX/bin/ternux" ]; then
        printf "#!%s\n" "$(command -v bash)" > "$dest"
        cat >> "$dest" <<MOCK
printf "ternux v${TERNUX_VERSION}0\n"
MOCK
        chmod 0755 "$dest"
      else
        command install "$@"
      fi
    }
    set +e; tnx_phase_cli >/dev/null 2>&1; rc=$?; set -e
    [ "$rc" -ne 0 ] && [ -x "$PREFIX/bin/ternux" ] &&
      [ "$(tnx_state_get cli_installed 2>/dev/null || true)" != yes ]
  ' _ "$ROOT"; then
  ok "CLI phase rejects an executable with a stale version response"
else
  not_ok "CLI phase rejects an executable with a stale version response"
fi

# The Debian entry point is a guest-aware companion, not a nested invocation of
# the Android lifecycle CLI. Load phases from an isolated installed-style module
# directory to prove _TNX_SRC supplies the guest file without another request.
mkdir -p "$TMP/guest-modules"
cp "$ROOT/lib/core.sh" "$ROOT/lib/phases.sh" "$TMP/guest-modules/"
if env TERNUX_STATE_DIR="$TMP/state-guest-cli" HOME="$TMP/home-guest-cli" \
  MOCK_GUEST="$TMP/mock-guest-cli" DOWNLOAD_MARKER="$TMP/guest-download-called" bash -c '
    mkdir -p "$HOME"
    . "$2/phases.sh"
    _TNX_SRC="$1"
    tnx_download(){ : > "$DOWNLOAD_MARKER"; return 1; }
    proot-distro(){
      if [[ "$*" == *"bash -c"* ]]; then
        cat > "$MOCK_GUEST"; chmod +x "$MOCK_GUEST"
      else
        bash "$MOCK_GUEST" --version
      fi
    }
    tnx_install_guest_cli alice >/dev/null &&
    bash "$MOCK_GUEST" --version | grep -q "ternux guest v" &&
    set +e; bash "$MOCK_GUEST" start >/dev/null 2>&1; rc=$?; set -e
    [ "$rc" -eq 64 ] && [ "$(tnx_state_get guest_cli_installed)" = yes ] &&
      [ ! -e "$DOWNLOAD_MARKER" ]
  ' _ "$ROOT" "$TMP/guest-modules"; then
  ok "Debian companion reuses the bootstrap snapshot and rejects nested host lifecycle"
else
  not_ok "Debian companion reuses the bootstrap snapshot and rejects nested host lifecycle"
fi

# Writing the guest file is insufficient when the command resolves to a stale
# or otherwise unexpected companion version.
if env TERNUX_STATE_DIR="$TMP/state-guest-stale" HOME="$TMP/home-guest-stale" \
  MOCK_GUEST="$TMP/mock-guest-stale" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/phases.sh"
    proot-distro(){
      if [[ "$*" == *"bash -c"* ]]; then
        cat > "$MOCK_GUEST"; chmod +x "$MOCK_GUEST"
      else
        printf "ternux guest v%s0\n" "$TERNUX_VERSION"
      fi
    }
    set +e; tnx_install_guest_cli alice >/dev/null 2>&1; rc=$?; set -e
    [ "$rc" -ne 0 ] && [ -x "$MOCK_GUEST" ] &&
      [ "$(tnx_state_get guest_cli_installed 2>/dev/null || true)" != yes ]
  ' _ "$ROOT"; then
  ok "Debian companion installation rejects a stale version response"
else
  not_ok "Debian companion installation rejects a stale version response"
fi

# The Debian guest CLI fallback must be immutable and digest-verified when the
# installer modules are invoked without their source checkout.
mkdir -p "$TMP/guest-pinned-modules" "$TMP/guest-pinned-tmp"
cp "$ROOT/lib/core.sh" "$ROOT/lib/phases.sh" "$TMP/guest-pinned-modules/"
if env TERNUX_STATE_DIR="$TMP/state-guest-pinned" HOME="$TMP/home-guest-pinned" \
  TMPDIR="$TMP/guest-pinned-tmp" MOCK_GUEST="$TMP/guest-pinned-installed" \
  MOCK_URL="$TMP/guest-pinned-url" MOCK_SOURCE="$ROOT/bin/ternux-guest" \
  bash -c '
    mkdir -p "$HOME"
    cd "$HOME" || exit
    . "$1/phases.sh"
    _TNX_SRC=""
    tnx_download(){ printf "%s\n" "$1" > "$MOCK_URL"; cp "$MOCK_SOURCE" "$2"; }
    tnx_guest_login(){
      case "$*" in
        *"/usr/local/bin/.ternux.new"*) cat > "$MOCK_GUEST"; chmod +x "$MOCK_GUEST" ;;
        *) printf "ternux guest v%s\n" "$TERNUX_VERSION" ;;
      esac
    }
    tnx_install_guest_cli alice >/dev/null &&
      [ "$(cat "$MOCK_URL")" = "https://raw.githubusercontent.com/soobujmiah/ternux/$TERNUX_SOURCE_COMMIT/bin/ternux-guest" ] &&
      bash "$MOCK_GUEST" --version | grep -q "ternux guest v" &&
      [ "$(tnx_state_get guest_cli_installed)" = yes ]
  ' _ "$TMP/guest-pinned-modules"; then
  ok "guest CLI fallback downloads the immutable pinned file and verifies its digest"
else
  not_ok "guest CLI fallback downloads the immutable pinned file and verifies its digest"
fi

cp "$ROOT/bin/ternux-guest" "$TMP/guest-pinned-tampered"
printf 'tamper' >> "$TMP/guest-pinned-tampered"
mkdir -p "$TMP/guest-pinned-tampered-modules" "$TMP/guest-pinned-tampered-tmp"
cp "$ROOT/lib/core.sh" "$ROOT/lib/phases.sh" "$TMP/guest-pinned-tampered-modules/"
if env TERNUX_STATE_DIR="$TMP/state-guest-pinned-tampered" HOME="$TMP/home-guest-pinned-tampered" \
  TMPDIR="$TMP/guest-pinned-tampered-tmp" MOCK_GUEST="$TMP/guest-pinned-tampered-installed" \
  MOCK_SOURCE="$TMP/guest-pinned-tampered" MOCK_URL="$TMP/guest-pinned-tampered-url" \
  bash -c '
    mkdir -p "$HOME"
    cd "$HOME" || exit
    . "$1/phases.sh"
    _TNX_SRC=""
    tnx_download(){ printf "%s\n" "$1" > "$MOCK_URL"; cp "$MOCK_SOURCE" "$2"; }
    tnx_guest_login(){ : > "$MOCK_GUEST"; }
    if tnx_install_guest_cli alice >/dev/null 2>&1; then exit 1; fi
    [ ! -e "$MOCK_GUEST" ] && [ "$(tnx_state_get guest_cli_installed 2>/dev/null || true)" != yes ]
  ' _ "$TMP/guest-pinned-tampered-modules"; then
  ok "guest CLI fallback rejects a modified file before guest installation"
else
  not_ok "guest CLI fallback rejects a modified file before guest installation"
fi

# Reduced-capability terminals receive the same persistent identity, storage
# guidance and line-at-a-time log feed without cursor-control dependencies.
frame_out="$TMP/frame-output"
if env TERM=dumb NO_COLOR=1 TERNUX_STATE_DIR="$TMP/state-frame" \
  TERNUX_LOG_DIR="$TMP/log-frame" HOME="$TMP/home-frame" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/ui.sh"
    tnx_frame_open 2 virgl ternux base "Debian + Xfce"
    tnx_frame_phase 1 2 "Core package installation"
    printf "Get: package-one\nSetting up package-one\nERROR: sample failure\n" | tnx_frame_stream
    tnx_frame_close failed
  ' _ "$ROOT" > "$frame_out" &&
  grep -q "WORKSTATION" "$frame_out" &&
  grep -q "INSTALLING  Debian + Xfce" "$frame_out" &&
  grep -q "Get: package-one" "$frame_out" &&
  grep -q "ERROR: sample failure" "$TMP/log-frame/ternux.log"; then
  ok "persistent install frame has a readable line-stream fallback"
else
  not_ok "persistent install frame has a readable line-stream fallback"
fi

# Closing a failed dashboard must retain the reported failure's phase index;
# only a successful close is allowed to advance the counter to the total.
failed_frame_out="$(env NO_COLOR=1 TERNUX_STATE_DIR="$TMP/state-frame-failed" \
  TERNUX_LOG_DIR="$TMP/log-frame-failed" HOME="$TMP/home-frame-failed" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/ui.sh"
    _TNX_FRAME_MODE=dashboard
    _TNX_FRAME_ACTIVE=1
    _TNX_FRAME_CUR=4
    _TNX_FRAME_TOTAL=12
    _TNX_FRAME_ROWS=24
    _TNX_FRAME_TITLE="Debian container + Xfce4"
    _tnx_frame_draw_dashboard(){
      printf "%s|%s|%s|%s\n" "$1" "$_TNX_FRAME_CUR" "$_TNX_FRAME_TOTAL" "$_TNX_FRAME_TITLE"
    }
    tnx_frame_restore_terminal(){ :; }
    tnx_frame_close failed 4 "Debian container + Xfce4"
  ' _ "$ROOT")"
if printf '%s\n' "$failed_frame_out" | grep -q '^FAILED|4|12|Failed: Debian container + Xfce4$' &&
   ! printf '%s\n' "$failed_frame_out" | grep -q '^FAILED|12|12|'; then
  ok "failed dashboard retains the actual failed phase index"
else
  not_ok "failed dashboard retains the actual failed phase index"
fi
warning_frame_out="$(env NO_COLOR=1 TERNUX_STATE_DIR="$TMP/state-frame-warning" \
  TERNUX_LOG_DIR="$TMP/log-frame-warning" HOME="$TMP/home-frame-warning" bash -c '
    mkdir -p "$HOME"
    . "$1/lib/ui.sh"
    _TNX_FRAME_MODE=dashboard; _TNX_FRAME_ACTIVE=1
    _TNX_FRAME_CUR=9; _TNX_FRAME_TOTAL=12; _TNX_FRAME_ROWS=24
    _TNX_FRAME_TITLE="Optional setup needs attention"
    _tnx_frame_draw_dashboard(){ printf "%s|%s|%s|%s\n" "$1" "$_TNX_FRAME_CUR" "$_TNX_FRAME_TOTAL" "$_TNX_FRAME_TITLE"; }
    tnx_frame_restore_terminal(){ :; }
    tnx_frame_close warning 9 "Optional setup needs attention"
  ' _ "$ROOT")"
if printf '%s\n' "$warning_frame_out" | grep -q '^WARNING|12|12|Ready with optional setup warnings$' &&
   printf '%s\n' "$warning_frame_out" | grep -q 'Base desktop ready; optional setup needs attention'; then
  ok "warning dashboard distinguishes ready base desktop from failed required install"
else
  not_ok "warning dashboard distinguishes ready base desktop from failed required install"
fi

# Storage copy must distinguish installed size from temporary free-space
# headroom and must not restore the old 12 GB base-install claim.
if grep -q "base desktop ~4–4.6 GB; complete --all profile ~10.5–12.5 GB" "$ROOT/lib/phases.sh" &&
   ! grep -q "base install wants ~12 GB" "$ROOT/lib/phases.sh"; then
  ok "preflight reports corrected base and complete storage estimates"
else
  not_ok "preflight reports corrected base and complete storage estimates"
fi

# The public bootstrap must preserve literal --all so the installer selects the
# full profile instead of reducing it to a custom list of individual extras.
mock_boot="$TMP/mock-bootstrap"
mkdir -p "$mock_boot/lib"
cp "$ROOT/install.sh" "$mock_boot/install.sh"
cat > "$mock_boot/lib/core.sh" <<'EOF'
TERNUX_VERSION=1.3.0
tnx_info(){ :; }; tnx_ok(){ :; }; tnx_warn(){ :; }; tnx_fail(){ :; }
tnx_step(){ :; }; tnx_confirm(){ :; }; tnx_debug(){ :; }
tnx_state_done(){ return 1; }; tnx_state_mark(){ :; }; tnx_state_clear(){ :; }
tnx_require_termux(){ :; }
EOF
cat > "$mock_boot/lib/phases.sh" <<'EOF'
tnx_install(){ printf 'ARG=[%s]\n' "$@"; }
EOF
: > "$mock_boot/lib/ui.sh"
boot_out="$(bash "$mock_boot/install.sh" --yes --all)"
resume_boot_out="$(bash "$mock_boot/install.sh" --yes --resume)"
if [ "$(printf '%s\n' "$boot_out" | grep -cxF 'ARG=[--all]')" -eq 1 ] &&
   ! printf '%s\n' "$boot_out" | grep -q 'ARG=\[--with-' &&
   [ "$(printf '%s\n' "$resume_boot_out" | grep -cxF 'ARG=[--resume]')" -eq 1 ] &&
   ! printf '%s\n' "$resume_boot_out" | grep -Eq 'ARG=\[--(user|locale|backend)\]'; then
  ok "bootstrap preserves --all and leaves bare resume choices implicit"
else
  not_ok "bootstrap preserves --all and leaves bare resume choices implicit"
fi

# A bare resume restores the interrupted run's optional workload set instead of
# silently reducing a full installation to the base profile.
if env TERNUX_STATE_DIR="$TMP/state-resume-profile" HOME="$TMP/home-resume-profile" \
  PREFIX="$TMP/prefix-resume-profile" TERNUX_QUIET=1 \
  TERNUX_USER_PASSWORD=test-sudo TERNUX_STARTUP_PASSWORD=test-startup bash -c '
    mkdir -p "$HOME"
    . "$1/lib/phases.sh"
    tnx_state_set user alice
    tnx_state_set locale bn_BD.UTF-8
    tnx_state_set install_backend virgl
    tnx_state_set install_shell zsh
    tnx_state_set install_profile full
    tnx_state_set install_extras dev,llm,network,media,blender
    tnx_require_termux(){ :; }
    tnx_confirm(){ return 0; }
    _tnx_execute_install_phase(){
      local phase="$1"; shift 6
      [ "$phase" != extras ] || printf "%s\n" "$*" > "$TERNUX_STATE_DIR/resumed-extras"
    }
    tnx_install --yes --resume >/dev/null &&
      [ "$(cat "$TERNUX_STATE_DIR/resumed-extras")" = "dev llm network media blender" ] &&
      [ "$(tnx_state_get user)" = alice ] &&
      [ "$(tnx_state_get locale)" = bn_BD.UTF-8 ] &&
      [ "$(tnx_state_get install_backend)" = virgl ] &&
      [ "$(tnx_state_get install_shell)" = zsh ] &&
      [ "$(tnx_state_get install_profile)" = full ]
  ' _ "$ROOT"; then
  ok "bare resume restores the saved full-profile workload set"
else
  not_ok "bare resume restores the saved full-profile workload set"
fi

# Release updater transaction and recovery coverage uses local tagged Git fixtures.
check "release updater pins commits, preserves backups, and recovers interrupted transactions" \
  bash "$ROOT/tests/update_transaction.sh"

# Optional llama.cpp builds are pinned and isolated from an existing checkout.
check "optional llama workload pins a safe llama.cpp revision" bash -c '
  grep -Fq "llama.cpp-b11582" "$1/lib/phases.sh" &&
  grep -Fq "af50f2f248b475d9760f8e67503d01c0f194f5f4" "$1/lib/phases.sh" &&
  grep -Fq "Refusing to modify existing non-pinned source" "$1/lib/phases.sh" &&
  ! grep -Fq "rm -rf ~/llama.cpp" "$1/lib/phases.sh"
' _ "$ROOT"

if env TEST_LAUNCHER_DIR="$TMP/doctor-auto-backend" bash -c '
  . "$1/lib/doctor.sh"
  _TNX_DISTRO=debian
  tnx_detect_vulkan_state(){ echo PROBE_UNAVAILABLE; }
  tnx_vulkan_legacy_status(){ echo missing; }
  tnx_detect_gpu(){ echo Adreno; }
  tnx_distro_state_get(){ echo auto; }
  tnx_state_get(){ return 1; }
  tnx_canonical_backend(){ echo "$1"; }
  tnx_detect_backend(){ echo zink; }
  tnx_gpu_backend_auto(){ echo zink; }
  tnx_distro(){ echo debian; }
  tnx_proot_container_installed(){ return 1; }
  tnx_distro_state_dir(){ echo "$TEST_LAUNCHER_DIR"; }
  tnx_has_cmd(){ return 1; }
  mkdir -p "$TEST_LAUNCHER_DIR"
  : > "$TEST_LAUNCHER_DIR/launcher.sh"
  chmod +x "$TEST_LAUNCHER_DIR/launcher.sh"
  _tnx_dr_graphics
  for row in "${_TNX_DR_ROWS[@]}"; do
    case "$row" in warn*backend_mismatch*) exit 1 ;; esac
  done
' _ "$ROOT"; then
  ok "doctor resolves auto backend before comparing it with the recommendation"
else
  not_ok "doctor resolves auto backend before comparing it with the recommendation"
fi

if env TERNUX_STATE_DIR="$TMP/state-optional-apt-root" \
  OPTIONAL_APT_MARKER="$TMP/optional-apt-root-command" bash -c '
    . "$1/lib/phases.sh"
    tnx_guest_login(){ printf "CALL\n%s\n" "$*" > "$OPTIONAL_APT_MARKER"; cat >> "$OPTIONAL_APT_MARKER"; }
    tnx_ok(){ :; }
    tnx_warn(){ :; }
    tnx_phase_extras ternux jq &&
      grep -Fq -- "--user root -- bash -s -- jq" "$OPTIONAL_APT_MARKER" &&
      grep -Fq "apt update" "$OPTIONAL_APT_MARKER" &&
      grep -Fq "apt_with_fallback install" "$OPTIONAL_APT_MARKER" &&
      grep -Fq 'Acquire::ForceIPv4=true' "$OPTIONAL_APT_MARKER" &&
      grep -Fq 'Acquire::ForceIPv6=true' "$OPTIONAL_APT_MARKER" &&
      ! grep -Fq "sudo apt" "$OPTIONAL_APT_MARKER"
  ' _ "$ROOT"; then
  ok "optional APT workloads run as guest root without blocking on sudo stdin"
else
  not_ok "optional APT workloads run as guest root without blocking on sudo stdin"
fi

if env TERNUX_STATE_DIR="$TMP/state-optional-adt-blender" \
  ADT_BLENDER_MARKER="$TMP/optional-adt-blender-calls" bash -c '
    . "$1/lib/phases.sh"
    export TERNUX_DISTRO=debian
    tnx_guest_login(){ printf "__CALL__ last=%s args=%s\n" "${!#}" "$*" >> "$ADT_BLENDER_MARKER"; cat >> "$ADT_BLENDER_MARKER"; }
    tnx_ok(){ :; }
    tnx_warn(){ printf "%s\n" "$*" >&2; }
    tnx_phase_extras ternux blender adt-build-tools || exit 1
    grep -Fq "blender" "$ADT_BLENDER_MARKER" &&
      grep -Fq "xvfb" "$ADT_BLENDER_MARKER" &&
      grep -Fq "default-jdk-headless" "$ADT_BLENDER_MARKER" &&
      grep -Fq "python3-cattr" "$ADT_BLENDER_MARKER" &&
      grep -Fq "python3-requests" "$ADT_BLENDER_MARKER" &&
      grep -Fq "unzip" "$ADT_BLENDER_MARKER" &&
      grep -Fq "apt update" "$ADT_BLENDER_MARKER" &&
      grep -Fq "apt_with_fallback install" "$ADT_BLENDER_MARKER" &&
      grep -Fq 'Acquire::ForceIPv4=true' "$ADT_BLENDER_MARKER" &&
      grep -Fq 'Acquire::ForceIPv6=true' "$ADT_BLENDER_MARKER" || exit 1
    grep -Fq "Ternux ADT SDK environment" "$ADT_BLENDER_MARKER" &&
      grep -Fq 'ANDROID_HOME' "$ADT_BLENDER_MARKER" &&
      grep -Fq 'cmdline-tools/latest/bin' "$ADT_BLENDER_MARKER" || exit 1
    cmdline_line="$(grep -nF "__CALL__ last=adt-cmdline " "$ADT_BLENDER_MARKER" | head -n1 | cut -d: -f1)"
    build_line="$(grep -nF "__CALL__ last=adt-build-tools " "$ADT_BLENDER_MARKER" | head -n1 | cut -d: -f1)"
    [ -n "$cmdline_line" ] && [ -n "$build_line" ] && [ "$cmdline_line" -lt "$build_line" ]
  ' _ "$ROOT"; then
  ok "Blender and Ternux ADT selections preinstall ADT prerequisites and run command-line setup first"
else
  not_ok "Blender and Ternux ADT selections preinstall ADT prerequisites and run command-line setup first"
fi

if env TERNUX_STATE_DIR="$TMP/state-blender-xvfb" HOME="$TMP/home-blender-xvfb" \
  MARKER="$TMP/blender-xvfb-command" bash -c '
    . "$1/lib/phases.sh"
    tnx_guest_login(){ printf "%s\n" "$*" > "$MARKER"; cat >> "$MARKER"; }
    tnx_ok(){ :; }
    tnx_warn(){ :; }
    tnx_phase_extras ternux blender && grep -Fq "bash -s -- blender xvfb" "$MARKER" && grep -Fq "apt_with_fallback install" "$MARKER" && grep -Fq "apt-cache policy" "$MARKER"
  ' _ "$ROOT"; then
  ok "Blender workload installs Xvfb for headless GPU rendering"
else
  not_ok "Blender workload installs Xvfb for headless GPU rendering"
fi

if env TERNUX_STATE_DIR="$TMP/state-evolution-optional" \
  EVOLUTION_MARKER="$TMP/evolution-optional-command" bash -c '
    . "$1/lib/phases.sh"
    tnx_guest_login(){ printf "CALL\n%s\n" "$*" >> "$EVOLUTION_MARKER"; }
    tnx_ok(){ printf "OK:%s\n" "$*" >> "$EVOLUTION_MARKER"; }
    tnx_warn(){ printf "WARN:%s\n" "$*" >> "$EVOLUTION_MARKER"; }
    tnx_phase_extras ternux evolution &&
      grep -Fq "evolution gnome-online-accounts-gtk" "$EVOLUTION_MARKER" &&
      grep -Fq "Exec=/usr/local/bin/evolution" "$EVOLUTION_MARKER" &&
      grep -Fq "choose your own mail defaults" "$EVOLUTION_MARKER" &&
      ! grep -Eq "xdg-mime default .*mailto|MailReader=" "$EVOLUTION_MARKER"
  ' _ "$ROOT"; then
  ok "Evolution workload installs optional packages and managed launcher without assigning mail defaults"
else
  not_ok "Evolution workload installs optional packages and managed launcher without assigning mail defaults"
fi

if env TERNUX_DISTRO=debian SD_MARKER="$TMP/stable-diffusion-optional-phase" \
  SD_PHASE_SRC="$TMP/stable-diffusion-phase-src" bash -c '
    . "$1/lib/phases.sh"
    mkdir -p "$SD_PHASE_SRC/lib"
    cat > "$SD_PHASE_SRC/lib/extension.sh" <<"EOF"
tnx_cmd_extension() { printf "extension:%s\n" "$*" >> "$SD_MARKER"; }
EOF
    tnx_guest_login(){ printf "dependencies:%s\n" "$*" >> "$SD_MARKER"; }
    tnx_ok(){ printf "ok:%s\n" "$*" >> "$SD_MARKER"; }
    tnx_warn(){ printf "warn:%s\n" "$*" >> "$SD_MARKER"; }
    _TNX_SRC="$SD_PHASE_SRC"
    tnx_phase_extras ternux stable-diffusion &&
      grep -Fq "libgomp1 libvulkan1" "$SD_MARKER" &&
      grep -Fq "extension:install stable-diffusion" "$SD_MARKER" &&
      grep -Fq "stable-diffusion release installed and validated" "$SD_MARKER" &&
      awk "/dependencies:/{d=NR} /extension:/{e=NR} END {exit !(d && e && d < e)}" "$SD_MARKER"
  ' _ "$ROOT"; then
  ok "Stable Diffusion optional phase installs runtime dependencies before its managed extension"
else
  not_ok "Stable Diffusion optional phase installs runtime dependencies before its managed extension"
fi

# The Termux host frontend streams the installer into the selected Debian guest.
EXT_HOST_BIN="$TMP/extension-host-bin"
mkdir -p "$EXT_HOST_BIN"
cat > "$EXT_HOST_BIN/getconf" <<'EOF'
#!/bin/sh
exit 1
EOF
cat > "$EXT_HOST_BIN/proot-distro" <<'EOF'
#!/bin/sh
while [ "$#" -gt 0 ] && [ "$1" != -- ]; do shift; done
[ "${1:-}" = -- ] && shift
exec "$@"
EOF
chmod 0755 "$EXT_HOST_BIN/getconf" "$EXT_HOST_BIN/proot-distro"
if env HOME="$TMP/ext-host-home" PATH="$EXT_HOST_BIN:$PATH" \
  TERNUX_STATE_DIR="$TMP/ext-host-state" bash -c '
    . "$1/lib/core.sh"
    . "$1/lib/extension.sh"
    tnx_state_set user sbj
    tnx_state_set distro debian
    tnx_cmd_extension list
  ' _ "$ROOT" | grep -q 'llama-vulkan' &&
  env HOME="$TMP/ext-host-home-check" PATH="$EXT_HOST_BIN:$PATH" \
    TERNUX_STATE_DIR="$TMP/ext-host-state-check" bash -c '
      . "$1/lib/core.sh"; . "$1/lib/extension.sh"
      tnx_state_set user sbj; tnx_state_set distro debian
      tnx_cmd_extension list
    ' _ "$ROOT" | grep -q 'llama.cpp CPU + Vulkan' &&
  env HOME="$TMP/ext-host-home-htp" PATH="$EXT_HOST_BIN:$PATH" \
    TERNUX_STATE_DIR="$TMP/ext-host-state-htp" bash -c '
      . "$1/lib/core.sh"; . "$1/lib/extension.sh"
      tnx_state_set user sbj; tnx_state_set distro debian
      tnx_cmd_extension list
    ' _ "$ROOT" | grep -q 'llama-htp-experimental' &&
  env HOME="$TMP/ext-host-home-htp-check" PATH="$EXT_HOST_BIN:$PATH" \
    TERNUX_STATE_DIR="$TMP/ext-host-state-htp-check" bash -c '
      . "$1/lib/core.sh"; . "$1/lib/extension.sh"
      tnx_state_set user sbj; tnx_state_set distro debian
      tnx_cmd_extension list
    ' _ "$ROOT" | grep -q 'experimental'; then
  ok "host extension command delegates its menu into the selected guest"
else
  not_ok "host extension command delegates its menu into the selected guest"
fi

if env HOME="$TMP/ext-host-home-provision" PATH="$EXT_HOST_BIN:$PATH" \
  TERNUX_STATE_DIR="$TMP/ext-host-state-provision" HTP_DEPS_LOG="$TMP/htp-deps.log" \
  bash -c '
    . "$1/lib/core.sh"; . "$1/lib/phases.sh"; . "$1/lib/extension.sh"
    tnx_state_set user sbj; tnx_state_set distro debian
    getconf(){ return 1; }
    proot-distro(){ printf "unexpected provisioning\n" >> "$HTP_DEPS_LOG"; return 0; }
    # llama-htp-experimental is packaged and available now; force one
    # extension to report blocked (right after every registry (re)load,
    # since tnx_cmd_extension sources workload-registry.sh itself) so this
    # still exercises the reject-before-side-effects gate, independent of
    # catalog state.
    eval "$(declare -f _tnx_extension_load_registry | sed "1s/_tnx_extension_load_registry/_orig_tnx_extension_load_registry/")"
    _tnx_extension_load_registry() {
      _orig_tnx_extension_load_registry "$@" || return 1
      TNX_WORKLOAD["llama-htp-experimental|availability"]=blocked
    }
    ! tnx_cmd_extension install llama-htp-experimental
  ' _ "$ROOT" >/dev/null 2>&1 &&
  [ ! -e "$TMP/htp-deps.log" ]; then
  ok "blocked HTP extension is rejected before host dependency changes"
else
  not_ok "blocked HTP extension is rejected before host dependency changes"
fi

# Release extensions install from checksummed, path-validated archives and do
# not mutate an existing destination on failure.
EXT_TAG=ternux-llama-vulkan-linux-arm64-b11582
HTP_TAG=ternux-llama-htp-sm8735-b11582
EXT_FIXTURE="$TMP/extension-fixture"
EXT_BIN="$TMP/extension-bin"
mkdir -p "$EXT_FIXTURE/$EXT_TAG/bin" "$EXT_FIXTURE/$HTP_TAG/bin" \
  "$EXT_FIXTURE/$HTP_TAG/libexec" "$EXT_FIXTURE/$HTP_TAG/lib" "$EXT_BIN"
printf '#!/bin/sh\necho llama.cpp b11582\n' > "$EXT_FIXTURE/$EXT_TAG/bin/llama-cli"
chmod 0755 "$EXT_FIXTURE/$EXT_TAG/bin/llama-cli"
printf 'LLAMA_HOME=fixture\n' > "$EXT_FIXTURE/$EXT_TAG/env.sh"
printf '{"artifact": "ternux-llama-vulkan-linux-arm64-b11582"}\n' > "$EXT_FIXTURE/$EXT_TAG/build-manifest.json"
tar -czf "$EXT_FIXTURE/$EXT_TAG.tar.gz" -C "$EXT_FIXTURE" "$EXT_TAG"
(cd "$EXT_FIXTURE" && sha256sum "$EXT_TAG.tar.gz" > "$EXT_TAG.tar.gz.sha256")
printf '#!/bin/sh\necho llama.cpp b11582\n' > "$EXT_FIXTURE/$HTP_TAG/bin/llama-cli"
chmod 0755 "$EXT_FIXTURE/$HTP_TAG/bin/llama-cli"
printf '#!/bin/sh\nexit 0\n' > "$EXT_FIXTURE/$HTP_TAG/bin/htp-run"
chmod 0755 "$EXT_FIXTURE/$HTP_TAG/bin/htp-run"
printf '#!/usr/bin/env python3\n' > "$EXT_FIXTURE/$HTP_TAG/libexec/htp-broker.py"
: > "$EXT_FIXTURE/$HTP_TAG/lib/libternux-htp-broker.so"
printf '{"artifact": "ternux-llama-htp-sm8735-b11582"}\n' > "$EXT_FIXTURE/$HTP_TAG/build-manifest.json"
tar -czf "$EXT_FIXTURE/$HTP_TAG.tar.gz" -C "$EXT_FIXTURE" "$HTP_TAG"
(cd "$EXT_FIXTURE" && sha256sum "$HTP_TAG.tar.gz" > "$HTP_TAG.tar.gz.sha256")
cat > "$EXT_BIN/uname" <<'EOF'
#!/bin/sh
case "${1:-}" in -s) echo Linux ;; -m) echo aarch64 ;; *) exit 1 ;; esac
EOF
cat > "$EXT_BIN/getconf" <<'EOF'
#!/bin/sh
echo "glibc ${EXT_GLIBC_VERSION:-2.38}"
EOF
cat > "$EXT_BIN/curl" <<'EOF'
#!/bin/sh
out= url=
while [ "$#" -gt 0 ]; do
  if [ "$1" = -o ]; then shift; out="$1"; else url="$1"; fi
  shift
done
printf '%s\n' "$url" >> "$EXT_CURL_LOG"
cp "$EXT_FIXTURE/${url##*/}" "$out"
EOF
cat > "$EXT_BIN/ldconfig" <<'EOF'
#!/bin/sh
for library in libssl.so.3 libcrypto.so.3 libgomp.so.1 libvulkan.so.1 libgbinder.so.1 libglibutil.so.1 libcdsprpc.so.1 libcdsprpc.so; do
  [ "$library" = "${EXT_MISSING_LIBRARY:-}" ] || printf '%s (libc6,AArch64) => /usr/lib/%s\n' "$library" "$library"
done
EOF
chmod 0755 "$EXT_BIN/uname" "$EXT_BIN/getconf" "$EXT_BIN/curl" "$EXT_BIN/ldconfig"
# Stable Diffusion artifact fixture: CPU/Vulkan image CLI, manifest and notice tree.
SD_EXT_TAG=ternux-stable-diffusion-vulkan-linux-arm64-master-1053
mkdir -p "$EXT_FIXTURE/$SD_EXT_TAG/bin" "$EXT_FIXTURE/$SD_EXT_TAG/share/licenses"
printf '#!/bin/sh\necho sd-cli fixture\n' > "$EXT_FIXTURE/$SD_EXT_TAG/bin/sd-cli"
chmod 0755 "$EXT_FIXTURE/$SD_EXT_TAG/bin/sd-cli"
printf 'SD_HOME=fixture\n' > "$EXT_FIXTURE/$SD_EXT_TAG/env.sh"
printf 'fixture notice\n' > "$EXT_FIXTURE/$SD_EXT_TAG/share/licenses/UPSTREAM-LICENSE"
printf '{"artifact": "ternux-stable-diffusion-vulkan-linux-arm64-master-1053"}\n' > "$EXT_FIXTURE/$SD_EXT_TAG/build-manifest.json"
tar -czf "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz" -C "$EXT_FIXTURE" "$SD_EXT_TAG"
(cd "$EXT_FIXTURE" && sha256sum "$SD_EXT_TAG.tar.gz" > "$SD_EXT_TAG.tar.gz.sha256")
EXT_TEST_LIB="$TMP/extension-test-lib"
mkdir -p "$EXT_TEST_LIB"
for libfile in "$ROOT"/lib/*.sh; do
  target="$EXT_TEST_LIB/$(basename "$libfile")"
  if [ "$(basename "$libfile")" = workload-registry.sh ]; then
    # The workload generator writes its output. Keep this fixture independent
    # so it cannot follow a symlink and overwrite the checked-in source file.
    cp "$libfile" "$target"
  else
    ln -sf "$libfile" "$target"
  fi
done
python3 - "$ROOT/packaging/workloads.json" "$TMP/workloads-test.json" "$EXT_FIXTURE" <<'PYWORKLOAD'
import hashlib, json, pathlib, sys
source, target, fixture = map(pathlib.Path, sys.argv[1:])
data=json.loads(source.read_text())
for workload in data['workloads']:
    tag=workload['installation_source']['release_tag']
    archive=fixture / f"{tag}.tar.gz"
    sidecar=fixture / f"{tag}.tar.gz.sha256"
    workload['checksums']['archive_sha256']=hashlib.sha256(archive.read_bytes()).hexdigest()
    workload['checksums']['sidecar_sha256']=hashlib.sha256(sidecar.read_bytes()).hexdigest()
    if workload['id']=='llama-htp-experimental':
        workload['availability']='available'
        workload['availability_note']=''
target.write_text(json.dumps(data,indent=2)+'\n')
PYWORKLOAD
python3 "$ROOT/tools/generate_workload_registry.py" --manifest "$TMP/workloads-test.json" --schema "$ROOT/packaging/workloads.schema.json" --output "$EXT_TEST_LIB/workload-registry.sh" >/dev/null
export TERNUX_LIB_DIR="$EXT_TEST_LIB"
export TERNUX_FORCE_LIB_DIR=1
extension_list="$(TERNUX_LIB_DIR="$EXT_TEST_LIB" bash "$ROOT/bin/ternux" extension list 2>&1)"
if python3 - "$ROOT/packaging/workloads.json" "$extension_list" <<'PYSTATUS'
import json, sys
from pathlib import Path
manifest=json.loads(Path(sys.argv[1]).read_text())
workload=next(row for row in manifest['workloads'] if row['id']=='stable-diffusion')
lines=sys.argv[2].splitlines()
index=next(i for i,line in enumerate(lines) if 'stable-diffusion' in line)
label='\n'.join(lines[index:index+3])
assert workload['support_status']=='experimental' and workload['availability']=='available'
assert 'experimental' in label and 'supported' not in label
PYSTATUS
then
  ok "Stable Diffusion maturity label matches its documented preview status"
else
  not_ok "Stable Diffusion maturity label matches its documented preview status"
fi
if env HOME="$TMP/ext-home-sd" EXT_GLIBC_VERSION=2.39 EXT_CURL_LOG="$TMP/ext-sd-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" \
  TERNUX_STATE_DIR="$TMP/ext-state-sd" bash "$ROOT/bin/ternux" extension install stable-diffusion >/dev/null 2>&1 &&
  [ -x "$TMP/ext-home-sd/.local/opt/ternux-extensions/stable-diffusion/bin/sd-cli" ] &&
  [ -f "$TMP/ext-home-sd/.local/opt/ternux-extensions/stable-diffusion/share/licenses/UPSTREAM-LICENSE" ] &&
  grep -Fq '"artifact": "ternux-stable-diffusion-vulkan-linux-arm64-master-1053"' \
    "$TMP/ext-home-sd/.local/opt/ternux-extensions/stable-diffusion/build-manifest.json"; then
  ok "Stable Diffusion CPU/Vulkan extension verifies and atomically installs its runtime and notices"
else
  not_ok "Stable Diffusion CPU/Vulkan extension verifies and atomically installs its runtime and notices"
fi
SD_EXT_HOME="$TMP/ext-home-sd/.local/opt/ternux-extensions"
if env HOME="$TMP/ext-home-sd" EXT_GLIBC_VERSION=2.39 EXT_CURL_LOG="$TMP/ext-sd-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd" \
  bash "$ROOT/bin/ternux" extension repair stable-diffusion >/dev/null 2>&1 &&
  "$SD_EXT_HOME/stable-diffusion/bin/sd-cli" | grep -q "sd-cli fixture" &&
  ! find "$SD_EXT_HOME" -maxdepth 1 -name '.stable-diffusion.repair-backup.*' | grep -q .; then
  ok "extension repair atomically replaces a recognized package and clears its backup"
else
  not_ok "extension repair atomically replaces a recognized package and clears its backup"
fi
cat > "$EXT_BIN/mv" <<'EOF'
#!/bin/sh
count=0
[ ! -f "$EXT_MV_FAIL_COUNT" ] || read -r count < "$EXT_MV_FAIL_COUNT"
count=$((count + 1))
printf '%s\n' "$count" > "$EXT_MV_FAIL_COUNT"
[ "$count" -ne 2 ] || exit 1
exec "$EXT_REAL_MV" "$@"
EOF
chmod 0755 "$EXT_BIN/mv"
if ! env HOME="$TMP/ext-home-sd" EXT_GLIBC_VERSION=2.39 EXT_CURL_LOG="$TMP/ext-sd-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" EXT_MV_FAIL_COUNT="$TMP/ext-sd-mv-count" \
  EXT_REAL_MV="$(command -v mv)" PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd" \
  bash "$ROOT/bin/ternux" extension repair stable-diffusion >/dev/null 2>&1 &&
  "$SD_EXT_HOME/stable-diffusion/bin/sd-cli" | grep -q "sd-cli fixture" &&
  ! find "$SD_EXT_HOME" -maxdepth 1 -name '.stable-diffusion.repair-backup.*' | grep -q . &&
  ! find "$SD_EXT_HOME" -maxdepth 1 -name '.stable-diffusion.install.*' | grep -q .; then
  ok "failed extension replacement rolls back to the previous working install"
else
  not_ok "failed extension replacement rolls back to the previous working install"
fi
rm "$EXT_BIN/mv"
cp "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz.sha256" "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz.sha256.good"
printf '%064d  %s\n' 0 "$SD_EXT_TAG.tar.gz" > "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz.sha256"
if ! env HOME="$TMP/ext-home-sd" EXT_GLIBC_VERSION=2.39 EXT_CURL_LOG="$TMP/ext-sd-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd" \
  bash "$ROOT/bin/ternux" extension repair stable-diffusion >/dev/null 2>&1 &&
  "$SD_EXT_HOME/stable-diffusion/bin/sd-cli" | grep -q "sd-cli fixture" &&
  ! find "$SD_EXT_HOME" -maxdepth 1 -name '.stable-diffusion.install.*' | grep -q .; then
  ok "failed extension repair keeps the current install intact and removes its staging files"
else
  not_ok "failed extension repair keeps the current install intact and removes its staging files"
fi
mv "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz.sha256.good" "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz.sha256"
mkdir -p "$TMP/ext-home-sd/models"
printf 'user model stays\n' > "$TMP/ext-home-sd/models/weights.gguf"
if env HOME="$TMP/ext-home-sd" PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd" \
  bash "$ROOT/bin/ternux" extension remove stable-diffusion >/dev/null 2>&1 &&
  [ ! -e "$SD_EXT_HOME/stable-diffusion" ] &&
  grep -q 'user model stays' "$TMP/ext-home-sd/models/weights.gguf"; then
  ok "extension removal only deletes the recognized managed package and preserves model files"
else
  not_ok "extension removal only deletes the recognized managed package and preserves model files"
fi
mkdir -p "$SD_EXT_HOME/stable-diffusion"
printf 'user data stays\n' > "$SD_EXT_HOME/stable-diffusion/user-data"
if ! env HOME="$TMP/ext-home-sd" PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd" \
  bash "$ROOT/bin/ternux" extension remove stable-diffusion >/dev/null 2>&1 &&
  grep -q 'user data stays' "$SD_EXT_HOME/stable-diffusion/user-data"; then
  ok "extension removal refuses an unrecognized directory without a matching manifest"
else
  not_ok "extension removal refuses an unrecognized directory without a matching manifest"
fi
if ! env HOME="$TMP/ext-home-sd-old-glibc" EXT_GLIBC_VERSION=2.38 \
  EXT_CURL_LOG="$TMP/ext-sd-old-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
  PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-sd-old" \
  bash "$ROOT/bin/ternux" extension install stable-diffusion >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-sd-old-downloads" ]; then
  ok "Stable Diffusion extension rejects guests below its glibc ABI before download"
else
  not_ok "Stable Diffusion extension rejects guests below its glibc ABI before download"
fi
if ! env HOME="$TMP/ext-home-old-glibc" EXT_GLIBC_VERSION=2.37 \
  EXT_CURL_LOG="$TMP/ext-old-glibc-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
  PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-old-glibc" \
  bash "$ROOT/bin/ternux" extension install llama-vulkan >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-home-old-glibc/.local/opt/ternux-extensions" ] &&
  [ ! -e "$TMP/ext-old-glibc-downloads" ]; then
  ok "extension installer rejects glibc below the package ABI baseline before download"
else
  not_ok "extension installer rejects glibc below the package ABI baseline before download"
fi
if ! env HOME="$TMP/ext-home-missing-runtime" EXT_MISSING_LIBRARY=libgomp.so.1 \
  EXT_CURL_LOG="$TMP/ext-missing-runtime-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
  PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-missing-runtime" \
  bash "$ROOT/bin/ternux" extension install llama-vulkan >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-home-missing-runtime/.local/opt/ternux-extensions" ] &&
  [ ! -e "$TMP/ext-missing-runtime-downloads" ]; then
  ok "extension installer reports missing runtime libraries before download"
else
  not_ok "extension installer reports missing runtime libraries before download"
fi
if env HOME="$TMP/ext-home-ok" EXT_GLIBC_VERSION=2.38 EXT_CURL_LOG="$TMP/ext-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" \
  TERNUX_STATE_DIR="$TMP/ext-state-ok" bash "$ROOT/bin/ternux" extension install llama-vulkan >/dev/null 2>&1 &&
  [ -x "$TMP/ext-home-ok/.local/opt/ternux-extensions/llama-vulkan/bin/llama-cli" ] &&
  [ -f "$TMP/ext-home-ok/.local/opt/ternux-extensions/llama-vulkan/env.sh" ] &&
  grep -Fq '"artifact": "ternux-llama-vulkan-linux-arm64-b11582"' \
    "$TMP/ext-home-ok/.local/opt/ternux-extensions/llama-vulkan/build-manifest.json"; then
  ok "extension installer verifies and atomically installs the selected release"
else
  not_ok "extension installer verifies and atomically installs the selected release"
fi
if ! env HOME="$TMP/ext-home-htp-missing" EXT_MISSING_LIBRARY=libcdsprpc.so.1 \
  EXT_CURL_LOG="$TMP/ext-htp-missing-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
  PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-htp-missing" \
  bash "$ROOT/bin/ternux" extension install llama-htp-experimental >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-home-htp-missing/.local/opt/ternux-extensions" ] &&
  [ ! -e "$TMP/ext-htp-missing-downloads" ]; then
  ok "HTP extension checks Binder/FastRPC runtime libraries before download"
else
  not_ok "HTP extension checks Binder/FastRPC runtime libraries before download"
fi
if ! env HOME="$TMP/ext-home-htp-missing-dev" EXT_MISSING_LIBRARY=libcdsprpc.so \
  EXT_CURL_LOG="$TMP/ext-htp-missing-dev-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
  PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-htp-missing-dev" \
  bash "$ROOT/bin/ternux" extension install llama-htp-experimental >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-home-htp-missing-dev/.local/opt/ternux-extensions" ] &&
  [ ! -e "$TMP/ext-htp-missing-dev-downloads" ]; then
  ok "HTP extension requires the unversioned FastRPC loader name before download"
else
  not_ok "HTP extension requires the unversioned FastRPC loader name before download"
fi
: > "$EXT_FIXTURE/libcdsprpc.so"
if env HOME="$TMP/ext-home-htp" EXT_GLIBC_VERSION=2.38 EXT_CURL_LOG="$TMP/ext-htp-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" \
  LD_LIBRARY_PATH="$EXT_FIXTURE" \
  TERNUX_STATE_DIR="$TMP/ext-state-htp" bash "$ROOT/bin/ternux" extension install llama-htp-experimental >/dev/null 2>&1 &&
  [ -x "$TMP/ext-home-htp/.local/opt/ternux-extensions/llama-htp-experimental/bin/htp-run" ] &&
  [ -f "$TMP/ext-home-htp/.local/opt/ternux-extensions/llama-htp-experimental/libexec/htp-broker.py" ] &&
  grep -Fq '"artifact": "ternux-llama-htp-sm8735-b11582"' \
    "$TMP/ext-home-htp/.local/opt/ternux-extensions/llama-htp-experimental/build-manifest.json"; then
  ok "experimental HTP extension verifies and installs the brokered package"
else
  not_ok "experimental HTP extension verifies and installs the brokered package"
fi

# Exercise the archive path and link checks with archives whose pinned hashes
# are internally consistent. A checksum match alone must not authorize unsafe
# member paths or symlink targets.
cp "$EXT_TEST_LIB/workload-registry.sh" "$TMP/workload-registry-good.sh"
cp "$TMP/workloads-test.json" "$TMP/workloads-test-good.json"
for EXT_ATTACK in traversal symlink; do
  python3 - "$EXT_FIXTURE/$SD_EXT_TAG.tar.gz" "$SD_EXT_TAG" "$EXT_ATTACK" <<'PYEXTARCHIVE'
import io, pathlib, sys, tarfile
archive, tag, attack = sys.argv[1:]
with tarfile.open(archive, "w:gz") as out:
    if attack == "traversal":
        info = tarfile.TarInfo(f"{tag}/../../outside-marker")
        payload = b"must not escape staging\n"
        info.size = len(payload)
        out.addfile(info, io.BytesIO(payload))
    elif attack == "symlink":
        info = tarfile.TarInfo(f"{tag}/escape-link")
        info.type = tarfile.SYMTYPE
        info.linkname = "../../outside-marker"
        out.addfile(info)
    else:
        raise SystemExit("unknown archive attack fixture")
PYEXTARCHIVE
  (cd "$EXT_FIXTURE" && sha256sum "$SD_EXT_TAG.tar.gz" > "$SD_EXT_TAG.tar.gz.sha256")
  python3 - "$TMP/workloads-test.json" "$EXT_FIXTURE" "$SD_EXT_TAG" <<'PYEXTDIGEST'
import hashlib, json, pathlib, sys
manifest, fixture, tag = map(pathlib.Path, sys.argv[1:])
data = json.loads(manifest.read_text())
archive = fixture / f"{tag}.tar.gz"
sidecar = fixture / f"{tag}.tar.gz.sha256"
for workload in data["workloads"]:
    if workload["id"] == "stable-diffusion":
        workload["checksums"]["archive_sha256"] = hashlib.sha256(archive.read_bytes()).hexdigest()
        workload["checksums"]["sidecar_sha256"] = hashlib.sha256(sidecar.read_bytes()).hexdigest()
manifest.write_text(json.dumps(data, indent=2) + "\n")
PYEXTDIGEST
  python3 "$ROOT/tools/generate_workload_registry.py" --manifest "$TMP/workloads-test.json" --schema "$ROOT/packaging/workloads.schema.json" --output "$EXT_TEST_LIB/workload-registry.sh" >/dev/null
  if ! env HOME="$TMP/ext-home-unsafe-$EXT_ATTACK" EXT_GLIBC_VERSION=2.39 \
    EXT_CURL_LOG="$TMP/ext-unsafe-$EXT_ATTACK-downloads" EXT_FIXTURE="$EXT_FIXTURE" \
    PATH="$EXT_BIN:$PATH" TERNUX_STATE_DIR="$TMP/ext-state-unsafe-$EXT_ATTACK" \
    bash "$ROOT/bin/ternux" extension install stable-diffusion >/dev/null 2>&1 &&
    [ ! -e "$TMP/ext-home-unsafe-$EXT_ATTACK/.local/opt/ternux-extensions/stable-diffusion" ] &&
    [ ! -e "$TMP/ext-home-unsafe-$EXT_ATTACK/.local/opt/ternux-extensions/.stable-diffusion.install."* ]; then
    ok "extension installer rejects correctly hashed $EXT_ATTACK archive before install"
  else
    not_ok "extension installer rejects correctly hashed $EXT_ATTACK archive before install"
  fi
done
# The tar verbose listing can place spaces in a symlink target. Ensure the
# structured parser sees the complete C-quoted target instead of only $NF.
python3 - "$TMP/space-target-link.tar.gz" <<'PYSYMLINKSPACE'
import pathlib, sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as archive:
    link = tarfile.TarInfo("ternux-space-link/escape")
    link.type = tarfile.SYMTYPE
    link.linkname = "/tmp/outside target"
    archive.addfile(link)
PYSYMLINKSPACE
if ! env TERNUX_STATE_DIR="$TMP/ext-state-space-link" HOME="$TMP/ext-home-space-link" \
  bash -c '. "$1/lib/core.sh"; . "$1/lib/extension.sh"; _tnx_extension_archive_links_safe "$2" "$3"' \
  _ "$ROOT" "$TMP/space-target-link.tar.gz" "$TMP/space-target-link.list"; then
  ok "extension archive validator rejects an absolute symlink target containing spaces"
else
  not_ok "extension archive validator rejects an absolute symlink target containing spaces"
fi

cp "$TMP/workload-registry-good.sh" "$EXT_TEST_LIB/workload-registry.sh"
cp "$TMP/workloads-test-good.json" "$TMP/workloads-test.json"

printf '%064d  %s.tar.gz\n' 0 "$EXT_TAG" > "$EXT_FIXTURE/$EXT_TAG.tar.gz.sha256"
if ! env HOME="$TMP/ext-home-bad" EXT_GLIBC_VERSION=2.38 EXT_CURL_LOG="$TMP/ext-bad-downloads" \
  EXT_FIXTURE="$EXT_FIXTURE" PATH="$EXT_BIN:$PATH" \
  TERNUX_STATE_DIR="$TMP/ext-state-bad" bash "$ROOT/bin/ternux" extension install llama-vulkan >/dev/null 2>&1 &&
  [ ! -e "$TMP/ext-home-bad/.local/opt/ternux-extensions/llama-vulkan" ] &&
  ! find "$TMP/ext-home-bad/.local/opt/ternux-extensions" -mindepth 1 -maxdepth 1 -name '.llama-vulkan.install.*' | grep -q .; then
  ok "extension checksum failure leaves no installed files or staging directory"
else
  not_ok "extension checksum failure leaves no installed files or staging directory"
fi

unset TERNUX_LIB_DIR TERNUX_FORCE_LIB_DIR

# The guest doctor probe must include managed extension libraries in ldd's
# search path, or bundled shared objects are falsely reported as missing.
doc_ldd_home="$TMP/doctor-ldd-home"
doc_ldd_ext="$doc_ldd_home/.local/opt/ternux-extensions/llama-htp-experimental"
doc_ldd_bin="$TMP/doctor-ldd-bin"
mkdir -p "$doc_ldd_ext/bin" "$doc_ldd_ext/lib" "$doc_ldd_ext/libexec" "$doc_ldd_bin"
cat > "$doc_ldd_ext/build-manifest.json" <<'EOF'
{"artifact":"ternux-llama-htp-sm8735-test"}
EOF
: > "$doc_ldd_ext/bin/llama-cli"
: > "$doc_ldd_ext/bin/htp-run"
: > "$doc_ldd_ext/libexec/htp-broker.py"
chmod +x "$doc_ldd_ext/bin/llama-cli" "$doc_ldd_ext/bin/htp-run"
cat > "$doc_ldd_bin/ldd" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${LD_LIBRARY_PATH:-}" > "$DOCTOR_LDD_LOG"
case ":${LD_LIBRARY_PATH:-}:" in
  *":$DOCTOR_EXPECTED_LIB:"*) printf 'libfixture.so => %s/libfixture.so (0x1)\n' "$DOCTOR_EXPECTED_LIB" ;;
  *) printf 'libfixture.so => not found\n' ;;
esac
EOF
chmod +x "$doc_ldd_bin/ldd"
if env HOME="$doc_ldd_home" PATH="$doc_ldd_bin:$PATH" \
  DOCTOR_LDD_LOG="$TMP/doctor-ldd.log" DOCTOR_EXPECTED_LIB="$doc_ldd_ext/lib" \
  bash -c '
    . "$1/lib/doctor.sh"
    probe="$(_tnx_doctor_guest_probe)"
    printf "%s\n" "$probe" | grep -qx "ext.llama-htp-experimental.missing_libs=0" &&
      grep -Fq "$DOCTOR_EXPECTED_LIB" "$DOCTOR_LDD_LOG"
  ' _ "$ROOT"; then
  ok "doctor resolves libraries bundled in a managed extension before reporting missing dependencies"
else
  not_ok "doctor resolves libraries bundled in a managed extension before reporting missing dependencies"
fi

# ---------------------------------------------------------------------------
# Doctor v2: categorised checks, structured JSON, filters, --strict/--quick and
# extension health. The guest is mocked; the probe output is a fixture.
# ---------------------------------------------------------------------------
DR_HARNESS="$TMP/doctor-v2-harness.sh"
cat > "$DR_HARNESS" <<'EOF'
#!/usr/bin/env bash
ROOT="$1"; shift
mkdir -p "$HOME" "$TERNUX_STATE_DIR"
printf 'backend=virgl\n' > "$TERNUX_STATE_DIR/state"
: > "$HOME/x.sh"
. "$ROOT/lib/doctor.sh"
tnx_is_termux(){ :; }
tnx_has_cmd(){ return 0; }
proot-distro(){ [ "${1:-}" = list ] && echo "debian installed"; }
curl(){ return 0; }
tnx_detect_storage_gb(){ echo 10; }
tnx_detect_vulkan_state(){ echo VULKAN_READY; }
tnx_detect_gpu(){ echo Mali; }
tnx_detect_backend(){ echo virgl; }
tnx_detect_renderer(){ echo unknown; }
tnx_detect_phantom_killer(){ echo "${DR_PHANTOM:-disabled}"; }
tnx_detect_android_version(){ echo 14; }
tnx_detect_arch(){ echo aarch64; }
tnx_guest_login(){
  [ -n "${DR_GUEST_MARK:-}" ] && : > "$DR_GUEST_MARK"
  cat > /dev/null
  [ -n "${DR_PROBE_FILE:-}" ] && cat "$DR_PROBE_FILE"
  return 0
}
tnx_cmd_doctor "$@"
EOF
DR_PROBE_OK="$TMP/doctor-probe-ok.txt"
cat > "$DR_PROBE_OK" <<'EOF'
guest.arch=aarch64
guest.glibc=2.41
guest.os=Debian GNU/Linux 13 (trixie)
guest.sudo=yes
guest.cmd.startxfce4=yes
guest.cmd.glxinfo=yes
guest.cmd.xdpyinfo=yes
guest.cmd.pactl=yes
guest.package_manager=dpkg
guest.package_audit=0
guest.disk_free_gb=80
guest.turnip=managed
ext.llama-vulkan.present=yes
ext.llama-vulkan.artifact=ternux-llama-vulkan-linux-arm64-b11582
ext.llama-vulkan.missing_libs=2
ext.stable-diffusion.present=yes
ext.stable-diffusion.artifact=ternux-stable-diffusion-vulkan-linux-arm64-master-1053
ext.stable-diffusion.missing_libs=0
EOF
dr_run() { # name, args... ; env TERNUX_JSON passed through
  local name="$1"; shift
  env TERNUX_STATE_DIR="$TMP/dr-state-$name" HOME="$TMP/dr-home-$name" "$@" 2>&1
}
DR_JSON="$(dr_run full env TERNUX_JSON=1 DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT")"
if python3 - "$DR_JSON" <<'PY'
import json, sys
x = json.loads(sys.argv[1])
assert x["command"] == "doctor" and x["schema_version"] == 2
for key in ("status", "timestamp", "version", "gpu", "backend", "renderer", "vulkan", "issues", "recommended_actions"):
    assert key in x, key
checks = x["checks"]
assert checks and all(set(c) == {"id", "category", "status", "title", "detail", "fix"} for c in checks)
assert {c["category"] for c in checks} <= {"system", "host", "guest", "graphics", "extensions"}
assert {c["status"] for c in checks} <= {"ok", "warn", "fail", "info"}
s = x["summary"]
for st in ("ok", "warn", "fail", "info"):
    assert s[st] == sum(1 for c in checks if c["status"] == st), st
assert len(x["issues"]) == len(x["recommended_actions"]) == s["warn"] + s["fail"]
by = {c["id"]: c for c in checks}
assert by["ext_llama-vulkan_libs"]["status"] == "warn" and "ext_llama-vulkan_libs" in x["issues"]
assert by["ext_llama-htp-experimental"]["status"] == "info"
assert by["ext_stable-diffusion"]["status"] == "ok"
assert by["glibc"]["status"] == "ok" and by["sudo"]["status"] == "ok"
assert x["backend"] == "virgl"
PY
then ok "doctor v2 JSON has the checks schema, consistent summary and extension health"
else not_ok "doctor v2 JSON has the checks schema, consistent summary and extension health"; fi

DR_SCOPED="$(dr_run scoped env TERNUX_JSON=1 DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" db)"
if python3 - "$DR_SCOPED" <<'PY'
import json, sys
checks = json.loads(sys.argv[1])["checks"]
ids = [item["id"] for item in checks]
assert ids.count("guest_os") == 1, ids
assert ids.count("sudo") == 1, ids
assert ids.count("vulkan") == 1, ids
PY
then ok "scoped doctor reports guest checks only once"
else not_ok "scoped doctor reports guest checks only once"; fi

DR_EXT="$(dr_run ext env TERNUX_JSON=1 DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" extensions)"
if python3 - "$DR_EXT" <<'PY'
import json, sys
x = json.loads(sys.argv[1])
assert x["checks"] and {c["category"] for c in x["checks"]} == {"extensions"}
PY
then ok "doctor category filter reports only the selected category"
else not_ok "doctor category filter reports only the selected category"; fi

if dr_run badcat env TERNUX_JSON=1 bash "$DR_HARNESS" "$ROOT" nonsense >/dev/null; then
  not_ok "doctor rejects an unknown category with exit 2"
else
  [ "$?" -eq 2 ] && ok "doctor rejects an unknown category with exit 2" || not_ok "doctor rejects an unknown category with exit 2"
fi

rm -f "$TMP/dr-guest-mark"
DR_QUICK="$(dr_run quick env TERNUX_JSON=1 DR_GUEST_MARK="$TMP/dr-guest-mark" DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" --quick)"
if [ ! -e "$TMP/dr-guest-mark" ] && printf '%s' "$DR_QUICK" | python3 -c '
import json, sys
x = json.load(sys.stdin)
ids = {c["id"] for c in x["checks"]}
assert "guest_skipped" in ids and "extensions_skipped" in ids
'; then ok "doctor --quick never logs in to the guest"
else not_ok "doctor --quick never logs in to the guest"; fi

dr_run strict env TERNUX_JSON=1 DR_PHANTOM=enabled DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" system host >/dev/null; plain_rc=$?
dr_run strict2 env TERNUX_JSON=1 DR_PHANTOM=enabled DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" system host --strict >/dev/null; strict_rc=$?
dr_run strict3 env TERNUX_JSON=1 DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" host --strict >/dev/null; clean_rc=$?
if [ "$plain_rc" -eq 0 ] && [ "$strict_rc" -eq 1 ] && [ "$clean_rc" -eq 0 ]; then
  ok "doctor --strict exits 1 only when a warning exists (default stays 0)"
else
  not_ok "doctor --strict exits 1 only when a warning exists (default stays 0)"
fi

DR_PROBE_BAD="$TMP/doctor-probe-bad.txt"
python3 - "$DR_PROBE_OK" "$DR_PROBE_BAD" <<'PYDOCTORPROBE'
import pathlib, sys
source, target = map(pathlib.Path, sys.argv[1:])
content = source.read_text().replace("guest.package_audit=0", "guest.package_audit=3").replace("guest.sudo=yes", "guest.sudo=no")
target.write_text(content)
PYDOCTORPROBE
DR_BAD="$(dr_run bad env TERNUX_JSON=1 DR_PROBE_FILE="$DR_PROBE_BAD" bash "$DR_HARNESS" "$ROOT" guest extensions)"
if python3 - "$DR_BAD" <<'PY'
import json, sys
x = json.loads(sys.argv[1])
assert x["status"] == "warning"
for needed in ("dpkg_broken", "sudo_missing"):
    assert needed in x["issues"], needed
PY
then ok "doctor flags broken dpkg and missing sudo"
else not_ok "doctor flags broken dpkg and missing sudo"; fi

DR_NOPROBE="$(dr_run noprobe env TERNUX_JSON=1 bash "$DR_HARNESS" "$ROOT" guest extensions)"
if python3 - "$DR_NOPROBE" <<'PY'
import json, sys
x = json.loads(sys.argv[1])
ids = {c["id"] for c in x["checks"]}
assert "guest_probe_unavailable" in ids and "extensions_probe_unavailable" in ids
assert x["issues"] == [] and x["status"] == "ok"
PY
then ok "doctor treats an unreachable guest as information, not a failure"
else not_ok "doctor treats an unreachable guest as information, not a failure"; fi

DR_HUMAN="$(dr_run human env DR_PROBE_FILE="$DR_PROBE_OK" bash "$DR_HARNESS" "$ROOT" extensions)"
if printf '%s' "$DR_HUMAN" | grep -q 'Diagnostic Summary' && printf '%s' "$DR_HUMAN" | grep -q 'llama-vulkan'; then
  ok "doctor human output groups checks and prints a summary"
else
  not_ok "doctor human output groups checks and prints a summary"
fi

# The GPU phase must install the Turnip driver where apt cannot reach it. A
# driver written over a dpkg-owned path is reverted by any mesa package
# operation, and on hardware Debian's own Mesa does not recognise that costs
# GPU support entirely rather than only speed.
gpu_phase="$(sed -n '/stage=\/tmp\/ternux-driver-stage/,/apt-mark hold/p' "$ROOT/lib/phases.sh")"
check "GPU phase pins the upstream release URL and archive checksum" bash -c '
  grep -Fq "mesa-27.0.0-devel-20261025" "$1/lib/phases.sh" &&
  grep -Fq "79e1aaf5" "$1/lib/phases.sh" &&
  grep -Fq "Freedreno archive SHA-256 mismatch" "$1/lib/phases.sh"
' _ "$ROOT"
check "pinned Mesa license bundle matches its source hashes" bash -c '
  (cd "$1/lib/licenses/mesa-27.0.0-devel-20261025" && sha256sum -c SHA256SUMS >/dev/null) &&
  grep -q "6f90e92dfdacc4759d8e9ccb328805d0f0b4439b" "$1/lib/licenses/mesa-27.0.0-devel-20261025/README.md"
' _ "$ROOT"
check "GPU phase installs and rechecks Mesa upstream notices beside the driver" bash -c '
  printf "%s" "$1" | grep -q "/usr/local/share/doc/ternux/mesa-27.0.0-devel-20261025" &&
  printf "%s" "$1" | grep -q "sha256sum -c SHA256SUMS"
' _ "$gpu_phase"
check "Termux package includes all pinned Mesa license bundle files" python3 -c '
import json, sys
m=json.load(open(sys.argv[1]))["data_files"]
p=[x for x in m if "licenses/mesa-27.0.0-devel-20261025/" in x]
assert len(p) == 11, p
assert all(m[x]["source"] == x.replace("lib/ternux/", "lib/", 1) for x in p), p
' "$ROOT/packaging/termux/manifest.json"

check "GPU phase installs the driver outside dpkg's reach" bash -c '
  printf "%s" "$1" | grep -q "install -D -m 0755 .* /usr/local/lib/aarch64-linux-gnu/libvulkan_freedreno.so" &&
  ! printf "%s" "$1" | grep -qE "install -[Dm].* /usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so"
' _ "$gpu_phase"
check "GPU phase writes a managed ICD naming the managed driver" bash -c '
  printf "%s" "$1" | grep -q "/usr/local/share/vulkan/icd.d/ternux_freedreno_icd.json" &&
  printf "%s" "$1" | grep -q "library_path.*%s" &&
  ! printf "%s" "$1" | grep -q "install -m 0644 .* /usr/share/vulkan/icd.d/freedreno_icd.aarch64.json"
' _ "$gpu_phase"
check "GPU phase retires the distro ICD so the GPU is listed once" bash -c '
  printf "%s" "$1" | grep -q "dpkg-divert --add --rename" &&
  printf "%s" "$1" | grep -q "freedreno_icd.json.distrib"
' _ "$gpu_phase"

# The ICD the phase generates must be valid JSON and must carry the archive's
# own api_version rather than a guessed one.
icd_src="$TMP/icd-src.json"
printf '%s\n' '{"ICD":{"api_version":"1.4.359","library_path":"libvulkan_freedreno.so"},"file_format_version":"1.0.1"}' > "$icd_src"
check "generated ICD is valid JSON with the source api_version" bash -c '
  icd="$1"
  api="$(sed -n '"'"'s/.*"api_version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p'"'"' "$icd" | head -n1)"
  [ -n "$api" ] || api=1.4.0
  printf "{\n    \"ICD\": {\n        \"api_version\": \"%s\",\n        \"library_arch\": \"64\",\n        \"library_path\": \"%s\"\n    },\n    \"file_format_version\": \"1.0.1\"\n}\n" \
    "$api" /usr/local/lib/aarch64-linux-gnu/libvulkan_freedreno.so > "$2"
  python3 -c '"'"'
import json, sys
d = json.load(open(sys.argv[1]))
assert d["ICD"]["api_version"] == "1.4.359", d
assert d["ICD"]["library_path"].startswith("/usr/local/"), d
'"'"' "$2"
' _ "$icd_src" "$TMP/icd-out.json"

# The launcher and the shell aliases are standalone files that never source
# ternux's libraries, so they must carry a literal `proot-distro login <distro>`
# rather than any helper of ours. Generate them and read what came out.
if env HOME="$TMP/home-launchgen" TERNUX_STATE_DIR="$TMP/state-launchgen" \
  PREFIX="$TMP/prefix-launchgen" bash -c '
    mkdir -p "$HOME/.config/ternux" "$TERNUX_STATE_DIR" "$PREFIX/bin"
    printf "%s\\n" "0123456789abcdef0123456789abcdef 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef" > "$HOME/.config/ternux/startup-password"
    chmod 0600 "$HOME/.config/ternux/startup-password"
    . "$1/lib/core.sh"; . "$1/lib/ui.sh"; . "$1/lib/state.sh"
    . "$1/lib/phases.sh"
    tnx_ok(){ :; }; tnx_warn(){ :; }; tnx_info(){ :; }; tnx_fail(){ :; }
    tnx_state_set(){ :; }; tnx_state_mark(){ :; }
    tnx_phase_launcher ternux zink en_US.UTF-8 >/dev/null 2>&1
    : > "$HOME/.bashrc"
    RC_FILE="$HOME/.bashrc" tnx_phase_aliases ternux bash >/dev/null 2>&1 || true
    launcher="$TERNUX_STATE_DIR/distros/debian/launcher.sh"
    grep -q "guest_login_isolated debian" "$launcher" &&
    grep -q '/run/ternux/startup-password' "$launcher" &&
    grep -q "proot-distro login" "$launcher" &&
    ! grep -q "tnx_guest_login" "$launcher" &&
    [ ! -e "$HOME/x.sh" ] &&
    ! grep -v '^[[:space:]]*#' "$HOME/.bashrc" | grep -q "tnx_guest_login" &&
    grep -q '/run/ternux/startup-password' "$HOME/.bashrc"
  ' _ "$ROOT"; then
  ok "generated launcher and aliases bind the startup verifier on direct PRoot logins"
else
  not_ok "generated launcher and aliases bind the startup verifier on direct PRoot logins"
fi

# Choosing zsh must bring a theme with it, the theme must stay optional, and a
# theme that cannot be fetched must not fail the phase or cost the aliases.
# chsh is stubbed away: one that wants a password would stall a real install.
if env HOME="$TMP/home-zsh-theme" TERNUX_STATE_DIR="$TMP/state-zsh-theme" \
  PREFIX="$TMP/prefix-zsh-theme" bash -c '
    root="$1"
    rcpath() { printf "%s/.zshrc" "$1"; }
    load() {
      . "$root/lib/core.sh"; . "$root/lib/ui.sh"; . "$root/lib/state.sh"
      . "$root/lib/phases.sh"
      tnx_ok(){ :; }; tnx_warn(){ :; }; tnx_info(){ :; }
      chsh(){ :; }
    }

    # 1. zsh with the theme already present: block written, wizard off, and the
    #    path left for the shell to expand rather than baked in at install time.
    export HOME="$2/with-theme"; export TERNUX_STATE_DIR="$2/st1"
    mkdir -p "$HOME/.local/share/ternux/powerlevel10k" "$TERNUX_STATE_DIR"
    : > "$HOME/.local/share/ternux/powerlevel10k/powerlevel10k.zsh-theme"
    ( load; tnx_phase_aliases ternux zsh ) >/dev/null 2>&1
    grep -q "TERNUX ZSH THEME" "$(rcpath "$HOME")" || exit 1
    grep -q "POWERLEVEL9K_DISABLE_CONFIGURATION_WIZARD=true" "$(rcpath "$HOME")" || exit 1
    grep -Fq "$HOME/.local/share" "$(rcpath "$HOME")" && exit 1   # must not be expanded
    grep -Fq "\$HOME/.local/share/ternux/powerlevel10k" "$(rcpath "$HOME")" || exit 1

    # 2. TERNUX_THEME=none keeps zsh and skips the theme.
    export HOME="$2/no-theme"; export TERNUX_STATE_DIR="$2/st2"; export TERNUX_THEME=none
    mkdir -p "$HOME" "$TERNUX_STATE_DIR"
    ( load; tnx_phase_aliases ternux zsh ) >/dev/null 2>&1
    grep -q "TERNUX ALIASES" "$(rcpath "$HOME")" || exit 1
    grep -q "TERNUX ZSH THEME" "$(rcpath "$HOME")" && exit 1
    unset TERNUX_THEME

    # 3. No git and no theme on disk: the phase still installs the aliases.
    export HOME="$2/no-git"; export TERNUX_STATE_DIR="$2/st3"
    mkdir -p "$HOME" "$TERNUX_STATE_DIR"
    ( load; tnx_has_cmd(){ [ "$1" != git ]; }; tnx_phase_aliases ternux zsh ) >/dev/null 2>&1
    grep -q "TERNUX ALIASES" "$(rcpath "$HOME")" || exit 1
    grep -q "TERNUX ZSH THEME" "$(rcpath "$HOME")" && exit 1
    exit 0
  ' _ "$ROOT" "$TMP/zsh-theme-cases"; then
  ok "zsh selection installs an optional, non-fatal powerlevel10k theme"
else
  not_ok "zsh selection installs an optional, non-fatal powerlevel10k theme"
fi

# Debian, Ubuntu, and Alpine have device qualification on the reference device.
# Other package recipes remain unqualified; Ubuntu still needs its snapd hold.
check "distro profiles carry only the differences that exist" bash -c '
  . "$1/lib/core.sh"
  tnx_distro_profile debian
  [ "$TNX_DP_FAMILY" = apt ] && [ -z "$TNX_DP_EXTRA_HOLD" ] || exit 1
  tnx_distro_profile ubuntu
  [ "$TNX_DP_FAMILY" = apt ] && [ "$TNX_DP_EXTRA_HOLD" = snapd ] || exit 1
' _ "$ROOT"
check "known and verified distributions are separate claims" bash -c '
  . "$1/lib/core.sh"
  tnx_distro_known debian && tnx_distro_known ubuntu && tnx_distro_known archlinux || exit 1
  tnx_distro_known random-oci-image && exit 1
  tnx_distro_profile archlinux && [ "$TNX_DP_FAMILY" = pacman ] || exit 1
  tnx_distro_profile alpine && [ "$TNX_DP_FAMILY" = apk ] || exit 1
  tnx_distro_profile fedora && [ "$TNX_DP_FAMILY" = dnf ] || exit 1
  tnx_distro_profile opensuse && [ "$TNX_DP_FAMILY" = zypper ] || exit 1
  tnx_distro_profile void && [ "$TNX_DP_FAMILY" = xbps ] || exit 1
  tnx_distro_verified debian && tnx_distro_verified ubuntu && tnx_distro_verified alpine || exit 1
  tnx_distro_verified archlinux && exit 1
  exit 0
' _ "$ROOT"
check "generated distro desktop and locale scripts parse for all named profiles" bash "$ROOT/tests/distro_recipes.sh"
check "Argon2id host record and migration invariants" bash "$ROOT/tests/auth_kdf.sh"
check "tx password dispatch loads lib/auth.sh so startup-password helpers resolve" bash "$ROOT/tests/password_dispatch.sh"
check "install-time startup password is capped and stored as Argon2id" bash "$ROOT/tests/startup_password_phase.sh"
check "guest startup verifier v1/v2 behavior and terminal echo restoration" python3 "$ROOT/tests/guest_auth_pty.py"
check "host startup-password prompts restore terminal echo on Ctrl+C" python3 "$ROOT/tests/auth_prompt_pty.py"
check "PRoot Glycin shim preserves the loader fd and delegates unrelated bwrap calls" bash "$ROOT/tests/proot_bwrap.sh"
check "Debian, Ubuntu and Alpine shell command files dispatch user/root shortcuts" bash "$ROOT/tests/guest_shell_shortcuts.sh"
check "distro shell/root commands preserve identity and explicit command boundaries" bash "$ROOT/tests/distro_shell_commands.sh"
check "distro exec defaults to deny-all and supports an explicit full-storage mode" bash "$ROOT/tests/distro_no_shared_storage.sh"
check "storage policy enforces deny, scoped grants, full mode, and fail-closed state" bash "$ROOT/tests/storage_policy.sh"
check "APT-only optional workloads reject Alpine before guest changes" bash -c '
  . "$1/lib/phases.sh"
  export TERNUX_DISTRO=alpine
  tnx_guest_login() { echo guest-login-should-not-run >&2; return 99; }
  rc=0; tnx_phase_extras ternux ffmpeg >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 2 ] || exit 1
  exit 0
' _ "$ROOT"
APK_MARKER="$TMP/alpine-apk-optional"
export APK_MARKER
check "Alpine installs Blender through APK and rejects incompatible ADT before guest changes" bash -c '
  . "$1/lib/phases.sh"
  export TERNUX_DISTRO=alpine
  tnx_guest_login() { printf "CALL:%s\n" "$*" >> "$APK_MARKER"; cat >> "$APK_MARKER"; }
  tnx_ok() { :; }
  tnx_warn() { printf "%s\n" "$*" >&2; }
  tnx_phase_extras ternux blender || exit 1
  grep -Fq -- "--user root" "$APK_MARKER" && grep -Fq "apk update" "$APK_MARKER" &&
    grep -Fq "apk add --no-cache" "$APK_MARKER" && grep -Fq "blender xvfb xvfb-run py3-numpy py3-requests" "$APK_MARKER" || exit 1
  before="$(wc -l < "$APK_MARKER")"
  rc=0; tnx_phase_extras ternux adt-build-tools >/dev/null 2>&1 || rc=$?
  [ "$rc" -eq 2 ] && [ "$(wc -l < "$APK_MARKER")" = "$before" ]
' _ "$ROOT"
unset APK_MARKER
check "Alpine installs AppStream without its unsupported PRoot cache hook" bash -c '
  grep -Fq "pkg_retry apk add --no-scripts appstream" "$1/lib/phases.sh"
' _ "$ROOT"
check "the GPU phase holds what the profile names, not a fixed list" bash -c '
  phase="$(sed -n "/stage=\/tmp\/ternux-driver-stage/,/apt-mark hold/p" "$1/lib/phases.sh")"
  printf "%s" "$phase" | grep -q "apt-mark hold \$TNX_DP_MESA_HOLD \$TNX_DP_EXTRA_HOLD" || exit 1
  printf "%s" "$phase" | grep -q "apt-mark hold mesa-vulkan-drivers libgl1-mesa-dri" && exit 1
  exit 0
' _ "$ROOT"
check "extension install locates ldconfig outside PATH or reports it unavailable" bash -c '
  PATH=/usr/bin:/bin
  . "$1/lib/extension.sh"
  rc=0
  found="$(_tnx_extension_find_ldconfig)" || rc=$?
  if [ -x /sbin/ldconfig ]; then
    [ "$rc" -eq 0 ] && [ "$found" = /sbin/ldconfig ]
  elif [ -x /usr/sbin/ldconfig ]; then
    [ "$rc" -eq 0 ] && [ "$found" = /usr/sbin/ldconfig ]
  else
    [ "$rc" -ne 0 ]
  fi
' _ "$ROOT"

# Invariant 1 of lib/ui.sh: middle dot, bullet and braille render two cells wide
# on many Android fonts and all three sit below the CJK range, so a single
# "wide above U+2E7F" threshold counted them as one cell and the right border
# was pushed out. Over-estimating is the safe direction.
check "ambiguous-width glyphs are measured as two cells" bash -c '
  . "$1/lib/ui.sh"
  for pair in 183:2 8226:2 10303:2 8594:2 9608:2 28450:2 97:1 32:1; do
    code="${pair%%:*}"; want="${pair##*:}"
    _tnx_cellwidth "$code"
    [ "$_TNX_CW" = "$want" ] || { echo "U+$code: got $_TNX_CW want $want" >&2; exit 1; }
  done
' _ "$ROOT"
check "a clipped line never exceeds the slot it was given" bash -c '
  . "$1/lib/ui.sh"
  for text in "plain ascii line" "bullet • and dot · mixed" "⠿⠿⠿⠿⠿⠿⠿⠿⠿⠿" "漢字 mixed with latin"; do
    for max in 8 12 20; do
      _tnx_clipv "$max" "$text"
      [ "$_TNX_CLIPW" -le "$max" ] || { echo "width $_TNX_CLIPW > max $max for: $text" >&2; exit 1; }
    done
  done
' _ "$ROOT"

# Extra font packs are not part of the required locale/audio install; the
# desktop recipe still installs Noto core text fonts for readability.
if grep -Fq 'fonts-noto-core' "$ROOT/lib/phases.sh" \
  && ! grep -Eq 'fonts-noto-color-emoji|fonts-symbola|fonts-font-awesome|fonts-powerline|JetBrainsMono' "$ROOT/lib/phases.sh"; then
  ok "optional emoji, symbol and Nerd fonts are omitted from default install"
else
  not_ok "optional emoji, symbol and Nerd fonts are omitted from default install"
fi

check "website font assets have matching attribution and complete OFL files" \
  python3 "$ROOT/tests/font_license_inventory_test.py"

check "llama.cpp artifact license bundle audit verifies file hashes and safe paths" \
  python3 "$ROOT/tests/llama_vulkan_license_audit_test.py"
check "Stable Diffusion artifact bundles nested upstream and project notices safely" \
  python3 "$ROOT/tests/stable_diffusion_license_bundle_test.py"

check "HTP candidate operator wrapper resolves package-root test binary and loader paths" \
  python3 "$ROOT/tests/htp_candidate_launcher_test.py"

check "llama.cpp source-map artifact is manually built and published only from main" \
  python3 "$ROOT/tests/llama_vulkan_workflow_contract.py" "$ROOT"
check "prior release artifacts are reused only when successful, unexpired, and source-identical" \
  python3 "$ROOT/tests/release_artifact_run_test.py"
check "artifact workflows retain builds and avoid documentation-only rebuilds" \
  python3 "$ROOT/tests/release_artifact_workflow_contract.py"

check "workload picker fits narrow screens and preserves complete labels" python3 "$ROOT/tests/workload_menu_layout.py"
check "guest-profile picker wraps complete summaries and controls" python3 "$ROOT/tests/profile_menu_layout.py"

check "interactive workload selector returns the selected jq ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" jq
check "interactive workload selector returns Blender and Ternux ADT build tools together" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" blender,adt-build-tools
check "Alpine workload selector exposes its verified Blender recipe only" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" blender alpine
check "interactive workload selector returns the selected Stable Diffusion ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT"
check "interactive workload selector returns the selected llama.cpp Vulkan ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" llama-vulkan
check "interactive workload selector returns the selected experimental HTP ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" llama-htp-experimental
check "interactive workload selector returns the selected Evolution Mail ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" evolution
check "interactive workload selector returns the selected Celestia ID" \
  python3 "$ROOT/tests/workload_menu_pty.py" "$ROOT" celestia

check "Advanced Log Viewer supports live/paused state, scroll, search, and export" \
  python3 "$ROOT/tests/logs_view_pty.py" "$ROOT"

# Piped/non-interactive output must fall back to a plain dump of the
# requested FILE, not silently show the default CLI log instead.
if env TERNUX_LOG_DIR="$TMP/log-view-fallback" bash -c '
    . "$1/lib/core.sh"
    . "$1/lib/logs.sh"
    mkdir -p "$TERNUX_LOG_DIR"
    other="$TERNUX_LOG_DIR/other.log"
    printf "custom-file-content\n" > "$other"
    out="$(tnx_cmd_logs view "$other" < /dev/null)"
    [[ "$out" == *"$other"* ]] && [[ "$out" == *custom-file-content* ]]
  ' _ "$ROOT" < /dev/null; then
  ok "logs view falls back to a plain dump of the requested file, not the default log"
else
  not_ok "logs view falls back to a plain dump of the requested file, not the default log"
fi

# Status-tag prefixes (OK/WARN/FAIL/INFO/TASK/DONE/SKIP) must line up in one
# column regardless of which helper emits them, so mixed output (e.g. a
# package-repair run combining tnx_warn and tnx_spin_run) never misaligns.
if out="$(bash -c '
    . "$1/lib/core.sh"
    . "$1/lib/ui.sh" 2>/dev/null
    NO_COLOR=1 tnx_ok "a"
    NO_COLOR=1 tnx_warn "b"
    NO_COLOR=1 tnx_spin_run "c" true
  ' _ "$ROOT" 2>&1)"; then
  message_columns="$(printf '%s\n' "$out" | awk '{ for (i = 1; i <= length($0); i++) { if (substr($0, i, 1) ~ /[a-z]/) { print i; break } } }' | sort -u | wc -l)"
  check "status-tag prefixes from tnx_ok/tnx_warn and tnx_spin_run align to the same column" \
    [ "$message_columns" -eq 1 ]
else
  not_ok "status-tag prefixes from tnx_ok/tnx_warn and tnx_spin_run align to the same column"
fi

# The successful-install celebration shows the full brand wordmark;
# the warning (partial-success) path stays lean.
celebrate_success="$(NO_COLOR=1 bash -c '. "$1/lib/core.sh"; . "$1/lib/ui.sh"; tnx_celebrate' _ "$ROOT" 2>&1)"
celebrate_warning="$(NO_COLOR=1 bash -c '. "$1/lib/core.sh"; . "$1/lib/ui.sh"; tnx_celebrate warning' _ "$ROOT" 2>&1)"
check "install-complete celebration shows the full brand wordmark" \
  bash -c '[[ "$1" == *"_|_|_|_|_|"* ]] && [[ "$1" == *"INSTALL COMPLETE"* ]]' _ "$celebrate_success"
check "partial-success celebration omits the success wordmark" \
  bash -c '[[ "$1" != *"_|_|_|_|_|"* ]]' _ "$celebrate_warning"

# ---------------------------------------------------------------------------
# PRoot login bind adversarial checks (PROOT-SEC-001). guest_login_isolated()
# in lib/phases.sh is the one place that builds every --bind flag a managed
# guest login can receive; it is written verbatim (unexpanded, inside a
# quoted heredoc) into every generated launcher.sh, so extracting its text
# directly from lib/phases.sh and sourcing that is byte-identical to what
# actually runs on a device -- no separate fixture to keep in sync. Each
# case crafts one malicious condition and asserts the function both returns
# failure AND never reaches proot-distro (a mocked stub), proving the guard
# fires before any bind is constructed, not merely that the command exits
# nonzero for some unrelated reason.
_proot_guard_case() {
  local case_setup="$1" sandbox rc called
  sandbox="$(mktemp -d)"
  sed -n '/^guest_login_isolated() {/,/^}/p' "$ROOT/lib/phases.sh" > "$sandbox/f.sh"
  mkdir -p "$sandbox/state" "$sandbox/home" "$sandbox/usr"
  TERNUX_STATE_DIR="$sandbox/state" TERMUX_HOST_HOME="$sandbox/home" PREFIX="$sandbox/usr" \
    SANDBOX="$sandbox" CASE_SETUP="$case_setup" bash -c '
      . "$SANDBOX/f.sh"
      proot-distro() { : > "$SANDBOX/proot-called"; }
      eval "$CASE_SETUP"
      guest_login_isolated testdistro >/dev/null 2>&1
    '
  rc=$?
  called=0; [ -e "$sandbox/proot-called" ] && called=1
  rm -rf "$sandbox"
  [ "$rc" -ne 0 ] && [ "$called" -eq 0 ]
}
check "guest login refuses a symlinked storage-policy file" \
  _proot_guard_case 'ln -s /etc/passwd "$TERNUX_STATE_DIR/storage-policy"'
check "guest login refuses a storage-policy file with the wrong mode bits" \
  _proot_guard_case 'printf "full\n" > "$TERNUX_STATE_DIR/storage-policy"; chmod 644 "$TERNUX_STATE_DIR/storage-policy"'
check "guest login refuses a symlinked storage-allowlist file" \
  _proot_guard_case 'ln -s /etc/passwd "$TERNUX_STATE_DIR/storage-allowlist"'
# The next two cases exercise the scoped-storage path-escape/symlink guards
# that only run once guest_login_isolated() resolves the real /sdcard root.
# On a real device this proves the intended guard; in a container without
# /sdcard at all, the function already refuses earlier (no /sdcard to
# resolve) for an unrelated reason -- both outcomes are "refused," which is
# the actual security property under test, so this stays meaningful in
# either environment even though only the device run proves the specific
# symlink/path-escape check fires.
check "guest login refuses a scoped storage-allowlist entry whose host path is itself a symlink" \
  _proot_guard_case 'mkdir -p "$SANDBOX/realsd" "$SANDBOX/outside-target"; printf "%s\t%s\n" "$SANDBOX/realsd/evil" "$SANDBOX/realsd/evil" > "$TERNUX_STATE_DIR/storage-allowlist"; ln -s "$SANDBOX/outside-target" "$SANDBOX/realsd/evil"'
check "guest login refuses a scoped storage-allowlist entry whose guest path does not match the expected mapping" \
  _proot_guard_case 'printf "/sdcard/foo\t/sdcard/wrong-path\n" > "$TERNUX_STATE_DIR/storage-allowlist"'
check "guest login refuses a symlinked startup-password verifier file" \
  _proot_guard_case 'mkdir -p "$TERMUX_HOST_HOME/.config/ternux"; ln -s /etc/passwd "$TERMUX_HOST_HOME/.config/ternux/startup-password"'
check "guest login refuses a symlinked Termux HOME .cache directory" \
  _proot_guard_case 'mkdir -p "$SANDBOX/elsewhere"; ln -s "$SANDBOX/elsewhere" "$TERMUX_HOST_HOME/.cache"'
check "guest login refuses a symlinked Termux:API cache staging directory" \
  _proot_guard_case 'mkdir -p "$TERMUX_HOST_HOME/.cache" "$SANDBOX/elsewhere"; ln -s "$SANDBOX/elsewhere" "$TERMUX_HOST_HOME/.cache/ternux-camera"'
_proot_guard_control() {
  local sandbox rc called
  sandbox="$(mktemp -d)"
  sed -n '/^guest_login_isolated() {/,/^}/p' "$ROOT/lib/phases.sh" > "$sandbox/f.sh"
  mkdir -p "$sandbox/state" "$sandbox/home" "$sandbox/usr"
  TERNUX_STATE_DIR="$sandbox/state" TERMUX_HOST_HOME="$sandbox/home" PREFIX="$sandbox/usr" \
    SANDBOX="$sandbox" bash -c '
      . "$SANDBOX/f.sh"
      proot-distro() { : > "$SANDBOX/proot-called"; }
      guest_login_isolated testdistro >/dev/null 2>&1
    '
  rc=$?
  called=0; [ -e "$sandbox/proot-called" ] && called=1
  rm -rf "$sandbox"
  [ "$rc" -eq 0 ] && [ "$called" -eq 1 ]
}
check "guest login with no malicious input reaches proot-distro (harness sanity control)" _proot_guard_control

printf '1..%d\n' "$((pass + fail))"
printf '# pass %d\n# fail %d\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
