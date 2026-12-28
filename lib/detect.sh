# =============================================================================
#  ternux — device detection and profiling library
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

# shellcheck source=lib/core.sh
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"

# ---------------------------------------------------------------------------
# Device profile — a comprehensive hardware/software snapshot
# ---------------------------------------------------------------------------
tnx_detect_android_version() {
  getprop ro.build.version.release 2>/dev/null || echo "unknown"
}

tnx_detect_android_sdk() {
  getprop ro.build.version.sdk 2>/dev/null || echo 0
}

tnx_detect_arch() {
  uname -m 2>/dev/null || echo "unknown"
}

tnx_detect_timezone() {
  local zone
  zone="$(getprop persist.sys.timezone 2>/dev/null)"
  printf '%s\n' "${zone:-UTC}"
}

tnx_detect_model() {
  getprop ro.product.model 2>/dev/null || echo "unknown"
}

tnx_detect_manufacturer() {
  getprop ro.product.manufacturer 2>/dev/null || echo "unknown"
}

tnx_detect_ram_gb() {
  awk '/MemTotal/{printf "%d", ($2/1048576)+0.5}' /proc/meminfo 2>/dev/null || echo "?"
}

tnx_detect_storage_gb() {
  local path="${1:-$HOME}"
  df -Pk "$path" 2>/dev/null | awk 'NR==2{print int($4/1024/1024)}' || echo "?"
}

tnx_detect_termux_version() {
  local version="${TERMUX_APP__APP_VERSION_NAME:-${TERMUX_VERSION:-}}"
  [ -n "$version" ] && { echo "$version"; return 0; }

  version="$(dpkg-query -W -f='${Version}' com.termux 2>/dev/null || true)"
  [ -n "$version" ] && { echo "$version"; return 0; }

  version="$(tnx_termux_apt_cache policy com.termux 2>/dev/null | awk '/Installed:/ {print $2; exit}')"
  [ -n "$version" ] && echo "$version" || echo "unknown"
}

# ---------------------------------------------------------------------------
# Companion apps (Termux:API, Termux:Boot, Termux:Styling, ...).
#
# These apps share Termux's own user ID (android:sharedUserId="com.termux"), so
# Android shows their data directories to Termux. That is proof of an installed
# app, needs no process, and does not depend on Android's package service.
# Otherwise one listing answers for all of them. It names this Android user: a
# listing for all users is refused to an app. An app counts as missing only when
# the same listing does show Termux itself; no answer is "unknown", never
# "not installed".
# ---------------------------------------------------------------------------
_tnx_android_query() {
  if tnx_has_cmd timeout; then timeout 5 "$@"; else "$@"; fi </dev/null 2>/dev/null
}

# A caller that asks for several apps calls this first, so that the answer is
# kept: a state read in $( ) cannot leave it behind.
tnx_android_app_listing_load() {
  local tool user listing
  [ -z "${_TNX_ANDROID_APP_LISTED:-}" ] || return 0
  _TNX_ANDROID_APP_LISTED=1 _TNX_ANDROID_APP_LISTING=""
  user="$(id -u 2>/dev/null)"
  [[ "$user" =~ ^[0-9]+$ ]] || user=0
  for tool in cmd pm; do
    tnx_has_cmd "$tool" || continue
    if [ "$tool" = cmd ]; then listing="$(_tnx_android_query cmd package list packages --user "$((user / 100000))" com.termux)"
    else listing="$(_tnx_android_query pm list packages --user "$((user / 100000))" com.termux)"; fi
    listing="${listing//$'\r'/}"
    if printf '%s\n' "$listing" | grep -qxF package:com.termux; then _TNX_ANDROID_APP_LISTING="$listing"; return 0; fi
  done
}

# Prints "installed", "not installed" or "unknown".
tnx_android_app_state() {
  local package_id="$1" files="${PREFIX:-/data/data/com.termux/files/usr}" tool answer
  if [[ "$files" == */com.termux/files/usr ]] && [ -d "${files%/com.termux/files/usr}/$package_id" ]; then
    echo installed; return 0
  fi
  tnx_android_app_listing_load
  if [ -n "$_TNX_ANDROID_APP_LISTING" ]; then
    if printf '%s\n' "$_TNX_ANDROID_APP_LISTING" | grep -qxF "package:$package_id"; then echo installed; else echo "not installed"; fi
    return 0
  fi
  for tool in cmd pm; do
    tnx_has_cmd "$tool" || continue
    if [ "$tool" = cmd ]; then answer="$(_tnx_android_query cmd package path "$package_id")"
    else answer="$(_tnx_android_query pm path "$package_id")"; fi
    [[ "$answer" != package:* ]] || { echo installed; return 0; }
  done
  echo unknown
}

tnx_detect_android_app_installed() { [ "$(tnx_android_app_state "$1")" = installed ]; }

# ---------------------------------------------------------------------------
# GPU Detection
# ---------------------------------------------------------------------------
tnx_detect_gpu() {
  # Check for Adreno via KGSL node
  if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
    # Try to get the GPU name from the device
    local gpu_model
    gpu_model="$(cat /sys/class/kgsl/kgsl-3d0/gpu_model 2>/dev/null || true)"
    if [ -n "$gpu_model" ]; then
      echo "Adreno ($gpu_model)"
    else
      echo "Adreno"
    fi
    return 0
  fi

  # Android often exposes the vendor GPU through EGL/Vulkan properties rather
  # than /proc/cpuinfo. Combine read-only properties with common kernel nodes.
  local gpu_hints=""
  gpu_hints="$( {
    getprop ro.hardware.egl 2>/dev/null
    getprop ro.hardware.vulkan 2>/dev/null
    getprop ro.hardware 2>/dev/null
    getprop ro.board.platform 2>/dev/null
    grep -hiE '^(DRIVER|OF_COMPATIBLE|PCI_ID|MODALIAS)=.*(mali|powervr|rogue|xclipse|adreno)' /sys/class/drm/card*/device/uevent 2>/dev/null
    grep -hiE 'mali|powervr|rogue|xclipse|adreno' /sys/class/misc/mali*/device/uevent 2>/dev/null
  } | tr '[:upper:]' '[:lower:]')"

  if printf '%s\n' "$gpu_hints" | grep -Eq 'powervr|rogue|imagination'; then
    echo "PowerVR"
    return 0
  fi

  if printf '%s\n' "$gpu_hints" | grep -q "mali" || grep -qi "mali" /proc/cpuinfo 2>/dev/null; then
    echo "Mali"
    return 0
  fi

  if printf '%s\n' "$gpu_hints" | grep -q "xclipse"; then
    echo "Xclipse"
    return 0
  fi

  if printf '%s\n' "$gpu_hints" | grep -qi "exynos"; then
    echo "Xclipse (Exynos)"
    return 0
  fi

  echo "unknown"
}

tnx_vulkan_probe_guest() {
  local bind_args=()
  if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
    bind_args+=(--bind "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}:/dev/kgsl-3d0")
    bind_args+=(--bind "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}:/dev/kgsl")
    [ -d /dev/dri ] && bind_args+=(--bind /dev/dri)
  fi
  # Device enumeration does not require an X server. Keep DISPLAY empty so
  # vulkaninfo skips surface probing when Termux:X11 is stopped.
  tnx_guest_login "${bind_args[@]}" -- env DISPLAY= XDG_RUNTIME_DIR= bash -c '
    overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"
    overlay_libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"
    case "$overlay" in /usr/local/lib/ternux/*)
      case "$overlay_libdir" in
        "$overlay"/*) [ -d "$overlay_libdir" ] || overlay_libdir="" ;;
        *) overlay_libdir="" ;;
      esac
      if [ -z "$overlay_libdir" ]; then
        for candidate in "$overlay/lib/aarch64-linux-gnu" "$overlay/lib"; do
          if [ -d "$candidate" ]; then overlay_libdir="$candidate"; break; fi
        done
      fi
      case "$overlay_libdir" in "$overlay"/*)
      export LD_LIBRARY_PATH="$overlay_libdir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      export VK_DRIVER_FILES="$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json"
      export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
      ;;
      esac
      ;;
    esac
    loader=no; icd=no; enum_rc=127; report=""
    if ldconfig -p 2>/dev/null | grep -q libvulkan; then
      loader=yes
    else
      # Alpine uses musl and does not provide ldconfig. Detect the loader by
      # its library files there, while retaining ldconfig for glibc guests.
      for candidate in /lib*/libvulkan.so* /usr/lib*/libvulkan.so* \
        /usr/local/lib*/libvulkan.so* /usr/lib/*/libvulkan.so* \
        /usr/local/lib/*/libvulkan.so*; do
        if [ -e "$candidate" ]; then loader=yes; break; fi
      done
    fi
    for d in /etc/vulkan/icd.d /usr/share/vulkan/icd.d /usr/local/share/vulkan/icd.d /usr/local/lib/aarch64-linux-gnu/vulkan/icd.d; do
      if [ -d "$d" ] && find "$d" -maxdepth 1 -type f -name "*.json" -print -quit 2>/dev/null | grep -q .; then icd=yes; break; fi
    done
    if command -v timeout >/dev/null 2>&1 && command -v vulkaninfo >/dev/null 2>&1; then
      report="$(timeout 10s vulkaninfo --summary 2>&1)"; enum_rc=$?
    fi
    printf "TNX_LOADER=%s\\nTNX_ICD=%s\\nTNX_ENUM_RC=%s\\n%s\\n" "$loader" "$icd" "$enum_rc" "$report"
  ' 2>/dev/null
}

tnx_vulkan_probe_host() {
  local prefix="${PREFIX:-/data/data/com.termux/files/usr}" report="" rc=127 loader=no icd=no
  compgen -G "$prefix/lib/libvulkan*.so*" >/dev/null && loader=yes
  for d in "$prefix/share/vulkan/icd.d" "$prefix/lib/vulkan/icd.d"; do
    if [ -d "$d" ] && find "$d" -maxdepth 1 -type f -name "*.json" -print -quit 2>/dev/null | grep -q .; then icd=yes; break; fi
  done
  if tnx_has_cmd timeout && tnx_has_cmd vulkaninfo; then report="$(timeout 10s vulkaninfo --summary 2>&1)"; rc=$?; fi
  printf 'TNX_LOADER=%s\nTNX_ICD=%s\nTNX_ENUM_RC=%s\n%s\n' "$loader" "$icd" "$rc" "$report"
}

tnx_vulkan_probe_has_hardware() {
  # A hardware Vulkan device counts when vulkaninfo calls it an integrated or
  # discrete GPU -- and also when the driver/device is plainly the Adreno
  # stack (driverName freedreno/turnip, deviceName Adreno ...). The second
  # form matters on Termux itself: its vulkaninfo builds do not always print
  # a deviceType line the first form can see, which used to make the native
  # desktop conclude "no Vulkan GPU" on a healthy Adreno phone and fall back
  # to VirGL even though Zink/Turnip enumerates fine.
  printf '%s\n' "${1:-}" | awk '
    function flush_device() {
      drv = tolower(driver); dev = tolower(devname)
      if (drv ~ /(llvmpipe|lavapipe|softpipe)/) return
      if (hardware) found=1
      if (drv ~ /(freedreno|turnip|adreno)/) found=1
      if (dev ~ /adreno/) found=1
    }
    /^GPU[0-9]+:/ { flush_device(); hardware=0; driver=""; devname="" }
    /deviceType[[:space:]]*=[[:space:]]*PHYSICAL_DEVICE_TYPE_(INTEGRATED_GPU|DISCRETE_GPU)/ { hardware=1 }
    /driverName[[:space:]]*=/ { driver=$0 }
    /deviceName[[:space:]]*=/ { devname=$0 }
    END { flush_device(); exit !found }
  '
}

tnx_detect_vulkan_state() {
  local probe="" loader="no" icd="no" enum_rc=127 gpu
  if tnx_has_cmd proot-distro; then
    probe="$(tnx_vulkan_probe_guest 2>/dev/null || true)"
  fi
  if [ -z "$probe" ]; then probe="$(tnx_vulkan_probe_host 2>/dev/null || true)"; fi
  loader="$(printf '%s\n' "$probe" | sed -n 's/^TNX_LOADER=//p' | head -1)"
  icd="$(printf '%s\n' "$probe" | sed -n 's/^TNX_ICD=//p' | head -1)"
  enum_rc="$(printf '%s\n' "$probe" | sed -n 's/^TNX_ENUM_RC=//p' | head -1)"
  gpu="$(tnx_detect_gpu)"

  if tnx_vulkan_probe_has_hardware "$probe"; then
    echo VULKAN_READY
  elif printf '%s\n' "$probe" | grep -Eqi 'deviceName[[:space:]]*=[[:space:]]*(llvmpipe|lavapipe|softpipe)' ||
       printf '%s\n' "$probe" | grep -Eq 'deviceType[[:space:]]*=[[:space:]]*PHYSICAL_DEVICE_TYPE_CPU'; then
    echo SOFTWARE_FALLBACK
  elif [ "$loader" != yes ]; then
    if [ "$gpu" = unknown ]; then echo NOT_DETECTED
    elif [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then echo LOADER_MISSING
    else echo HARDWARE_AVAILABLE
    fi
  elif [ "$icd" != yes ]; then
    if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then echo DRIVER_MISSING; else echo ICD_MISSING; fi
  elif [ "$enum_rc" = 127 ]; then
    echo PROBE_UNAVAILABLE
  elif [ "$enum_rc" != 0 ]; then
    echo DEVICE_ENUMERATION_FAILED
  else
    echo DEVICE_ENUMERATION_FAILED
  fi
}

# The two graphics probes log in to the guest and run a graphics program there,
# which takes seconds on a phone. Their answer cannot change while the packages,
# the driver files, the device software and the X server they ran against stay
# the same, so `tx info` remembers it for a day under a key made of all of
# those. `tx doctor`, `tx verify` and `tx profile` always probe.
_tnx_graphics_key() {
  local distro="$1" backend="$2" rootfs="" base
  for base in "${PREFIX:-/data/data/com.termux/files/usr}/var/lib/proot-distro"/{containers/"$distro"/rootfs,installed-rootfs/"$distro"}; do
    [ ! -d "$base" ] || { rootfs="$base"; break; }
  done
  # Without a package database there is nothing that tells of a new driver.
  [ -n "$rootfs" ] && { [ -f "$rootfs/var/lib/dpkg/status" ] || [ -f "$rootfs/lib/apk/db/installed" ] || [ -f "$rootfs/usr/lib/apk/db/installed" ]; } || return 1
  {
    printf '%s\n' "$TERNUX_VERSION" "$distro" "$backend" "$rootfs" "$(getprop ro.build.fingerprint 2>/dev/null)"
    [ ! -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ] || echo kgsl
    stat -c '%n %Y %s' "$rootfs/var/lib/dpkg/status" "$rootfs/lib/apk/db/installed" "$rootfs/usr/lib/apk/db/installed" \
      "$rootfs/etc/ternux" "$rootfs/etc/ternux"/mesa-overlay* "$rootfs"/usr/local/lib/ternux{,/*} "$rootfs"/{etc,usr/share,usr/local/share}/vulkan/icd.d 2>/dev/null
    printf '%s\n' "${@:3}"
  } | sha256sum | cut -d' ' -f1
}

# tnx_graphics_remembered NAME KEY: prints the stored answer.
tnx_graphics_remembered() {
  local file="$TERNUX_STATE_DIR/cache/graphics-$1" key="" time="" value=""
  [ -n "$2" ] && [ -f "$file" ] && [ ! -L "$file" ] || return 1
  { IFS= read -r key && IFS= read -r time && IFS= read -r value; } < "$file" || return 1
  [ "$key" = "$2" ] && [[ "$time" =~ ^[0-9]+$ ]] && [ -n "$value" ] || return 1
  time=$(($(date +%s) - time))
  [ "$time" -ge 0 ] && [ "$time" -lt 86400 ] && printf '%s\n' "$value"
}

tnx_graphics_remember() {
  local file="$TERNUX_STATE_DIR/cache/graphics-$1"
  [ -n "$2" ] && mkdir -p "$TERNUX_STATE_DIR/cache" 2>/dev/null &&
    printf '%s\n%s\n%s\n' "$2" "$(date +%s)" "$3" > "$file.$$" 2>/dev/null && mv -f "$file.$$" "$file"
}

tnx_vulkan_legacy_status() {
  case "${1:-$(tnx_detect_vulkan_state)}" in
    VULKAN_READY) echo yes ;;
    PROBE_UNAVAILABLE) echo "unverified (vulkaninfo missing)" ;;
    SOFTWARE_FALLBACK) echo "no (software fallback)" ;;
    *) echo "no ($1)" ;;
  esac
}

tnx_detect_vulkan() {
  tnx_vulkan_legacy_status "$(tnx_detect_vulkan_state)"
}

tnx_renderer_is_software() {
  printf '%s\n' "${1:-}" | grep -Eiq \
    'llvmpipe|lavapipe|softpipe|swrast|swiftshader|software[[:space:]_-]*rasterizer|gdi[[:space:]_-]*generic'
}

tnx_detect_graphics_state() {
  local vulkan_state="${1:-$(tnx_detect_vulkan_state)}" renderer="${2:-$(tnx_detect_renderer)}"
  if printf '%s\n' "$renderer" | grep -Eqi 'not running|display.*stopped'; then
    echo DISPLAY_STOPPED
  elif tnx_renderer_is_software "$renderer"; then
    echo SOFTWARE_FALLBACK
  elif [ -z "$renderer" ] || [ "$renderer" = unknown ]; then
    echo "$vulkan_state"
  else
    echo OPENGL_ACCELERATION_READY
  fi
}

tnx_detect_backend() {
  # Backend recommendations depend on the host GPU and the selected guest;
  # profile assets are independently pinned and runtime-probed.
  tnx_gpu_backend_auto "$(tnx_distro)"
}

# Name the renderer of the live native Termux:X11 desktop from the host
# side: $1 is the display (:N), $2 the route (zink|virgl|other). Prints the
# renderer string and nothing else; empty when no glxinfo is installed, no
# Termux:X11 server is running, or the probe fails. The guest probe in
# tnx_detect_renderer stays primary -- this is the fallback for when no
# guest is live, which used to leave `tx info` at "Renderer: unknown" even
# while the native desktop rendered through Zink/Turnip.
_tnx_host_glx_renderer() {
  local host_display="${1:-:0}" route="${2:-}" renderer=""
  command -v glxinfo >/dev/null 2>&1 && command -v timeout >/dev/null 2>&1 || return 0
  if ! pgrep -f "^termux-x11 com\\.termux\\.x11([[:space:]]|$)" >/dev/null 2>&1 &&
     ! pgrep -f "com\\.termux\\.x11" >/dev/null 2>&1; then
    # The X server can run under a differently-shaped command line; its
    # listening socket is unambiguous evidence either way.
    local disp_num="${host_display#:}" prefix="${PREFIX:-/data/data/com.termux/files/usr}"
    [ -S "$prefix/tmp/.X11-unix/X$disp_num" ] || return 0
  fi
  local -a host_env=()
  case "$route" in
    virgl) host_env+=(GALLIUM_DRIVER=virpipe MESA_GL_VERSION_OVERRIDE=4.3COMPAT MESA_GLES_VERSION_OVERRIDE=3.2 MESA_NO_ERROR=1 LIBGL_DRI3_DISABLE=1) ;;
    zink) host_env+=(MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw) ;;
  esac
  renderer="$(env DISPLAY="$host_display" "${host_env[@]}" timeout 5s glxinfo -B 2>/dev/null |
    sed -n 's/^OpenGL renderer string: //p' | head -1 || true)"
  [ -n "$renderer" ] && printf '%s\n' "$renderer"
  return 0
}

# Device name from host vulkaninfo. Unlike glxinfo it needs no X server,
# so it still names the GPU when Termux:X11 is stopped or mesa-demos is
# missing -- the two shapes that used to leave `tx info` at "unknown" on a
# phone whose Zink/Turnip stack was in fact enumerated fine. Prefers the
# first hardware device when several ICDs answer; a software-only stack
# reports its own name so tnx_detect_graphics_state can still call it
# SOFTWARE_FALLBACK honestly.
_tnx_host_vulkan_renderer() {
  tnx_has_cmd vulkaninfo && tnx_has_cmd timeout || return 0
  local report device
  report="$(timeout 10s vulkaninfo --summary 2>/dev/null || true)"
  [ -n "$report" ] || return 0
  device="$(printf '%s\n' "$report" | awk '
    function flush_device() {
      drv = tolower(driver); dev = tolower(devname)
      if (devname == "") return
      if (drv ~ /(llvmpipe|lavapipe|softpipe)/ || dev ~ /(llvmpipe|lavapipe|softpipe)/) {
        if (first == "") first = devname
        return
      }
      if (first_hw == "") first_hw = devname
    }
    /^GPU[0-9]+:/ { flush_device(); driver=""; devname="" }
    /deviceName[[:space:]]*=/ { sub(/.*=[[:space:]]*/, ""); devname=$0 }
    /driverName[[:space:]]*=/ { sub(/.*=[[:space:]]*/, ""); driver=$0 }
    END { flush_device(); print (first_hw != "" ? first_hw : first) }
  ')"
  [ -n "$device" ] && printf '%s\n' "$device"
  return 0
}

tnx_detect_renderer() {
  local display="${DISPLAY:-}" renderer display_num="" distro backend bind_args=()
  if ! tnx_has_cmd proot-distro; then
    renderer="$(_tnx_host_glx_renderer "${DISPLAY:-:0}" "")"
    [ -n "$renderer" ] || renderer="$(_tnx_host_vulkan_renderer)"
    [ -n "$renderer" ] && echo "$renderer" || echo "unknown"
    return 0
  fi

  distro="$(tnx_distro)"
  backend="$(tnx_canonical_backend "$(tnx_distro_state_get "$distro" backend 2>/dev/null || tnx_state_get backend 2>/dev/null || tnx_gpu_backend_auto "$distro")")"

  # A doctor command launched from Termux does not inherit the guest desktop's
  # DISPLAY. Probe the live Termux:X11 display when it is running so the result
  # reflects the renderer actually used by Xfce, rather than "unknown".
  if [ -z "$display" ] && pgrep -f "^termux-x11 com\\.termux\\.x11([[:space:]]|$)" >/dev/null 2>&1; then
    display_num="$(tnx_distro_display 2>/dev/null || true)"
    [ -n "$display_num" ] || display_num=0
    display=:$display_num
  fi
  if [ -z "$display" ]; then
    renderer="$(_tnx_host_vulkan_renderer)"
    if [ -n "$renderer" ]; then echo "$renderer"; else echo "not running (Termux:X11 stopped)"; fi
    return 0
  fi
  if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then
    bind_args+=(--bind "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}:/dev/kgsl-3d0")
    bind_args+=(--bind "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}:/dev/kgsl")
    [ -d /dev/dri ] && bind_args+=(--bind /dev/dri)
  fi
  local -a renderer_env=("DISPLAY=$display")
  if [ "$backend" = virgl ]; then
    renderer_env+=(GALLIUM_DRIVER=virpipe MESA_GL_VERSION_OVERRIDE=4.3COMPAT MESA_GLES_VERSION_OVERRIDE=3.2 MESA_NO_ERROR=1 LIBGL_DRI3_DISABLE=1)
    local prefix="${PREFIX:-/data/data/com.termux/files/usr}"
    [ -S "$prefix/tmp/.virgl_test" ] && bind_args+=(--bind "$prefix/tmp/.virgl_test:/tmp/.virgl_test")
  elif [ "$backend" = zink ]; then
    renderer_env+=(MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw)
  fi
  renderer="$(tnx_guest_login --shared-tmp --shared-x11 "${bind_args[@]}" -- env "${renderer_env[@]}" bash -c '
    overlay="$(cat /etc/ternux/mesa-overlay 2>/dev/null || true)"
    overlay_libdir="$(cat /etc/ternux/mesa-overlay-libdir 2>/dev/null || true)"
    case "$overlay" in /usr/local/lib/ternux/*)
      case "$overlay_libdir" in
        "$overlay"/*) [ -d "$overlay_libdir" ] || overlay_libdir="" ;;
        *) overlay_libdir="" ;;
      esac
      if [ -z "$overlay_libdir" ]; then
        for candidate in "$overlay/lib/aarch64-linux-gnu" "$overlay/lib"; do
          if [ -d "$candidate" ]; then overlay_libdir="$candidate"; break; fi
        done
      fi
      case "$overlay_libdir" in "$overlay"/*)
      export LD_LIBRARY_PATH="$overlay_libdir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      export LIBGL_DRIVERS_PATH="$overlay_libdir/dri"
      export VK_DRIVER_FILES="$overlay/share/vulkan/icd.d/ternux_freedreno_icd.json"
      export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
      ;;
      esac
      ;;
    esac
    renderer=""
    if [ "${GALLIUM_DRIVER:-}" = virpipe ] && command -v glxgears >/dev/null 2>&1 &&
       command -v timeout >/dev/null 2>&1; then
      renderer="$(timeout 5s glxgears -info 2>&1 |
        sed -n "s/^GL_RENDERER[[:space:]]*=[[:space:]]*//p" | head -1 || true)"
    fi
    if [ -z "$renderer" ] && [ -n "${DISPLAY:-}" ] && command -v glxinfo >/dev/null 2>&1 &&
       command -v timeout >/dev/null 2>&1; then
      renderer="$(timeout 5s glxinfo -B 2>/dev/null |
        sed -n "s/^OpenGL renderer string: //p" | head -1 || true)"
    fi
    # Driver/ICD files are installation evidence only. Report a renderer only
    # when glxinfo queries the selected X11 display successfully.
    [ -n "$renderer" ] && printf "%s\n" "$renderer" || echo "unknown"
  ' 2>/dev/null)" || renderer=unknown
  if [ -z "$renderer" ] || [ "$renderer" = unknown ]; then
    # No live guest could name its renderer. When the native desktop is
    # up, its own renderer is the honest answer for this host.
    renderer="$(_tnx_host_glx_renderer "$display" "$backend")"
    [ -n "$renderer" ] || renderer="$(_tnx_host_vulkan_renderer)"
  fi
  [ -n "$renderer" ] && echo "$renderer" || echo "unknown"
}

# ---------------------------------------------------------------------------
# Detect if phantom process killer is enabled (Android 12+)
# ---------------------------------------------------------------------------
tnx_detect_phantom_killer() {
  local sdk cur rc
  sdk="$(tnx_detect_android_sdk)"
  [ "$sdk" -lt 31 ] 2>/dev/null && { echo "disabled (pre-Android 12)"; return 0; }
  if ! command -v settings >/dev/null 2>&1; then
    echo "unreadable (Android settings command unavailable)"
    return 0
  fi
  cur="$(settings get global settings_enable_monitor_phantom_procs 2>&1)"; rc=$?
  if [ "$rc" -ne 0 ] || printf '%s' "$cur" | grep -Eqi 'SecurityException|Permission Denial|requires .* permission'; then
    echo "unreadable (Termux cannot access Android settings)"
    return 0
  fi
  case "$cur" in
    0|false) echo "disabled" ;;
    1|true)  echo "enabled" ;;
    *)       echo "unavailable (setting not exposed)" ;;
  esac
}

# ---------------------------------------------------------------------------
# Generate a full device profile (used by `ternux profile` and `ternux info`)
# ---------------------------------------------------------------------------
tnx_profile() {
  local android_ver arch model manufacturer ram storage termux_ver gpu vulkan backend phantom

  android_ver="$(tnx_detect_android_version)"
  arch="$(tnx_detect_arch)"
  model="$(tnx_detect_model)"
  manufacturer="$(tnx_detect_manufacturer)"
  ram="$(tnx_detect_ram_gb)"
  storage="$(tnx_detect_storage_gb)"
  termux_ver="$(tnx_detect_termux_version)"
  gpu="$(tnx_detect_gpu)"
  local vulkan_state
  vulkan_state="$(tnx_detect_vulkan_state)"
  vulkan="$(tnx_vulkan_legacy_status "$vulkan_state")"
  backend="$(tnx_detect_backend)"
  phantom="$(tnx_detect_phantom_killer)"

  # Export for other commands to use
  export TNX_ANDROID="$android_ver"
  export TNX_ARCH="$arch"
  export TNX_MODEL="$model"
  export TNX_MANUFACTURER="$manufacturer"
  export TNX_RAM="$ram"
  export TNX_STORAGE="$storage"
  export TNX_GPU="$gpu"
  export TNX_VULKAN="$vulkan"
  export TNX_BACKEND="$backend"
  export TNX_PHANTOM="$phantom"

  # Return profile as JSON
  if [ "${TERNUX_JSON:-0}" = "1" ]; then
    tnx_json_object "profile" "complete" \
      "android_version" "$android_ver" \
      "architecture" "$arch" \
      "model" "$model" \
      "manufacturer" "$manufacturer" \
      "ram_gb" "$ram" \
      "storage_gb" "$storage" \
      "termux_version" "$termux_ver" \
      "gpu" "$gpu" \
      "vulkan" "$vulkan" \
      "vulkan_state" "$vulkan_state" \
      "graphics_state" "$(tnx_detect_graphics_state "$vulkan_state" unknown)" \
      "backend" "$backend" \
      "phantom_process_killer" "$phantom"
    return 0
  fi

  # Human-readable output
  tnx_header "Device Profile"
  tnx_print_field 'Android version:' "$android_ver"
  tnx_print_field 'Architecture:' "$arch"
  tnx_print_field 'Model:' "$model"
  tnx_print_field 'Manufacturer:' "$manufacturer"
  tnx_print_field 'RAM:' "$ram GB"
  tnx_print_field 'Storage:' "$storage GB free"
  tnx_print_field 'Termux version:' "$termux_ver"
  tnx_print_field 'GPU:' "$gpu"
  tnx_print_field 'Vulkan:' "$vulkan"
  tnx_print_field 'GPU backend:' "$backend"
  tnx_print_field 'Phantom killer:' "$phantom"
  echo ""
}
