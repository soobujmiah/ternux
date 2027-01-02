# =============================================================================
#  ternux — diagnostics (doctor) and verify commands
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

# shellcheck source=lib/core.sh
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"
# shellcheck source=lib/detect.sh
. "$(dirname "${BASH_SOURCE[0]}")/detect.sh"

# ---------------------------------------------------------------------------
# tnx_cmd_doctor — categorised diagnostics with structured JSON
#
#   ternux doctor [CATEGORY...] [--quick] [--strict] [--json]
#
# Every check is recorded as one row: status|category|id|title|detail|fix.
# Rendering (human or JSON) happens after collection, so both outputs always
# describe exactly the same set of checks. Statuses: ok, warn, fail, info
# (info is context and never counts as an issue).
# ---------------------------------------------------------------------------
TNX_DOCTOR_CATEGORIES="system host guest graphics gpu extensions"
TNX_DOCTOR_EXTENSIONS="llama-vulkan stable-diffusion llama-htp-experimental"
_TNX_DR_US=$'\x1f'
declare -a _TNX_DR_ROWS=()
declare -a _TNX_DR_FILTER=()
declare -gA _TNX_DR_GUEST=()

_tnx_dr_add() { # status category id title [detail] [fix]
  _TNX_DR_ROWS+=("$1${_TNX_DR_US}$2${_TNX_DR_US}$3${_TNX_DR_US}$4${_TNX_DR_US}${5:-}${_TNX_DR_US}${6:-}")
}

_tnx_dr_want() {
  [ ${#_TNX_DR_FILTER[@]} -eq 0 ] && return 0
  local c
  for c in "${_TNX_DR_FILTER[@]}"; do [ "$c" = "$1" ] && return 0; done
  return 1
}

_tnx_dr_jesc() {
  local v="$1"
  v="${v//\\/\\\\}"; v="${v//\"/\\\"}"
  v="${v//$'\n'/\\n}"; v="${v//$'\t'/\\t}"; v="${v//$'\r'/\\r}"
  printf '%s' "$v"
}

# Runs inside the selected PRoot guest (serialised with `declare -f`). It only reads
# state and prints `key=value` lines; it never installs or changes anything.
_tnx_doctor_guest_probe() {
  local one root="$HOME/.local/opt/ternux-extensions" e name manifest artifact out libs binary overlay overlay_libdir sudo_rule sudo_rule_none sudo_configured sudo_mode sudo_file
  _p() { printf '%s=%s\n' "$1" "$(printf '%s' "$2" | tr '\n\r' '  ')"; }
  _p guest.arch "$(uname -m 2>/dev/null)"
  _p guest.glibc "$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}')"
  _p guest.os "$( (. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-unknown}") )"
  sudo_rule="$(id -un) ALL=(ALL:ALL) ALL"
  sudo_rule_none="$(id -un) ALL=(ALL:ALL) NOPASSWD: ALL"
  sudo_configured=0; sudo_mode=""
  for sudo_file in /etc/sudoers /etc/sudoers.d/*; do
    [ -f "$sudo_file" ] || continue
    if grep -Fqx -- "$sudo_rule_none" "$sudo_file"; then sudo_configured=1; sudo_mode=none
    elif grep -Fqx -- "$sudo_rule" "$sudo_file"; then sudo_configured=1; [ -z "$sudo_mode" ] && sudo_mode=required; fi
  done
  [ "$sudo_configured" -eq 1 ] && _p guest.sudo yes || _p guest.sudo no
  _p guest.sudo_mode "${sudo_mode:-unknown}"
  for one in startxfce4 glxinfo xdpyinfo pactl; do
    if command -v "$one" >/dev/null 2>&1; then _p "guest.cmd.$one" yes; else _p "guest.cmd.$one" no; fi
  done
  if command -v dpkg >/dev/null 2>&1; then
    _p guest.package_manager dpkg
    _p guest.package_audit "$(dpkg --audit 2>/dev/null | grep -c . )"
  elif command -v apk >/dev/null 2>&1; then
    _p guest.package_manager apk
    _p guest.package_audit "$(apk audit --system 2>/dev/null | grep -c .)"
  else
    _p guest.package_manager unknown
    _p guest.package_audit unknown
  fi
  _p guest.disk_free_gb "$(df -Pk "$HOME" 2>/dev/null | awk 'NR==2{print int($4/1024/1024)}')"
  overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"
  overlay_libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"
  case "$overlay_libdir" in
    "$overlay"/*) [ -d "$overlay_libdir" ] || overlay_libdir="" ;;
    *) overlay_libdir="" ;;
  esac
  if [ -n "$overlay" ] && [ -z "$overlay_libdir" ]; then
    for candidate in "$overlay/lib/aarch64-linux-gnu" "$overlay/lib"; do
      if [ -d "$candidate" ]; then overlay_libdir="$candidate"; break; fi
    done
  fi
  if [ -n "$overlay" ] && [ "${overlay#/usr/local/lib/ternux/}" != "$overlay" ] \
     && [ "${overlay_libdir#"$overlay"/}" != "$overlay_libdir" ] \
     && [ -f "$overlay_libdir/libvulkan_freedreno.so" ] \
     && [ -f "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" ] \
     && python3 -m json.tool "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" >/dev/null 2>&1 \
     && grep -F "$overlay_libdir/libvulkan_freedreno.so" "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" >/dev/null; then
    _p guest.turnip overlay
  elif [ -f /usr/local/lib/aarch64-linux-gnu/libvulkan_freedreno.so ] \
     && [ -f /usr/local/share/vulkan/icd.d/ternux_freedreno_icd.json ]; then
    _p guest.turnip managed
  elif find /usr -name zink_dri.so -print -quit 2>/dev/null | grep -q . \
       && find /usr -name 'libvulkan_freedreno.so*' -print -quit 2>/dev/null | grep -q .; then
    _p guest.turnip distro
  elif [ -f /usr/share/vulkan/icd.d/freedreno_icd.aarch64.json ]; then
    _p guest.turnip fragile
  else
    _p guest.turnip missing
  fi
  for e in "$root"/*; do
    [ -d "$e" ] || continue
    name="${e##*/}"
    case "$name" in .*) continue ;; esac
    _p "ext.$name.present" yes
    manifest="$e/build-manifest.json"
    if [ -f "$manifest" ]; then
      artifact="$(sed -n 's/.*"artifact": *"\([^"]*\)".*/\1/p' "$manifest" | head -1)"
      _p "ext.$name.artifact" "${artifact:-unknown}"
    fi
    case "$name" in
      llama-vulkan|llama-htp-experimental|stable-diffusion)
        binary=llama-cli; [ "$name" = stable-diffusion ] && binary=sd-cli
        if [ -x "$e/bin/$binary" ]; then
          # Include bundled libraries in the runtime search path so ldd reports
          # missing system dependencies, not this extension's own .so files.
          libs="$(LD_LIBRARY_PATH="$e/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
            ldd "$e/bin/$binary" 2>/dev/null | grep -c 'not found')"
          _p "ext.$name.missing_libs" "${libs:-0}"
          if [ "$name" = llama-vulkan ] && [ -f "$e/env.sh" ]; then
            out="$( ( . "$e/env.sh" >/dev/null 2>&1; timeout 15 llama-cli --version 2>&1 | head -2 ) )"
            _p "ext.$name.version" "$out"
          fi
        else
          _p "ext.$name.binary" missing
        fi
        if [ "$name" = llama-htp-experimental ]; then
          if [ -x "$e/bin/htp-run" ] && [ -f "$e/libexec/htp-broker.py" ]; then _p "ext.$name.broker" yes; else _p "ext.$name.broker" no; fi
        fi
        ;;
    esac
  done
  return 0
}

_tnx_dr_collect_guest() {
  local distro="${1:-$(tnx_distro)}" out line user
  unset _TNX_DISTRO
  export TERNUX_DISTRO="$distro"
  user="$(tnx_distro_user "$distro")"
  out="$(
    {
      declare -f _tnx_doctor_guest_probe
      printf '_tnx_doctor_guest_probe\n'
    } | tnx_guest_login --shared-tmp --user "$user" -- bash -s 2>/dev/null
  )" || out=""
  while IFS= read -r line; do
    case "$line" in
      guest.*=*|ext.*=*) _TNX_DR_GUEST["${line%%=*}"]="${line#*=}" ;;
    esac
  done <<< "$out"
  [ ${#_TNX_DR_GUEST[@]} -gt 0 ]
}

_tnx_dr_system() {
  local arch storage ram avail swap sdk zone temp t name
  arch="$(tnx_detect_arch)"
  case "$arch" in
    aarch64|arm64) _tnx_dr_add ok system architecture "Architecture: $arch" ;;
    *) _tnx_dr_add fail system unsupported_architecture "Architecture: $arch" "Ternux targets ARM64 (aarch64) Android devices" "Use an ARM64 Android device" ;;
  esac
  sdk="$(tnx_detect_android_sdk)"
  _tnx_dr_add info system android "Android $(tnx_detect_android_version) (SDK ${sdk:-?})"

  storage="$(tnx_detect_storage_gb)"
  if [ "$storage" != "?" ] && [ "$storage" -lt 2 ] 2>/dev/null; then
    _tnx_dr_add warn system low_storage "Storage: ~${storage} GB free" "The desktop, GPU driver and extensions need several GB" "Free up storage space"
  else
    _tnx_dr_add ok system storage "Storage: ~${storage} GB free"
  fi

  ram="$(tnx_detect_ram_gb)"
  avail="$(awk '/MemAvailable/{printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)"
  swap="$(awk '/SwapTotal/{printf "%d", $2/1024}' /proc/meminfo 2>/dev/null)"
  if [ -n "$avail" ] && [ "$avail" -lt 800 ] 2>/dev/null; then
    _tnx_dr_add warn system low_memory "Memory: ${avail} MB available of ~${ram} GB (swap ${swap:-0} MB)" "Android may kill background processes such as the desktop session" "Close other apps before starting the desktop or an emulator workload"
  else
    _tnx_dr_add ok system memory "Memory: ${avail:-?} MB available of ~${ram} GB (swap ${swap:-0} MB)"
  fi

  for zone in /sys/class/thermal/thermal_zone*; do
    [ -r "$zone/type" ] && [ -r "$zone/temp" ] || continue
    name="$(cat "$zone/type" 2>/dev/null)"
    case "$name" in *battery*) ;; *) continue ;; esac
    t="$(cat "$zone/temp" 2>/dev/null)"
    case "$t" in ''|*[!0-9-]*) continue ;; esac
    [ "$t" -gt 1000 ] 2>/dev/null && t=$((t / 1000))
    temp="$t"
    break
  done
  if [ -n "${temp:-}" ]; then
    if [ "$temp" -ge 43 ] 2>/dev/null; then
      _tnx_dr_add warn system battery_hot "Battery temperature: ${temp} °C" "Sustained heavy work at this temperature is throttled by Android" "Pause heavy builds, rendering or inference until the device cools"
    else
      _tnx_dr_add ok system battery_temp "Battery temperature: ${temp} °C"
    fi
  fi

  local sdir="${TERNUX_STATE_DIR:-$HOME/.local/share/ternux}"
  if [ -d "$sdir" ] && [ ! -w "$sdir" ]; then
    _tnx_dr_add fail system state_unwritable "State directory is not writable: $sdir" "Ternux cannot record installation progress" "Fix ownership: chmod u+w \"$sdir\""
  fi
}

_tnx_dr_host() {
  if tnx_has_cmd proot-distro; then
    _tnx_dr_add ok host proot_distro "proot-distro installed"
    local selected="${_TNX_DISTRO:-$(tnx_distro)}"
    if tnx_proot_container_installed "$selected"; then
      _tnx_dr_add ok host "${selected}_container" "$selected container installed"
    else
      _tnx_dr_add info host "${selected}_container_missing" "$selected container not installed"
    fi
    local guests="" guest
    while IFS= read -r guest; do
      guest="${guest%% *}"
      [ -n "$guest" ] && tnx_distro_known "$guest" && tnx_proot_container_installed "$guest" && guests+="${guests:+, }$guest"
    done < <(proot-distro list --quiet 2>/dev/null || true)
    if [ -n "$guests" ]; then
      _tnx_dr_add ok host guest_containers "Installed managed guests: $guests"
    else
      _tnx_dr_add warn host guest_containers_missing "No managed desktop guest is installed" "" "Install a profile: tx install --distro debian"
    fi
  else
    _tnx_dr_add warn host proot_distro_missing "proot-distro missing" "" "pkg install proot-distro"
  fi
  if tnx_has_cmd termux-x11; then _tnx_dr_add ok host termux_x11 "termux-x11 installed"
  else _tnx_dr_add warn host termux_x11_missing "termux-x11 missing" "" "pkg install termux-x11-nightly"; fi
  if tnx_has_cmd pulseaudio; then _tnx_dr_add ok host pulseaudio "PulseAudio installed"
  else _tnx_dr_add warn host pulseaudio_missing "PulseAudio missing" "" "pkg install pulseaudio"; fi
  # Native-desktop Bengali typing, link by link: the packages, the pinned
  # Avro engine files, the session helpers, and -- when this shell belongs
  # to a running native desktop -- the live daemon answering with Avro
  # loaded. Each missing link is named with its own remedy instead of one
  # unexplained "not working".
  local _dr_ime_missing="" _dr_ime_what="" _dr_ime_fix=""
  tnx_has_cmd ibus-daemon || _dr_ime_missing="$_dr_ime_missing ibus"
  tnx_has_cmd cjs || _dr_ime_missing="$_dr_ime_missing cjs"
  tnx_has_cmd dbus-run-session || _dr_ime_missing="$_dr_ime_missing dbus"
  if [ -n "$_dr_ime_missing" ]; then
    _dr_ime_what="Bengali typing packages missing:${_dr_ime_missing}"
    _dr_ime_fix="pkg install${_dr_ime_missing} (or run tx gui and accept the Bengali typing offer)"
  elif [ ! -f "${PREFIX:-/data/data/com.termux/files/usr}/share/ibus/component/ibus-avro.xml" ]; then
    _dr_ime_what="Avro engine files are not installed for the native desktop"
    _dr_ime_fix="Run tx gui once and accept the Bengali typing offer, or reinstall with the native desktop"
  elif [ ! -x "${PREFIX:-/data/data/com.termux/files/usr}/bin/ternux-ibus-session-init" ]; then
    _dr_ime_what="IBus session helpers are not installed"
    _dr_ime_fix="Run tx gui once so the session helpers are installed"
  fi
  if [ -z "$_dr_ime_what" ]; then
    local _dr_ime_live=""
    # The daemon is due whenever this shell has a display OR a desktop
    # session is running beside a display-less shell (the usual `tx doc`
    # from Termux next to a live native desktop). The old check skipped
    # the live query entirely without DISPLAY and reported a dead daemon
    # as ready. Screen-less identity, matching the session init/watcher.
    local _dr_ime_display="${DISPLAY:-:0}"
    _dr_ime_display="$(printf '%s' "$_dr_ime_display" | sed 's/\.[0-9][0-9]*$//')"
    local _dr_ime_key
    _dr_ime_key="$(printf '%s' "$_dr_ime_display" | sed 's/[^A-Za-z0-9_.-]/_/g')"
    local _dr_ime_addr="${IBUS_ADDRESS:-unix:path=${PREFIX:-/data/data/com.termux/files/usr}/var/lib/ternux/runtime/ibus-${_dr_ime_key}.sock}"
    if [ -n "${DISPLAY:-}" ] || _tnx_display_process_running xfce4-session "$_dr_ime_display"; then
      # list-engine indents engine lines ("  ibus-avro - ..."), and a
      # daemon can list Avro yet hold no global engine -- in which state
      # it accepts no input at all (3.6.10 device log: "No engine is
      # set"). Ready means: Avro listed AND a global engine set.
      local _dr_ime_ok=0 _dr_ime_eng=""
      if IBUS_ADDRESS="$_dr_ime_addr" timeout 10 ibus list-engine 2>/dev/null | grep -Eq '^[[:space:]]*(ibus-avro|m17n:bn:avro-phonetic)([[:space:]]|$)'; then
        _dr_ime_eng="$(IBUS_ADDRESS="$_dr_ime_addr" timeout 10 ibus engine 2>/dev/null || true)"
        case "$_dr_ime_eng" in ''|*'No engine'*) ;; *) _dr_ime_ok=1 ;; esac
      fi
      if [ "$_dr_ime_ok" = 1 ]; then
        _dr_ime_live="daemon running with Avro loaded"
      else
        _dr_ime_what="IBus daemon is not answering with Avro on this display"
        _dr_ime_fix="Start the native desktop with tx gui; if it stays down, read ~/.cache/ternux/ibus-session-init.log and ~/.runtime/ibus-${_dr_ime_key}.log"
      fi
    else
      _dr_ime_live="packages and engine ready (start tx gui to run the daemon)"
    fi
    [ -n "$_dr_ime_what" ] || _tnx_dr_add ok host native_bengali_typing "Bengali typing (IBus + Avro) ready" "$_dr_ime_live"
  fi
  [ -z "$_dr_ime_what" ] || _tnx_dr_add warn host native_bengali_typing_missing "$_dr_ime_what" "" "$_dr_ime_fix"
  if tnx_has_cmd setsid; then _tnx_dr_add ok host session_detach "setsid available for persistent desktop sessions"
  else _tnx_dr_add warn host session_detach_missing "Desktop session detachment is unavailable" "Background desktop may stop when the launching shell closes" "pkg install util-linux"; fi
  if tnx_has_cmd curl; then
    if curl --version >/dev/null 2>&1; then _tnx_dr_add ok host curl "curl runs"
    else _tnx_dr_add warn host curl_broken "curl fails to start (OpenSSL/library mismatch)" "Downloads, updates and extensions depend on it" "Run: ternux repair"; fi
  else
    _tnx_dr_add warn host curl_missing "curl missing" "" "pkg install curl"
  fi
  local phantom
  phantom="$(tnx_detect_phantom_killer)"
  case "$phantom" in
    enabled) _tnx_dr_add warn host phantom_process_killer_enabled "Android child-process monitoring appears ENABLED" "" "Review Android process restrictions and other Signal 9 causes (see docs)" ;;
    disabled) _tnx_dr_add ok host phantom_process_killer "Android child-process monitoring appears disabled" ;;
  esac
  local storage_mode storage_allowlist storage_count
  if storage_mode="$(_tnx_storage_policy_mode 2>/dev/null)"; then
    case "$storage_mode" in
      none) _tnx_dr_add ok host storage_exposure "Shared storage: deny-all (no Android storage mounts)" ;;
      full) _tnx_dr_add warn host storage_exposure "Shared storage: allow-all (/sdcard fully exposed to managed guests)" "" "Review with: tx storage status" ;;
      scoped)
        storage_allowlist="$TERNUX_STATE_DIR/storage-allowlist"
        storage_count=0
        [ -L "$storage_allowlist" ] || [ ! -f "$storage_allowlist" ] || storage_count="$(grep -c '' "$storage_allowlist" 2>/dev/null || printf '0')"
        _tnx_dr_add info host storage_exposure "Shared storage: scoped ($storage_count granted)"
        ;;
    esac
  else
    _tnx_dr_add warn host storage_exposure_unsafe "Shared storage policy/allowlist file is unsafe" "" "Inspect \$TERNUX_STATE_DIR/storage-policy and storage-allowlist"
  fi
}

_tnx_dr_guest() {
  local distro="${1:-$(tnx_distro)}" k v glibc_minor idp="" titlep=""
  if [ "${_TNX_DR_GUEST_COUNT:-1}" -gt 1 ]; then idp="${distro}_"; titlep="$distro: "; fi
  if ! tnx_proot_container_installed "$distro"; then
    _tnx_dr_add info guest "${idp}guest_absent" "${titlep}guest checks skipped: not installed"
    return 0
  fi
  if [ "${_TNX_DR_QUICK:-0}" = 1 ]; then
    _tnx_dr_add info guest guest_skipped "Guest checks skipped (--quick)"
    return 0
  fi
  if [ ${#_TNX_DR_GUEST[@]} -eq 0 ]; then
    _tnx_dr_add info guest "${idp}guest_probe_unavailable" "${titlep}could not query the guest" "The probe could not log in; this is not necessarily a fault" "Try: tx doctor $distro"
    return 0
  fi
  _tnx_dr_add ok guest "${idp}guest_os" "${titlep}${_TNX_DR_GUEST["guest.os"]:-unknown} (${_TNX_DR_GUEST["guest.arch"]:-?})"
  v="${_TNX_DR_GUEST["guest.glibc"]:-}"
  glibc_minor="${v#2.}"
  if [[ "$v" =~ ^2\.([0-9]+)$ ]]; then
    if [ "${BASH_REMATCH[1]}" -lt 38 ]; then
      _tnx_dr_add warn guest "${idp}glibc_old" "${titlep}glibc $v" "Release extensions need glibc 2.38 or newer" "Use a glibc 2.38+ guest for binary extensions"
    else
      _tnx_dr_add ok guest "${idp}glibc" "${titlep}glibc $v (extensions need 2.38+)"
    fi
  else
    _tnx_dr_add info guest "${idp}glibc" "${titlep}glibc version unknown"
  fi
  if [ "${_TNX_DR_GUEST["guest.sudo"]:-no}" = yes ]; then
    if [ "${_TNX_DR_GUEST["guest.sudo_mode"]:-}" = none ]; then _tnx_dr_add ok guest "${idp}sudo" "${titlep}passwordless sudo is configured (no-password mode)"
    else _tnx_dr_add ok guest "${idp}sudo" "${titlep}password-required sudo is configured"; fi
  else _tnx_dr_add warn guest "${idp}sudo_missing" "${titlep}sudo rule is not configured" "Package installs inside the guest may require root" "Run: tx install --resume"; fi
  for k in startxfce4 glxinfo xdpyinfo pactl; do
    if [ "${_TNX_DR_GUEST["guest.cmd.$k"]:-no}" = yes ]; then _tnx_dr_add ok guest "${idp}cmd_$k" "${titlep}$k present"
    else _tnx_dr_add warn guest "${idp}guest_cmd_${k}_missing" "${titlep}$k missing" "" "Run: tx install --resume --distro $distro"; fi
  done
  local package_manager="${_TNX_DR_GUEST[guest.package_manager]:-unknown}"
  v="${_TNX_DR_GUEST[guest.package_audit]:-unknown}"
  case "$package_manager:$v" in
    dpkg:unknown|apk:unknown|unknown:*)
      _tnx_dr_add info guest "${idp}package_audit" "${titlep}package database audit unavailable (${package_manager})" ;;
    dpkg:0)
      _tnx_dr_add ok guest "${idp}dpkg" "${titlep}dpkg audit found no unfinished packages" ;;
    dpkg:*)
      _tnx_dr_add warn guest "${idp}dpkg_broken" "${titlep}dpkg reports unfinished or broken packages" "Interrupted upgrades leave the package database inconsistent" "In $distro run: sudo dpkg --configure -a && sudo apt -f install" ;;
    apk:0)
      _tnx_dr_add ok guest "${idp}apk" "${titlep}apk audit found no package problems" ;;
    apk:*)
      _tnx_dr_add warn guest "${idp}apk_audit" "${titlep}apk reports package filesystem differences" "The package database audit found changed or missing files" "Review: apk audit --system" ;;
  esac
  v="${_TNX_DR_GUEST["guest.disk_free_gb"]:-}"
  if [ -n "$v" ] && [ "$v" -lt 2 ] 2>/dev/null; then
    _tnx_dr_add warn guest "${idp}guest_low_disk" "${titlep}home has ~${v} GB free" "" "Free up storage space in $distro"
  elif [ -n "$v" ]; then
    _tnx_dr_add ok guest "${idp}guest_disk" "${titlep}home has ~${v} GB free"
  fi
}

_tnx_dr_graphics() {
  local vulkan vulkan_state gpu backend configured_backend renderer="" current_backend kgsl distro launcher_path
  vulkan_state="$(tnx_detect_vulkan_state)"
  vulkan="$(tnx_vulkan_legacy_status "$vulkan_state")"
  case "$vulkan_state" in
    VULKAN_READY) _tnx_dr_add ok graphics vulkan "Vulkan hardware device enumerated" ;;
    SOFTWARE_FALLBACK) _tnx_dr_add warn graphics vulkan_software "Vulkan reports software rendering" "No hardware Vulkan device was enumerated" "Check KGSL access and the selected ICD" ;;
    HARDWARE_AVAILABLE) _tnx_dr_add warn graphics vulkan_device_unavailable "GPU model is detected but its device node is unavailable" "Hardware detection alone does not prove Vulkan support" "Check Android GPU device access" ;;
    DRIVER_MISSING) _tnx_dr_add warn graphics vulkan_driver_missing "KGSL is visible but no usable Vulkan ICD is installed" "Turnip or the device driver is missing" "Run: ternux repair" ;;
    ICD_MISSING) _tnx_dr_add warn graphics vulkan_icd_missing "Vulkan loader is present but no ICD was found" "The loader cannot enumerate a device without an ICD" "Run: ternux repair" ;;
    LOADER_MISSING) _tnx_dr_add warn graphics vulkan_loader_missing "GPU device is visible but the Vulkan loader is missing" "" "Install the guest Vulkan loader" ;;
    DEVICE_ENUMERATION_FAILED) _tnx_dr_add warn graphics vulkan_enumeration_failed "Vulkan loader and ICD did not enumerate a hardware device" "" "Check: vulkaninfo --summary" ;;
    PROBE_UNAVAILABLE) _tnx_dr_add info graphics vulkan_probe_unavailable "Vulkan hardware was not checked because vulkaninfo is missing" "This is not a failed hardware enumeration" "Install Vulkan tools in the selected host or guest, then rerun: ternux doctor graphics" ;;
    *) _tnx_dr_add info graphics vulkan_not_detected "Vulkan hardware was not detected" ;;
  esac
  gpu="$(tnx_detect_gpu)"
  configured_backend="$(tnx_canonical_backend "$(tnx_distro_state_get "${_TNX_DISTRO:-$(tnx_distro)}" backend 2>/dev/null || tnx_state_get "backend")")"
  backend="$(tnx_detect_backend)"
  _DR_GPU="$gpu"; _DR_BACKEND_RECOMMENDED="$backend"; _DR_BACKEND_CONFIGURED="$configured_backend"; _DR_VULKAN="$vulkan"
  _tnx_dr_add ok graphics gpu "GPU: $gpu"
  _tnx_dr_add ok graphics backend_recommended "Recommended backend: $backend"
  if [ -n "$configured_backend" ]; then
    _tnx_dr_add ok graphics backend_configured "Configured: $configured_backend"
    current_backend="$configured_backend"
    if [ "$configured_backend" = auto ]; then
      current_backend="$(tnx_gpu_backend_auto "${_TNX_DISTRO:-$(tnx_distro)}")"
    fi
    if [ "$current_backend" != "$backend" ]; then
      _tnx_dr_add warn graphics backend_mismatch "Configured backend ($configured_backend${current_backend:+ → $current_backend}) differs from the recommended one ($backend)" "" "If unintended: ternux backend set auto && ternux repair"
    fi
  else
    _tnx_dr_add warn graphics backend_not_configured "GPU backend is not configured" "" "Run: ternux backend set auto && ternux repair"
  fi

  kgsl="${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}"
  if [ "$configured_backend" = zink ]; then
    if [ -e "$kgsl" ]; then _tnx_dr_add ok graphics kgsl "Adreno KGSL node visible ($kgsl)"
    else _tnx_dr_add warn graphics kgsl_missing "Zink is configured but $kgsl is not visible" "Zink/Turnip cannot reach the GPU without it" "ternux backend set virgl && ternux repair"; fi
    case "${_TNX_DR_GUEST["guest.turnip"]:-}" in
      managed) _tnx_dr_add ok graphics turnip "Turnip driver present (apt-safe layout)" ;;
      overlay) _tnx_dr_add ok graphics turnip "Turnip driver present (isolated Ternux Mesa overlay)" ;;
      distro) _tnx_dr_add ok graphics turnip "Turnip driver present (distro package layout)" ;;
      fragile) _tnx_dr_add warn graphics turnip_fragile "Turnip is on a dpkg-owned path" "A mesa upgrade will revert it (docs/GRAPHICS-PERSISTENCE.md)" "Run: ternux repair" ;;
      missing) _tnx_dr_add warn graphics turnip_missing "Turnip driver files missing" "" "Run: ternux repair" ;;
    esac
  fi

  if tnx_proot_container_installed "${_TNX_DISTRO:-$(tnx_distro)}"; then
    renderer="$(tnx_detect_renderer)"
    if [ -n "$renderer" ] && [ "$renderer" != "unknown" ]; then
      if tnx_renderer_is_software "$renderer"; then
        _tnx_dr_add warn graphics software_rendering "Renderer: $renderer" "Software rendering is much slower than the GPU path" "Reinstall GPU driver: ternux repair"
      else
        _tnx_dr_add ok graphics renderer "Renderer: $renderer"
      fi
      tnx_state_set "renderer" "$renderer"
    fi
  fi
  _DR_RENDERER="$renderer"

  distro="$(tnx_distro)"
  launcher_path="$(tnx_distro_state_dir "$distro")/launcher.sh"
  if [ -x "$launcher_path" ]; then _tnx_dr_add ok graphics launcher "Launcher exists for $distro"
  else _tnx_dr_add warn graphics launcher_missing "Launcher missing for $distro" "" "Run: tx repair"; fi

  current_backend="$configured_backend"
  if [ "$current_backend" = virgl ] || [ -z "$current_backend" ]; then
    if tnx_has_cmd virgl_test_server_android; then _tnx_dr_add ok graphics virgl "VirGL present"
    else _tnx_dr_add warn graphics virgl_missing "VirGL not installed" "" "pkg install virglrenderer-android"; fi
  fi
}

_tnx_dr_extensions() {
  local name p v art
  if ! tnx_debian_installed; then
    _tnx_dr_add info extensions extensions_absent "Extension checks skipped: Debian container is not installed"
    return 0
  fi
  if [ "${_TNX_DR_QUICK:-0}" = 1 ]; then
    _tnx_dr_add info extensions extensions_skipped "Extension checks skipped (--quick)"
    return 0
  fi
  if [ ${#_TNX_DR_GUEST[@]} -eq 0 ]; then
    _tnx_dr_add info extensions extensions_probe_unavailable "Extension checks need the Debian guest, which could not be queried"
    return 0
  fi
  for name in $TNX_DOCTOR_EXTENSIONS; do
    p="ext.$name"
    if [ "${_TNX_DR_GUEST["$p.present"]:-no}" != yes ]; then
      _tnx_dr_add info extensions "ext_$name" "$name: not installed" "" "ternux extension install $name"
      continue
    fi
    art="${_TNX_DR_GUEST["$p.artifact"]:-}"
    if [ -z "$art" ]; then
      _tnx_dr_add warn extensions "ext_${name}_manifest" "$name: build-manifest.json missing or unreadable" "The installation looks incomplete" "Inspect, then remove the exact directory and reinstall: ternux extension install $name"
      continue
    fi
    case "$name" in
      llama-vulkan|llama-htp-experimental|stable-diffusion)
        if [ "${_TNX_DR_GUEST["$p.binary"]:-}" = missing ]; then
          binary=llama-cli; [ "$name" = stable-diffusion ] && binary=sd-cli
          _tnx_dr_add warn extensions "ext_${name}_binary" "$name: bin/$binary missing" "" "Reinstall: ternux extension install $name"
        elif [ "${_TNX_DR_GUEST["$p.missing_libs"]:-0}" -gt 0 ] 2>/dev/null; then
          _tnx_dr_add warn extensions "ext_${name}_libs" "$name: ${_TNX_DR_GUEST["$p.missing_libs"]} shared librar(ies) not found" "" "In Debian: sudo apt install libgomp1 libvulkan1 libssl3t64 (HTP: libgbinder1 libglibutil1 libfastrpc1)"
        else
          v="${_TNX_DR_GUEST["$p.version"]:-}"
          _tnx_dr_add ok extensions "ext_$name" "$name: $art${v:+ — ${v%%$'\n'*}}"
        fi
        if [ "$name" = llama-htp-experimental ]; then
          if [ "${_TNX_DR_GUEST["$p.broker"]:-no}" = yes ]; then _tnx_dr_add ok extensions ext_htp_broker "HTP launcher and broker present (experimental)"
          else _tnx_dr_add warn extensions ext_htp_broker_missing "HTP launcher or broker missing" "" "Reinstall: ternux extension install llama-htp-experimental"; fi
        fi
        ;;
    esac
  done
}

tnx_cmd_doctor() {
  local strict=0 quick=0 arg c valid _TNX_DISTRO="" scope="" saw_category=0 distro selected_distro
  _TNX_DR_ROWS=(); _TNX_DR_FILTER=(); _TNX_DR_GUEST=(); _TNX_DR_QUICK=0
  _DR_GPU=""; _DR_BACKEND_RECOMMENDED=""; _DR_BACKEND_CONFIGURED=""; _DR_VULKAN=""; _DR_RENDERER=""
  for arg in "$@"; do
    case "$arg" in
      --strict) strict=1 ;;
      --quick) quick=1 ;;
      -*) tnx_fail "Unknown doctor option: $arg"; echo "Usage: ternux doctor [CATEGORY...] [--quick] [--strict] [--json]" >&2; return 2 ;;
      *)
        case "$arg" in
          gpu) _TNX_DR_FILTER+=(graphics); saw_category=1; continue ;;
        esac
        distro="$(tnx_distro_canonical "$arg")"
        if tnx_distro_known "$distro"; then
          [ -z "$scope" ] || [ "$scope" = "$distro" ] || { tnx_fail "Choose one guest per doctor run."; return 2; }
          scope="$distro"
          continue
        fi
        valid=0
        for c in $TNX_DOCTOR_CATEGORIES; do [ "$c" = "$arg" ] && valid=1; done
        if [ "$valid" -ne 1 ]; then
          tnx_fail "Unknown doctor category or guest: $arg (categories: system host guest graphics gpu extensions)"
          return 2
        fi
        _TNX_DR_FILTER+=("$arg")
        saw_category=1
        ;;
    esac
  done
  _TNX_DR_QUICK="$quick"
  # A guest name scopes both guest and GPU checks. Bare `doctor NAME` is a
  # useful per-guest diagnostic; add explicit categories to narrow it further.
  if [ -n "$scope" ]; then
    _TNX_DISTRO="$scope"
    TERNUX_DISTRO="$scope"
    export TERNUX_DISTRO
    if [ "$saw_category" -eq 0 ]; then _TNX_DR_FILTER=(guest graphics); fi
  fi
  # Prefer the active installed guest over an old saved install choice so
  # diagnostics inspect the desktop that is actually running.
  if [ -n "${TERNUX_DISTRO:-}" ]; then
    local requested_distro
    requested_distro="$(tnx_distro_canonical "$TERNUX_DISTRO")"
    if tnx_distro_known "$requested_distro"; then
      _TNX_DISTRO="$requested_distro"
    else
      _TNX_DISTRO="$(tnx_verify_select_distro 2>/dev/null || true)"
    fi
  else
    _TNX_DISTRO="$(tnx_verify_select_distro 2>/dev/null || true)"
  fi
  selected_distro="${_TNX_DISTRO:-$(tnx_distro)}"

  tnx_step "Running diagnostics..."
  tnx_require_termux

  if _tnx_dr_want guest && [ "$quick" -eq 0 ]; then
    local -a diagnostic_guests=()
    if [ -n "$scope" ]; then
      diagnostic_guests=("$scope")
    else
      while IFS= read -r distro; do [ -n "$distro" ] && diagnostic_guests+=("$distro"); done \
        < <(tnx_distro_installed_managed_list)
      if [ "${#diagnostic_guests[@]}" -eq 0 ] && tnx_proot_container_installed "$selected_distro"; then
        diagnostic_guests=("$selected_distro")
      fi
    fi
    _TNX_DR_GUEST_COUNT="${#diagnostic_guests[@]}"
    if [ "${#diagnostic_guests[@]}" -eq 0 ]; then
      _tnx_dr_add info guest no_managed_guests "No installed managed guests were found"
    else
      for distro in "${diagnostic_guests[@]}"; do
        _TNX_DR_GUEST=()
        _tnx_dr_collect_guest "$distro" || true
        _tnx_dr_guest "$distro"
      done
    fi
    unset _TNX_DISTRO
    export TERNUX_DISTRO="$selected_distro"
  elif _tnx_dr_want guest; then
    _tnx_dr_add info guest guest_skipped "Guest checks skipped (--quick)"
  fi
  _tnx_dr_want system && _tnx_dr_system
  _tnx_dr_want host && _tnx_dr_host
  _tnx_dr_want graphics && _tnx_dr_graphics
  if _tnx_dr_want extensions; then
    if [ "$quick" -eq 1 ]; then
      _tnx_dr_extensions
    elif tnx_debian_installed; then
      _TNX_DR_GUEST=()
      _tnx_dr_collect_guest debian || true
      _tnx_dr_extensions
    else
      _tnx_dr_extensions
    fi
  fi

  local status="ok" n_ok=0 n_warn=0 n_fail=0 n_info=0
  local -a issues=() actions=()
  local row st cat id title detail fix
  for row in "${_TNX_DR_ROWS[@]}"; do
    IFS="$_TNX_DR_US" read -r st cat id title detail fix <<< "$row"
    case "$st" in
      ok) n_ok=$((n_ok + 1)) ;;
      info) n_info=$((n_info + 1)) ;;
      warn) n_warn=$((n_warn + 1)); issues+=("$id"); actions+=("$fix"); [ "$status" = "ok" ] && status="warning" ;;
      fail) n_fail=$((n_fail + 1)); issues+=("$id"); actions+=("$fix"); status="error" ;;
    esac
  done

  local rc=0
  if [ "$strict" -eq 1 ]; then
    case "$status" in warning) rc=1 ;; error) rc=2 ;; esac
  fi

  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    local checks_json="" first=1
    for row in "${_TNX_DR_ROWS[@]}"; do
      IFS="$_TNX_DR_US" read -r st cat id title detail fix <<< "$row"
      [ "$first" -eq 0 ] && checks_json+=","
      first=0
      checks_json+="{\"id\":\"$(_tnx_dr_jesc "$id")\",\"category\":\"$cat\",\"status\":\"$st\",\"title\":\"$(_tnx_dr_jesc "$title")\",\"detail\":\"$(_tnx_dr_jesc "$detail")\",\"fix\":\"$(_tnx_dr_jesc "$fix")\"}"
    done
    tnx_json_init
    tnx_json_add "command" "doctor"
    tnx_json_add "status" "$status"
    tnx_json_add "timestamp" "$(__tnx_ts)"
    tnx_json_add "version" "$TERNUX_VERSION"
    tnx_json_add "android_version" "$(tnx_detect_android_version)"
    tnx_json_add "architecture" "$(tnx_detect_arch)"
    tnx_json_add "gpu" "$_DR_GPU"
    tnx_json_add "backend" "${_DR_BACKEND_CONFIGURED:-$_DR_BACKEND_RECOMMENDED}"
    tnx_json_add "renderer" "${_DR_RENDERER:-unknown}"
    tnx_json_add "vulkan" "$_DR_VULKAN"
    tnx_json_add_raw "schema_version" "2"
    tnx_json_add_raw "summary" "{\"ok\":$n_ok,\"warn\":$n_warn,\"fail\":$n_fail,\"info\":$n_info}"
    tnx_json_add_raw "checks" "[$checks_json]"
    tnx_json_add_array "issues" "${issues[@]}"
    tnx_json_add_array "recommended_actions" "${actions[@]}"
    tnx_json_end
    return "$rc"
  fi

  # --- Human output ---
  local last_cat=""
  for row in "${_TNX_DR_ROWS[@]}"; do
    IFS="$_TNX_DR_US" read -r st cat id title detail fix <<< "$row"
    if [ "$cat" != "$last_cat" ]; then
      tnx_header "$(printf '%s' "$cat" | sed 's/./\U&/')"
      last_cat="$cat"
    fi
    case "$st" in
      ok) tnx_ok "$title" ;;
      warn) tnx_warn "$title" ;;
      fail) tnx_fail "$title" ;;
      info) tnx_info "$title" ;;
    esac
    if [ "$st" = warn ] || [ "$st" = fail ] || [ "$st" = info ]; then
      [ -n "$detail" ] && [ "${TERNUX_QUIET:-0}" != "1" ] && tnx_print_field 'Detail:' "$detail" "$TNX_CD"
      [ -n "$fix" ] && [ "${TERNUX_QUIET:-0}" != "1" ] && tnx_print_field 'Action:' "$fix" "$TNX_CD"
    fi
  done
  echo ""

  tnx_header "Diagnostic Summary"
  tnx_print_field 'Status:' "$status · ok $n_ok · warn $n_warn · fail $n_fail · info $n_info" "$TNX_CY"
  if [ ${#issues[@]} -eq 0 ]; then
    printf "  ${TNX_CG}✓ All checks passed${TNX_C0}\n"
    tnx_info "Your installation looks healthy."
  else
    tnx_print_field 'Issues:' "${#issues[@]}" "$TNX_CY"
    printf '\n'
    local i
    for ((i=0; i<${#issues[@]}; i++)); do
      tnx_print_field 'Issue:' "${issues[$i]}" "$TNX_CR"
      [ -n "${actions[$i]}" ] && tnx_print_field 'Action:' "${actions[$i]}" "$TNX_CD"
    done
  fi
  echo ""
  return "$rc"
}

# ---------------------------------------------------------------------------
# tnx_cmd_verify — installation completeness check
# ---------------------------------------------------------------------------
tnx_verify_select_distro() {
  local requested="${1:-}" active="" selected="" candidate
  if [ -n "$requested" ]; then
    selected="$(tnx_distro_canonical "$requested")"
    tnx_distro_known "$selected" || return 2
    printf '%s' "$selected"
    return 0
  fi

  # Multi-guest installs need verification to follow the currently selected
  # desktop when an older saved install choice points at an incomplete guest.
  active="$(cat "$TERNUX_STATE_DIR/session/distro" 2>/dev/null || true)"
  if [ -n "$active" ] && tnx_distro_known "$active" && tnx_proot_container_installed "$active"; then
    printf '%s' "$active"
    return 0
  fi

  selected="$(tnx_distro)"
  if tnx_distro_known "$selected" && tnx_proot_container_installed "$selected"; then
    printf '%s' "$selected"
    return 0
  fi
  if tnx_proot_container_installed debian; then
    printf debian
    return 0
  fi
  for candidate in $TERNUX_DISTRO_KNOWN; do
    if tnx_proot_container_installed "$candidate"; then
      printf '%s' "$candidate"
      return 0
    fi
  done
  printf '%s' "${selected:-debian}"
}

tnx_cmd_verify() {
  tnx_step "Verifying installation..."
  [ "$#" -le 1 ] || { tnx_fail "Usage: ternux verify [DISTRO] [--json]"; return 2; }

  # Verification is safe to run anywhere: outside Termux the normal checks
  # report missing components instead of replacing structured output with a
  # fatal environment error.
  local rc=0
  local -a checks=()
  clear_line() { printf "\r\033[K"; }

  # Check binaries
  for b in termux-x11 proot-distro pulseaudio setsid; do
    if tnx_has_cmd "$b"; then
      checks+=("${b}:installed")
      [ "${TERNUX_JSON:-0}" != "1" ] && tnx_ok "$b found"
    else
      checks+=("${b}:missing")
      [ "${TERNUX_JSON:-0}" != "1" ] && tnx_fail "$b missing"
      rc=1
    fi
  done

  # Selected guest and its generated launcher
  local distro launcher backend guest_installed=0
  local TERNUX_DISTRO="" _TNX_DISTRO=""
  distro="$(tnx_verify_select_distro "${1:-}")" || {
    tnx_fail "Unknown guest profile '$1'. Run 'tx distro list' to see supported names."
    return 2
  }
  TERNUX_DISTRO="$distro"
  _TNX_DISTRO="$distro"
  launcher="$(tnx_distro_state_dir "$distro")/launcher.sh"
  if [ -x "$launcher" ]; then
    checks+=("launcher:present")
    [ "${TERNUX_JSON:-0}" != "1" ] && tnx_ok "${distro} launcher executable"
  else
    checks+=("launcher:missing"); rc=1
    [ "${TERNUX_JSON:-0}" != "1" ] && tnx_fail "${distro} launcher missing"
  fi

  if tnx_proot_container_installed "$distro"; then
    guest_installed=1
    checks+=("${distro}:installed")
    if tnx_guest_login --user "$(tnx_distro_user "$distro")" -- bash -c 'command -v startxfce4 >/dev/null && command -v pactl >/dev/null && { grep -Fqx "$(id -un) ALL=(ALL:ALL) ALL" /etc/sudoers.d/ternux || grep -Fqx "$(id -un) ALL=(ALL:ALL) NOPASSWD: ALL" /etc/sudoers.d/ternux; }' 2>/dev/null; then
      checks+=("${distro}_services:ok")
      [ "${TERNUX_JSON:-0}" != "1" ] && tnx_ok "${distro} desktop services verified"
    else
      checks+=("${distro}_services:failed"); rc=1
      [ "${TERNUX_JSON:-0}" != "1" ] && tnx_fail "${distro} desktop services or sudo configuration are incomplete"
    fi
  else
    checks+=("${distro}:not_installed"); rc=1
    [ "${TERNUX_JSON:-0}" != "1" ] && tnx_warn "${distro} not installed"
  fi

  # Check the backend recorded for this guest. Distro-specific GPU payloads
  # use either Debian's apt-safe Turnip copy, an isolated exact-match Mesa
  # overlay, or the guest's native package stack.
  backend="$(tnx_canonical_backend "$(tnx_distro_state_get "$distro" backend 2>/dev/null || tnx_state_get "backend")")"
  if [ "$backend" = "auto" ]; then
    backend="$(tnx_gpu_backend_auto "$distro")"
  fi
  if [ "$backend" = "zink" ]; then
    local turnip_layout="missing" asset_kind=""
    asset_kind="$(tnx_state_get "freedreno_asset_kind" 2>/dev/null || true)"
    if [ "$guest_installed" -eq 1 ]; then
      turnip_layout="$(tnx_guest_login -- bash -c '
        overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"
        overlay_libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"
        if [ -n "$overlay" ] && [ "${overlay#/usr/local/lib/ternux/}" != "$overlay" ] &&
           [ "${overlay_libdir#"$overlay"/}" != "$overlay_libdir" ] &&
           [ -f "$overlay_libdir/libvulkan_freedreno.so" ] &&
           [ -f "$overlay_libdir/dri/zink_dri.so" ] &&
           [ -f "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" ] &&
           python3 -m json.tool "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" >/dev/null 2>&1 &&
           grep -F "$overlay_libdir/libvulkan_freedreno.so" "$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json" >/dev/null; then
          echo overlay
        elif [ -f /usr/local/lib/aarch64-linux-gnu/libvulkan_freedreno.so ] &&
           [ -f /usr/local/share/vulkan/icd.d/ternux_freedreno_icd.json ] &&
           [ -f /usr/local/share/doc/ternux/mesa-27.0.0-devel-20261025/README.md ]; then
          echo managed
        elif find /usr -name zink_dri.so -print -quit 2>/dev/null | grep -q . &&
             find /usr -name "libvulkan_freedreno.so*" -print -quit 2>/dev/null | grep -q . &&
             find /usr -path "*/vulkan/icd.d/freedreno_icd*.json" -print -quit 2>/dev/null | grep -q .; then
          echo distro
        else
          echo missing
        fi' 2>/dev/null)"
    fi
    case "$turnip_layout" in
      managed|overlay|distro)
        checks+=("turnip:present")
        [ "${TERNUX_JSON:-0}" != "1" ] && tnx_ok "Turnip driver present (${turnip_layout} Mesa layout)"
        ;;
      *)
        checks+=("turnip:missing"); rc=1
        [ "${TERNUX_JSON:-0}" != "1" ] && tnx_warn "Turnip files missing for ${distro}"
        ;;
    esac
  elif [ "$backend" = "virgl" ]; then
    if tnx_has_cmd virgl_test_server_android; then
      checks+=("virgl:present")
    else
      checks+=("virgl:missing"); rc=1
      [ "${TERNUX_JSON:-0}" != "1" ] && tnx_warn "VirGL host renderer missing"
    fi
  else
    checks+=("backend:not_configured"); rc=1
    [ "${TERNUX_JSON:-0}" != "1" ] && tnx_warn "GPU backend is not configured"
  fi

  # JSON output
  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    local all_checks=""
    for c in "${checks[@]}"; do
      [ -n "$all_checks" ] && all_checks+=","
      all_checks+="$c"
    done
    tnx_json_object "verify" "$([ $rc -eq 0 ] && echo "passed" || echo "failed")" \
      "android_version" "$(tnx_detect_android_version)" \
      "gpu" "$(tnx_detect_gpu)" \
      "checks" "$all_checks"
    return "$rc"
  fi

  echo ""
  [ "$rc" -eq 0 ] && tnx_ok "Verification passed." || tnx_warn "Verification found issues. Run 'ternux doctor' for details."
  return "$rc"
}
