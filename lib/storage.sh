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
      _tnx_storage_set_policy "$mode" || return $?
      case "$mode" in
        full) _tnx_storage_result "$action" yes "" "Enabled full /sdcard access for future guest sessions." ;;
        none) _tnx_storage_result "$action" yes "" "Disabled all Android shared-storage binds for future guest sessions; saved grants were retained." ;;
        scoped) _tnx_storage_result "$action" yes "" "Enabled only explicitly granted Android storage directories for future guest sessions." ;;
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
      _tnx_storage_result grant yes "$guest" "Granted $guest. Scoped-only mode applies unless full access is explicitly enabled; restart the desktop to apply this new mount."
      ;;
    *) tnx_help_storage; return 2 ;;
  esac
}
