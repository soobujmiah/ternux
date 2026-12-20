#!/usr/bin/env bash

_tnx_password_read_new() {
  local label="$1" first="" second=""
  [ -t 0 ] || { tnx_fail "Password changes need an interactive terminal."; return 1; }
  printf '%s: ' "$label" >&2
  IFS= read -r -s first || { printf '\n' >&2; return 1; }
  printf '\n' >&2
  if ! _tnx_auth_password_within_limit "$first"; then
    unset first
    tnx_fail "Password must be between 1 and 1024 bytes."
    return 1
  fi
  printf 'Confirm %s: ' "$label" >&2
  IFS= read -r -s second || { printf '\n' >&2; unset first second; return 1; }
  printf '\n' >&2
  if ! _tnx_auth_password_within_limit "$second"; then
    unset first second
    tnx_fail "Password must be between 1 and 1024 bytes."
    return 1
  fi
  if [ -z "$first" ] || [ "$first" != "$second" ]; then
    unset first second
    tnx_fail "Passwords must be non-empty and match."
    return 1
  fi
  TNX_NEW_PASSWORD="$first"
  unset first second
}

tnx_cmd_password() {
  local what="${1:-}" file="$HOME/.config/ternux/startup-password" config="$HOME/.config/ternux"
  local TNX_AUTH_LOCK_FD
  case "$what" in
    startup)
      [ -t 0 ] || {
        tnx_fail "Startup password changes need an interactive terminal; no guest packages were changed."
        return 1
      }
      command -v argon2 >/dev/null 2>&1 || {
        tnx_fail "Argon2 is required on the Termux host. Install it with: pkg install argon2"
        return 1
      }
      _tnx_auth_lock "$config" || { tnx_fail "Could not acquire the startup-authentication lock."; return 1; }
      if ! _tnx_auth_guest_ready; then
        tnx_confirm "Install Argon2 and refresh startup-authentication hooks in all managed guests before changing the password?" no || {
          tnx_info "Startup password was not changed."
          return 1
        }
        _tnx_auth_prepare_guests || return 1
      fi
      [ ! -L "$config" ] && [ ! -L "$file" ] || { tnx_fail "Unsafe startup password path."; return 1; }
      _tnx_password_read_new "New startup password" || return 1
      if ! _tnx_auth_write_v2 "$file" "$TNX_NEW_PASSWORD"; then
        unset TNX_NEW_PASSWORD
        tnx_fail "Could not atomically write the Argon2id startup password record."
        return 1
      fi
      unset TNX_NEW_PASSWORD
      tnx_ok "Startup password changed to Argon2id v2 for native Termux and all prepared managed guest shells."
      ;;
    sudo)
      local distro user password
      distro="$(tnx_state_get distro 2>/dev/null || true)"
      user="$(tnx_state_get user 2>/dev/null || true)"
      [ -n "$distro" ] && [ -n "$user" ] || { tnx_fail "No installed Ternux guest was found."; return 1; }
      _tnx_password_read_new "New guest sudo/root password" || return 1
      password="$TNX_NEW_PASSWORD"
      unset TNX_NEW_PASSWORD
      if ! (builtin printf '%s:%s\nroot:%s\n' "$user" "$password" "$password" | tnx_guest_login --user root -- chpasswd); then
        unset password
        tnx_fail "Could not change the sudo/root password for '$distro'."
        return 1
      fi
      unset password
      tnx_ok "Guest sudo and root passwords changed for '$distro'."
      ;;
    *)
      printf 'Usage: tx password startup | sudo\n' >&2
      return 2
      ;;
  esac
}
