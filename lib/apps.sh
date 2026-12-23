#!/usr/bin/env bash
# =============================================================================
#  ternux — desktop programs from the Termux repositories
#
#  Copyright (c) 2026 Sobuj Miah (@soobujmiah)
#  Licensed under the GNU General Public License v3.0 or later.
#  https://github.com/soobujmiah/ternux
# =============================================================================

# shellcheck source=lib/core.sh
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"

# Programs for the native Termux desktop (`tx gui`), the host-side counterpart
# of the guest software in lib/phases.sh. Every name is a package of Termux's
# own main or x11 repository; no other source is ever added. Three parallel
# lists, in the order the menus show them.
TNX_APP_ITEMS=(firefox synaptic chromium thunderbird telegram-desktop qbittorrent thunar xarchiver xfce4-taskmanager xfce4-screenshooter xfce4-whiskermenu-plugin galculator pavucontrol keepassxc mousepad geany code-oss meld evince abiword gnumeric libreoffice ristretto gimp inkscape krita vlc-qt mpv-x audacious audacity kdenlive shotcut obs-studio godot git python nodejs neovim tmux htop ffmpeg)
TNX_APP_GROUPS=(WEB SYSTEM WEB MAIL CHAT NET FILES FILES SYSTEM SYSTEM SYSTEM TOOLS SOUND TOOLS EDIT DEV DEV DEV OFFICE OFFICE OFFICE OFFICE IMAGE DESIGN DESIGN DESIGN MEDIA MEDIA MEDIA MEDIA VIDEO VIDEO VIDEO GAME CLI CLI CLI CLI CLI CLI CLI)
TNX_APP_LABELS=("Firefox web browser" "Synaptic package manager" "Chromium web browser" "Thunderbird mail" "Telegram Desktop" "qBittorrent" "Thunar file manager" "Xarchiver archive manager" "Xfce task manager" "Xfce screenshot tool" "Whisker application menu" "Galculator" "PulseAudio volume control" "KeePassXC password manager" "Mousepad text editor" "Geany IDE" "Code - OSS editor" "Meld file comparison" "Evince PDF viewer" "AbiWord" "Gnumeric spreadsheet" "LibreOffice (large)" "Ristretto image viewer" "GIMP" "Inkscape" "Krita" "VLC" "mpv with a window" "Audacious music player" "Audacity" "Kdenlive video editor" "Shotcut video editor" "OBS Studio" "Godot game engine" "Git" "Python" "Node.js" "Neovim" "tmux" "htop" "FFmpeg")

# The native desktop always gets a browser and a graphical package manager. A
# browser the user already chose counts.
tnx_app_base_missing() {
  local installed; installed=" $(tnx_app_installed firefox chromium falkon epiphany netsurf synaptic | tr '\n' ' ')"
  [[ "$installed" =~ \ (firefox|chromium|falkon|epiphany|netsurf)\  ]] || echo firefox
  [[ "$installed" == *" synaptic "* ]] || echo synaptic
}

# Prints those of the given packages that are installed, one per line.
tnx_app_installed() {
  local name
  [ "$#" -gt 0 ] || return 0
  if tnx_has_cmd dpkg-query; then
    # shellcheck disable=SC2016 # dpkg-query's own placeholders
    LD_LIBRARY_PATH='' dpkg-query -W -f='${db:Status-Status} ${Package}\n' "$@" 2>/dev/null | sed -n 's/^installed //p'
    return 0
  fi
  for name in "$@"; do ! tnx_has_cmd "$name" || printf '%s\n' "$name"; done
}

tnx_app_known() { [[ " ${TNX_APP_ITEMS[*]} " == *" $1 "* ]]; }

# tnx_app_check LIST: a comma-separated list of known, different names.
tnx_app_check() {
  local item seen=","
  local -a items=()
  IFS=, read -r -a items <<< "$1"
  [ "${#items[@]}" -gt 0 ] || { tnx_fail "Name at least one program. See: tx app list"; return 2; }
  for item in "${items[@]}"; do
    tnx_app_known "$item" || { tnx_fail "Unknown program '$item'. See: tx app list"; return 2; }
    [[ "$seen" != *",$item,"* ]] || { tnx_fail "'$item' is named twice."; return 2; }
    seen+="$item,"
  done
}

tnx_app_list() {
  local index item list="[" installed state
  installed=" $(tnx_app_installed "${TNX_APP_ITEMS[@]}" | tr '\n' ' ')"
  [ "${TERNUX_JSON:-0}" = 1 ] || tnx_header "Programs for the Termux desktop"
  for index in "${!TNX_APP_ITEMS[@]}"; do
    item="${TNX_APP_ITEMS[index]}" state=false
    [[ "$installed" != *" $item "* ]] || state=true
    if [ "${TERNUX_JSON:-0}" != 1 ]; then
      if [ "$state" = true ]; then tnx_print_two_col "$item" "${TNX_APP_LABELS[index]} · installed" "$TNX_CG"
      else tnx_print_two_col "$item" "${TNX_APP_LABELS[index]}" "$TNX_CC"; fi
      continue
    fi
    [ "$index" -eq 0 ] || list+=","
    _tnx_json_escape "${TNX_APP_LABELS[index]}"
    list+="{\"id\":\"$item\",\"label\":\"$TNX_JSON_ESCAPED\",\"group\":\"${TNX_APP_GROUPS[index]}\",\"installed\":$state}"
  done
  if [ "${TERNUX_JSON:-0}" != 1 ]; then
    printf '\n  Install: tx app install NAME ...   Remove: tx app remove NAME\n\n'
    return 0
  fi
  tnx_json_init
  tnx_json_add "schema_version" "1.0.0"
  tnx_json_add "command" "manager.app.list"
  tnx_json_add "status" "ok"
  tnx_json_add "timestamp" "$( __tnx_ts )"
  tnx_json_add_raw "apps" "$list]"
  tnx_json_end
}

# tnx_app_install LIST: one program that cannot be installed must not cost the
# user the others, so a failed transaction is repeated name by name.
tnx_app_install() {
  local item
  local -a items=() failed=()
  tnx_app_check "$1" || return
  IFS=, read -r -a items <<< "$1"
  if ! tnx_native_gui_install_packages "${items[@]}"; then
    [ "${#items[@]}" -gt 1 ] || { tnx_fail "Could not install ${items[0]}. Update the package lists with 'pkg update' and try again."; return 1; }
    for item in "${items[@]}"; do tnx_termux_pkg install -y "$item" || failed+=("$item"); done
  fi
  if [ "${#failed[@]}" -gt 0 ]; then tnx_fail "Could not install: ${failed[*]}. Try again with: tx app install ${failed[*]}"; return 1; fi
  tnx_ok "Installed: ${items[*]}. They are in the application menu of the Termux desktop (tx gui)."
}

tnx_app_remove() {
  tnx_app_check "$1" || return
  [ -n "$(tnx_app_installed "$1")" ] || { tnx_info "$1 is not installed."; return 0; }
  # `pkg` has no way to answer apt's question for the caller.
  LD_LIBRARY_PATH='' apt-get remove -y "$1" || { tnx_fail "Could not remove $1."; return 1; }
  tnx_ok "Removed $1. Its settings were kept."
}
