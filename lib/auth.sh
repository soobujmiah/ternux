#!/usr/bin/env bash

# Shell comparison only avoids first-mismatch short-circuiting. It is not a
# formal constant-time primitive; startup authentication remains a convenience
# gate, not a security boundary.
_tnx_const_time_eq() {
  local a="$1" b="$2" i diff=0
  [ "${#a}" -eq "${#b}" ] || return 1
  for ((i = 0; i < ${#a}; i++)); do
    [ "${a:i:1}" = "${b:i:1}" ] || diff=1
  done
  return "$diff"
}

_tnx_auth_lock() {
  local config="$1" parent lock
  parent="${config%/*}"
  [ ! -L "$HOME" ] && [ ! -L "$parent" ] && [ ! -L "$config" ] || return 1
  mkdir -p -m 0700 "$parent" "$config" || return 1
  [ -d "$config" ] && [ ! -L "$config" ] || return 1
  chmod 0700 "$config" || return 1
  lock="$config/startup-password.lock"
  [ ! -L "$lock" ] || return 1
  exec {TNX_AUTH_LOCK_FD}>"$lock" || return 1
  chmod 0600 "$lock" || return 1
  command -v flock >/dev/null 2>&1 || return 127
  flock "$TNX_AUTH_LOCK_FD"
}

_tnx_auth_password_within_limit() {
  local LC_ALL=C password="$1"
  [ -n "$password" ] && (( ${#password} <= 1024 ))
}

_tnx_argon2_hash() {
  local password="$1" salt="$2" encoded
  _tnx_auth_password_within_limit "$password" || return 2
  [[ "$salt" =~ ^[0-9a-f]{32}$ ]] || return 2
  command -v argon2 >/dev/null 2>&1 || return 127
  encoded="$(printf '%s' "$password" | argon2 "$salt" -id -t 3 -m 15 -p 1 -l 32 -e -v 13 2>/dev/null)" || return 1
  [[ "$encoded" =~ ^\$argon2id\$v=19\$m=32768,t=3,p=1\$[A-Za-z0-9+/]{43}\$[A-Za-z0-9+/]{43}$ ]] || return 1
  printf '%s' "$encoded"
}

_tnx_argon2_verify() {
  local password="$1" encoded="$2" rest salt_b64 salt padded actual
  _tnx_auth_password_within_limit "$password" || return 1
  [[ "$encoded" =~ ^\$argon2id\$v=19\$m=32768,t=3,p=1\$[A-Za-z0-9+/]{43}\$[A-Za-z0-9+/]{43}$ ]] || return 1
  rest="${encoded#\$argon2id\$v=19\$m=32768,t=3,p=1\$}"
  salt_b64="${rest%%\$*}"
  padded="$salt_b64"
  while (( ${#padded} % 4 )); do padded+="="; done
  salt="$(printf '%s' "$padded" | base64 -d 2>/dev/null)" || return 1
  [[ "$salt" =~ ^[0-9a-f]{32}$ ]] || return 1
  actual="$(_tnx_argon2_hash "$password" "$salt")" || return 1
  _tnx_const_time_eq "$actual" "$encoded"
}

_tnx_auth_read_record() {
  local file="$1" bytes lines owner mode record
  [ -f "$file" ] && [ ! -L "$file" ] && [ -r "$file" ] || return 1
  bytes="$(wc -c < "$file" | tr -d '[:space:]')"
  lines="$(wc -l < "$file" | tr -d '[:space:]')"
  owner="$(stat -c '%u' "$file" 2>/dev/null)" || return 1
  mode="$(stat -c '%a' "$file" 2>/dev/null)" || return 1
  [[ "$bytes" =~ ^[0-9]+$ && "$lines" == 1 && "$owner" == "$(id -u)" && "$mode" =~ ^[0-7]{3,4}$ ]] || return 1
  (( (8#$mode & 077) == 0 && bytes <= 512 )) || return 1
  IFS= read -r record < "$file" || return 1
  printf '%s' "$record"
}

_tnx_auth_verify_record() {
  local password="$1" file="$2" record salt digest extra actual
  _tnx_auth_password_within_limit "$password" || return 1
  record="$(_tnx_auth_read_record "$file")" || return 1
  case "$record" in
    "v2 "*)
      _tnx_argon2_verify "$password" "${record#v2 }"
      ;;
    *)
      IFS=' ' read -r salt digest extra <<< "$record"
      [[ -z "$extra" && "$salt" =~ ^[0-9a-f]{32}$ && "$digest" =~ ^[0-9a-f]{64}$ ]] || return 1
      actual="$(printf '%s:%s' "$salt" "$password" | sha256sum | awk '{print $1}')" || return 1
      _tnx_const_time_eq "$actual" "$digest"
      ;;
  esac
}

_tnx_auth_write_v2() {
  local file="$1" password="$2" expected_source_hash="${3:-}" config salt encoded tmp current_hash
  _tnx_auth_password_within_limit "$password" || return 1
  config="${file%/*}"
  [ -d "$config" ] && [ ! -L "$config" ] || return 1
  [ ! -L "$file" ] || return 1
  salt="$(od -An -N16 -tx1 /dev/urandom 2>/dev/null | tr -d ' \n')"
  [[ "$salt" =~ ^[0-9a-f]{32}$ ]] || return 1
  encoded="$(_tnx_argon2_hash "$password" "$salt")" || return 1
  tmp="$(umask 077; mktemp "$config/.startup-password.XXXXXX")" || return 1
  if ! printf 'v2 %s\n' "$encoded" > "$tmp" || ! chmod 0600 "$tmp"; then
    rm -f -- "$tmp"
    return 1
  fi
  if [ -n "$expected_source_hash" ]; then
    current_hash="$(sha256sum "$file" 2>/dev/null | awk '{print $1}')" || { rm -f -- "$tmp"; return 1; }
    [ "$current_hash" = "$expected_source_hash" ] || { rm -f -- "$tmp"; return 1; }
  fi
  sync "$tmp" 2>/dev/null || true
  mv -f -- "$tmp" "$file" || { rm -f -- "$tmp"; return 1; }
  sync "$config" 2>/dev/null || true
}

_tnx_auth_guest_ready() {
  local distro _TNX_DISTRO user script
  while IFS= read -r distro; do
    [ -n "$distro" ] || continue
    user="$(tnx_distro_user "$distro")"
    [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || return 1
    # A plain single-quoted `sh -c '...'` argument cannot itself contain the
    # single-quoted literals this check needs (the argon2 salt, the awk
    # program) -- bash has no quote nesting, so the embedded quotes used to
    # silently close the outer one early and truncate the script. A heredoc
    # has no such problem (quote characters inside it are just text), and
    # matches the pattern _tnx_auth_prepare_guests already uses for its own
    # probe. $user is validated above and $distro only ever comes from
    # tnx_distro_installed_managed_list, so both are safe to interpolate
    # directly; every other `$` must reach the guest shell literally.
    script="$(cat <<EOF
H="\$(getent passwd '$user' | cut -d: -f6)"
command -v argon2 >/dev/null 2>&1 &&
  probe="\$(printf '%s' 'ternux-kdf-contract-check' | argon2 '0123456789abcdef0123456789abcdef' -id -t 1 -m 15 -p 1 -l 32 -e -v 13 2>/dev/null)" &&
  printf '%s\n' "\$probe" | awk -F '\044' 'NF == 6 && \$1 == "" && \$2 == "argon2id" && \$3 == "v=19" && \$4 == "m=32768,t=1,p=1" && length(\$5) == 43 && length(\$6) == 43 { ok=1 } END { exit !ok }' &&
  [ -x /usr/local/bin/ternux-authenticate ] && [ ! -L /usr/local/bin/ternux-authenticate ] &&
  [ -x /usr/local/bin/ternux-configure-prompt ] && [ ! -L /usr/local/bin/ternux-configure-prompt ] &&
  [ -n "\$H" ] && [ ! -L "\$H/.bashrc" ] && [ ! -L "\$H/.zshrc" ] &&
  grep -Fq "/usr/local/bin/ternux-authenticate" "\$H/.bashrc" &&
  grep -Fq "/usr/local/bin/ternux-authenticate" "\$H/.zshrc" &&
  { [ "$distro" != alpine ] || { [ ! -L "\$H/.profile" ] && grep -Fq "/usr/local/bin/ternux-authenticate" "\$H/.profile"; }; }
EOF
)" || return 1
    _TNX_DISTRO="$distro" tnx_guest_run_script "$script" --no-shared-storage --user root >/dev/null 2>&1 || return 1
  done < <(tnx_distro_installed_managed_list)
}

_tnx_auth_prepare_guests() {
  local distro family user helper_b64 configure_b64 script lib_dir
  lib_dir="${_TNX_LIB_DIR:-${BASH_SOURCE[0]%/*}}"
  [ -s "$lib_dir/ternux-assets/bin/ternux-authenticate" ] &&
    [ -s "$lib_dir/ternux-assets/bin/ternux-configure-prompt" ] || {
      tnx_fail "Guest startup-authentication assets are missing."
      return 1
    }
  helper_b64="$(base64 < "$lib_dir/ternux-assets/bin/ternux-authenticate" | tr -d '\n')" || return 1
  configure_b64="$(base64 < "$lib_dir/ternux-assets/bin/ternux-configure-prompt" | tr -d '\n')" || return 1
  while IFS= read -r distro; do
    [ -n "$distro" ] || continue
    local _TNX_DISTRO="$distro"
    tnx_distro_profile "$distro" || { tnx_fail "No package recipe for guest '$distro'."; return 1; }
    family="$TNX_DP_FAMILY"
    user="$(tnx_distro_user "$distro")"
    [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { tnx_fail "Unsafe managed guest username for '$distro'."; return 1; }
    script="$(cat <<EOF
set -eu
case '$family' in
  apt)
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends argon2
    ;;
  apk) apk add argon2 ;;
  pacman) pacman -S --noconfirm --needed argon2 ;;
  dnf) dnf install -y argon2 ;;
  zypper) zypper --non-interactive install -y argon2 ;;
  xbps) xbps-install -Sy argon2 ;;
  *) echo 'Unsupported package manager family for Argon2.' >&2; exit 2 ;;
esac
probe="\$(printf '%s' 'ternux-kdf-contract-check' | argon2 '0123456789abcdef0123456789abcdef' -id -t 1 -m 15 -p 1 -l 32 -e -v 13 2>/dev/null)"
printf '%s\n' "\$probe" | awk -F '\\044' 'NF == 6 && \$1 == "" && \$2 == "argon2id" && \$3 == "v=19" && \$4 == "m=32768,t=1,p=1" && length(\$5) == 43 && length(\$6) == 43 { ok=1 } END { exit !ok }'
install -d -m 0755 /usr/local/bin
[ -d /usr/local/bin ] && [ ! -L /usr/local/bin ] &&
  [ ! -L /usr/local/bin/ternux-authenticate ] &&
  [ ! -L /usr/local/bin/ternux-configure-prompt ] || exit 1
printf '%s' '$helper_b64' | base64 -d > /usr/local/bin/ternux-authenticate
printf '%s' '$configure_b64' | base64 -d > /usr/local/bin/ternux-configure-prompt
chmod 0755 /usr/local/bin/ternux-authenticate /usr/local/bin/ternux-configure-prompt
U='$user'
D='$distro'
H="\$(getent passwd "\$U" | cut -d: -f6)"
[ -n "\$H" ] || { echo 'Managed guest user home could not be resolved.' >&2; exit 1; }
/usr/local/bin/ternux-configure-prompt "\$D" "\$H" /root
command -v argon2 >/dev/null 2>&1
EOF
)" || return 1
    tnx_guest_run_script "$script" --no-shared-storage || {
      tnx_fail "Could not prepare Argon2 and the startup-authentication hook in '$distro'. The legacy verifier remains active."
      return 1
    }
  done < <(tnx_distro_installed_managed_list)
  _tnx_auth_guest_ready || {
    tnx_fail "Guest startup-authentication readiness verification failed after preparation."
    return 1
  }
}

tnx_cmd_auth() {
  local action="${1:-}" config="$HOME/.config/ternux" file="$HOME/.config/ternux/startup-password"
  local TNX_AUTH_LOCK_FD source_hash
  case "$action" in
    startup|migrate) ;;
    *) tnx_fail "Usage: tx auth startup | migrate"; return 2 ;;
  esac

  _tnx_auth_lock "$config" || { tnx_fail "Could not acquire the startup-authentication lock."; return 1; }
  if [ "$action" = migrate ] && [ ! -e "$file" ]; then
    command -v argon2 >/dev/null 2>&1 || { tnx_fail "Argon2 is required on the Termux host. Install it with: pkg install argon2"; return 1; }
    _tnx_auth_prepare_guests || return 1
    tnx_ok "Guest Argon2 support is prepared. Run 'tx password startup' to create a v2 verifier."
    return 0
  fi
  if [ ! -e "$file" ]; then
    # No verifier on the device means "no-password mode" (chosen at install
    # time, or with `tx password off`): the shell hook lets the shell through
    # silently, on every shell, instead of printing advice nobody asked for.
    # `tx password status` shows how to turn passwords back on.
    return 0
  fi
  if [ ! -r "$file" ]; then
    tnx_fail "Startup password file exists but is unreadable."
    return 1
  fi

  local record entered tty_fd="" is_v2=0
  record="$(_tnx_auth_read_record "$file")" || { tnx_fail "Startup password file is invalid or unsafe."; return 1; }
  source_hash="$(sha256sum "$file" 2>/dev/null | awk '{print $1}')" || { tnx_fail "Could not fingerprint the startup password record."; return 1; }
  [[ "$record" == "v2 "* ]] && is_v2=1
  if [ "$is_v2" -eq 1 ] && ! command -v argon2 >/dev/null 2>&1; then
    tnx_fail "Argon2 is required to verify this v2 startup password. Install it with: pkg install argon2"
    return 1
  fi
  if [ "$action" = migrate ] && [ "$is_v2" -eq 1 ]; then
    command -v argon2 >/dev/null 2>&1 || { tnx_fail "Argon2 is required on the Termux host. Install it with: pkg install argon2"; return 1; }
    _tnx_auth_prepare_guests || return 1
    tnx_ok "Startup password is already using Argon2id; all installed managed guest hooks are refreshed."
    return 0
  fi
  if { exec 3<>/dev/tty; } 2>/dev/null; then tty_fd=3
  elif [ -t 0 ]; then tty_fd=0
  else tnx_fail "Startup password authentication needs an interactive terminal."; return 1
  fi
  IFS= read -r -s -u "$tty_fd" -p 'Ternux startup password: ' entered || { printf '\n' >&2; [ "$tty_fd" = 3 ] && exec 3>&-; return 1; }
  printf '\n' >&2
  [ "$tty_fd" = 3 ] && exec 3>&-
  if ! _tnx_auth_password_within_limit "$entered"; then
    unset entered
    tnx_fail "Startup password exceeds the 1024-byte limit."
    return 1
  fi
  if ! _tnx_auth_verify_record "$entered" "$file"; then
    unset entered
    tnx_fail "Startup password is incorrect or the verifier could not be checked."
    return 1
  fi

  if [ "$is_v2" -eq 1 ]; then
    unset entered
    tnx_ok "Startup password authenticated with Argon2id."
    return 0
  fi

  command -v argon2 >/dev/null 2>&1 || {
    unset entered
    tnx_info "Legacy startup password authenticated; migration is pending. Install Argon2 with: pkg install argon2"
    return 0
  }
  if [ "$action" = migrate ]; then
    _tnx_auth_prepare_guests || { unset entered; return 1; }
  elif ! _tnx_auth_guest_ready; then
    unset entered
    tnx_info "Legacy startup password authenticated. Run 'tx auth migrate' to prepare all managed guests before upgrading."
    return 0
  fi
  if ! _tnx_auth_write_v2 "$file" "$entered" "$source_hash"; then
    unset entered
    tnx_fail "Could not atomically upgrade the startup password verifier; the legacy record was preserved."
    return 1
  fi
  unset entered
  tnx_ok "Startup password migrated to Argon2id v2."
}
