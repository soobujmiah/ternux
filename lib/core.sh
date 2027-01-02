# =============================================================================
#  ternux — core library
#  Shared utilities, I/O helpers, version info, and JSON/CLI framework.
#  Every other library sources this first.
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

TERNUX_VERSION="3.7.0"
TERNUX_NAME="ternux"
TERNUX_DESC="Linux desktop for Android with Zink and VirGL graphics routes"
TERNUX_REPO="https://github.com/soobujmiah/ternux"
# Immutable source snapshot shared by the standalone bootstrap and CLI fallback.
# Keep these values aligned with install.sh; refresh only from a reviewed archive.
TERNUX_SOURCE_COMMIT="e4c5dc5d717d7c76ffbab4a3d5dcb666b22ff50a"
TERNUX_SOURCE_SHA256="4185a8e43408d7d654fc967cf7926b553e95e99cb764e930d5a814947c510ece"
TERNUX_GUEST_CLI_SHA256="ab59a321fab1fab9942edad9819b83ef0e8b73fa45585f3a6d057875d6331e56"
TERNUX_STATE_DIR="${TERNUX_STATE_DIR:-$HOME/.local/share/ternux}"
TERNUX_LOG_DIR="${TERNUX_LOG_DIR:-${TMPDIR:-/data/data/com.termux/files/usr/tmp}/ternux}"
TERNUX_LOG_FILE="$TERNUX_LOG_DIR/ternux.log"

# Legacy state file (from older versions) — used as fallback
TERNUX_LEGACY_STATE="$HOME/.ternux-state"

# ---------------------------------------------------------------------------
# Guest distribution
#
# Official PRoot-Distro aliases with a supported desktop package manager receive
# a family-based Ternux recipe; arbitrary OCI images remain shell-only.
# Resolution: explicit TERNUX_DISTRO, saved choice, then Debian.
# ---------------------------------------------------------------------------
TERNUX_DISTRO_VERIFIED="debian ubuntu kali alpine"
TERNUX_DISTRO_KNOWN="debian ubuntu kali alpine archlinux fedora opensuse void artix chimera deepin manjaro pardus rockylinux adelie"
TERNUX_NATIVE_DISPLAY=0

# Guests share the host pid namespace view: a PRoot/bwrap guest's xfwm4,
# xfdesktop and xfce4-session are ordinary host processes on their own
# displays, so a bare host `pgrep -x xfwm4` matches them too. Every
# session launcher here exports DISPLAY into what it starts, so a
# process belongs to a display only when its environ names it (a .N
# suffix is ignored). These helpers list/check processes by that owner.
_tnx_pids_on_display() {
  # $1 = pgrep flag (-x exact comm, -f full cmdline), $2 = pattern,
  # $3 = display (empty = unfiltered: every match is listed).
  local pgrep_flag="$1" pattern="$2" want="${3:-}" pid disp
  if [ -n "$want" ]; then
    want="$(printf '%s' "$want" | sed 's/\.[0-9][0-9]*$//')"
  fi
  for pid in $(pgrep "$pgrep_flag" "$pattern" 2>/dev/null || true); do
    if [ -n "$want" ]; then
      [ -r "/proc/$pid/environ" ] || continue
      disp="$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | sed -n 's/^DISPLAY=//p' | head -n 1)"
      disp="$(printf '%s' "$disp" | sed 's/\.[0-9][0-9]*$//')"
      [ "$disp" = "$want" ] || continue
    fi
    printf '%s\n' "$pid"
  done
  return 0
}

_tnx_display_process_pids() {
  _tnx_pids_on_display -x "$1" "${2:-}"
}

_tnx_display_pattern_pids() {
  _tnx_pids_on_display -f "$1" "${2:-}"
}

_tnx_display_process_running() {
  [ -n "$(_tnx_display_process_pids "$1" "${2:-}")" ]
}

tnx_distro() {
  if [ -z "${_TNX_DISTRO:-}" ]; then
    _TNX_DISTRO="${TERNUX_DISTRO:-}"
    if [ -z "$_TNX_DISTRO" ] && command -v tnx_state_get >/dev/null 2>&1; then
      _TNX_DISTRO="$(tnx_state_get distro 2>/dev/null || true)"
    fi
    [ -n "$_TNX_DISTRO" ] || _TNX_DISTRO="debian"
  fi
  printf '%s' "$_TNX_DISTRO"
}

# Terminal-aware information rows. Keep the left key/command in a fixed
# column and wrap its description/value only inside the right column.
tnx_terminal_width() {
  local width=""
  if [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    width="$(tput cols 2>/dev/null || true)"
  fi
  [[ "$width" =~ ^[0-9]+$ ]] || width="${COLUMNS:-}"
  if ! [[ "$width" =~ ^[0-9]+$ ]] || (( width < 32 )); then
    width="$(tput cols 2>/dev/null || true)"
  fi
  [[ "$width" =~ ^[0-9]+$ ]] || width=80
  (( width < 32 )) && width=32
  (( width > 180 )) && width=180
  printf '%s' "$width"
}

tnx_print_two_col() {
  local left="${1:-}" right="${2:-}" left_color="${3:-${TNX_CC:-}}"
  local width left_width right_width indent first=1 part
  width="$(tnx_terminal_width)"
  left_width=24
  (( width < 60 )) && left_width=16
  (( width < 40 )) && left_width=10
  (( left_width < 8 )) && left_width=8
  if (( ${#left} > left_width )); then
    printf '  %s%s%s\n' "$left_color" "$left" "${TNX_C0:-}"
    (( ${#right} == 0 )) && return 0
    indent=2
    right_width=$(( width - indent - 2 ))
    while IFS= read -r part || [ -n "$part" ]; do printf '%*s%s\n' "$indent" '' "$part"; done \
      < <(printf '%s\n' "$right" | fold -s -w "$right_width")
    return 0
  fi
  right_width=$(( width - left_width - 7 ))
  indent=$(( left_width + 5 ))

  if [ -z "$right" ]; then
    printf '  %s%-*s%s\n' "$left_color" "$left_width" "$left" "${TNX_C0:-}"
    return 0
  fi

  while IFS= read -r part || [ -n "$part" ]; do
    if (( first )); then
      printf '  %s%-*s%s │ ' "$left_color" "$left_width" "$left" "${TNX_C0:-}"
      first=0
    else
      printf '%*s│ ' "$((indent - 2))" ''
    fi
    printf '%s\n' "$part"
  done < <(printf '%s\n' "$right" | fold -s -w "$right_width")
}

tnx_print_centered() {
  local text="${1:-}" color="${2:-${TNX_CG:-}}" width part pad
  width="$(tnx_terminal_width)"
  while IFS= read -r part || [ -n "$part" ]; do
    pad=$(( (width - ${#part}) / 2 )); (( pad < 0 )) && pad=0
    printf '%*s%s%s%s\n' "$pad" '' "$color" "$part" "${TNX_C0:-}"
  done < <(printf '%s\n' "$text" | fold -s -w "$width")
}

tnx_print_field() {
  tnx_print_two_col "${1:-}" "${2:-}" "${3:-${TNX_CW:-}}"
}

# True when the resolved guest is one ternux has verified on a device.
tnx_distro_verified() {
  case " $TERNUX_DISTRO_VERIFIED " in
    *" ${1:-$(tnx_distro)} "*) return 0 ;;
  esac
  return 1
}

# Prefer Mesa Zink/Turnip on Adreno/KGSL only for profile families with a
# pinned compatible asset. Other profiles use VirGL and its llvmpipe fallback.
tnx_gpu_backend_auto() {
  local distro="${1:-$(tnx_distro)}"
  [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ] || { printf 'virgl'; return; }
  case "$distro" in
    debian|ubuntu|kali|alpine|archlinux|fedora|opensuse|void|deepin) printf 'zink' ;;
    *) printf 'virgl' ;;
  esac
}

# True when the name is one ternux has a profile for at all.
tnx_distro_known() {
  case " $TERNUX_DISTRO_KNOWN " in
    *" ${1:-$(tnx_distro)} "*) return 0 ;;
  esac
  return 1
}

# Stable short names accepted by desktop commands as well as shell aliases.
tnx_distro_canonical() {
  case "${1:-}" in
    db) printf debian ;; ub) printf ubuntu ;; alp) printf alpine ;;
    kali-linux) printf kali ;; arch|archx) printf archlinux ;; fed) printf fedora ;; suse) printf opensuse ;;
    vsh) printf void ;; art) printf artix ;;
    chim) printf chimera ;; deep) printf deepin ;; manj) printf manjaro ;;
    par) printf pardus ;; rock) printf rockylinux ;; adel) printf adelie ;;
    *) printf '%s' "${1:-}" ;;
  esac
}

# Return installed named desktop profiles in the catalog's stable serial order.
# PRoot-Distro's own list order is an implementation detail and can be lexical.
tnx_distro_installed_managed_list() {
  tnx_has_cmd proot-distro || return 0
  local listing guest
  listing="$(proot-distro list --quiet 2>/dev/null || true)"
  local -A installed=()
  while IFS= read -r guest; do
    guest="${guest%% *}"
    [ -n "$guest" ] || continue
    guest="$(tnx_distro_canonical "$guest")"
    tnx_distro_known "$guest" && installed["$guest"]=1
  done <<< "$listing"
  for guest in $TERNUX_DISTRO_KNOWN; do
    [ -n "${installed[$guest]+yes}" ] && printf '%s\n' "$guest"
  done
  return 0
}

# Package-manager families for official PRoot-Distro aliases. Sets TNX_DP_*.
# These recipes share the Ternux desktop assets but remain device-unverified
# except for the established Debian profile.
tnx_distro_target_display() {
  local distro="${1:-$(tnx_distro)}"
  # v3 reserves :0 for the native Termux workspace. Keep profile identities
  # stable so installing/removing a different guest never renumbers these.
  case "$distro" in
    debian) printf '1' ;; ubuntu) printf '2' ;; kali) printf '3' ;; alpine) printf '4' ;;
    archlinux) printf '5' ;; fedora) printf '6' ;; opensuse) printf '7' ;; void) printf '8' ;;
    artix) printf '9' ;; chimera) printf '10' ;; deepin) printf '11' ;; manjaro) printf '12' ;; pardus) printf '13' ;; rockylinux) printf '14' ;; adelie) printf '15' ;;
    *) return 1 ;;
  esac
}

tnx_distro_display() {
  local distro="${1:-$(tnx_distro)}" display=""
  # Existing v2 assignments are authoritative until an explicit migration.
  display="$(tnx_distro_state_get "$distro" display 2>/dev/null || true)"
  if [[ "$display" =~ ^[0-9]{1,2}$ ]]; then printf '%s' "$display"; return 0; fi
  tnx_distro_target_display "$distro"
}

# Durable workspace display/lifecycle registry. Profile files remain the
# source of saved assignments; this index is an atomically refreshed record
# for manager clients and staged migration diagnostics. Never infer ownership
# from this file alone: live socket/process probes remain authoritative.
TNX_WORKSPACE_REGISTRY_VERSION=1
tnx_workspace_registry_path() { printf '%s/workspaces.tsv' "$TERNUX_STATE_DIR"; }

tnx_workspace_registry_validate() {
  local file="${1:-$(tnx_workspace_registry_path)}"
  [ -f "$file" ] || return 0
  awk -F '\t' '
    NR == 1 { if ($0 != "ternux-workspace-registry-v1") exit 1; next }
    NF != 6 || $1 !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ || $1 != $2 ||
      $3 !~ /^[0-9][0-9]?$/ || $4 !~ /^[1-9][0-9]?$/ ||
      $5 !~ /^(STOPPED|STARTING|READY|STOPPING|FAILED|RECOVERING)$/ ||
      $6 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/ ||
      seen[$1]++ { exit 1 }
    END { if (NR == 0) exit 1 }
  ' "$file"
}

tnx_workspace_registry_get() {
  local distro="${1:-}" key="${2:-}" file column
  case "$key" in id) column=1 ;; name) column=2 ;; display) column=3 ;; target) column=4 ;; lifecycle) column=5 ;; updated_at) column=6 ;; *) return 2 ;; esac
  [[ "$distro" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || return 2
  file="$(tnx_workspace_registry_path)"
  [ -f "$file" ] || return 1
  tnx_workspace_registry_validate "$file" || return 2
  awk -F '\t' -v id="$distro" -v column="$column" '$1 == id { print $column; found=1 } END { if (!found) exit 1 }' "$file"
}

tnx_workspace_registry_update_impl() {
  local distro="${1:-}" lifecycle="${2:-}" display registry dir tmp now target lock_fd
  [[ "$distro" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || return 2
  tnx_distro_known "$distro" || return 2
  case "$lifecycle" in STOPPED|STARTING|READY|STOPPING|FAILED|RECOVERING) ;; *) return 2 ;; esac
  display="${3:-$(tnx_distro_display "$distro")}"; target="$(tnx_distro_target_display "$distro")" || return 2
  [[ "$display" =~ ^[0-9]{1,2}$ && "$target" =~ ^[1-9][0-9]?$ ]] || return 2
  dir="$TERNUX_STATE_DIR"; registry="$(tnx_workspace_registry_path)"
  mkdir -p "$dir" || return 1
  exec {lock_fd}>"$dir/workspaces.lock" || return 1
  flock -x "$lock_fd" || { exec {lock_fd}>&-; return 1; }
  if ! tnx_workspace_registry_validate "$registry"; then
    tnx_warn "Workspace registry is malformed; refusing to overwrite it: $registry"
    exec {lock_fd}>&-
    return 1
  fi
  tmp="$(mktemp "$dir/.workspaces.XXXXXX")" || { exec {lock_fd}>&-; return 1; }
  now="$(date -u '+%Y-%m-%dT%H:%M:%SZ')" || { rm -f "$tmp"; exec {lock_fd}>&-; return 1; }
  if [ -f "$registry" ]; then
    awk -F '\t' -v OFS='\t' -v id="$distro" -v display="$display" -v target="$target" -v lifecycle="$lifecycle" -v now="$now" '
      NR == 1 { print; next }
      $1 == id { print id,id,display,target,lifecycle,now; found=1; next }
      { print }
      END { if (!found) print id,id,display,target,lifecycle,now }
    ' "$registry" > "$tmp" || { rm -f "$tmp"; exec {lock_fd}>&-; return 1; }
  else
    printf 'ternux-workspace-registry-v1\n%s\t%s\t%s\t%s\t%s\t%s\n' "$distro" "$distro" "$display" "$target" "$lifecycle" "$now" > "$tmp" || { rm -f "$tmp"; exec {lock_fd}>&-; return 1; }
  fi
  chmod 0600 "$tmp" && mv -f "$tmp" "$registry" || { rm -f "$tmp"; exec {lock_fd}>&-; return 1; }
  exec {lock_fd}>&-
}

tnx_distro_tag() {
  local distro="${1:-$(tnx_distro)}"
  [[ "$distro" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || return 2
  printf 'ternux-%s' "$distro"
}

tnx_distro_session_dir() {
  local distro="${1:-$(tnx_distro)}"
  if [ "$distro" = debian ]; then printf '%s/session' "$TERNUX_STATE_DIR"
  else printf '%s/session' "$(tnx_distro_state_dir "$distro")"; fi
}

tnx_distro_state_dir() {
  local distro="${1:-$(tnx_distro)}"
  [[ "$distro" =~ ^[a-zA-Z0-9._-]+$ ]] || return 2
  printf '%s/distros/%s' "$TERNUX_STATE_DIR" "$distro"
}

tnx_distro_state_get() {
  local distro="${1:-$(tnx_distro)}" key="${2:-}" file line
  [[ "$key" =~ ^[a-zA-Z0-9._-]+$ ]] || return 2
  file="$(tnx_distro_state_dir "$distro")/profile"
  [ -f "$file" ] || return 1
  line="$(grep -sm1 "^${key}=" "$file")" || return 1
  printf '%s\n' "${line#*=}"
}

# Resolve the unprivileged account for the selected managed guest. TERNUX_USER
# remains the legacy/default account and may belong to another distro.
tnx_distro_user() {
  local distro="${1:-$(tnx_distro)}" user=""
  user="$(tnx_distro_state_get "$distro" user 2>/dev/null || true)"
  user="${user:-${TERNUX_USER:-}}"
  user="${user:-$(tnx_state_get user 2>/dev/null || true)}"
  printf '%s\n' "${user:-ternux}"
}

tnx_distro_state_set_impl() {
  local distro="${1:-$(tnx_distro)}" key="${2:-}" value="${3-}" dir file tmp
  [[ "$key" =~ ^[a-zA-Z0-9._-]+$ && "$value" != *$'\n'* ]] || return 2
  dir="$(tnx_distro_state_dir "$distro")" || return 2
  mkdir -p "$dir" || return 1
  file="$dir/profile"; tmp="$dir/.profile.tmp.$$"
  if [ -f "$file" ]; then
    awk -v key="$key" -v value="$value" 'index($0,key "=")==1 { print key "=" value; found=1; next } { print } END { if (!found) print key "=" value }' "$file" > "$tmp" || { rm -f "$tmp"; return 1; }
  else
    printf '%s=%s\n' "$key" "$value" > "$tmp" || { rm -f "$tmp"; return 1; }
  fi
  chmod 0600 "$tmp" && mv -f "$tmp" "$file"
}


tnx_display_migration_shared_call() {
  local callback="$1" lock_fd rc
  shift
  if [ "${TERNUX_DISPLAY_MIGRATION_LOCK_HELD:-0}" = 1 ]; then
    "$callback" "$@"
    return $?
  fi
  command -v flock >/dev/null 2>&1 || return 1
  mkdir -p "$TERNUX_STATE_DIR" || return 1
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -s "$lock_fd" || { exec {lock_fd}>&-; return 1; }
  TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 "$callback" "$@"; rc=$?
  exec {lock_fd}>&-
  return "$rc"
}

tnx_workspace_registry_update() {
  tnx_display_migration_shared_call tnx_workspace_registry_update_impl "$@"
}

tnx_distro_state_set() {
  tnx_display_migration_shared_call tnx_distro_state_set_impl "$@"
}

tnx_distro_desktop_ready() {
  local distro="${1:-$(tnx_distro)}" recorded=""
  recorded="$(tnx_distro_state_get "$distro" status 2>/dev/null || true)"
  if [ -n "$recorded" ]; then
    [ "$recorded" = ready ]
    return $?
  fi
  # Upgrade compatibility: older single-Debian installs recorded successful
  # verification globally before per-guest profiles were introduced.
  [ "$(tnx_state_get distro 2>/dev/null || true)" = "$distro" ] && tnx_state_done phase_verify
}

tnx_distro_profile() {
  TNX_DP_FAMILY=""
  TNX_DP_MESA_HOLD="mesa-vulkan-drivers libgl1-mesa-dri libglx-mesa0 libgbm1 libegl-mesa0"
  TNX_DP_EXTRA_HOLD=""
  case "${1:-$(tnx_distro)}" in
    debian|ubuntu|kali|deepin|pardus) TNX_DP_FAMILY="apt" ;;
    alpine|adelie) TNX_DP_FAMILY="apk" ;;
    archlinux|artix|manjaro) TNX_DP_FAMILY="pacman" ;;
    fedora|rockylinux) TNX_DP_FAMILY="dnf" ;;
    opensuse) TNX_DP_FAMILY="zypper" ;;
    void) TNX_DP_FAMILY="xbps" ;;
    chimera) TNX_DP_FAMILY="apk" ;;
    *) return 1 ;;
  esac
  [ "${1:-$(tnx_distro)}" != ubuntu ] || TNX_DP_EXTRA_HOLD="snapd"
}

# Add only directory mounts explicitly granted by the user. The allowlist is
# validated on every login so stale paths or hand-edited entries fail closed.
_tnx_storage_policy_mode() {
  local LC_ALL=C policy_file="$TERNUX_STATE_DIR/storage-policy"
  local allowlist_file="$TERNUX_STATE_DIR/storage-allowlist" mode bytes mode_bits
  if [ ! -e "$policy_file" ] && [ ! -L "$policy_file" ]; then
    if [ -L "$allowlist_file" ] || { [ -e "$allowlist_file" ] && [ ! -f "$allowlist_file" ]; }; then
      echo "Unsafe Ternux storage allowlist; refusing storage mounts." >&2
      return 1
    fi
    if [ -s "$allowlist_file" ]; then printf 'scoped\n'; else printf 'none\n'; fi
    return 0
  fi
  [ ! -L "$policy_file" ] && [ -f "$policy_file" ] || { echo "Unsafe Ternux storage policy; refusing storage mounts." >&2; return 1; }
  mode_bits="$(stat -c '%a' "$policy_file" 2>/dev/null)" || return 1
  [ "$mode_bits" = 600 ] || { echo "Ternux storage policy must have mode 0600; refusing storage mounts." >&2; return 1; }
  bytes="$(wc -c < "$policy_file" | tr -d '[:space:]')" || return 1
  mode="$(<"$policy_file")"
  case "$mode:$bytes" in
    none:5|full:5|scoped:7) printf '%s\n' "$mode" ;;
    *) echo "Invalid Ternux storage policy; refusing storage mounts." >&2; return 1 ;;
  esac
}

tnx_storage_guest_args() {
  local -n _tnx_login_args="$1"
  local file="$TERNUX_STATE_DIR/storage-allowlist" host guest root resolved expected_guest extra mode
  # Default is deny-all. Existing explicit scoped grants remain scoped; a full
  # /sdcard bind requires an explicit tx storage allow-all policy.
  mode="$(_tnx_storage_policy_mode)" || return 1
  [ "$mode" != none ] || return 0
  root="$(realpath -e /sdcard 2>/dev/null || true)"
  if [ "$mode" = full ]; then
    [ -n "$root" ] && [ -d "$root" ] || {
      echo "Android shared storage is unavailable while full access is enabled; complete Android storage permission, then retry." >&2
      return 1
    }
    _tnx_login_args+=(--bind "$root:/sdcard")
    return 0
  fi
  [ -e "$file" ] || [ -L "$file" ] || return 0
  [ ! -L "$file" ] && [ -f "$file" ] || { echo "Unsafe Ternux storage allowlist; refusing storage mounts." >&2; return 1; }
  [ -n "$root" ] && [ -d "$root" ] || { echo "Granted Android storage is unavailable; run termux-setup-storage and retry." >&2; return 1; }
  while IFS=$'\t' read -r host guest extra || [ -n "$host$guest$extra" ]; do
    [ -n "$host" ] || continue
    expected_guest="/sdcard/${host#"$root"/}"
    [ -z "$extra" ] && [[ "$host" == "$root"/* && "$host" != *:* && "$guest" == "$expected_guest" && "$guest" != *:* ]] || { echo "Out-of-scope Ternux storage grant; refusing storage mounts." >&2; return 1; }
    resolved="$(realpath -e -- "$host" 2>/dev/null)" || { echo "A granted storage directory is no longer available: $guest" >&2; return 1; }
    [ "$resolved" = "$host" ] && [ -d "$host" ] || { echo "A granted storage directory changed identity: $guest" >&2; return 1; }
    _tnx_login_args+=(--bind "$host:$guest")
  done < "$file"
}

# Run a command in an isolated guest. Storage binds follow the persisted
# deny/scoped/full policy; --no-shared-storage overrides every saved mode.
tnx_guest_login() {
  local timeout_seconds="" startup_hash="${HOME}/.config/ternux/startup-password" no_shared_storage=0
  local -a login_args=(--isolated)
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --no-shared-storage)
        no_shared_storage=1
        shift
        ;;
      --shared-x11)
        login_args+=(--shared-x11)
        shift
        ;;
      --_tnx-timeout-seconds)
        # The locale phase budgets up to 4800 seconds for installation,
        # dpkg recovery, and a bounded retry on slow PRoot devices.
        [ "$#" -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]{0,3}$ ]] && [ "$2" -le 4800 ] || {
          echo "Invalid internal PRoot timeout." >&2
          return 2
        }
        timeout_seconds="$2"
        shift 2
        ;;
      *) break ;;
    esac
  done
  # The explicit no-shared-storage mode skips both the canonical /sdcard
  # bind and every scoped storage-allowlist grant for this invocation.
  if [ "$no_shared_storage" -eq 0 ]; then
    tnx_storage_guest_args login_args || return $?
  fi
  # Isolated managed logins do not bind Termux HOME. Expose only the salted
  # startup verifier needed by interactive guest shell hooks, never all of HOME.
  # An absent verifier means password mode "none" (the guest authenticate
  # helper then lets the shell through), but a verifier that exists in an
  # unsafe shape must refuse the login instead of silently skipping the bind
  # and letting the shell through unauthenticated.
  if [ -e "$startup_hash" ] || [ -L "$startup_hash" ]; then
    if [ ! -L "$startup_hash" ] && [ -f "$startup_hash" ] && [ -r "$startup_hash" ]; then
      login_args+=(--bind "$startup_hash:/run/ternux/startup-password")
    else
      echo "Unsafe or unreadable Ternux startup password file; refusing guest login." >&2
      return 1
    fi
  fi
  if [ -n "$timeout_seconds" ]; then
    tnx_has_cmd timeout || return 127
    timeout --signal=TERM --kill-after=1 "$timeout_seconds" \
      proot-distro login "${login_args[@]}" "$(tnx_distro)" "$@"
  else
    proot-distro login "${login_args[@]}" "$(tnx_distro)" "$@"
  fi
}

# Send setup scripts over stdin rather than as a `sh -c` argument. Desktop
# asset bundles can exceed Linux's per-argument size limit even though the
# overall argv/environment is otherwise small.
tnx_guest_run_script() {
  local script="${1:-}"
  shift || true
  tnx_guest_login "$@" -- sh -s < <(printf '%s\n' "$script")
}

# Store host package ownership beside Termux's package metadata, not in user
# installation state: `uninstall state` must not discard cleanup evidence.
tnx_termux_package_ledger() {
  printf '%s/var/lib/ternux/owned-packages' "${PREFIX:-/data/data/com.termux/files/usr}"
}

# Record only explicitly requested Termux packages that were absent before a
# Ternux package transaction. This gives `uninstall all` reliable ownership
# evidence without guessing from the current host package inventory.
_tnx_record_termux_package_ownership() {
  local -a packages=("$@") newly=()
  local package status prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  local ledger_dir="$prefix/var/lib/ternux" ledger tmp
  ledger="$(tnx_termux_package_ledger)"
  for package in "${packages[@]}"; do
    [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || continue
    status="$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)"
    [ "$status" = installed ] && newly+=("$package")
  done
  [ "${#newly[@]}" -gt 0 ] || return 0
  mkdir -p -m 700 -- "$ledger_dir" || return 1
  [ ! -L "$prefix/var" ] && [ ! -L "$prefix/var/lib" ] &&
    [ ! -L "$ledger_dir" ] && [ ! -L "$ledger" ] || return 1
  if [ -e "$ledger" ] && { [ ! -f "$ledger" ] || [ -L "$ledger" ]; }; then return 1; fi
  if [ -f "$ledger" ]; then
    while IFS= read -r package || [ -n "$package" ]; do
      [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || return 1
    done < "$ledger"
  fi
  tmp="$(mktemp "$ledger_dir/.owned-packages.XXXXXX")" || return 1
  { [ ! -f "$ledger" ] || cat "$ledger"; printf '%s\n' "${newly[@]}"; } |
    awk 'NF && !seen[$0]++' > "$tmp" || { rm -f -- "$tmp"; return 1; }
  chmod 600 "$tmp" && mv -f -- "$tmp" "$ledger" || { rm -f -- "$tmp"; return 1; }
}

# ---------------------------------------------------------------------------
# Progress event bus (V3-PLAN.md Group 1/3)
#
# A thin, deliberately boring abstraction between install plumbing (this
# file's apt wrapper, later lib/phases.sh call sites) and whichever renderer
# is listening. Every event is logged; events carrying package/percent
# fields also update a small snapshot file (lib/ui.sh's single-writer
# stream loop polls it on its own idle tick and repaints — this function
# itself must never touch the terminal, since it can run from a
# background subshell, e.g. the apt status-fd reader below, and the
# dashboard's single-writer invariant would break if two processes wrote
# escape sequences at once).
# ---------------------------------------------------------------------------
tnx_progress_emit() {
  local event="$1"; shift
  tnx_log_info "progress $event $*" 2>/dev/null || true
  _tnx_progress_write_subtask_snapshot "$@"
}

_tnx_progress_write_subtask_snapshot() {
  [ -n "${TERNUX_LOG_DIR:-}" ] || return 0
  local kv package="" percent="" message=""
  for kv in "$@"; do
    case "$kv" in
      package=*) package="${kv#package=}" ;;
      percent=*) percent="${kv#percent=}" ;;
      message=*) message="${kv#message=}" ;;
    esac
  done
  [ -n "$package" ] || return 0
  mkdir -p "$TERNUX_LOG_DIR" 2>/dev/null || return 0
  local tmp
  tmp="$(mktemp "$TERNUX_LOG_DIR/.progress-subtask.XXXXXX" 2>/dev/null)" || return 0
  if printf '%s\n%s\n%s\n' "$package" "$percent" "$message" > "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$TERNUX_LOG_DIR/progress.subtask" 2>/dev/null || rm -f "$tmp"
  else
    rm -f "$tmp"
  fi
}

# Overridable in tests to simulate a non-apt host without PATH tricks.
_tnx_apt_available() { command -v apt-get >/dev/null 2>&1; }

# Reads APT's machine-readable `-o APT::Status-Fd=N` protocol from stdin —
# lines shaped `pmstatus:<pkg>:<percent>:<message>` or `dlstatus:...`
# (verified against a real `apt-get install -o APT::Status-Fd=N` run) — and
# re-emits each as a progress event. Best-effort: a line that doesn't match
# is skipped rather than failing the install it's reporting on.
_tnx_progress_consume_apt_status_fd() {
  local label="$1" line kind rest pkg percent message
  while IFS= read -r line; do
    kind="${line%%:*}"
    case "$kind" in
      pmstatus|dlstatus) ;;
      *) continue ;;
    esac
    rest="${line#*:}"
    pkg="${rest%%:*}"; [ "$rest" != "$pkg" ] || continue
    # APT's dpkg-exec record is a transaction event, not package progress.
    # Treating it as a 0% package makes the UI look falsely stuck.
    [ "$pkg" != dpkg-exec ] || continue
    rest="${rest#*:}"
    # Multi-arch package names can contain a colon, e.g. libc-bin:arm64.
    percent="${rest%%:*}"
    if [[ ! "$percent" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
      [ "$rest" != "$percent" ] || continue
      pkg+=":${percent}"
      rest="${rest#*:}"
      percent="${rest%%:*}"
    fi
    [ "$rest" != "$percent" ] || continue
    message="${rest#*:}"
    [[ "$percent" =~ ^[0-9]+(\.[0-9]+)?$ ]] || continue
    tnx_progress_emit "$kind" "label=$label" "package=$pkg" "percent=${percent%%.*}" "message=$message"
  done
}

# Avoid a host toolchain override shadowing Termux libraries in APT.
_tnx_termux_install_tracked() {
  local manager="$1" arg skip=0 rc
  local -a requested=() absent=()
  shift
  for arg in "$@"; do
    if [ "$skip" -eq 1 ]; then skip=0; continue; fi
    case "$arg" in
      -o|--option|-t|--root) skip=1 ;;
      -*) ;;
      *) [[ "$arg" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] && requested+=("$arg") ;;
    esac
  done
  for arg in "${requested[@]}"; do
    [ "$(dpkg-query -W -f='${db:Status-Status}' "$arg" 2>/dev/null || true)" = installed ] || absent+=("$arg")
  done
  # APT::Status-Fd is an apt/apt-get option; Termux's `pkg` wrapper forwards
  # unrecognized args straight through to `apt install`, so this applies to
  # both managers — but only when the host is actually apt-based (the
  # option would be meaningless, possibly rejected, on a non-apt backend).
  if _tnx_apt_available; then
    LD_LIBRARY_PATH= APT_CONFIG="${_TNX_APT_CONFIG:-${APT_CONFIG:-}}" "$manager" install -o APT::Status-Fd=3 "$@" \
      3> >(_tnx_progress_consume_apt_status_fd "$manager install"); rc=$?
  else
    LD_LIBRARY_PATH= "$manager" install "$@"; rc=$?
  fi
  if [ "${#absent[@]}" -gt 0 ]; then
    _tnx_record_termux_package_ownership "${absent[@]}" || {
      tnx_warn "Could not save Termux package ownership for uninstall tracking."
      [ "$rc" -ne 0 ] || rc=1
    }
  fi
  return "$rc"
}

tnx_termux_pkg() {
  local command="${1:-}"
  shift || true
  if [ "$command" = install ]; then
    _tnx_termux_install_tracked pkg "$@"
  else
    LD_LIBRARY_PATH= APT_CONFIG="${_TNX_APT_CONFIG:-${APT_CONFIG:-}}" pkg "$command" "$@"
  fi
}

tnx_termux_apt_get() {
  local command="${1:-}"
  shift || true
  if [ "$command" = install ]; then
    _tnx_termux_install_tracked apt-get "$@"
  else
    LD_LIBRARY_PATH= APT_CONFIG="${_TNX_APT_CONFIG:-${APT_CONFIG:-}}" apt-get "$command" "$@"
  fi
}
tnx_termux_apt_cache() { LD_LIBRARY_PATH= apt-cache "$@"; }

# ---------------------------------------------------------------------------
# UTC timestamp (ISO 8601) — used for all log entries and JSON output
# ---------------------------------------------------------------------------
__tnx_ts() { date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo "unknown"; }

# ---------------------------------------------------------------------------
# Colours / styling (respect NO_COLOR and non-TTY)
# ---------------------------------------------------------------------------
if [ -n "${NO_COLOR:-}" ] || [ "${TERM:-dumb}" = "dumb" ] || [ ! -t 1 ]; then
  TNX_C0=""; TNX_CG=""; TNX_CC=""; TNX_CY=""; TNX_CR=""; TNX_CM=""; TNX_CB=""; TNX_CW=""; TNX_CD=""
else
  TNX_C0=$'\033[0m';    TNX_CG=$'\033[1;32m'; TNX_CC=$'\033[1;36m'
  TNX_CY=$'\033[1;33m'; TNX_CR=$'\033[1;31m'; TNX_CM=$'\033[1;35m'
  TNX_CB=$'\033[1;34m'; TNX_CW=$'\033[1;37m'; TNX_CD=$'\033[2m'
fi

# ---------------------------------------------------------------------------
# I/O: info, ok, warn, fail, die, step, progress
# ---------------------------------------------------------------------------
tnx_info() { [ "${TERNUX_QUIET:-0}" != "1" ] && [ "${TERNUX_JSON:-0}" != "1" ] && printf "${TNX_CB}[INFO]${TNX_C0}  %s\n" "$1"; }
tnx_ok()   { [ "${TERNUX_QUIET:-0}" != "1" ] && [ "${TERNUX_JSON:-0}" != "1" ] && printf "${TNX_CG}[ OK ]${TNX_C0}  %s\n" "$1"; }
tnx_warn() { [ "${TERNUX_QUIET:-0}" != "1" ] && [ "${TERNUX_JSON:-0}" != "1" ] && printf "${TNX_CY}[WARN]${TNX_C0}  %s\n" "$1"; }
tnx_fail() {
  if [ "${TERNUX_JSON:-0}" = "1" ]; then _tnx_json_guard_note "$1"; return 1; fi
  [ "${TERNUX_QUIET:-0}" != "1" ] && printf "${TNX_CR}[FAIL]${TNX_C0}  %s\n" "$1"
}
tnx_die()  {
  tnx_fail "$1"
  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    tnx_json_object "error" "fatal" "message" "$1"
  fi
  _tnx_json_guard_cleanup
  exit "${2:-1}"
}
tnx_step() { [ "${TERNUX_JSON:-0}" != "1" ] && printf "\n${TNX_CM}==>${TNX_C0} ${TNX_CW}%s${TNX_C0}\n" "$1"; }
tnx_debug(){ [ "${TERNUX_VERBOSE:-0}" = "1" ] && [ "${TERNUX_JSON:-0}" != "1" ] && printf "${TNX_CD}[DEBUG]${TNX_C0} %s\n" "$1"; }
tnx_header(){ [ "${TERNUX_QUIET:-0}" != "1" ] && [ "${TERNUX_JSON:-0}" != "1" ] && printf "\n${TNX_CD}━━━ %s ━━━${TNX_C0}\n" "$1"; }

# ---------------------------------------------------------------------------
# JSON output builder — assemble a machine-readable JSON record
# ---------------------------------------------------------------------------
# Usage: tnx_json_start; tnx_json_add "key" "val"; tnx_json_end
#        tnx_json_object <cmd> <status> <extra_keyvals...>
#
# The JSON object is accumulated in $TNX_JSON and printed/done at the end.
# This avoids fragile ad-hoc string concatenation.
TNX_JSON=""
TNX_JSON_PARTS=""

tnx_json_init() {
  TNX_JSON=""
  TNX_JSON_PARTS=""
}

# Escapes one string for a JSON string literal into $TNX_JSON_ESCAPED. JSON
# forbids every raw control character, not only newline/tab/CR: a log line
# carrying an ANSI colour (ESC, 0x1b) would otherwise make the whole document
# unparseable.
TNX_JSON_ESCAPED=""
_tnx_json_escape() {
  local val="$1" code char hex
  val="${val//\\/\\\\}"
  val="${val//\"/\\\"}"
  val="${val//$'\n'/\\n}"
  val="${val//$'\t'/\\t}"
  val="${val//$'\r'/\\r}"
  if [[ "$val" == *[[:cntrl:]]* ]]; then
    for ((code=1; code<32; code++)); do
      printf -v hex '%02x' "$code"
      printf -v char "\\x$hex"
      val="${val//"$char"/\\u00$hex}"
    done
  fi
  TNX_JSON_ESCAPED="$val"
}

tnx_json_add() {
  local key="$1"
  _tnx_json_escape "$2"
  [ -n "$TNX_JSON_PARTS" ] && TNX_JSON_PARTS+=","
  TNX_JSON_PARTS+="\"${key}\":\"${TNX_JSON_ESCAPED}\""
}

tnx_json_add_raw() {
  local key="$1" val="$2"
  [ -n "$TNX_JSON_PARTS" ] && TNX_JSON_PARTS+=","
  TNX_JSON_PARTS+="\"${key}\":${val}"
}

tnx_json_add_array() {
  local key="$1"; shift
  local items="[" item
  local first=1
  for item in "$@"; do
    _tnx_json_escape "$item"
    [ "$first" -eq 0 ] && items+=","
    items+="\"${TNX_JSON_ESCAPED}\""
    first=0
  done
  items+="]"
  [ -n "$TNX_JSON_PARTS" ] && TNX_JSON_PARTS+=","
  TNX_JSON_PARTS+="\"${key}\":${items}"
}

tnx_json_end() {
  [ -z "${_TNX_JSON_GUARD_DIR:-}" ] || { : > "$_TNX_JSON_GUARD_DIR/printed"; } 2>/dev/null || true
  echo "{${TNX_JSON_PARTS}}"
}

# ---------------------------------------------------------------------------
# JSON failure guard. tnx_fail prints nothing in JSON mode, so a command that
# only reports a failure through it exits nonzero with an empty stdout, which
# a JSON client can neither parse nor explain. tnx_json_guard runs a command
# and, if it failed without printing any JSON of its own, calls EMIT_ERROR
# with the last tnx_fail message. The state lives in a private temporary
# directory rather than a variable because many commands run their real work
# in a subshell. Without a usable temporary directory the command runs
# unguarded: the guard must never be the reason an operation cannot run.
# ---------------------------------------------------------------------------
# Library modules source this file again, so an active guard must survive that.
_TNX_JSON_GUARD_DIR="${_TNX_JSON_GUARD_DIR:-}"

_tnx_json_guard_note() {
  [ -n "${_TNX_JSON_GUARD_DIR:-}" ] || return 0
  { printf '%s' "$1" > "$_TNX_JSON_GUARD_DIR/message"; } 2>/dev/null || true
}

_tnx_json_guard_cleanup() {
  [ -n "${_TNX_JSON_GUARD_DIR:-}" ] || return 0
  rm -f -- "$_TNX_JSON_GUARD_DIR/message" "$_TNX_JSON_GUARD_DIR/printed" 2>/dev/null
  rmdir -- "$_TNX_JSON_GUARD_DIR" 2>/dev/null || true
  _TNX_JSON_GUARD_DIR=""
}

# tnx_json_guard EMIT_ERROR COMMAND [ARG...]
tnx_json_guard() {
  local emit="$1" rc message="" parent; shift
  if [ "${TERNUX_JSON:-0}" != 1 ] || [ -n "$_TNX_JSON_GUARD_DIR" ]; then "$@"; return $?; fi
  for parent in "${TMPDIR:-}" "${PREFIX:-/data/data/com.termux/files/usr}/tmp" /tmp; do
    [ -d "$parent" ] && [ -w "$parent" ] || continue
    _TNX_JSON_GUARD_DIR="$(mktemp -d "$parent/.ternux-json.XXXXXX" 2>/dev/null)" && break
    _TNX_JSON_GUARD_DIR=""
  done
  # With nowhere to keep notes, still run the command; only the fallback is lost.
  if [ -z "$_TNX_JSON_GUARD_DIR" ]; then "$@"; return $?; fi
  "$@"
  rc=$?
  if [ "$rc" -ne 0 ] && [ ! -e "$_TNX_JSON_GUARD_DIR/printed" ]; then
    message="$(cat "$_TNX_JSON_GUARD_DIR/message" 2>/dev/null || true)"
    "$emit" "${message:-The command failed without reporting a reason.}" "$rc" || true
  fi
  _tnx_json_guard_cleanup
  return "$rc"
}

tnx_json_object() {
  local cmd="$1" status="$2"; shift 2
  tnx_json_init
  tnx_json_add "command" "$cmd"
  tnx_json_add "status" "$status"
  tnx_json_add "timestamp" "$(__tnx_ts)"
  tnx_json_add "version" "$TERNUX_VERSION"
  # Add extra key-value pairs passed as arguments (key1 val1 key2 val2...)
  local extra_keys=("$@")
  for ((i=0; i<${#extra_keys[@]}; i+=2)); do
    local k="${extra_keys[$i]}" v="${extra_keys[$((i+1))]}"
    tnx_json_add "$k" "$v"
  done
  tnx_json_end
}

# ---------------------------------------------------------------------------
# Global CLI flags (set by bin/ternux before loading libraries)
# ---------------------------------------------------------------------------
[ -z "${TERNUX_JSON:-}" ]    && TERNUX_JSON=0
[ -z "${TERNUX_VERBOSE:-}" ] && TERNUX_VERBOSE=0
[ -z "${TERNUX_QUIET:-}" ]   && TERNUX_QUIET=0

# ---------------------------------------------------------------------------
# Platform detection helpers
# ---------------------------------------------------------------------------
tnx_is_termux() {
  [ -d "/data/data/com.termux/files/usr" ] && return 0
  return 1
}

tnx_require_termux() {
  tnx_is_termux && return 0
  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    tnx_json_object "error" "fatal" "message" "Not running in Termux environment"
    exit 1
  fi
  tnx_die "This does not look like a Termux environment.\nInstall the main Termux release from F-Droid or GitHub, then run this inside Termux.\nKeep Termux and plugins from one source; the Google Play line is separate and experimental." 1
}

tnx_has_cmd() { command -v "$1" >/dev/null 2>&1; }

# The Termux packages `tx gui` still needs, one per line. The installer's
# native_gui phase and `tx gui` itself both read this list, so a clean install
# and a first launch cannot disagree. xfdesktop, the panel and the settings
# daemon are named outright: apt only *recommends* them with xfce4-session, and
# tnx_cmd_gui waits for xfdesktop before it opens the window.
tnx_native_gui_missing_packages() {
  tnx_has_cmd python3 || echo python
  python3 -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk' >/dev/null 2>&1 ||
    printf '%s\n' pygobject gtk3
  tnx_has_cmd termux-x11 || echo termux-x11-nightly
  tnx_has_cmd startxfce4 || echo xfce4-session
  tnx_has_cmd xfwm4 || echo xfwm4
  tnx_has_cmd xfdesktop || echo xfdesktop
  tnx_has_cmd xfce4-panel || echo xfce4-panel
  tnx_has_cmd xfsettingsd || echo xfce4-settings
  tnx_has_cmd xterm || echo xterm
  # The desktop's Terminal entry prefers xfce4-terminal (the guests'
  # terminal); xterm above remains the fallback when it is absent.
  tnx_has_cmd xfce4-terminal || echo xfce4-terminal
  # Bengali typing on the native desktop: IBus itself, plus the Cinnamon
  # JavaScript interpreter the pinned Avro engine runs on (see
  # tnx_install_host_avro below; Termux ships no Avro package).
  tnx_has_cmd ibus-daemon || echo ibus
  tnx_has_cmd cjs || echo cjs
  # The native desktop launches inside its own D-Bus session so the
  # IBus daemon and its panel have a bus to live on.
  tnx_has_cmd dbus-run-session || echo dbus
  # Host glxinfo is how `tx info`/`tx doctor` (and system-information
  # dialogs) name the renderer the native desktop is actually using.
  # Termux calls the glxinfo package mesa-demos (x11 repo); mesa-utils is
  # the Debian guest's name for the same tools and does not exist here.
  tnx_has_cmd glxinfo || echo mesa-demos
  # The native desktop always takes the Zink/Turnip route on Adreno (see
  # tnx_cmd_gui), so on such a device the host Freedreno Vulkan ICD and a
  # vulkaninfo are named whenever they are missing -- regardless of the
  # saved guest backend, whose VirGL resolution used to suppress this offer
  # and strand the native desktop on VirGL with no ICD ever installed.
  if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
    local _tnx_icd_dir _tnx_icd_found=0
    for _tnx_icd_dir in "${PREFIX:-/data/data/com.termux/files/usr}/share/vulkan/icd.d" \
                         "${PREFIX:-/data/data/com.termux/files/usr}/lib/vulkan/icd.d"; do
      compgen -G "$_tnx_icd_dir/*freedreno*.json" >/dev/null 2>&1 && _tnx_icd_found=1
    done
    [ "$_tnx_icd_found" -eq 1 ] || echo mesa-vulkan-icd-freedreno
    tnx_has_cmd vulkaninfo || echo vulkan-tools
    # Newer Turnip for chips the stock build rejects (see the
    # installer phase): offered here too so an upgraded install that
    # never re-ran the packages phase still gets the choice at first
    # `tx gui`, where the native desktop actually needs it.
    [ -d "${PREFIX:-/data/data/com.termux/files/usr}/opt/mfac-mesa/lib" ] || echo mfac-mesa
  fi
}

# Can apt's own resolver locate this package name, including through a
# virtual Provides (xterm -> aterm on Termux)? A name absent from every
# index ("Unable to locate package") fails identically on every mirror --
# switching mirrors can never fix it, and inside a bulk transaction it
# aborts the packages that would have installed fine. Fail open when apt
# or its index is unavailable and let the real install judge then.
_tnx_package_available() {
  command -v apt-get >/dev/null 2>&1 && command -v apt-cache >/dev/null 2>&1 || return 0
  [ -n "$(apt-cache pkgnames 2>/dev/null | head -n 1)" ] || return 0
  local out
  out="$(apt-get -s install -y "$1" 2>&1)" && return 0
  case "$out" in *"Unable to locate package"*) return 1 ;; esac
  return 0
}

# x11-repo carries everything above except python and pygobject; a clean Termux
# without it answers "Unable to locate package". Names no repository carries
# are skipped by name; a failed bulk transaction is retried package by
# package, so one bad name cannot cost the rest. Non-zero when any requested
# package could not be installed.
tnx_native_gui_install_packages() {
  local -a pkgs=() skipped=() failed=()
  local pkg
  for pkg in "$@"; do
    if _tnx_package_available "$pkg"; then pkgs+=("$pkg"); else skipped+=("$pkg"); fi
  done
  [ "${#skipped[@]}" -eq 0 ] || tnx_warn "Not available in the Termux repositories, skipping: ${skipped[*]}"
  tnx_termux_pkg install -y x11-repo ||
    tnx_warn "Could not enable the X11 repository; packages from it may be unavailable."
  [ "${#pkgs[@]}" -gt 0 ] || return 1
  if tnx_termux_pkg install -y "${pkgs[@]}"; then return 0; fi
  for pkg in "${pkgs[@]}"; do
    tnx_termux_pkg install -y "$pkg" || failed+=("$pkg")
  done
  [ "${#failed[@]}" -eq 0 ] || tnx_warn "Could not install: ${failed[*]}"
  [ "${#failed[@]}" -eq 0 ]
}

# The upstream xfce4-about dialog cannot name the GPU on Termux:X11 (its
# GL probe comes back empty there), so the native desktop shows
# "GPU: Unknown" while `tx info` reports the Zink/Turnip renderer. Shadow
# the binary with Ternux's own About dialog (lib/ternux-about.py, which
# reads the same fields from /proc, glxinfo and vulkaninfo), keeping the
# upstream binary as xfce4-about.real; TERNUX_XFCE_ABOUT_REAL=1 bypasses
# the shadow. Idempotent, and re-applied when a package upgrade puts the
# upstream binary back. Best-effort (never blocks `tx gui`), but a
# missing dialog script is named: shadowing without it would dead-click.
tnx_install_native_about() {
  local prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  local bin="$prefix/bin/xfce4-about" real="$prefix/bin/xfce4-about.real"
  local dialog="$prefix/lib/ternux/ternux-about.py"
  [ -f "$bin" ] || return 0
  if [ -L "$bin" ]; then
    tnx_warn "Preserving symlink at xfce4-about; the Ternux About dialog was not installed."
    return 0
  fi
  grep -aq 'TERNUX_XFCE_ABOUT_WRAPPER=2' "$bin" 2>/dev/null && return 0
  if [ ! -f "$dialog" ]; then
    # Without the dialog script a wrapper could only dead-click. Leave
    # the upstream binary working and say why, instead of shadowing it
    # silently (an existing wrapper from an older release already falls
    # back to .real by itself, so it needs no warning here).
    if ! grep -aq 'TERNUX_XFCE_ABOUT_WRAPPER=' "$bin" 2>/dev/null; then
      tnx_warn "Ternux About dialog is missing ($dialog); keeping the upstream xfce4-about. Reinstall Ternux to restore it."
    fi
    return 0
  fi
  [ -x "$bin" ] || return 0
  # A v1 wrapper is refreshed in place; its .real stays untouched. Only a
  # fresh shadow moves the upstream binary aside.
  local _tnx_about_refresh=0 _tnx_about_tmp="$bin.ternux-tmp"
  grep -aq 'TERNUX_XFCE_ABOUT_WRAPPER=1' "$bin" 2>/dev/null && _tnx_about_refresh=1
  if [ "$_tnx_about_refresh" -eq 0 ]; then
    if [ -L "$real" ]; then
      tnx_warn "Preserving symlink at xfce4-about.real; the Ternux About dialog was not installed."
      return 0
    fi
    mv -f -- "$bin" "$real" 2>/dev/null || return 0
  fi
  if ! cat > "$_tnx_about_tmp" <<'TERNUX_ABOUT_WRAPPER'
#!/bin/sh
# TERNUX_XFCE_ABOUT_WRAPPER=2
# Ternux native-desktop About dialog. The upstream binary is kept as
# xfce4-about.real; set TERNUX_XFCE_ABOUT_REAL=1 to run it instead. If
# the dialog script cannot be reached, run the upstream binary rather
# than opening nothing; python's stderr is kept in
# ~/.cache/ternux/ternux-about-error.log for the next bug report.
_bin_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
if [ "${TERNUX_XFCE_ABOUT_REAL:-}" = 1 ] && [ -x "$_bin_dir/xfce4-about.real" ]; then
  exec "$_bin_dir/xfce4-about.real" "$@"
fi
_dialog="$_bin_dir/../lib/ternux/ternux-about.py"
if [ -f "$_dialog" ]; then
  if [ -n "${HOME:-}" ]; then
    mkdir -p "$HOME/.cache/ternux" 2>/dev/null || true
    [ -d "$HOME/.cache/ternux" ] &&
      exec python3 "$_dialog" "$@" 2>>"$HOME/.cache/ternux/ternux-about-error.log"
  fi
  exec python3 "$_dialog" "$@"
fi
exec "$_bin_dir/xfce4-about.real" "$@"
TERNUX_ABOUT_WRAPPER
  then
    rm -f -- "$_tnx_about_tmp"
    [ "$_tnx_about_refresh" -eq 0 ] && mv -f -- "$real" "$bin" 2>/dev/null
    return 0
  fi
  chmod 0755 "$_tnx_about_tmp" 2>/dev/null ||
    { rm -f -- "$_tnx_about_tmp"; [ "$_tnx_about_refresh" -eq 0 ] && mv -f -- "$real" "$bin" 2>/dev/null; return 0; }
  mv -f -- "$_tnx_about_tmp" "$bin" 2>/dev/null ||
    { rm -f -- "$_tnx_about_tmp"; [ "$_tnx_about_refresh" -eq 0 ] && mv -f -- "$real" "$bin" 2>/dev/null; return 0; }
}

# ---------------------------------------------------------------------------
# Native-host Bengali typing: Avro phonetic for IBus
# ---------------------------------------------------------------------------
# Termux ships ibus (x11-packages) but no Avro/Bangla engine package, and
# the maintained upstream engine (sarim/ibus-avro, MPL-2.0) is a GJS
# program that installs by file copy -- there is no build to port. The
# snapshot below is integrity-pinned; the component XML and evars.js are
# regenerated every run with this device's real $PREFIX (the upstream
# templates carry /usr paths), and the engine runs on Termux's cjs
# interpreter through the ternux-gjs shim (plus a guarded gjs -> cjs
# symlink for the scripts' own shebangs and spawned setup commands).
TERNUX_AVRO_COMMIT="dd521a139af0b4bb64eaeeca44fef03f5fb770cf"
TERNUX_AVRO_SHA256="91a6dc38a77e4129803f869043834ed8545cd70768fabe45ecb5ca44c986ec3b"
TERNUX_AVRO_URL="https://codeload.github.com/sarim/ibus-avro/tar.gz/dd521a139af0b4bb64eaeeca44fef03f5fb770cf"

_tnx_host_avro_installed() {
  local prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  [ -f "$prefix/share/ibus-avro/main-gjs.js" ] &&
    [ -f "$prefix/share/ibus/component/ibus-avro.xml" ] &&
    [ -f "$prefix/share/glib-2.0/schemas/com.omicronlab.avro.gschema.xml" ]
}

tnx_install_host_avro() {
  local prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  local pkgdatadir="$prefix/share/ibus-avro"
  local compdir="$prefix/share/ibus/component"
  local schemadir="$prefix/share/glib-2.0/schemas"
  local work tarball src top digest file
  work="$(mktemp -d "${TMPDIR:-/tmp}/ternux-avro.XXXXXXXX")" || {
    tnx_warn "Bengali typing: could not create a temporary directory."
    return 1
  }
  if ! _tnx_host_avro_installed; then
    tarball="$work/avro.tgz"
    if ! tnx_download "$TERNUX_AVRO_URL" "$tarball"; then
      tnx_warn "Bengali typing: could not download the pinned Avro engine from $TERNUX_AVRO_URL."
      rm -rf -- "$work"
      return 1
    fi
    if tnx_has_cmd sha256sum; then
      digest="$(sha256sum "$tarball" 2>/dev/null | awk '{print $1}')"
      if [ "$digest" != "$TERNUX_AVRO_SHA256" ]; then
        tnx_warn "Bengali typing: Avro engine checksum mismatch (expected $TERNUX_AVRO_SHA256, got ${digest:-unreadable}); refusing to install."
        rm -rf -- "$work"
        return 1
      fi
    fi
    top="$(tar -tzf "$tarball" 2>/dev/null | head -n 1 | cut -d/ -f1)"
    if [ -z "$top" ] || ! tar -xzf "$tarball" -C "$work" 2>/dev/null; then
      tnx_warn "Bengali typing: could not unpack the Avro engine archive."
      rm -rf -- "$work"
      return 1
    fi
    src="$work/$top"
    # The dictionary and libraries the engine loads at runtime; a missing
    # file means this archive is not the pinned snapshot, so stop loudly
    # instead of installing a half-engine that dies silently at typing.
    for file in autocorrect.js avrodict.js avrolib.js avroregexlib.js \
                database-compiler.js dbsearch.js levenshtein.js \
                suffixdict.js suggestionbuilder.js utf8.js \
                avropref.ui avro-bangla.png LICENSE \
                com.omicronlab.avro.gschema.xml; do
      if [ ! -f "$src/$file" ]; then
        tnx_warn "Bengali typing: Avro engine archive is missing $file; not installing."
        rm -rf -- "$work"
        return 1
      fi
    done
    mkdir -p -- "$pkgdatadir" "$schemadir" || {
      tnx_warn "Bengali typing: could not create $pkgdatadir."
      rm -rf -- "$work"
      return 1
    }
    for file in autocorrect.js avrodict.js avrolib.js avroregexlib.js \
                database-compiler.js dbsearch.js levenshtein.js \
                suffixdict.js suggestionbuilder.js utf8.js \
                avropref.ui avro-bangla.png LICENSE; do
      install -m 0644 -- "$src/$file" "$pkgdatadir/$file" || {
        tnx_warn "Bengali typing: could not install $pkgdatadir/$file."
        rm -rf -- "$work"
        return 1
      }
    done
    for file in main-gjs.js pref.js; do
      install -m 0755 -- "$src/$file" "$pkgdatadir/$file" || {
        tnx_warn "Bengali typing: could not install $pkgdatadir/$file."
        rm -rf -- "$work"
        return 1
      }
    done
    install -m 0644 -- "$src/com.omicronlab.avro.gschema.xml" "$schemadir/" || {
      tnx_warn "Bengali typing: could not install the Avro settings schema."
      rm -rf -- "$work"
      return 1
    }
  fi
  # Regenerated every run: paths baked by an earlier install (or an
  # upstream /usr template) must never strand the engine on paths this
  # device does not have.
  mkdir -p -- "$pkgdatadir" "$compdir" "$schemadir" || {
    tnx_warn "Bengali typing: could not create the IBus component directory."
    rm -rf -- "$work"
    return 1
  }
  if ! cat > "$pkgdatadir/evars.js" <<TERNUX_EVARS
function get_pkgdatadir(){
return "$pkgdatadir";
}
function get_libexecdir(){
return "$pkgdatadir";
}
TERNUX_EVARS
  then
    tnx_warn "Bengali typing: could not write $pkgdatadir/evars.js."
    rm -rf -- "$work"
    return 1
  fi
  if ! sed "s|@PREFIX@|$prefix|g" > "$compdir/ibus-avro.xml" <<'TERNUX_AVRO_XML'
<?xml version="1.0" encoding="utf-8"?>
<component>
  <name>org.freedesktop.IBus.Avro</name>
  <description>Avro Phonetic</description>
  <exec>@PREFIX@/bin/ternux-gjs --include-path=@PREFIX@/share/ibus-avro @PREFIX@/share/ibus-avro/main-gjs.js --ibus > /dev/null</exec>
  <version>1.1</version>
  <author>Sarim Khan &lt;sarim2005@gmail.com&gt;</author>
  <license>MPL 2.0</license>
  <homepage>https://github.com/sarim/ibus-avro</homepage>
  <textdomain>ibus-avro</textdomain>
  <engines>
    <engine>
      <name>ibus-avro</name>
      <language>bn</language>
      <license>MPL</license>
      <author>Sarim Khan &lt;sarim2005@gmail.com&gt;</author>
      <icon>@PREFIX@/share/ibus-avro/avro-bangla.png</icon>
      <layout>us</layout>
      <longname>Avro Phonetic</longname>
      <description>Avro Phonetic Input Method</description>
      <setup>@PREFIX@/bin/ternux-gjs --include-path=@PREFIX@/share/ibus-avro @PREFIX@/share/ibus-avro/pref.js --standalone</setup>
      <rank>0</rank>
    </engine>
  </engines>
</component>
TERNUX_AVRO_XML
  then
    tnx_warn "Bengali typing: could not write $compdir/ibus-avro.xml."
    rm -rf -- "$work"
    return 1
  fi
  if ! cat > "$prefix/bin/ternux-gjs" <<'TERNUX_GJS_SHIM'
#!/bin/sh
# Ternux: the Avro engine is a GJS program; Termux's compatible
# interpreter is cjs (x11-packages). A named shim so the engine never
# needs a binary literally called "gjs".
exec cjs "$@"
TERNUX_GJS_SHIM
  then
    tnx_warn "Bengali typing: could not write $prefix/bin/ternux-gjs."
    rm -rf -- "$work"
    return 1
  fi
  chmod 0755 "$prefix/bin/ternux-gjs" || {
    tnx_warn "Bengali typing: could not make $prefix/bin/ternux-gjs executable."
    rm -rf -- "$work"
    return 1
  }
  # The engine scripts carry "#!/usr/bin/env gjs" shebangs and spawn each
  # other by name. Provide that name only while nothing real owns it, so
  # a future gjs package is never shadowed by this link.
  if [ ! -e "$prefix/bin/gjs" ] && [ ! -L "$prefix/bin/gjs" ] && tnx_has_cmd cjs; then
    ln -s cjs "$prefix/bin/gjs" 2>/dev/null ||
      tnx_warn "Bengali typing: could not link $prefix/bin/gjs to cjs; the Avro preferences may not open."
  fi
  if ! tnx_has_cmd glib-compile-schemas; then
    tnx_warn "Bengali typing: glib-compile-schemas is missing; reinstall the glib package."
    rm -rf -- "$work"
    return 1
  fi
  glib-compile-schemas "$schemadir" 2>/dev/null || {
    tnx_warn "Bengali typing: glib-compile-schemas failed for $schemadir; the Avro engine will not load its settings."
    rm -rf -- "$work"
    return 1
  }
  rm -rf -- "$work"
  return 0
}

# The per-session IBus starter and the Ctrl+Space cycler the native
# desktop shares with the guest desktops. They live with the other
# bundled assets; copy them where PATH and the XFCE shortcut reach them.
tnx_install_host_ibus_assets() {
  local prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  local src_dir="${_TNX_LIB_DIR:-$prefix/lib/ternux}/ternux-assets/bin"
  local name
  for name in ternux-ibus-session-init ternux-ibus-next-engine ternux-ibus-session-watch; do
    if [ ! -f "$src_dir/$name" ]; then
      tnx_warn "Bengali typing helper is missing from the Ternux libraries: $src_dir/$name"
      return 1
    fi
    install -m 0755 -- "$src_dir/$name" "$prefix/bin/$name" || {
      tnx_warn "Bengali typing: could not install $prefix/bin/$name."
      return 1
    }
  done
  # XFCE autostart is the session-native second trigger: whatever path
  # started this desktop (the dbus-run-session wrapper or a plain
  # startxfce4), the watchdog comes up at login and keeps this session's
  # daemon (with Avro) alive for the session's whole life -- Android can
  # kill the daemon mid-session, and nothing else would restart it. The
  # init it calls is scoped to this user/display/bus and idempotent, so
  # running it after the wrapper's copy is harmless. Best-effort beside
  # the copies.
  if [ -n "${HOME:-}" ]; then
    local autostart_dir="$HOME/.config/autostart"
    local autostart_file="$autostart_dir/ternux-ibus-session-init.desktop"
    if mkdir -p -- "$autostart_dir" 2>/dev/null &&
       cat > "$autostart_file" <<TERNUX_IBUS_AUTOSTART
[Desktop Entry]
Type=Application
Name=Ternux Bengali typing (IBus)
Comment=Start IBus with Avro Bengali typing for the Ternux desktop
Exec=$prefix/bin/ternux-ibus-session-watch
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
TERNUX_IBUS_AUTOSTART
    then
      chmod 0644 "$autostart_file" 2>/dev/null ||
        tnx_warn "Bengali typing: could not set permissions on $autostart_file."
    else
      tnx_warn "Bengali typing: could not write the XFCE autostart entry at $autostart_file; tx gui will still start IBus itself."
    fi
  fi
}

# Probe an installed PRoot-Distro container without depending on the human
# `list` layout. PRoot-Distro 5 prints installed names with `list --quiet`,
# while older Termux releases used a multi-line Alias/Status display and stored
# root files under installed-rootfs/. Check the machine-readable interface and
# both known layouts, then retain a conservative legacy-output fallback.
tnx_proot_container_installed() {
  local name="${1:-debian}" prefix="${PREFIX:-/data/data/com.termux/files/usr}"
  local runtime="$prefix/var/lib/proot-distro" listing=""

  tnx_has_cmd proot-distro || return 1

  if [ -d "$runtime/containers/$name/rootfs" ] ||
     [ -d "$runtime/installed-rootfs/$name" ]; then
    return 0
  fi

  listing="$(proot-distro list --quiet 2>/dev/null || true)"
  if printf '%s\n' "$listing" | grep -Fqx -- "$name"; then
    return 0
  fi

  # Compatibility with pre-v5 output and simple test doubles. Match either a
  # same-line "debian ... installed" record or an Alias followed by Status.
  listing="$(proot-distro list 2>/dev/null || true)"
  printf '%s\n' "$listing" | awk -v wanted="$name" '
    BEGIN { wanted=tolower(wanted); candidate=0; found=0 }
    {
      line=tolower($0)
      if (line ~ "(^|[^[:alnum:]_])" wanted "([^[:alnum:]_]|$).*installed") found=1
      if (line ~ "alias[[:space:]]*:[[:space:]]*" wanted "([[:space:]]|$)") candidate=1
      else if (candidate && line ~ "status[[:space:]]*:[[:space:]]*installed") found=1
      else if (candidate && line ~ "alias[[:space:]]*:") candidate=0
    }
    END { exit(found ? 0 : 1) }
  '
}

# A guest phase ledger is meaningful only for the container it configured.
# If the PRoot container was removed outside Ternux, discard guest-only state
# before a managed reinstall so stale entries cannot skip setup in a new rootfs.
tnx_install_reset_missing_guest_state() {
  local distro="${1:-$(tnx_distro)}" dir
  tnx_proot_container_installed "$distro" && return 0
  dir="$(tnx_distro_state_dir "$distro")" || return 2
  [ -d "$dir" ] || return 0
  rm -f -- "$dir/phases" || return 1
  rm -rf -- "$dir/session" || return 1
}

tnx_debian_installed() { tnx_proot_container_installed "$(tnx_distro)"; }

# Preserve compatibility with state written before the backend names were
# simplified, but never expose or persist the legacy spelling in new output.
tnx_canonical_backend() {
  case "${1:-}" in
    zink-turnip) printf '%s' "zink" ;;
    *) printf '%s' "${1:-}" ;;
  esac
}

# Whether this device installs/runs with passwords, as one switch covering
# both password kinds Ternux manages:
#   required -- a shared startup password (native + guest shells) and a guest
#               sudo/root password (the historical default)
#   none     -- no startup verifier is created and guest sudo is passwordless
# Resolution: TERNUX_PASSWORD_MODE, then the saved device mode, then the
# historical default. `tx password on|off` and the installer both save the
# choice with tnx_state_set password_mode.
tnx_password_mode() {
  case "${TERNUX_PASSWORD_MODE:-}" in
    required|none) printf '%s' "$TERNUX_PASSWORD_MODE"; return 0 ;;
  esac
  case "$(tnx_state_get password_mode 2>/dev/null || true)" in
    required|none) printf '%s' "$(tnx_state_get password_mode 2>/dev/null)" ;;
    *) printf 'required' ;;
  esac
}

# The one canonical /etc/sudoers.d/ternux line for a guest user in each mode.
# Install, repair, doctor and `tx password on|off` must never disagree about
# this spelling, or one of them would flag (or undo) another's work.
tnx_sudoers_rule() {
  local user_name="${1:-ternux}" mode="${2:-$(tnx_password_mode)}"
  case "$mode" in
    none) printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$user_name" ;;
    *) printf '%s ALL=(ALL:ALL) ALL\n' "$user_name" ;;
  esac
}

# Remove one guest account's password for a no-password install. An empty
# password is tried first, but Debian's pam_unix refuses one for root
# ("No password has been supplied" / pam_chauthtok failure), so fall back
# to locking the account: equally unusable for authentication, and
# `tx password on` sets a real password again afterwards either way.
tnx_guest_clear_password() {
  local account="$1"
  if (builtin printf '%s:\n' "$account" | tnx_guest_login --user root -- chpasswd) 2>/dev/null; then
    return 0
  fi
  tnx_guest_login --user root -- sh -c 'usermod -L "$1" 2>/dev/null || passwd -l "$1" 2>/dev/null || usermod -p "!" "$1"' _ "$account"
}

# ---------------------------------------------------------------------------
# Download helper with fallback
# ---------------------------------------------------------------------------
tnx_download() {
  local url="$1" dest="$2" attempt=1
  if tnx_has_cmd curl; then
    while [ "$attempt" -le 3 ]; do
      curl -fL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 900 \
        -o "$dest" "$url" 2>/dev/null && return 0
      rm -f "$dest"
      attempt=$((attempt + 1))
      [ "$attempt" -le 3 ] && sleep "$attempt"
    done
  fi
  attempt=1
  if tnx_has_cmd wget; then
    while [ "$attempt" -le 3 ]; do
      wget -q --timeout=900 --tries=3 -O "$dest" "$url" 2>/dev/null && return 0
      rm -f "$dest"
      attempt=$((attempt + 1))
      [ "$attempt" -le 3 ] && sleep "$attempt"
    done
  fi
  return 1
}

# ---------------------------------------------------------------------------
# State management — with legacy ~/.ternux-state sync
# ---------------------------------------------------------------------------
tnx_state_init() {
  mkdir -p "$TERNUX_STATE_DIR" "$TERNUX_LOG_DIR" 2>/dev/null || true
  # Migrate legacy state if it exists and new state doesn't
  if [ -f "$TERNUX_LEGACY_STATE" ] && [ ! -f "$TERNUX_STATE_DIR/phases" ]; then
    mkdir -p "$TERNUX_STATE_DIR"
    cp "$TERNUX_LEGACY_STATE" "$TERNUX_STATE_DIR/legacy_phases" 2>/dev/null || true
  fi
}

tnx_state_get() {
  local key="$1" line=""
  [ -f "$TERNUX_STATE_DIR/state" ] || return 1
  line="$(grep -sm1 "^${key}=" "$TERNUX_STATE_DIR/state")" || return 1
  printf '%s\n' "${line#*=}"
}

tnx_state_set() {
  local key="$1" val="$2"
  mkdir -p "$TERNUX_STATE_DIR"
  local state_file="$TERNUX_STATE_DIR/state" tmp_file="$TERNUX_STATE_DIR/.state.tmp.$$"
  # Values include URLs and paths, so they must not be interpolated into a sed
  # replacement expression. Rewrite through awk variables and atomically swap.
  if [ -f "$state_file" ]; then
    awk -v key="$key" -v val="$val" '
      index($0, key "=") == 1 { print key "=" val; found=1; next }
      { print }
      END { if (!found) print key "=" val }
    ' "$state_file" > "$tmp_file" || { rm -f "$tmp_file"; return 1; }
  else
    printf '%s=%s\n' "$key" "$val" > "$tmp_file" || { rm -f "$tmp_file"; return 1; }
  fi
  mv -f "$tmp_file" "$state_file"
}

tnx_state_done() {
  local phase="$1"
  [ -f "$TERNUX_STATE_DIR/phases" ] && grep -qsx "$phase" "$TERNUX_STATE_DIR/phases"
}

tnx_state_mark() {
  local phase="$1"
  tnx_state_done "$phase" || echo "$phase" >> "$TERNUX_STATE_DIR/phases"
}

# Identify the CLI source used by the current installer. A checkout uses its
# actual Git revision; standalone archives use the verified pinned source commit.
# This lets --resume detect CLI phases completed by an older installer build,
# even when both builds report the same user-facing version.
tnx_cli_source_identity() {
  local source_root="${_TNX_SRC:-}" identity=""
  if [ -n "$source_root" ] && command -v git >/dev/null 2>&1; then
    identity="$(git -C "$source_root" rev-parse --verify HEAD 2>/dev/null || true)"
    if [[ "$identity" =~ ^[a-f0-9]{40}$ ]]; then
      printf 'git:%s\n' "$identity"
      return 0
    fi
  fi
  identity="${TERNUX_SOURCE_COMMIT:-}"
  [[ "$identity" =~ ^[a-f0-9]{40}$ ]] || return 1
  printf 'pin:%s\n' "$identity"
}

# Host bootstrap phases are shared, while desktop configuration is owned by
# each named guest. Keep the old aggregate phase file for existing readers,
# but use a per-guest ledger when deciding what an interrupted install may skip.
tnx_distro_phase_done() {
  local distro="${1:-$(tnx_distro)}" phase="${2:-}" file
  [[ "$phase" =~ ^[a-z][a-z0-9_]*$ ]] || return 2
  file="$(tnx_distro_state_dir "$distro")/phases"
  [ -f "$file" ] && grep -qsx "phase_$phase" "$file"
}

tnx_distro_phase_mark() {
  local distro="${1:-$(tnx_distro)}" phase="${2:-}" dir file tmp
  [[ "$phase" =~ ^[a-z][a-z0-9_]*$ ]] || return 2
  dir="$(tnx_distro_state_dir "$distro")" || return 2
  mkdir -p "$dir" || return 1
  file="$dir/phases"
  tnx_distro_phase_done "$distro" "$phase" && return 0
  tmp="$dir/.phases.tmp.$$"
  { [ ! -f "$file" ] || cat "$file"; printf 'phase_%s\n' "$phase"; } > "$tmp" || { rm -f "$tmp"; return 1; }
  chmod 0600 "$tmp" && mv -f "$tmp" "$file"
}

# The startup password is shared by Termux and every guest, so a later guest
# does not need a new one.
tnx_startup_password_exists() {
  local file="$HOME/.config/ternux/startup-password"
  [ -f "$file" ] && [ ! -L "$file" ] && [ ! -L "${file%/*}" ] && [ -s "$file" ]
}

tnx_install_phase_done() {
  local phase="${1#phase_}" distro="${2:-$(tnx_distro)}"
  case "$phase" in
    preflight|packages) tnx_state_done "phase_$phase" ;;
    cli)
      local expected="" recorded=""
      tnx_state_done phase_cli || return 1
      expected="$(tnx_cli_source_identity 2>/dev/null)" || return 1
      recorded="$(tnx_state_get cli_source_identity 2>/dev/null || true)"
      [ -n "$recorded" ] && [ "$recorded" = "$expected" ]
      ;;
    *)
      # A removed guest may still have a phase ledger from an older Ternux
      # release. Never let that stale ledger make --resume report success
      # without an actual PRoot container to configure and verify.
      tnx_proot_container_installed "$distro" || return 1
      # Guest root now shares the selected user's sudo password. If the sudo
      # phase still needs to run, reapply root from that same in-memory secret.
      if [ "$phase" = root_password ] && ! tnx_distro_phase_done "$distro" user_password; then return 1; fi
      tnx_distro_phase_done "$distro" "$phase" || return 1
      if [ "$phase" = extras ]; then
        local requested_extras="${TERNUX_SELECTED_EXTRAS:-}"
        local installed_extras="$(tnx_distro_state_get "$distro" installed_extras 2>/dev/null || true)"
        [ "$requested_extras" = "$installed_extras" ] || return 1
      fi
      return 0
      ;;
  esac
}

tnx_install_phase_mark() {
  local phase="${1#phase_}" distro="${2:-$(tnx_distro)}"
  tnx_state_mark "phase_$phase" || return 1
  case "$phase" in
    preflight|packages) return 0 ;;
    cli)
      local identity=""
      identity="$(tnx_cli_source_identity)" || return 1
      tnx_state_set cli_source_identity "$identity"
      ;;
    *)
      if [ "$phase" = extras ]; then
        tnx_distro_state_set "$distro" installed_extras "${TERNUX_SELECTED_EXTRAS:-}" || return 1
      fi
      tnx_distro_phase_mark "$distro" "$phase"
      ;;
  esac
}

tnx_state_clear() {
  rm -rf "$TERNUX_STATE_DIR"
  rm -f "$TERNUX_LEGACY_STATE"
  tnx_state_init
}

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
tnx_log() {
  local level="$1" msg="$2"
  if mkdir -p "$TERNUX_LOG_DIR" 2>/dev/null; then
    printf '%s [%s] %s\n' "$(__tnx_ts)" "$level" "$msg" >> "$TERNUX_LOG_FILE" 2>/dev/null || true
  fi
}

tnx_log_info()  { tnx_log "INFO" "$1"; }
tnx_log_warn()  { tnx_log "WARN" "$1"; }
tnx_log_error() { tnx_log "ERROR" "$1"; }

# ---------------------------------------------------------------------------
# Utility: confirm action
# ---------------------------------------------------------------------------
tnx_confirm() {
  [ "${TERNUX_YES:-0}" = "1" ] && return 0
  [ -t 0 ] || { tnx_info "$1 -> y (non-interactive)"; return 0; }
  local a default="${2:-no}" prompt="[y/N]"
  [ "$default" = "yes" ] && prompt="[Y/n]"
  # Installer phases stream child stdout/stderr through a line-oriented
  # renderer. `read -p` writes an unterminated prompt to stderr, so that
  # renderer can buffer it forever while the user waits for a prompt they
  # cannot see. Write and read prompts through the controlling terminal.
  if [ -r /dev/tty ] && [ -w /dev/tty ]; then
    printf '%s?%s %s %s: ' "$TNX_CC" "$TNX_C0" "$1" "$prompt" > /dev/tty
    IFS= read -r a < /dev/tty || return 1
  else
    read -r -p "${TNX_CC}?${TNX_C0} $1 $prompt: " a || return 1
  fi
  if [ "$default" = "yes" ] && [ -z "$a" ]; then return 0; fi
  case "$a" in [Yy]|[Yy][Ee][Ss]) return 0 ;; *) return 1 ;; esac
}

# ---------------------------------------------------------------------------
# Initialise environment on source
# ---------------------------------------------------------------------------
tnx_state_init

# Persist the Debian account selected by `--user` so every later CLI command
# (doctor, verify, benchmark, repair) targets the same account.
if [ -z "${TERNUX_USER:-}" ]; then
  TERNUX_USER="$(tnx_state_get "user" 2>/dev/null || true)"
fi
TERNUX_USER="${TERNUX_USER:-ternux}"
export TERNUX_USER
