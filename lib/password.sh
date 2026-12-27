#!/usr/bin/env bash

_tnx_password_read_new() {
  local label="$1" first="" second=""
  [ -t 0 ] || { tnx_fail "Password changes need an interactive terminal."; return 1; }
  IFS= read -r -s -p "$label: " first || { printf '\n' >&2; return 1; }
  printf '\n' >&2
  if ! _tnx_auth_password_within_limit "$first"; then
    unset first
    tnx_fail "Password must be between 1 and 1024 bytes."
    return 1
  fi
  IFS= read -r -s -p "Confirm $label: " second || { printf '\n' >&2; unset first second; return 1; }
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

# Apply one password mode to one managed guest: rewrite its sudoers rule to
# the canonical line for the mode (lib/core.sh tnx_sudoers_rule) and set or
# clear the guest user + root passwords to match. In "none" mode the
# passwords are cleared and sudo is passwordless; in "required" mode the
# given password is set for both accounts. PRoot logins never authenticate,
# so clearing is safe here and `tx password on` can set a password again.
_tnx_password_apply_guest() {
  local distro="$1" user_name="$2" mode="$3" password="${4:-}" rule
  local _TNX_DISTRO="$distro"
  rule="$(tnx_sudoers_rule "$user_name" "$mode")"
  tnx_guest_login --user root -- bash -c 'set -eu; rule="$1"; tmp="$(mktemp /tmp/ternux-sudoers.XXXXXX)"; trap "rm -f \"$tmp\"" EXIT; printf "%s\n" "$rule" > "$tmp"; chmod 0440 "$tmp"; chown root:root "$tmp"; visudo -cf "$tmp" >/dev/null; install -o root -g root -m 0440 "$tmp" /etc/sudoers.d/ternux' _ "$rule" || return 1
  if [ "$mode" = none ]; then
    # One account at a time: Debian's pam_unix refuses an empty root
    # password, so clearing must fall back to locking per account.
    tnx_guest_clear_password "$user_name" || return 1
    tnx_guest_clear_password root || return 1
  else
    [ -n "$password" ] || return 1
    builtin printf '%s:%s\nroot:%s\n' "$user_name" "$password" "$password" | tnx_guest_login --user root -- chpasswd || return 1
  fi
}

# The sudo mode actually configured in one guest: none | required | missing.
_tnx_password_guest_sudo_mode() {
  local distro="$1" user_name="$2" mode
  local _TNX_DISTRO="$distro"
  mode="$(tnx_guest_login --user "$user_name" -- sh -c 'if grep -Fqx "$1 ALL=(ALL:ALL) NOPASSWD: ALL" /etc/sudoers.d/ternux 2>/dev/null; then printf none; elif grep -Fqx "$1 ALL=(ALL:ALL) ALL" /etc/sudoers.d/ternux 2>/dev/null; then printf required; else printf missing; fi' _ "$user_name" 2>/dev/null || true)"
  case "$mode" in none|required|missing) printf '%s' "$mode" ;; *) printf 'missing' ;; esac
}

_tnx_password_guests() {
  tnx_distro_installed_managed_list 2>/dev/null || true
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
      tnx_state_set "password_mode" "required" 2>/dev/null || true
      ;;
    sudo)
      local distro user password
      distro="$(tnx_state_get distro 2>/dev/null || true)"
      user="$(tnx_state_get user 2>/dev/null || true)"
      [ -n "$distro" ] && [ -n "$user" ] || { tnx_fail "No installed Ternux guest was found."; return 1; }
      _tnx_password_read_new "New guest sudo/root password" || return 1
      password="$TNX_NEW_PASSWORD"
      unset TNX_NEW_PASSWORD
      # Setting a password only counts if sudo asks for it: rewrite the
      # sudoers rule to password-required as well (a no-password install
      # has NOPASSWD here, and setting the password alone would change
      # nothing the user can feel).
      if ! _tnx_password_apply_guest "$distro" "$user" required "$password"; then
        unset password
        tnx_fail "Could not change the sudo/root password for '$distro'."
        return 1
      fi
      unset password
      tnx_ok "Guest sudo and root passwords changed for '$distro'."
      tnx_state_set "password_mode" "required" 2>/dev/null || true
      ;;
    status)
      local startup_state=off distro user_name guest_mode guests_seen=0 sudo_summary=not-installed
      tnx_startup_password_exists && startup_state=on
      local -a guest_lines=() status_guests=()
      local seen_none=0 seen_required=0 seen_missing=0
      mapfile -t status_guests < <(_tnx_password_guests)
      for distro in "${status_guests[@]}"; do
        [ -n "$distro" ] || continue
        guests_seen=1
        user_name="$(tnx_distro_user "$distro")"
        guest_mode="$(_tnx_password_guest_sudo_mode "$distro" "$user_name")"
        case "$guest_mode" in
          none) seen_none=1; guest_lines+=("$distro: passwordless sudo") ;;
          required) seen_required=1; guest_lines+=("$distro: password-required sudo") ;;
          *) seen_missing=1; guest_lines+=("$distro: no Ternux sudo rule") ;;
        esac
      done
      if [ "$guests_seen" -eq 1 ]; then
        if [ "$seen_none" -eq 1 ] && [ "$seen_required" -eq 1 ]; then sudo_summary=mixed
        elif [ "$seen_none" -eq 1 ]; then sudo_summary=passwordless
        elif [ "$seen_required" -eq 1 ]; then sudo_summary=password-required
        else sudo_summary=missing; fi
      fi
      if [ "${TERNUX_JSON:-0}" = "1" ]; then
        tnx_json_object "password" "ok" \
          "startup_password" "$startup_state" \
          "guest_sudo" "$sudo_summary" \
          "mode" "$(tnx_password_mode)"
        return 0
      fi
      printf 'Startup password: %s\n' "$startup_state"
      if [ "$guests_seen" -eq 0 ]; then
        printf 'Guest sudo: no guest installed\n'
      else
        local guest_line
        for guest_line in "${guest_lines[@]}"; do printf 'Guest sudo (%s)\n' "$guest_line"; done
      fi
      printf 'Password mode: %s\n' "$(tnx_password_mode)"
      ;;
    off)
      tnx_confirm "Turn OFF all Ternux passwords? Native and guest shells will open without the startup password, and guest sudo will be passwordless in every installed guest" no || {
        tnx_info "Passwords were not changed."
        return 1
      }
      _tnx_auth_lock "$config" || { tnx_fail "Could not acquire the startup-authentication lock."; return 1; }
      [ ! -L "$file" ] || { tnx_fail "Refusing symlinked startup password file."; return 1; }
      if [ -e "$file" ]; then
        rm -f -- "$file" || { tnx_fail "Could not remove the startup password verifier."; return 1; }
        sync "$config" 2>/dev/null || true
      fi
      local distro user_name
      local -a off_guests=()
      mapfile -t off_guests < <(_tnx_password_guests)
      for distro in "${off_guests[@]}"; do
        [ -n "$distro" ] || continue
        user_name="$(tnx_distro_user "$distro")"
        [[ "$user_name" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { tnx_fail "Unsafe managed guest username for '$distro'."; return 1; }
        _tnx_password_apply_guest "$distro" "$user_name" none || { tnx_fail "Could not turn passwords off in '$distro'."; return 1; }
        tnx_ok "Passwords off for '$distro' (passwordless sudo, no startup password)."
      done
      tnx_state_set "password_mode" "none" 2>/dev/null || true
      tnx_state_set "install_password_mode" "none" 2>/dev/null || true
      tnx_ok "Ternux passwords are off. Turn them back on any time with: tx password on"
      ;;
    on)
      [ -t 0 ] || {
        tnx_fail "Turning passwords on needs an interactive terminal."
        return 1
      }
      local distro user_name guests_seen=0
      local -a on_guests=() on_users=() listed_guests=()
      mapfile -t listed_guests < <(_tnx_password_guests)
      for distro in "${listed_guests[@]}"; do
        [ -n "$distro" ] || continue
        user_name="$(tnx_distro_user "$distro")"
        [[ "$user_name" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { tnx_fail "Unsafe managed guest username for '$distro'."; return 1; }
        guests_seen=1
        on_guests+=("$distro"); on_users+=("$user_name")
      done
      if ! tnx_startup_password_exists; then
        command -v argon2 >/dev/null 2>&1 || {
          tnx_fail "Argon2 is required on the Termux host. Install it with: pkg install argon2"
          return 1
        }
        _tnx_auth_lock "$config" || { tnx_fail "Could not acquire the startup-authentication lock."; return 1; }
        if ! _tnx_auth_guest_ready; then
          tnx_confirm "Install Argon2 and refresh startup-authentication hooks in all managed guests before turning passwords on?" no || {
            tnx_info "Passwords were not turned on."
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
        tnx_ok "Startup password turned on for native Termux and all prepared managed guest shells."
      else
        tnx_info "The existing startup password was kept."
      fi
      if [ "$guests_seen" -eq 1 ]; then
        _tnx_password_read_new "New guest sudo/root password (used for every installed guest)" || return 1
        local guest_password="$TNX_NEW_PASSWORD" guest_index
        unset TNX_NEW_PASSWORD
        for guest_index in "${!on_guests[@]}"; do
          if ! _tnx_password_apply_guest "${on_guests[$guest_index]}" "${on_users[$guest_index]}" required "$guest_password"; then
            unset guest_password
            tnx_fail "Could not turn passwords on in '${on_guests[$guest_index]}'."
            return 1
          fi
          tnx_ok "Passwords on for '${on_guests[$guest_index]}' (password-required sudo)."
        done
        unset guest_password
      fi
      tnx_state_set "password_mode" "required" 2>/dev/null || true
      tnx_state_set "install_password_mode" "required" 2>/dev/null || true
      tnx_ok "Ternux passwords are on."
      ;;
    *)
      printf 'Usage: tx password startup | sudo | on | off | status\n' >&2
      return 2
      ;;
  esac
}
