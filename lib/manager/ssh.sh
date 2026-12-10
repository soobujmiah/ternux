# =============================================================================
# Ternux manager: OpenSSH diagnostic and lifecycle (manager.ssh)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

# ---------------------------------------------------------------------------
# manager.ssh (CONSOL-300, read-only first increment). Ternux ships no SSH
# feature today (REQUIREMENTS-TRACKER.md's own GUI-002 note: "no SSH feature
# exists anywhere in the CLI"), so this is the greenfield start, scoped the
# same cautious way as manager.adb/manager.backup: read-only first, informed
# by (not copied from) ternuxx's ssh_diagnostics.py ("never reads credential
# files"). Uses `sshd -T`, OpenSSH's own config-dump mode, which validates
# and prints the fully-resolved configuration without binding a socket or
# forking -- never falls back to guessing from sshd_config comments unless
# `sshd -T` itself is unavailable (e.g. host keys not yet generated), in
# which case config_source says so explicitly rather than presenting a
# guess as fact. Only counts non-comment authorized_keys lines and checks
# host key *public* half presence by filename; never opens a private key or
# prints key material. Enrollment/service setup is a later, separate
# increment, same as manager.backup's create/restore.
# ---------------------------------------------------------------------------
tnx_manager_ssh() {
  local sshd_installed=false sshd_running=false config_source=null
  local port=null listen_json="[]" authorized_present=false authorized_count=0
  local host_keys_json="[" first=1 key_type pub_file effective
  local ssh_etc="${PREFIX:-/data/data/com.termux/files/usr}/etc/ssh"

  tnx_has_cmd sshd && sshd_installed=true
  pgrep -x sshd >/dev/null 2>&1 && sshd_running=true

  if [ "$sshd_installed" = true ]; then
    effective="$(sshd -T 2>/dev/null)"
    if [ -n "$effective" ]; then
      config_source='"sshd-effective"'
      port="$(printf '%s\n' "$effective" | awk 'tolower($1)=="port"{print $2; exit}')"
      [[ "$port" =~ ^[0-9]+$ ]] || port=null
      listen_json="$(printf '%s\n' "$effective" | awk '
        tolower($1)=="listenaddress"{
          v=$2
          if (v ~ /^\[/) { sub(/^\[/,"",v); sub(/\]:[0-9]+$/,"",v) } else { sub(/:[0-9]+$/,"",v) }
          printf "%s\"%s\"", (n++>0?",":""), v
        }')"
      listen_json="[${listen_json}]"
    fi
  fi
  if [ "$config_source" = null ] && [ -f "$ssh_etc/sshd_config" ]; then
    config_source='"sshd_config-best-effort"'
    port="$(awk 'tolower($1)=="port"{print $2; exit}' "$ssh_etc/sshd_config" 2>/dev/null)"
    [[ "$port" =~ ^[0-9]+$ ]] || port=8022
    listen_json='["0.0.0.0","::"]'
  fi

  if [ -f "$HOME/.ssh/authorized_keys" ]; then
    authorized_present=true
    # grep -c always prints a count and exits non-zero when that count is 0,
    # so "|| echo 0" would print a second, duplicate line here -- validate
    # the output shape instead of branching on grep's exit status.
    authorized_count="$(grep -vcE '^[[:space:]]*(#|$)' "$HOME/.ssh/authorized_keys" 2>/dev/null)"
    [[ "$authorized_count" =~ ^[0-9]+$ ]] || authorized_count=0
  fi

  for key_type in ecdsa ed25519 rsa; do
    pub_file="$ssh_etc/ssh_host_${key_type}_key.pub"
    [ "$first" -eq 1 ] || host_keys_json+=","; first=0
    if [ -f "$pub_file" ]; then host_keys_json+="{\"type\":\"$key_type\",\"public_key_present\":true}"
    else host_keys_json+="{\"type\":\"$key_type\",\"public_key_present\":false}"; fi
  done
  host_keys_json+="]"

  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.ssh"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "sshd_installed" "$sshd_installed"
    tnx_json_add_raw "sshd_running" "$sshd_running"
    tnx_json_add_raw "config_source" "$config_source"
    tnx_json_add_raw "port" "$port"
    tnx_json_add_raw "listen_addresses" "$listen_json"
    tnx_json_add_raw "host_keys" "$host_keys_json"
    tnx_json_add_raw "authorized_keys_present" "$authorized_present"
    tnx_json_add_raw "authorized_keys_entry_count" "$authorized_count"
    tnx_json_add_raw "safety" '{"read_only":true,"credentials_read":false,"service_started_or_stopped":false}'
    tnx_json_end
  else
    tnx_header "SSH Diagnostics"
    tnx_print_field 'sshd installed:' "$sshd_installed"
    tnx_print_field 'sshd running:' "$sshd_running"
    if [ "$port" != null ]; then
      tnx_print_field 'Effective port:' "$port"
      tnx_print_field 'Listen addresses:' "$(printf '%s' "$listen_json" | tr -d '[]"')"
      if printf '%s' "$listen_json" | grep -qE '0\.0\.0\.0|::'; then
        tnx_warn "sshd listens on all interfaces by default, not loopback-only. Review exposure before enabling the service."
      fi
    fi
    tnx_print_field 'authorized_keys present:' "$authorized_present"
    tnx_print_field 'authorized_keys entries:' "$authorized_count"
  fi
}

# ---------------------------------------------------------------------------
# manager.ssh enroll/start/stop (CONSOL-300 mutation). Enrollment is purely
# additive and idempotent (append-if-absent to authorized_keys), so it does
# not need the plan-id+journal treatment -- the only real risk is appending
# something that isn't actually a public key, guarded by a strict format
# check and a single-line requirement (a multi-line "key" could smuggle a
# second authorized_keys entry, e.g. one with a command= option, past a
# casual glance at what was actually added).
#
# start/stop matter more: Termux's sshd defaults to listening on ALL
# interfaces (verified on-device, see manager.ssh's own diagnostic), so
# `tx manager ssh start` deliberately overrides that with
# `-o ListenAddress=127.0.0.1` every time, unconditionally -- ternux never
# widens this on its own. A user who wants LAN-reachable SSH can still run
# sshd themselves outside ternux's management; this is the conservative
# default, not the only possible one. Process tracking mirrors
# tnx_cmd_manager_start/stop's identity-verified pidfile pattern exactly,
# but without managerd's crash-respawn loop: sshd is a simple opt-in
# service, not one that needs supervision the way the always-on-if-enabled
# manager daemon does. The launcher script writes its own identity, then
# execs sshd -- exec replaces the process image but keeps the PID, so the
# identity recorded before the exec stays valid for the sshd process after.
# ---------------------------------------------------------------------------
_tnx_manager_ssh_pid_file() { printf '%s\n' "$(_tnx_manager_control_dir)/sshd.pid"; }

tnx_manager_ssh_running() {
  local pid_file; pid_file="$(_tnx_manager_ssh_pid_file)"
  local identity_file="$pid_file.identity" pid identity_pid="" identity_start="" identity_pgid=""
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] || return 1
  [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid" || return 1
  printf '%s\n' "$pid"
}

tnx_manager_ssh_enroll() {
  local key="$1" keys_dir="$HOME/.ssh" keys_file
  [ -n "$key" ] || { tnx_fail 'Usage: tx manager ssh enroll --key "ssh-ed25519 AAAA... [comment]"'; return 2; }
  case "$key" in *$'\n'*) tnx_fail "Key must be a single line."; return 1 ;; esac
  [[ "$key" =~ ^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384|ecdsa-sha2-nistp521)[[:space:]]+[A-Za-z0-9+/]+=*([[:space:]]+.*)?$ ]] || {
    tnx_fail "Not a recognized public key format (expected: TYPE BASE64KEY [comment])."
    return 1
  }
  keys_file="$keys_dir/authorized_keys"
  mkdir -p "$keys_dir" && chmod 700 "$keys_dir" || { tnx_fail "Could not prepare $keys_dir."; return 1; }
  if [ ! -f "$keys_file" ]; then
    : > "$keys_file" && chmod 600 "$keys_file" || { tnx_fail "Could not create $keys_file."; return 1; }
  fi
  if grep -qxF "$key" "$keys_file" 2>/dev/null; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.enroll" "ok" "already_present" "yes"
    else tnx_ok "Key is already enrolled."; fi
    return 0
  fi
  printf '%s\n' "$key" >> "$keys_file" || { tnx_fail "Could not append to $keys_file."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.enroll" "ok" "already_present" "no"
  else tnx_ok "Key enrolled. Loopback SSH access (after 'tx manager ssh start') will accept it."; fi
}

tnx_cmd_manager_ssh_start() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager ssh start"; return 2; }
  tnx_has_cmd sshd || { tnx_fail "sshd is not installed. Install it with: pkg install openssh"; return 69; }
  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local pid_file; pid_file="$(_tnx_manager_ssh_pid_file)"
  local launcher="$control_dir/sshd-launch.sh"
  local log_file="$TERNUX_LOG_DIR/ssh.log"
  local existing; existing="$(tnx_manager_ssh_running)"
  if [ -n "$existing" ]; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.start" "ok" "already_running" "yes" "pid" "$existing" "listen_address" "127.0.0.1"
    else tnx_ok "SSH service is already running (pid $existing), loopback-only (127.0.0.1)."; fi
    return 0
  fi
  mkdir -p "$control_dir" "$TERNUX_LOG_DIR" || { tnx_fail "Could not prepare SSH service directories."; return 1; }
  rm -f "$pid_file" "$pid_file.identity"
  cat > "$launcher.tmp" <<'TNXSSHLAUNCH'
#!/data/data/com.termux/files/usr/bin/bash
proc_start_identity() { awk '{ sub(/^.*\) /, ""); print $20 }' "/proc/$1/stat" 2>/dev/null; }
start_id="$(proc_start_identity "$$")"
pgid="$(ps -o pgid= -p "$$" 2>/dev/null | tr -d '[:space:]')"
printf '%s\n' "$$" > "$TNX_PID_FILE" 2>/dev/null || true
if [ -n "$start_id" ] && [ "$pgid" = "$$" ]; then
  printf '%s %s %s\n' "$$" "$start_id" "$pgid" > "${TNX_PID_FILE}.identity.tmp" &&
    mv -f "${TNX_PID_FILE}.identity.tmp" "${TNX_PID_FILE}.identity" || true
fi
exec sshd -D -o ListenAddress=127.0.0.1
TNXSSHLAUNCH
  chmod 0700 "$launcher.tmp" && mv -f "$launcher.tmp" "$launcher" || {
    tnx_fail "Could not write the SSH launcher script."
    rm -f "$launcher.tmp"
    return 1
  }
  setsid env TNX_PID_FILE="$pid_file" nohup bash "$launcher" >>"$log_file" 2>&1 </dev/null &
  disown "$!" 2>/dev/null || true
  local waited=0 pid=""
  while [ "$waited" -lt 50 ]; do
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    [[ "$pid" =~ ^[0-9]+$ ]] && [ -r "$pid_file.identity" ] && break
    sleep 0.1
    waited=$((waited + 1))
  done
  if [[ "$pid" =~ ^[0-9]+$ ]] && tnx_process_is_live "$pid"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.start" "ok" "already_running" "no" "pid" "$pid" "listen_address" "127.0.0.1"
    else tnx_ok "SSH service started (pid $pid), loopback-only (127.0.0.1); logs: $log_file"; fi
    return 0
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.start" "error" "reason" "launcher_did_not_start"
  else tnx_fail "SSH service did not start; check $log_file"; fi
  return 1
}

tnx_cmd_manager_ssh_stop() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager ssh stop"; return 2; }
  local pid_file; pid_file="$(_tnx_manager_ssh_pid_file)"
  local identity_file="$pid_file.identity"
  local pid identity_pid="" identity_start="" identity_pgid="" found=0 waited=0
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  if [[ "$pid" =~ ^[0-9]+$ ]] && [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] &&
     [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; then
    tnx_signal_process_group TERM "$pid"
    while [ "$waited" -lt 50 ] && { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; do
      sleep 0.1
      waited=$((waited + 1))
    done
    if { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; then
      tnx_signal_process_group KILL "$pid"
    fi
    found=1
  fi
  rm -f "$pid_file" "$identity_file"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.ssh.stop" "ok" "found" "$([ "$found" -eq 1 ] && echo yes || echo no)"
  else
    [ "$found" -eq 1 ] && tnx_ok "SSH service stopped." || tnx_info "SSH service was not running under ternux's supervision."
  fi
  return 0
}
