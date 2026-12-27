# =============================================================================
#  ternux — repair (auto-fix common issues)
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

# shellcheck source=lib/core.sh
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"
# shellcheck source=lib/detect.sh
. "$(dirname "${BASH_SOURCE[0]}")/detect.sh"
# Reuse the same validated GPU and launcher implementations as installation.
# shellcheck source=lib/phases.sh
. "$(dirname "${BASH_SOURCE[0]}")/phases.sh"

# Helpers set this to 1 only when they actually change the installation.
_TNX_REPAIR_CHANGED=0

# Kept as a helper so the hardware boundary can be isolated in tests without
# creating anything under /dev.
_tnx_repair_kgsl_available() { [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; }

# ---------------------------------------------------------------------------
# tnx_cmd_repair
# ---------------------------------------------------------------------------
tnx_cmd_repair() {
  tnx_step "Running repairs..."
  tnx_require_termux
  local rc=0
  local -a repairs_done=()

  # Package managers and driver phases print their own progress. In JSON mode
  # stdout must hold exactly one document, so that output goes to stderr.
  if [ "${TERNUX_JSON:-0}" = 1 ]; then _tnx_repair_run_all >&2; else _tnx_repair_run_all; fi

  [ "${TERNUX_JSON:-0}" != "1" ] && echo ""

  mkdir -p "$TERNUX_STATE_DIR"
  local r
  for r in "${repairs_done[@]}"; do
    echo "$(__tnx_ts) $r" >> "$TERNUX_STATE_DIR/repairs"
  done

  [ "${TERNUX_JSON:-0}" = "1" ] && {
    tnx_json_object "repair" "$([ $rc -eq 0 ] && echo "ok" || echo "partial")" \
      "repairs_performed" "$(IFS=,; echo "${repairs_done[*]}")"
    return "$rc"
  }

  tnx_header "Repair Summary"
  if [ ${#repairs_done[@]} -eq 0 ]; then
    [ "$rc" -eq 0 ] && tnx_ok "No repairs needed." || tnx_warn "No repair completed; review the errors above."
  else
    tnx_ok "${#repairs_done[@]} repair(s) performed:"
    for r in "${repairs_done[@]}"; do
      printf "  ${TNX_CG}✓${TNX_C0}  ${TNX_CD}%s${TNX_C0}\n" "$r"
    done
    echo ""
    tnx_info "Run 'ternux doctor' and verify the renderer after restarting the desktop."
  fi
  return "$rc"
}

# Runs every repair step, setting the caller's `rc` and `repairs_done`.
_tnx_repair_run_all() {
  # Each helper reports success even when its component is already healthy.
  # The changed flag keeps the summary from calling a health check a repair.
  tnx_header "1/7  curl/OpenSSL"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_curl || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("curl_fixed")

  tnx_header "2/7  Termux:X11"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_x11 || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("x11_fixed")

  tnx_header "3/7  GPU backend"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_backend || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("backend_applied")

  tnx_header "4/7  Launcher"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_launcher || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("launcher_regenerated")

  tnx_header "5/7  Mesa cache"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_mesa_cache || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("cache_cleared")

  tnx_header "6/7  PulseAudio"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_pulseaudio || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("pulseaudio_fixed")

  tnx_header "7/7  Sudo policy"
  _TNX_REPAIR_CHANGED=0
  _tnx_repair_sudo || rc=1
  [ "$_TNX_REPAIR_CHANGED" = "1" ] && repairs_done+=("sudo_policy_repaired")
}

_tnx_repair_curl() {
  local DPKG_FORCE="-o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef"
  if tnx_has_cmd curl && curl --version >/dev/null 2>&1; then
    tnx_ok "curl working"
    return 0
  fi

  tnx_warn "curl is missing or cannot start; repairing Termux package/library state with apt-get full-upgrade..."
  if ! tnx_termux_apt_get update -y $DPKG_FORCE; then
    tnx_fail "Could not refresh Termux package indexes with apt-get. Check the configured Termux mirror and retry."
    return 1
  fi
  if ! tnx_termux_apt_get full-upgrade -y $DPKG_FORCE; then
    tnx_warn "Termux full-upgrade was interrupted; configuring pending packages and retrying once."
    LD_LIBRARY_PATH= dpkg --configure -a --force-confold --force-confdef || true
    tnx_termux_apt_get update -y $DPKG_FORCE && tnx_termux_apt_get full-upgrade -y $DPKG_FORCE || {
      tnx_fail "Could not complete Termux package recovery with apt-get full-upgrade."
      return 1
    }
  fi

  if ! tnx_has_cmd curl; then
    tnx_termux_apt_get install -y $DPKG_FORCE curl || {
      tnx_fail "Termux package recovery finished, but curl could not be installed."
      return 1
    }
  fi
  if ! curl --version >/dev/null 2>&1; then
    # Reinstall the tightly-coupled downloader and TLS runtime from the same
    # refreshed index if a full upgrade alone did not restore the executable.
    tnx_termux_apt_get install -y --reinstall $DPKG_FORCE curl libcurl openssl openssl-tool || true
  fi
  if curl --version >/dev/null 2>&1; then
    _TNX_REPAIR_CHANGED=1
    tnx_ok "curl repaired and verified"
    return 0
  fi

  tnx_fail "curl still cannot start after Termux package recovery; run 'apt update && apt full-upgrade' and inspect the package output."
  return 1
}

_tnx_repair_x11() {
  tnx_has_cmd termux-x11 && { tnx_ok "termux-x11 installed"; return 0; }
  tnx_warn "Installing Termux:X11 package..."
  tnx_termux_pkg install -y x11-repo 2>/dev/null || true
  tnx_termux_pkg install -y termux-x11-nightly 2>/dev/null || tnx_termux_pkg install -y termux-x11 2>/dev/null || true
  if tnx_has_cmd termux-x11; then
    _TNX_REPAIR_CHANGED=1
    tnx_ok "termux-x11 installed"
    return 0
  fi
  tnx_fail "Could not install termux-x11-nightly or termux-x11"
  return 1
}

_tnx_repair_backend() {
  local backend user_name locale launcher_ok=0 driver_ok=0 launcher
  backend="$(tnx_state_get "backend")"
  [ -z "$backend" ] && backend="$(tnx_detect_backend)"
  [ "$backend" = "zink-turnip" ] && backend="zink"

  case "$backend" in
    zink)
      _tnx_repair_kgsl_available || { tnx_fail "Zink/Turnip requires /dev/kgsl-3d0."; return 1; }
      local expected_driver_sha="" expected_icd_sha="" current_driver_sha="" current_icd_sha=""
      expected_driver_sha="$(tnx_state_get "freedreno_driver_sha")"
      expected_icd_sha="$(tnx_state_get "freedreno_icd_sha")"
      if tnx_has_cmd proot-distro; then
        current_driver_sha="$(tnx_guest_login -- bash -c 'overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"; libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"; if [ -n "$overlay" ] && [ "${libdir#"$overlay"/}" != "$libdir" ]; then sha256sum "$libdir/libvulkan_freedreno.so" 2>/dev/null; else for f in /usr/local/lib/aarch64-linux-gnu/libvulkan_freedreno.so /usr/lib/aarch64-linux-gnu/libvulkan_freedreno.so; do [ -f "$f" ] && { sha256sum "$f"; break; }; done; fi' 2>/dev/null | awk '{print $1}')"
        current_icd_sha="$(tnx_guest_login -- bash -c 'overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"; libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"; if [ -n "$overlay" ] && [ "${libdir#"$overlay"/}" != "$libdir" ]; then f="$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json"; driver="$libdir/libvulkan_freedreno.so"; python3 -m json.tool "$f" >/dev/null 2>&1 && grep -F "$driver" "$f" >/dev/null && sha256sum "$f" 2>/dev/null; else for f in /usr/local/share/vulkan/icd.d/ternux_freedreno_icd.json /usr/share/vulkan/icd.d/freedreno_icd.aarch64.json; do [ -f "$f" ] && { sha256sum "$f"; break; }; done; fi' 2>/dev/null | awk '{print $1}')"
      fi
      if [ -n "$expected_driver_sha" ] && [ -n "$expected_icd_sha" ] && \
         [ "$current_driver_sha" = "$expected_driver_sha" ] && \
         [ "$current_icd_sha" = "$expected_icd_sha" ]; then
        driver_ok=1
      fi
      if [ "$driver_ok" -eq 0 ]; then
        tnx_warn "Turnip files are missing or incomplete — reinstalling the validated targets..."
        tnx_phase_gpu zink || return 1
        _TNX_REPAIR_CHANGED=1
      fi
      ;;
    virgl)
      if ! tnx_has_cmd virgl_test_server_android; then
        tnx_warn "Installing the VirGL host renderer..."
        tnx_termux_pkg install -y virglrenderer-android 2>/dev/null || {
          tnx_fail "Could not install virglrenderer-android"
          return 1
        }
        _TNX_REPAIR_CHANGED=1
      fi
      ;;
    *)
      tnx_fail "Stored backend '$backend' is invalid. Run: ternux backend set auto"
      return 1
      ;;
  esac

  user_name="$(tnx_state_get "user")"
  locale="$(tnx_state_get "locale")"
  user_name="${user_name:-ternux}"
  locale="${locale:-C.UTF-8}"
  launcher="$(tnx_distro_state_dir "$(tnx_distro)")/launcher.sh"

  if [ -f "$launcher" ] && bash -n "$launcher" 2>/dev/null && \
     grep -q -- "--user $user_name" "$launcher"; then
    case "$backend" in
      zink) grep -q "MESA_LOADER_DRIVER_OVERRIDE=zink" "$launcher" && launcher_ok=1 ;;
      virgl) grep -q "GALLIUM_DRIVER=virpipe" "$launcher" && launcher_ok=1 ;;
    esac
  fi

  if [ "$launcher_ok" -eq 0 ]; then
    tnx_warn "Regenerating launcher for backend '$backend'..."
    tnx_phase_launcher "$user_name" "$backend" "$locale" || return 1
    _TNX_REPAIR_CHANGED=1
  fi

  tnx_state_set "backend" "$backend"
  tnx_ok "Backend applied: $backend"
  return 0
}

_tnx_repair_launcher() {
  local backend user_name locale launcher
  backend="$(tnx_state_get "backend")"
  user_name="$(tnx_state_get "user")"
  locale="$(tnx_state_get "locale")"
  launcher="$(tnx_distro_state_dir "$(tnx_distro)")/launcher.sh"
  [ -x "$launcher" ] && bash -n "$launcher" 2>/dev/null &&
    grep -q '^# TERNUX_DESKTOP_LAUNCHER=23$' "$launcher" &&
    grep -q '^PULSE_PORT=""$' "$launcher" && { tnx_ok "Launcher OK: $launcher"; return 0; }
  backend="${backend:-$(tnx_detect_backend)}"
  [ "$backend" = "zink-turnip" ] && backend="zink"
  user_name="${user_name:-ternux}"
  locale="${locale:-C.UTF-8}"

  tnx_warn "Launcher missing, outdated or broken — regenerating..."
  tnx_phase_launcher "$user_name" "$backend" "$locale" || return 1
  _TNX_REPAIR_CHANGED=1
  return 0
}

_tnx_repair_sudo() {
  local distro user_name result
  distro="$(tnx_distro)"
  user_name="$(tnx_distro_user "$distro")"
  tnx_proot_container_installed "$distro" || { tnx_info "No installed managed guest; sudo repair skipped."; return 0; }
  local mode; mode="$(tnx_password_mode)"
  result="$(tnx_guest_login --user root -- sh -s -- "$user_name" "$mode" 2>&1 <<'TNX_SUDO_REPAIR'
set -eu
user="$1"
mode="${2:-required}"
if [ "$mode" = none ]; then
  # No-password installs intentionally have an empty/locked password; the
  # NOPASSWD rule below is the whole policy. Repair must not force a
  # password-required rule (or demand a password) on them.
  rule="$user ALL=(ALL:ALL) NOPASSWD: ALL"
else
  shadow_hash="$(awk -F: -v name="$user" '$1 == name { print $2; exit }' /etc/shadow)"
  case "$shadow_hash" in
    ""|"!"|"!!"|"*"|\!*) echo PASSWORD_MISSING; exit 3 ;;
  esac
  rule="$user ALL=(ALL:ALL) ALL"
fi
file=/etc/sudoers.d/ternux
changed=0
install -d -m 0750 /etc/sudoers.d
if [ -f /etc/sudoers.d/README ] && [ ! -L /etc/sudoers.d/README ]; then
  readme_mode="$(stat -c %a /etc/sudoers.d/README)"
  readme_owner="$(stat -c %u /etc/sudoers.d/README)"
  if [ "$readme_mode" != 440 ] || [ "$readme_owner" != 0 ]; then
    chown root:root /etc/sudoers.d/README
    chmod 0440 /etc/sudoers.d/README
    changed=1
  fi
fi
if [ -r "$file" ] && grep -Fqx -- "$rule" "$file" && { [ "$mode" = none ] || ! grep -Fq 'NOPASSWD:' "$file"; }; then
  if [ "$changed" -eq 1 ]; then echo SUDO_POLICY_REPAIRED; else echo SUDO_POLICY_OK; fi
  exit 0
fi
tmp="$(mktemp /etc/sudoers.d/.ternux.XXXXXX)"
trap 'rm -f "$tmp"' EXIT
printf '%s\n' "$rule" > "$tmp"
chmod 0440 "$tmp"
chown root:root "$tmp"
visudo -cf "$tmp" >/dev/null
mv -f "$tmp" "$file"
visudo -c >/dev/null
echo SUDO_POLICY_REPAIRED
TNX_SUDO_REPAIR
)" || {
    case "$result" in
      *PASSWORD_MISSING*) tnx_fail "Guest user '$user_name' has no usable password. Set it with: tx password sudo" ;;
      *) tnx_fail "Could not inspect or repair the sudo policy for '$user_name': $result" ;;
    esac
    return 1
  }
  case "$result" in
    *SUDO_POLICY_REPAIRED*) tnx_ok "Sudo policy repaired for '$user_name'."; _TNX_REPAIR_CHANGED=1 ;;
    *SUDO_POLICY_OK*)
      if [ "$mode" = none ]; then tnx_ok "Passwordless sudo is configured for '$user_name'."
      else tnx_ok "Password-required sudo is configured for '$user_name'."; fi ;;
    *) tnx_fail "Sudo repair returned an unexpected response."; return 1 ;;
  esac
}

_tnx_repair_mesa_cache() {
  local out=""
  if tnx_has_cmd proot-distro; then
    out="$(tnx_guest_login --user "$(tnx_distro_user)" -- bash -c '
      cleared=0
      for cache in ~/.cache/mesa ~/.cache/mesa_shader_cache ~/.cache/mesa_shader_cache_db ~/.cache/mesa_shader_cache_sf; do
        if [ -d "$cache" ] && [ -n "$(ls -A "$cache" 2>/dev/null)" ]; then
          rm -rf -- "$cache" 2>/dev/null && cleared=1
        fi
      done
      [ "$cleared" -eq 1 ] && echo CLEARED
    ' 2>/dev/null || true)"
  fi
  if printf '%s' "$out" | grep -q "CLEARED"; then
    _TNX_REPAIR_CHANGED=1
    tnx_ok "Mesa cache cleared"
  else
    tnx_ok "No stale cache"
  fi
  return 0
}

_tnx_repair_pulseaudio() {
  local pa_conf="${PREFIX:-/data/data/com.termux/files/usr}/etc/pulse/default.pa"
  [ ! -f "$pa_conf" ] && { tnx_warn "PulseAudio config not found"; return 1; }
  _tnx_configure_pulse_bridge "$pa_conf" || return 1
  if [ "$_TNX_PULSE_CHANGED" = "1" ]; then
    _TNX_REPAIR_CHANGED=1
    tnx_ok "PulseAudio bridge repaired and bound to loopback"
  else
    tnx_ok "PulseAudio bridge configured"
  fi
  return 0
}
