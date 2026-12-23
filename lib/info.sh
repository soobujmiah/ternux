# =============================================================================
#  ternux — system information command (machine-readable output supported)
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
# tnx_cmd_info — structured device + software summary
# ---------------------------------------------------------------------------
tnx_cmd_info() {
  if ! tnx_is_termux && [ "${TERNUX_JSON:-0}" != "1" ]; then
    tnx_warn "Not running in Termux — limited information."
  fi

  local android_ver android_sdk arch model manufacturer ram ram_available storage termux_ver gpu vulkan vulkan_state graphics_state backend phantom renderer cpu_cores load
  local api_app api_pkg boot_app styling_app x11_pkg

  android_ver="$(tnx_detect_android_version)"
  android_sdk="$(tnx_detect_android_sdk)"
  arch="$(tnx_detect_arch)"
  model="$(tnx_detect_model)"
  manufacturer="$(tnx_detect_manufacturer)"
  ram="$(tnx_detect_ram_gb)"
  ram_available="$(awk '/MemAvailable/{printf "%.1f", $2/1048576}' /proc/meminfo 2>/dev/null)"
  [ -n "$ram_available" ] || ram_available="unknown"
  # `nproc`/counting /proc/cpuinfo entries only reflects currently-online
  # cores; Android's power management routinely idles whole big.LITTLE
  # clusters, so either method can under-report a device's real core
  # count. /sys/devices/system/cpu/possible lists every core the kernel
  # knows about regardless of online state (e.g. "0-7" for 8 cores), so it
  # is tried first; nproc/cpuinfo remain the fallback when that file isn't
  # readable.
  cpu_cores="$(awk -F- '{n=0; split($0,parts,","); for (i in parts) {split(parts[i],r,"-"); n += (r[2]?r[2]:r[1]) - r[1] + 1}; print n}' /sys/devices/system/cpu/possible 2>/dev/null)"
  [[ "$cpu_cores" =~ ^[0-9]+$ ]] && [ "$cpu_cores" -gt 0 ] || cpu_cores="$(nproc 2>/dev/null || awk '/^processor[[:space:]]*:/ { n++ } END { if (n) print n }' /proc/cpuinfo 2>/dev/null)"
  [ -n "$cpu_cores" ] || cpu_cores="unavailable"
  load="$(awk '{print $1", "$2", "$3}' /proc/loadavg 2>/dev/null || true)"
  [ -n "$load" ] || load="unavailable (Android restricts /proc/loadavg)"
  storage="$(tnx_detect_storage_gb)"
  termux_ver="$(tnx_detect_termux_version)"
  gpu="$(tnx_detect_gpu)"
  vulkan_state="$(tnx_detect_vulkan_state)"
  vulkan="$(tnx_vulkan_legacy_status "$vulkan_state")"
  backend="$(tnx_canonical_backend "$(tnx_state_get "backend" || tnx_detect_backend)")"
  phantom="$(tnx_detect_phantom_killer)"
  renderer="$(tnx_detect_renderer)"
  graphics_state="$(tnx_detect_graphics_state "$vulkan_state" "$renderer")"

  tnx_detect_termux_api_app_installed && api_app=installed || api_app="not installed"
  tnx_has_cmd termux-camera-photo && api_pkg=installed || api_pkg="not installed"
  tnx_detect_termux_boot_app_installed && boot_app=installed || boot_app="not installed"
  tnx_detect_termux_styling_app_installed && styling_app=installed || styling_app="not installed"
  tnx_has_cmd termux-x11 && x11_pkg=installed || x11_pkg="not installed"

  # JSON output
  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    tnx_json_object "info" "ok" \
      "android_version" "$android_ver" \
      "android_sdk" "$android_sdk" \
      "architecture" "$arch" \
      "model" "$model" \
      "manufacturer" "$manufacturer" \
      "ram_gb" "$ram" \
      "ram_available_gb" "$ram_available" \
      "cpu_cores" "$cpu_cores" \
      "load_average" "$load" \
      "storage_gb" "${storage}" \
      "termux_version" "$termux_ver" \
      "gpu" "$gpu" \
      "vulkan" "$vulkan" \
      "vulkan_state" "$vulkan_state" \
      "graphics_state" "$graphics_state" \
      "backend" "$backend" \
      "renderer" "${renderer:-unknown}" \
      "phantom_process_killer" "$phantom" \
      "termux_api_app" "$api_app" \
      "termux_api_package" "$api_pkg" \
      "termux_boot_app" "$boot_app" \
      "termux_styling_app" "$styling_app" \
      "termux_x11_package" "$x11_pkg"
    return 0
  fi

  tnx_header "Ternux System Information"
  printf "  ${TNX_CC}Device and host${TNX_C0}\n"
  tnx_print_field 'Ternux:' "v${TERNUX_VERSION}"
  tnx_print_field 'Android:' "$android_ver (SDK $android_sdk)"
  tnx_print_field 'Device:' "$manufacturer $model · $cpu_cores CPU cores"
  tnx_print_field 'Architecture:' "$arch"
  tnx_print_field 'Termux:' "$termux_ver"
  printf "  ${TNX_CC}Resources${TNX_C0}\n"
  tnx_print_field 'Memory:' "$ram GB total · $ram_available GB available"
  tnx_print_field 'Storage:' "$storage GB free"
  tnx_print_field 'Load average:' "$load"
  printf "  ${TNX_CC}Graphics${TNX_C0}\n"
  tnx_print_field 'GPU:' "$gpu"
  tnx_print_field 'Vulkan:' "$vulkan"
  tnx_print_field 'Vulkan state:' "$vulkan_state"
  tnx_print_field 'Graphics state:' "$graphics_state"
  tnx_print_field 'Backend:' "$backend"
  tnx_print_field 'Renderer:' "${renderer:-unknown}"
  tnx_print_field 'Phantom process killer:' "$phantom"
  printf "  ${TNX_CC}Companions${TNX_C0}\n"
  tnx_print_field 'Termux:API app:' "$api_app"
  tnx_print_field 'Termux:API package:' "$api_pkg"
  tnx_print_field 'Termux:Boot app:' "$boot_app"
  tnx_print_field 'Termux:Styling app:' "$styling_app"
  tnx_print_field 'Termux:X11 package:' "$x11_pkg"
  echo ""
}
