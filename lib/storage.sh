#!/usr/bin/env bash
# Scoped Android shared-storage grants for PRoot guest sessions.

_tnx_storage_file() { printf '%s/storage-allowlist' "$TERNUX_STATE_DIR"; }
_tnx_storage_policy_file() { printf '%s/storage-policy' "$TERNUX_STATE_DIR"; }

_tnx_storage_set_policy() {
  local mode="$1" file tmp
  case "$mode" in none|scoped|full) ;; *) _tnx_storage_error "Invalid storage mode: $mode"; return 2 ;; esac
  file="$(_tnx_storage_policy_file)"
  install -d -m 0700 -- "$TERNUX_STATE_DIR" || return 1
  [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { _tnx_storage_error "Unsafe Ternux storage policy; inspect $file."; return 1; }
  tmp="$(umask 077; mktemp "$TERNUX_STATE_DIR/.storage-policy.XXXXXX")" || return 1
  if ! printf '%s\n' "$mode" > "$tmp" || ! chmod 0600 "$tmp" || ! mv -f -- "$tmp" "$file"; then
    rm -f -- "$tmp"
    _tnx_storage_error "Could not update Ternux storage policy."
    return 1
  fi
}

# The guest-side SD Card entry points (Thunar bookmark, SD-Card.desktop
# launcher) are written by the install-time debian phase from the storage
# mode at that moment. Changing the policy afterwards changes the mount but
# not those files, so refresh them here to match. Best-effort: a refresh
# failure never undoes a policy change that already succeeded, and stdout
# stays clean for JSON mode (this helper's output goes to stderr).
_tnx_storage_refresh_guest_entrypoints() {
  local mode distro user
  declare -F tnx_proot_container_installed >/dev/null 2>&1 || return 0
  declare -F tnx_guest_login >/dev/null 2>&1 || return 0
  mode="$(_tnx_storage_policy_mode 2>/dev/null)" || return 0
  if [ "$mode" = scoped ] && [ ! -s "$(_tnx_storage_file)" ]; then mode=none; fi
  distro="$(tnx_distro 2>/dev/null || printf debian)"
  tnx_proot_container_installed "$distro" || return 0
  user="$(tnx_distro_user "$distro" 2>/dev/null || printf ternux)"
  tnx_guest_login --user root -- bash -s -- "$mode" "$user" <<'TNX_SDCARD_REFRESH'
set -e
mode="$1"
user="$2"
home="$(getent passwd "$user" | cut -d: -f6)"
[ -n "$home" ] && [ -d "$home" ] || exit 0
bookmarks="$home/.config/gtk-3.0/bookmarks"
launcher="/usr/share/applications/ternux-sdcard.desktop"
desktop="$home/Desktop/SD-Card.desktop"
if [ "$mode" != none ]; then
  tmp="$(mktemp /tmp/ternux-sdcard.XXXXXX)"
  cat > "$tmp" <<'TNX_SDCARD_DESKTOP'
[Desktop Entry]
Type=Application
Name=SD Card
Comment=Open Android shared storage in Thunar
Exec=thunar /sdcard
Icon=drive-removable-media
Terminal=false
Categories=System;FileTools;
StartupNotify=true
TNX_SDCARD_DESKTOP
  install -m 0644 "$tmp" "$launcher"
  rm -f "$tmp"
  [ ! -L "$bookmarks" ] || { echo "Refusing symlinked GTK bookmarks file." >&2; exit 1; }
  install -d -m 0755 "$(dirname "$bookmarks")"
  touch "$bookmarks"
  grep -Fxq 'file:///sdcard SD Card' "$bookmarks" || printf '%s\n' 'file:///sdcard SD Card' >> "$bookmarks"
  chown "$user:$user" "$bookmarks"
  chmod 0644 "$bookmarks"
  install -d -m 0755 "$home/Desktop"
  if [ ! -e "$desktop" ]; then
    cp "$launcher" "$desktop"
    chown "$user:$user" "$desktop"
    chmod 0755 "$desktop"
  fi
else
  rm -f "$launcher"
  if [ -f "$bookmarks" ] && [ ! -L "$bookmarks" ]; then
    bookmark_tmp="$(mktemp "$(dirname "$bookmarks")/.bookmarks.XXXXXX")"
    if grep -Fvx 'file:///sdcard SD Card' "$bookmarks" > "$bookmark_tmp"; then :; else
      grep_status="$?"
      [ "$grep_status" -eq 1 ] || { rm -f "$bookmark_tmp"; exit 1; }
    fi
    chown "$user:$user" "$bookmark_tmp"
    chmod 0644 "$bookmark_tmp"
    mv -f "$bookmark_tmp" "$bookmarks"
  fi
  if [ -f "$desktop" ] && [ ! -L "$desktop" ] && grep -Fxq 'Exec=thunar /sdcard' "$desktop" && grep -Fxq 'Comment=Open Android shared storage in Thunar' "$desktop"; then
    rm -f "$desktop"
  fi
fi
TNX_SDCARD_REFRESH
}

_tnx_storage_refresh_entrypoints_best_effort() {
  _tnx_storage_refresh_guest_entrypoints >&2 || \
    printf '%s\n' "Warning: storage policy changed, but refreshing the guest SD Card shortcuts failed; the bind applies on the next guest start and 'tx storage status' shows the saved policy." >&2
}

# Machine-readable view of the shared-storage policy and its grants, so
# the GTK/terminal/browser clients can read it through the manager
# operation registry instead of scraping the human table. Emits the guest
# paths only -- the same thing the text listing shows -- never the raw
# host side of a grant beyond what the user already granted themselves.
_tnx_storage_jesc() {
  _tnx_json_escape "$1"
  printf '%s' "$TNX_JSON_ESCAPED"
}

# Reports one finished change: a sentence for a person, one document in JSON
# mode. CHANGED is "no" when the requested state already held.
_tnx_storage_result() {
  local action="$1" changed="$2" guest_path="$3" message="$4"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "storage" "ok" "action" "$action" "changed" "$changed" "guest_path" "$guest_path" \
      "policy" "$(_tnx_storage_policy_mode 2>/dev/null || echo unknown)" "message" "$message"
  else
    printf '%s\n' "$message"
  fi
}

# Errors stay on stderr in both modes; the note lets the JSON failure guard
# repeat the reason to a client that only reads stdout.
_tnx_storage_error() {
  _tnx_json_guard_note "$1"
  printf '%s\n' "$1" >&2
}

_tnx_storage_json() {
  local command="$1" mode="$2" file entries="[" count=0 host guest
  file="$(_tnx_storage_file)"
  if [ -L "$file" ] || { [ -e "$file" ] && [ ! -f "$file" ]; }; then
    _tnx_storage_error "Unsafe Ternux storage allowlist; inspect $file."
    return 1
  fi
  if [ -s "$file" ]; then
    while IFS=$'\t' read -r host guest; do
      [ -n "$guest" ] || continue
      [ "$count" -eq 0 ] || entries+=","
      entries+="{\"guest_path\":\"$(_tnx_storage_jesc "$guest")\",\"host_path\":\"$(_tnx_storage_jesc "$host")\"}"
      count=$((count + 1))
    done < "$file"
  fi
  entries+="]"
  tnx_json_init
  tnx_json_add "command" "storage"
  tnx_json_add "status" "ok"
  tnx_json_add "timestamp" "$(__tnx_ts)"
  tnx_json_add "version" "$TERNUX_VERSION"
  tnx_json_add "view" "$command"
  tnx_json_add "policy" "$mode"
  tnx_json_add_raw "granted_count" "$count"
  tnx_json_add_raw "grants" "$entries"
  tnx_json_end
}

tnx_cmd_storage() {
  local action="${1:-list}" path root resolved relative file tmp host guest existing existing_guest extra existing_real mode
  case "$action" in
    status)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_storage; return 2; }
      mode="$(_tnx_storage_policy_mode)" || { _tnx_json_guard_note "The saved storage policy or allowlist is unsafe or invalid; inspect $(_tnx_storage_policy_file)."; return 1; }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        _tnx_storage_json status "$mode"
        return $?
      fi
      case "$mode" in
        none) echo "Shared storage mode: deny-all (no Android storage mounts)." ;;
        scoped) echo "Shared storage mode: scoped-only (explicit directory grants only)." ;;
        full) echo "Shared storage mode: allow-all (/sdcard is available to managed guests)." ;;
      esac
      tnx_cmd_storage list
      ;;
    allow-all|deny-all|scoped-only)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_storage; return 2; }
      case "$action" in allow-all) mode=full ;; deny-all) mode=none ;; scoped-only) mode=scoped ;; esac
      if [ "$mode" = full ]; then
        # Full access is an explicit opt-in, so make sure the Android side
        # is actually granted now (the same prompt `grant` uses) instead of
        # writing a policy the next guest start can only fail on.
        root="$(realpath -e /sdcard 2>/dev/null)" || root=""
        if [ -z "$root" ] && tnx_has_cmd termux-setup-storage; then
          termux-setup-storage >&2 || { _tnx_storage_error "Android storage permission was not granted."; return 1; }
          root="$(realpath -e /sdcard 2>/dev/null)" || root=""
        fi
        [ -n "$root" ] && [ -d "$root" ] || { _tnx_storage_error "Android shared storage is unavailable. Complete Android storage permission, then retry."; return 1; }
      fi
      _tnx_storage_set_policy "$mode" || return $?
      _tnx_storage_refresh_entrypoints_best_effort
      case "$mode" in
        full) _tnx_storage_result "$action" yes "" "Enabled full /sdcard access for future guest sessions. Restart the guest desktop to apply it." ;;
        none) _tnx_storage_result "$action" yes "" "Disabled all Android shared-storage binds for future guest sessions; saved grants were retained. Restart guest sessions to apply it." ;;
        scoped) _tnx_storage_result "$action" yes "" "Enabled only explicitly granted Android storage directories for future guest sessions. Restart the guest desktop to apply it." ;;
      esac
      ;;
    list)
      shift || true
      [ "$#" -eq 0 ] || { tnx_help_storage; return 2; }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        mode="$(_tnx_storage_policy_mode)" || { _tnx_json_guard_note "The saved storage policy or allowlist is unsafe or invalid; inspect $(_tnx_storage_policy_file)."; return 1; }
        _tnx_storage_json list "$mode"
        return $?
      fi
      file="$(_tnx_storage_file)"
      [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { _tnx_storage_error "Unsafe Ternux storage allowlist; inspect $file."; return 1; }
      if [ ! -s "$file" ]; then echo "No Android storage directories are granted."; return 0; fi
      while IFS=$'\t' read -r host guest; do [ -n "$guest" ] && printf '%s\n' "$guest"; done < "$file"
      ;;
    grant|revoke)
      shift
      [ "$#" -eq 1 ] && [ -n "$1" ] || { tnx_help_storage; return 2; }
      if [ "$action" = grant ]; then mode="$(_tnx_storage_policy_mode)" || { _tnx_json_guard_note "The saved storage policy or allowlist is unsafe or invalid; inspect $(_tnx_storage_policy_file)."; return 1; }; fi
      path="$1"
      case "$path" in *$'\n'*|*$'\r'*|*$'\t'*) _tnx_storage_error "Storage path must be a single-line path."; return 2 ;; esac
      case "$path" in /sdcard/*|/storage/emulated/0/*) ;; *) _tnx_storage_error "Choose a directory below /sdcard; the storage root itself is never allowed."; return 2 ;; esac
      case "$path" in *"/../"*|*"/./"*|*/..|*/.) _tnx_storage_error "Storage path must not contain dot segments."; return 2 ;; esac
      file="$(_tnx_storage_file)"
      if [ "$action" = revoke ]; then
        case "$path" in /sdcard/*) guest="$path" ;; /storage/emulated/0/*) guest="/sdcard/${path#/storage/emulated/0/}" ;; esac
        [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { _tnx_storage_error "Unsafe Ternux storage allowlist; inspect $file."; return 1; }
        [ -f "$file" ] || { _tnx_storage_result revoke no "$guest" "No matching storage grant: $guest"; return 0; }
        tmp="$(umask 077; mktemp "${file}.tmp.XXXXXX")" || return 1
        local revoked=0
        while IFS=$'\t' read -r existing existing_guest extra; do
          [ -n "$existing" ] || continue
          [ -z "$extra" ] || { rm -f -- "$tmp"; _tnx_storage_error "Malformed Ternux storage grant; refusing to update it."; return 1; }
          if [ "$existing_guest" = "$guest" ]; then revoked=1; continue; fi
          printf '%s\t%s\n' "$existing" "$existing_guest" >> "$tmp" || { rm -f -- "$tmp"; return 1; }
        done < "$file"
        chmod 0600 "$tmp" && mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; return 1; }
        [ -s "$file" ] || rm -f -- "$file"
        if [ "$revoked" = 1 ]; then _tnx_storage_result revoke yes "$guest" "Revoked $guest. Existing guest sessions keep their current mount until they exit."; else _tnx_storage_result revoke no "$guest" "No matching storage grant: $guest"; fi
        return 0
      fi
      root="$(realpath -e /sdcard 2>/dev/null)" || root=""
      if [ -z "$root" ] && tnx_has_cmd termux-setup-storage; then
        termux-setup-storage >&2 || { _tnx_storage_error "Android storage permission was not granted."; return 1; }
        root="$(realpath -e /sdcard 2>/dev/null)" || root=""
      fi
      [ -n "$root" ] || { _tnx_storage_error "Android shared storage is unavailable. Complete Android storage permission, then retry."; return 1; }
      resolved="$(realpath -e -- "$path" 2>/dev/null)" || { _tnx_storage_error "Directory does not exist or is not accessible: $path"; return 1; }
      [[ "$resolved" == "$root"/* ]] && [ -d "$resolved" ] || { _tnx_storage_error "Directory must resolve to a subdirectory of Android shared storage."; return 2; }
      case "$resolved" in *:*|*$'\n'*|*$'\r'*|*$'\t'*) _tnx_storage_error "Storage paths with colon, tab or newline characters cannot be mounted safely."; return 2 ;; esac
      relative="${resolved#"$root"/}"
      [ -n "$relative" ] || { _tnx_storage_error "The shared storage root cannot be granted."; return 2; }
      host="$resolved"; guest="/sdcard/$relative"
      [[ "$host" != *:* && "$guest" != *:* ]] || { _tnx_storage_error "Storage paths containing ':' cannot be mounted safely."; return 2; }
      install -d -m 0700 -- "$TERNUX_STATE_DIR" || return 1
      [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { _tnx_storage_error "Unsafe Ternux storage allowlist; inspect $file."; return 1; }
      tmp="$(umask 077; mktemp "${file}.tmp.XXXXXX")" || return 1
      if [ -f "$file" ]; then
        while IFS=$'\t' read -r existing existing_guest extra; do
          [ -n "$existing" ] || continue
          expected_guest="/sdcard/${existing#"$root"/}"
          [ -z "$extra" ] && [[ "$existing" == "$root"/* && "$existing" != *:* && "$existing_guest" == "$expected_guest" && "$existing_guest" != *:* ]] || { rm -f -- "$tmp"; _tnx_storage_error "Malformed Ternux storage grant; refusing to update it."; return 1; }
          existing_real="$(realpath -e -- "$existing" 2>/dev/null)" || { rm -f -- "$tmp"; _tnx_storage_error "A previously granted directory is unavailable; refusing to update grants."; return 1; }
          [ "$existing_real" = "$existing" ] && [ -d "$existing" ] || { rm -f -- "$tmp"; _tnx_storage_error "A previously granted directory changed identity; refusing to update grants."; return 1; }
          if [ "$existing" = "$host" ]; then
            rm -f -- "$tmp"
            if [ "$mode" = none ]; then _tnx_storage_set_policy scoped || return 1; fi
            _tnx_storage_result grant no "$guest" "Already granted: $guest"
            return 0
          fi
          printf '%s\t%s\n' "$existing" "$existing_guest" >> "$tmp" || { rm -f -- "$tmp"; return 1; }
        done < "$file"
      fi
      printf '%s\t%s\n' "$host" "$guest" >> "$tmp" || { rm -f -- "$tmp"; return 1; }
      chmod 0600 "$tmp" && mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; return 1; }
      if [ "$mode" = none ]; then _tnx_storage_set_policy scoped || return 1; fi
      _tnx_storage_refresh_entrypoints_best_effort
      _tnx_storage_result grant yes "$guest" "Granted $guest. Scoped-only mode applies unless full access is explicitly enabled; restart the desktop to apply this new mount."
      ;;
    *) tnx_help_storage; return 2 ;;
  esac
}
