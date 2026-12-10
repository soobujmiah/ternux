# =============================================================================
# Ternux manager: cron diagnostic and job lifecycle (manager.cron)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

# ---------------------------------------------------------------------------
# manager.cron (CONSOL-303, read-only first increment). Ternux ships no
# scheduling/automation feature today -- same greenfield situation as
# manager.ssh. Termux's cron daemon (the `cronie` package) is optional and,
# on this device, not installed, mirroring how OpenSSH happened to already
# be installed for manager.ssh but cron is not: both paths are exercised by
# this project's real environment, not simulated. Reports whether cron is
# installed/running and whether ternux has its own job registry (it doesn't
# yet -- registry_job_count stays 0 against a directory that doesn't exist,
# same honest-placeholder pattern as manager.backup's config-backups/).
# Deliberately does not read any personal crontab's job content -- only
# whether one exists -- for the same privacy reason manager.ssh never reads
# authorized_keys content: a user's own unrelated cron jobs are not ternux's
# to inventory. Scope informed by (not copied from) ternuxx's cron_daemon.py/
# cron_registry.py, which the consolidation audit found keep "no boot
# integration" at this layer by the same design logic.
# ---------------------------------------------------------------------------
tnx_manager_cron() {
  local cron_installed=false cron_running=false user_crontab_present=false
  local registry_dir="$TERNUX_STATE_DIR/cron" registry_job_count=0

  tnx_has_cmd crond && cron_installed=true
  pgrep -x crond >/dev/null 2>&1 && cron_running=true
  if tnx_has_cmd crontab && crontab -l >/dev/null 2>&1; then user_crontab_present=true; fi
  if [ -d "$registry_dir" ]; then
    registry_job_count="$(find "$registry_dir" -mindepth 1 -maxdepth 1 -type f 2>/dev/null | wc -l)"
  fi

  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.cron"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "cron_installed" "$cron_installed"
    tnx_json_add_raw "cron_running" "$cron_running"
    tnx_json_add "registry_directory" "$registry_dir"
    tnx_json_add_raw "registry_job_count" "$registry_job_count"
    tnx_json_add_raw "user_crontab_present" "$user_crontab_present"
    tnx_json_add_raw "safety" '{"read_only":true,"crontab_content_read":false,"daemon_started_or_stopped":false}'
    tnx_json_end
  else
    tnx_header "Cron Diagnostics"
    tnx_print_field 'cron installed:' "$cron_installed"
    tnx_print_field 'cron running:' "$cron_running"
    tnx_print_field 'Ternux-owned jobs:' "$registry_job_count"
    tnx_print_field 'Personal crontab exists:' "$user_crontab_present"
  fi
}

# ---------------------------------------------------------------------------
# manager.cron enable/disable (CONSOL-303 mutation). Deliberately NOT a
# generic "schedule any command" primitive -- that would be exactly the
# unrestricted shell management surface the owner's own consolidation
# directive warns against. Exactly one named, hardcoded job exists so far
# (periodic `tx manager backup create`, the classic, zero-destructive-risk
# cron use case already proven safe in MANAGER-009); the map below is where
# a future job would be added, never a free-text schedule+command pair from
# the caller. Enable/disable manage ternux's own crontab lines the same
# append-safely/idempotent way manager.ssh enroll manages authorized_keys:
# every ternux-owned line is paired with a preceding `# ternux:cron:JOB`
# marker comment so it can be found and removed without touching any of
# the user's own unrelated crontab entries, which are never read for
# content, only checked for the marker's presence.
#
# Enabling a job is useless if nothing will ever run it, and disabling must
# never report success while the crontab write itself failed -- so enable
# ensures the cronie daemon is actually running (starting it if installed
# but idle, warning plainly if cronie isn't installed at all) and disable
# only drops the registry marker after the crontab update is confirmed.
# ---------------------------------------------------------------------------
declare -Ag TNX_CRON_JOB_COMMAND=(
  [backup-create]="manager backup create"
)
declare -Ag TNX_CRON_JOB_SCHEDULE=(
  [backup-create]="0 3 * * *"
)

_tnx_manager_cron_marker() { printf '# ternux:cron:%s' "$1"; }

# Starts cronie's crond if it's installed but not already running. crond
# daemonizes itself (forks and detaches), so this only needs a before/after
# pgrep check, not the pidfile+identity tracking manager.ssh uses for sshd.
_tnx_manager_cron_ensure_daemon() {
  tnx_has_cmd crond || { tnx_fail "cronie is not installed, so enabled jobs will never run. Install it with: pkg install cronie"; return 69; }
  pgrep -x crond >/dev/null 2>&1 && return 0
  crond >/dev/null 2>&1
  local waited=0
  while [ "$waited" -lt 20 ]; do
    pgrep -x crond >/dev/null 2>&1 && return 0
    sleep 0.1
    waited=$((waited + 1))
  done
  tnx_fail "cronie is installed but crond did not start; enabled jobs will not run until it does."
  return 1
}

tnx_manager_cron_enable() {
  local job="$1" marker existing line registry_dir="$TERNUX_STATE_DIR/cron" daemon_warning=""
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron enable --job backup-create (the only supported job)"; return 2; }
  tnx_has_cmd crontab || { tnx_fail "crontab is not installed. Install it with: pkg install cronie"; return 69; }
  _tnx_manager_cron_ensure_daemon || daemon_warning="$?"
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  mkdir -p "$registry_dir" || { tnx_fail "Could not create $registry_dir."; return 1; }
  if printf '%s\n' "$existing" | grep -qxF "$marker"; then
    : > "$registry_dir/$job" 2>/dev/null || true
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "yes" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
    else tnx_ok "Cron job '$job' is already enabled."; fi
    return 0
  fi
  line="${TNX_CRON_JOB_SCHEDULE[$job]} ${PREFIX:-/data/data/com.termux/files/usr}/bin/ternux ${TNX_CRON_JOB_COMMAND[$job]} >>${TERNUX_LOG_DIR}/cron-${job}.log 2>&1"
  { [ -n "$existing" ] && printf '%s\n' "$existing"; printf '%s\n%s\n' "$marker" "$line"; } | crontab - || {
    tnx_fail "Could not update the crontab."
    return 1
  }
  : > "$registry_dir/$job" || true
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "no" "schedule" "${TNX_CRON_JOB_SCHEDULE[$job]}" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
  else
    tnx_ok "Cron job '$job' enabled (${TNX_CRON_JOB_SCHEDULE[$job]})."
    [ -z "$daemon_warning" ] || tnx_info "cronie's crond is not running, so this job will not execute until it is."
  fi
}

tnx_manager_cron_disable() {
  local job="$1" marker existing filtered registry_dir="$TERNUX_STATE_DIR/cron"
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  if ! printf '%s\n' "$existing" | grep -qxF "$marker"; then
    rm -f "$registry_dir/$job"
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "no"
    else tnx_info "Cron job '$job' was not enabled."; fi
    return 0
  fi
  filtered="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
  printf '%s\n' "$filtered" | crontab - || { tnx_fail "Could not update the crontab; the job remains enabled."; return 1; }
  rm -f "$registry_dir/$job"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "yes"
  else tnx_ok "Cron job '$job' disabled."; fi
}
