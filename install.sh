#!/data/data/com.termux/files/usr/bin/bash
# =============================================================================
#  ternux — standalone bootstrapper
#  Linux desktop for Android with Zink and VirGL graphics routes. No root required.
#
#  Two modes:
#    1. Repository:  bash install.sh        (lib/*.sh are local)
#    2. Standalone:  curl ... | bash         (libs downloaded from GitHub)
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
#
#  Usage
#    See README.md for the current immutable standalone bootstrap command.
#    bash install.sh [options]
#
#  Options
#    --yes                           run with sensible defaults, no questions
#    --user NAME                     guest user (default: ternux)
#    --locale LANG                   locale inside the selected guest (default: en_US.UTF-8)
#    --backend auto|zink|virgl       graphics route (default: auto)
#    --distro NAME                   select one named guest profile
#    --distros LIST                  comma-separated profiles for multiple guests
#    --with-dev  --with-llm  --with-network  --with-media  --with-blender
#    --with-native-gui               native Termux desktop: `tx gui`, browser, Synaptic
#    --native-apps LIST|none         the same with extra Termux programs (tx app list)
#    --no-native-gui                 do not ask about the native Termux desktop
#    --all                           all optional workloads
#    --zsh                           use zsh instead of bash
#    --with-password                 ask for a startup + guest sudo/root password (default)
#    --no-password                   install without passwords: no startup
#                                    password, passwordless guest sudo
#    --password-mode required|none   same choice, spelled as a value
#    --resume                        continue an interrupted install
#    --ui auto|dashboard|plain|off   installer renderer (default: auto)
#    --plain                         plain scrolling output, no dashboard
#    --no-anim                       freeze the spinner and colour cycling
#    --version | --help
#
#  Non-interactive installs (--yes) skip the password prompts, so set these
#  environment variables beforehand or the installer fails fast with a
#  "Set TERNUX_USER_PASSWORD/TERNUX_STARTUP_PASSWORD" error:
#    TERNUX_STARTUP_PASSWORD   shared startup password for all selected guests
#    TERNUX_USER_PASSWORD      sudo/root password for each selected guest
#  `--no-password` (or TERNUX_PASSWORD_MODE=none) needs neither: it installs
#  with no startup password and passwordless guest sudo. Turn passwords on
#  later with `tx password on`.
# =============================================================================
set -u

# ---------------------------------------------------------------------------
# Bootstrap: locate or download library modules
# ---------------------------------------------------------------------------
_TNX_SRC="$(cd "$(dirname "$0")" && pwd 2>/dev/null || echo "$PWD")"
# Pin the exact source snapshot and its hosted codeload bytes. Keep this aligned
# with lib/core.sh; refresh both after reviewing the archive and verifying its digest.
_TNX_BOOTSTRAP_COMMIT="a7fa058312307a58a7ecc0ad4861b6c107539cf0"
_TNX_BOOTSTRAP_SHA256="246adc3f60d3a01b0e44adae378851e57fa0df57adcee6e8881f26e3f572c790"

_tnx_load_local() {
  [ -f "$_TNX_SRC/lib/core.sh" ] && [ -f "$_TNX_SRC/lib/phases.sh" ] && [ -f "$_TNX_SRC/lib/ui.sh" ] || return 1
  . "$_TNX_SRC/lib/core.sh" && . "$_TNX_SRC/lib/phases.sh" && . "$_TNX_SRC/lib/ui.sh"
}

_tnx_bootstrap_cleanup() {
  if [ -n "${_TNX_REMOTE_DIR:-}" ]; then
    rm -rf "$_TNX_REMOTE_DIR"
    _TNX_REMOTE_DIR=""
  fi
}

# Select a downloader that can actually start. A Termux package operation can
# leave curl present on PATH but unable to load its just-upgraded libraries;
# in that state an already-working wget must remain usable as the bootstrap.
_tnx_download_archive() {
  local url="${1:?missing archive URL}" archive="${2:?missing archive path}"
  local tool

  for tool in curl wget; do
    command -v "$tool" >/dev/null 2>&1 || continue
    if ! "$tool" --version >/dev/null 2>&1; then
      echo "[WARN]  $tool is installed but cannot start; trying another downloader." >&2
      continue
    fi

    echo "[INFO]  Downloading the pinned source bundle with $tool..."
    case "$tool" in
      curl)
        curl -fL --retry 2 --retry-delay 2 --connect-timeout 15 --max-time 180 \
          "$url" -o "$archive" 2>/dev/null && return 0
        ;;
      wget)
        wget -q --timeout=60 --tries=2 "$url" -O "$archive" 2>/dev/null && return 0
        ;;
    esac
    rm -f "$archive"
    echo "[WARN]  $tool could not download the source bundle; trying another downloader." >&2
  done
  return 1
}

_tnx_load_remote() {
  local url="https://codeload.github.com/soobujmiah/ternux/tar.gz/${_TNX_BOOTSTRAP_COMMIT}"
  local tmpdir="${TMPDIR:-/tmp}/ternux-bootstrap.$$" archive="" listing=""
  local root_name="" root="" lib=""

  if ! command -v tar >/dev/null 2>&1; then
    echo "[FATAL] tar is required to unpack the ternux source bundle." >&2
    exit 1
  fi
  if ! command -v sha256sum >/dev/null 2>&1; then
    echo "[FATAL] sha256sum is required to verify the pinned ternux source bundle." >&2
    exit 1
  fi
  mkdir -p "$tmpdir" || exit 1
  archive="$tmpdir/ternux.tar.gz"
  listing="$tmpdir/archive.list"

  # One retryable, atomic source snapshot replaces four bootstrap requests and
  # the later per-module CLI requests. The extracted bin/ and lib/ files remain
  # available to every install phase and are removed by the EXIT cleanup.
  if ! _tnx_download_archive "$url" "$archive"; then
    echo "[FATAL] Neither curl nor wget could download the ternux source bundle." >&2
    rm -rf "$tmpdir"
    exit 1
  fi

  if ! printf "%s  %s\n" "$_TNX_BOOTSTRAP_SHA256" "$archive" | sha256sum --check --status; then
    echo "[FATAL] Downloaded ternux source bundle failed its pinned SHA-256 check." >&2
    rm -rf "$tmpdir"
    exit 1
  fi

  if ! tar -tzf "$archive" > "$listing" 2>/dev/null ||
     grep -qE '^/|(^|/)\.\.(/|$)' "$listing"; then
    echo "[FATAL] Downloaded ternux source bundle is invalid or unsafe." >&2
    rm -rf "$tmpdir"
    exit 1
  fi
  root_name="$(sed -n '1{s#/.*##;p;}' "$listing")"
  case "$root_name" in ternux-*) ;; *) root_name="" ;; esac
  if [ -z "$root_name" ] || grep -qv "^${root_name}/" "$listing" ||
     ! tar -xzf "$archive" -C "$tmpdir"; then
    echo "[FATAL] Could not validate or unpack the ternux source bundle." >&2
    rm -rf "$tmpdir"
    exit 1
  fi
  root="$tmpdir/$root_name"

  for lib in core.sh phases.sh detect.sh ui.sh; do
    if [ ! -f "$root/lib/$lib" ] || ! bash -n "$root/lib/$lib" 2>/dev/null; then
      echo "[FATAL] Bundled ternux library failed validation: $lib" >&2
      rm -rf "$tmpdir"
      exit 1
    fi
  done
  if [ ! -f "$root/bin/ternux" ] || [ ! -f "$root/bin/ternux-guest" ]; then
    echo "[FATAL] Bundled ternux command files are incomplete." >&2
    rm -rf "$tmpdir"
    exit 1
  fi

  _TNX_REMOTE_DIR="$tmpdir"
  _TNX_SRC="$root"
  export _TNX_REMOTE_DIR _TNX_SRC
  trap '_tnx_bootstrap_cleanup' EXIT
  . "$root/lib/core.sh" && . "$root/lib/phases.sh" && . "$root/lib/detect.sh" && . "$root/lib/ui.sh" || {
    echo "[FATAL] Failed to load bundled ternux libraries." >&2
    _tnx_bootstrap_cleanup
    exit 1
  }
  # The fetched snapshot is one commit behind HEAD by construction (a commit
  # cannot embed its own hash), so its own lib/core.sh carries whatever pin
  # *it* was created with. Force the value this already-verified bootstrap
  # just downloaded, so a later guest-cli fallback re-download never chases a
  # stale or unreachable commit.
  TERNUX_SOURCE_COMMIT="$_TNX_BOOTSTRAP_COMMIT"
  TERNUX_SOURCE_SHA256="$_TNX_BOOTSTRAP_SHA256"
  return 0
}

if ! _tnx_load_local; then
  echo "[INFO]  Loading ternux libraries from GitHub..."
  _tnx_load_remote || exit 1
fi
# _TNX_SRC kept for action dispatch below

# ---------------------------------------------------------------------------
# Legacy forward-compatibility: map install.sh functions to tnx_* equivalents
# ---------------------------------------------------------------------------
VERSION="$TERNUX_VERSION"
info()  { tnx_info "$1"; }
ok()    { tnx_ok "$1"; }
warn()  { tnx_warn "$1"; }
fail()  { tnx_fail "$1"; }
step()  { tnx_step "$1"; }
ask()   { tnx_confirm "$1"; }
run()   { local l="$1"; shift; tnx_debug "Running: $*"; "$@"; }
state_done()  { tnx_state_done "phase_$1"; }
state_mark()  { tnx_state_mark "phase_$1"; }
state_clear() { tnx_state_clear; }

detect_backend() { [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ] && echo "zink" || echo "virgl"; }
require_termux() { tnx_require_termux; }

tnx_installer_usage() {
  cat <<'USAGE'
Usage
  See README.md for the current immutable standalone bootstrap command.
  bash install.sh [options]

Options
  --yes                           run with sensible defaults, no questions
  --user NAME                     guest user (default: ternux)
  --locale LANG                   locale inside the selected guest
  --backend auto|zink|virgl       graphics route (default: auto)
  --distro NAME                   select one named guest profile
  --distros LIST                  comma-separated profiles for multiple guests
  --with-dev --with-llm --with-network --with-media --with-blender
  --with-native-gui               native Termux desktop: `tx gui`, browser, Synaptic
  --native-apps LIST|none         the same with extra Termux programs (tx app list)
  --no-native-gui                 do not ask about the native Termux desktop
  --all                           all optional workloads
  --zsh                           use zsh instead of bash
  --with-password                   install with startup + guest sudo passwords (default)
  --no-password                     install WITHOUT passwords (no startup
                                    password, passwordless guest sudo)
  --password-mode required|none     same choice, spelled as a value
  --resume                        continue an interrupted install
  --ui auto|dashboard|plain|off   choose the installer display
  --plain                         plain scrolling output, no dashboard
  --no-anim                       disable spinner and colour cycling
  --version | --help

Non-interactive installs (--yes) skip the password prompts; set these first
or the installer fails with a "Set TERNUX_USER_PASSWORD/TERNUX_STARTUP_PASSWORD"
error:
  TERNUX_STARTUP_PASSWORD   shared startup password for all selected guests
  TERNUX_USER_PASSWORD      sudo/root password for each selected guest
With --no-password (or TERNUX_PASSWORD_MODE=none) neither is needed: the
install creates no passwords. `tx password on` turns them on later,
`tx password off` turns them off, `tx password status` shows the state.
USAGE
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
ACTION="install"
YES=0
USER_NAME="ternux"
LOCALE="en_US.UTF-8"
BACKEND="auto"
SHELL_CHOICE="bash"
NO_THEME=0
DISTRO_CHOICE="debian"
DISTRO_SET=0
DISTROS_CHOICE=""
DISTROS_SET=0
USER_SET=0; LOCALE_SET=0; BACKEND_SET=0; SHELL_SET=0
WITH_DEV=0; WITH_LLM=0; WITH_NETWORK=0; WITH_MEDIA=0; WITH_BLENDER=0; WITH_ALL=0; WITH_NATIVE_GUI=""; NATIVE_APPS=""
PASSWORD_MODE_ARG=""
FIX="no"

while [ $# -gt 0 ]; do
  case "$1" in
    --yes) YES=1; export TERNUX_YES=1 ;;
    --user|--locale)
      opt="$1"
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  $opt needs a value" >&2
        exit 2
      fi
      if [ "$opt" = "--user" ]; then
        USER_NAME="$2"; USER_SET=1
      else
        LOCALE="$2"; LOCALE_SET=1
      fi
      shift
      ;;
    --backend)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --backend needs a value" >&2
        exit 2
      fi
      case "$2" in
        auto|zink|virgl) BACKEND="$2"; BACKEND_SET=1; shift ;;
        *) echo "[FAIL]  --backend must be auto, zink or virgl" >&2; exit 2 ;;
      esac
      ;;
    --with-password) PASSWORD_MODE_ARG="required" ;;
    --no-password) PASSWORD_MODE_ARG="none" ;;
    --password-mode)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --password-mode needs required or none" >&2
        exit 2
      fi
      case "$2" in
        required|none) PASSWORD_MODE_ARG="$2"; shift ;;
        *) echo "[FAIL]  --password-mode must be required or none" >&2; exit 2 ;;
      esac
      ;;
    --zsh) SHELL_CHOICE="zsh"; SHELL_SET=1 ;;
    --shell) SHELL_CHOICE="${2:-}"; SHELL_SET=1; shift ;;
    --no-theme) export TERNUX_THEME=none; NO_THEME=1 ;;
    --distro)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --distro needs a profile name" >&2
        exit 2
      fi
      DISTRO_CHOICE="$2"; DISTRO_SET=1; shift ;;
    --distros)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --distros needs a comma-separated profile list" >&2
        exit 2
      fi
      DISTROS_CHOICE="$2"; DISTROS_SET=1; shift ;;
    --with-dev) WITH_DEV=1 ;;
    --with-llm) WITH_LLM=1 ;;
    --with-network) WITH_NETWORK=1 ;;
    --with-media) WITH_MEDIA=1 ;;
    --with-blender) WITH_BLENDER=1 ;;
    --with-native-gui) WITH_NATIVE_GUI=1 ;;
    --no-native-gui) WITH_NATIVE_GUI=0 ;;
    --native-apps)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --native-apps needs a comma-separated list or none" >&2
        exit 2
      fi
      NATIVE_APPS="$2"; shift ;;
    --all) WITH_ALL=1; WITH_DEV=1; WITH_LLM=1; WITH_NETWORK=1; WITH_MEDIA=1; WITH_BLENDER=1 ;;
    --doctor) ACTION="doctor"; [ "${2:-}" = "--fix" ] && { FIX="yes"; shift; } ;;
    --fix) FIX="yes" ;;
    --ui)
      if [ $# -lt 2 ] || [ -z "$2" ] || [[ "$2" == --* ]]; then
        echo "[FAIL]  --ui needs a value" >&2
        exit 2
      fi
      case "$2" in
        auto|dashboard|plain|off) export TERNUX_UI="$2"; shift ;;
        *) echo "[FAIL]  --ui must be auto, dashboard, plain or off" >&2; exit 2 ;;
      esac
      ;;
    --plain) export TERNUX_UI=plain ;;
    --no-anim) export TERNUX_NO_ANIM=1 ;;
    --resume) ACTION="resume" ;;
    --status) ACTION="status" ;;
    --uninstall) ACTION="uninstall" ;;
    --version) echo "ternux installer v${TERNUX_VERSION:-3.6.11} — https://github.com/soobujmiah/ternux"; exit 0 ;;
    -h|--help) tnx_installer_usage; exit 0 ;;
    *) echo "[FAIL]  Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

if [[ ! "$USER_NAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
  echo "[FAIL]  --user must start with a-z or _, use only a-z, 0-9, _ or -, and be at most 32 characters."
  exit 1
fi
if [[ ! "$LOCALE" =~ ^[A-Za-z0-9_.@-]+$ ]]; then
  echo "[FAIL]  --locale contains unsupported characters."
  exit 1
fi

# ---------------------------------------------------------------------------
# Action dispatch
# ---------------------------------------------------------------------------
case "${ACTION}" in
  doctor)
    DOCTOR_BACKEND="$BACKEND"
    if [ "$DOCTOR_BACKEND" = "auto" ]; then
      DOCTOR_BACKEND="$(detect_backend)"
    fi
    if [ "$FIX" = "yes" ]; then
      tnx_info "Running diagnosis + repair..."
      preflight_rc=0
      tnx_phase_preflight || preflight_rc=$?
      if [ "$preflight_rc" -ne 0 ]; then
        tnx_fail "Preflight failed; repair phases were not run."
        exit "$preflight_rc"
      fi
      repair_rc=0
      for pkg in packages debian gpu audio_fonts launcher aliases; do
        if ! tnx_state_done "phase_$pkg"; then
          tnx_warn "Phase '$pkg' not completed — re-running..."
          phase_rc=0
          case "$pkg" in
            packages)    tnx_phase_packages "$DOCTOR_BACKEND" || phase_rc=$? ;;
            debian)      tnx_phase_debian "$USER_NAME" || phase_rc=$? ;;
            gpu)         tnx_phase_gpu "$DOCTOR_BACKEND" || phase_rc=$? ;;
            audio_fonts) tnx_phase_audio_fonts "$USER_NAME" "$LOCALE" || phase_rc=$? ;;
            launcher)    tnx_phase_launcher "$USER_NAME" "$DOCTOR_BACKEND" "$LOCALE" || phase_rc=$? ;;
            aliases)     tnx_phase_aliases "$USER_NAME" "$SHELL_CHOICE" || phase_rc=$? ;;
          esac
          if [ "$phase_rc" -eq 0 ]; then
            tnx_state_mark "phase_$pkg"
          else
            repair_rc="$phase_rc"
            break
          fi
        fi
      done
      verify_rc=0
      tnx_phase_verify "$USER_NAME" "$DOCTOR_BACKEND" || verify_rc=$?
      [ "$repair_rc" -ne 0 ] && exit "$repair_rc"
      exit "$verify_rc"
    else
      tnx_info "Running diagnosis..."
      tnx_require_termux
      tnx_phase_preflight || true
      for pkg in packages debian gpu audio_fonts launcher aliases; do
        if tnx_state_done "phase_$pkg"; then tnx_ok "phase '$pkg' completed"
        else tnx_warn "phase '$pkg' not completed"; fi
      done
      tnx_phase_verify "$USER_NAME" "$DOCTOR_BACKEND"
    fi
    ;;
  status)
    echo "Installation status:"
    for pkg in packages cli debian root_password user_password startup_password gpu audio_fonts launcher aliases extras phantom verify; do
      if tnx_state_done "phase_$pkg"; then printf "  done    %s\n" "$pkg"
      else printf "  pending %s\n" "$pkg"; fi
    done
    echo ""
    status_distro="$(tnx_distro)"
    status_launcher="$(tnx_distro_state_dir "$status_distro")/launcher.sh"
    [ -x "$status_launcher" ] && echo "  Launcher: $status_launcher" || echo "  Launcher: not created"
    ;;
  uninstall)
    # Delegate to CLI if installed, otherwise use the standalone uninstaller
    if [ -f "$_TNX_SRC/uninstall.sh" ]; then
      exec bash "$_TNX_SRC/uninstall.sh"
    fi
    echo "See: ternux uninstall  or  bash uninstall.sh"
    ;;
  resume|install)
    # Preserve argument boundaries and pass --yes only when the caller asked
    # for it. Prompts use /dev/tty, so curl|bash can still offer the numbered
    # workload chooser when launched from an attached terminal. Without a
    # controlling terminal it uses the base profile.
    INSTALL_ARGS=()
    [ "$USER_SET" = "1" ] && INSTALL_ARGS+=(--user "$USER_NAME")
    [ "$LOCALE_SET" = "1" ] && INSTALL_ARGS+=(--locale "$LOCALE")
    [ "$BACKEND_SET" = "1" ] && INSTALL_ARGS+=(--backend "$BACKEND")
    [ "$YES" = "1" ] && INSTALL_ARGS+=(--yes)
    [ "$ACTION" = "resume" ] && INSTALL_ARGS+=(--resume)
    if [ "$WITH_ALL" = "1" ]; then
      INSTALL_ARGS+=(--all)
    else
      [ "$WITH_DEV" = "1" ] && INSTALL_ARGS+=(--with-dev)
      [ "$WITH_LLM" = "1" ] && INSTALL_ARGS+=(--with-llm)
      [ "$WITH_NETWORK" = "1" ] && INSTALL_ARGS+=(--with-network)
      [ "$WITH_MEDIA" = "1" ] && INSTALL_ARGS+=(--with-media)
      [ "$WITH_BLENDER" = "1" ] && INSTALL_ARGS+=(--with-blender)
    fi
    [ "$WITH_NATIVE_GUI" = "1" ] && INSTALL_ARGS+=(--with-native-gui)
    [ "$WITH_NATIVE_GUI" = "0" ] && INSTALL_ARGS+=(--no-native-gui)
    [ -n "$NATIVE_APPS" ] && INSTALL_ARGS+=(--native-apps "$NATIVE_APPS")
    case "$PASSWORD_MODE_ARG" in
      required) INSTALL_ARGS+=(--with-password) ;;
      none) INSTALL_ARGS+=(--no-password) ;;
    esac
    [ "$SHELL_CHOICE" = "zsh" ] && INSTALL_ARGS+=(--zsh)
    [ "$NO_THEME" = "1" ] && INSTALL_ARGS+=(--no-theme)
    if [ "$DISTRO_SET" = "1" ] && [ "$DISTROS_SET" = "1" ]; then
      echo "[FAIL]  Use either --distro or --distros, not both." >&2
      exit 2
    fi
    [ "$DISTRO_SET" = "1" ] && INSTALL_ARGS+=(--distro "$DISTRO_CHOICE")
    [ "$DISTROS_SET" = "1" ] && INSTALL_ARGS+=(--distros "$DISTROS_CHOICE")

    tnx_install "${INSTALL_ARGS[@]}"
    ;;
esac
