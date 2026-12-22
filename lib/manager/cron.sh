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
  local registry_dir registry_job_count=0
  registry_dir="$(_tnx_schedule_jobs_dir)"

  tnx_has_cmd crond && cron_installed=true
  pgrep -x crond >/dev/null 2>&1 && cron_running=true
  if tnx_has_cmd crontab && crontab -l >/dev/null 2>&1; then user_crontab_present=true; fi
  if [ ! -L "$registry_dir" ] && [ -d "$registry_dir" ]; then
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
declare -Ag TNX_CRON_JOB_NAME=(
  [backup-create]="Scheduled configuration backup"
)

# ---------------------------------------------------------------------------
# SCHED-001 (first slice): a durable, schema-validated job record, replacing
# the old empty-marker-file placeholder. This is the "Built-in Ternux
# operations" provider family from docs/project/SCHEDULER-DESIGN.md -- an
# explicit, separate allowlist of what's schedulable, deliberately not
# derived from the general manager.capabilities catalog ("a command does not
# become schedulable merely because a CLI command exists"). Multi-job
# creation, timezone/DST tests, concurrency, cancellation, run history and
# script-job providers remain open; see SCHED-001 in REQUIREMENTS-TRACKER.md.
# ---------------------------------------------------------------------------
declare -Ag TNX_SCHEDULE_PROVIDER_OPERATION=(
  [backup-create]="manager.backup.create"
)

_tnx_manager_cron_marker() { printf '# ternux:cron:%s' "$1"; }

_tnx_schedule_jobs_dir() { printf '%s/schedule/jobs' "$TERNUX_STATE_DIR"; }

# Writes (or overwrites) one job's record as a single tab-separated line --
# the same flat-file convention lib/storage.sh already uses for its own
# state (storage-allowlist, storage-policy), not JSON, since nothing in this
# library needs a JSON parser to read its own records back; `manager.schedule.list`
# builds JSON output from these fields with the existing tnx_json_* helpers.
# Fields: schema_version id name operation_id schedule timezone enabled created_at updated_at
_tnx_schedule_write_job() {
  local id="$1" name="$2" operation_id="$3" schedule="$4" timezone="$5" enabled="$6" created_at="$7" updated_at="$8"
  local dir file tmp row
  case "$name" in *$'\t'*|*$'\n'*|*$'\r'*) echo "Ternux schedule job name must be a single line without tabs." >&2; return 2 ;; esac
  [[ "$timezone" =~ ^[A-Za-z_+-]+(/[A-Za-z_+-]+){0,2}$ ]] || { echo "Ternux schedule job timezone must look like a valid IANA zone name." >&2; return 2; }
  dir="$(_tnx_schedule_jobs_dir)"
  install -d -m 0700 -- "$TERNUX_STATE_DIR" "$TERNUX_STATE_DIR/schedule" "$dir" || return 1
  [ ! -L "$dir" ] && [ -d "$dir" ] || { echo "Unsafe Ternux schedule job directory; inspect $dir." >&2; return 1; }
  file="$dir/$id"
  [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { echo "Unsafe Ternux schedule job record; inspect $file." >&2; return 1; }
  row="$(printf '1\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s' "$id" "$name" "$operation_id" "$schedule" "$timezone" "$enabled" "$created_at" "$updated_at")"
  tmp="$(umask 077; mktemp "$dir/.${id}.XXXXXX")" || return 1
  if ! printf '%s\n' "$row" > "$tmp" || ! chmod 0600 "$tmp" || ! mv -f -- "$tmp" "$file"; then
    rm -f -- "$tmp"
    echo "Could not write Ternux schedule job record." >&2
    return 1
  fi
}

# Populates the global _TNX_SCHEDULE_JOB_FIELDS array (schema_version id name
# operation_id schedule timezone enabled created_at updated_at) from one
# job's on-disk record. Returns 0 on success, 2 if the record simply does
# not exist (a normal outcome, not an error), 1 for anything unsafe or
# malformed -- fails closed rather than silently trusting or skipping
# tampered state, matching this project's existing storage-allowlist/
# storage-policy safety discipline.
_tnx_schedule_read_job() {
  local id="$1" dir file bytes line
  _TNX_SCHEDULE_JOB_FIELDS=()
  dir="$(_tnx_schedule_jobs_dir)"
  [ ! -L "$dir" ] || { echo "Unsafe Ternux schedule job directory; inspect $dir." >&2; return 1; }
  [ -d "$dir" ] || return 2
  file="$dir/$id"
  if [ ! -e "$file" ] && [ ! -L "$file" ]; then return 2; fi
  [ ! -L "$file" ] && [ -f "$file" ] || { echo "Unsafe Ternux schedule job record; inspect $file." >&2; return 1; }
  bytes="$(wc -c < "$file" 2>/dev/null | tr -d '[:space:]')"
  [[ "$bytes" =~ ^[0-9]+$ ]] && [ "$bytes" -le 16384 ] || { echo "Ternux schedule job record exceeded its size limit; inspect $file." >&2; return 1; }
  IFS= read -r line < "$file" || { echo "Ternux schedule job record is malformed; inspect $file." >&2; return 1; }
  IFS=$'\t' read -r -a _TNX_SCHEDULE_JOB_FIELDS <<< "$line"
  if [ "${#_TNX_SCHEDULE_JOB_FIELDS[@]}" -ne 9 ] || [ "${_TNX_SCHEDULE_JOB_FIELDS[0]}" != 1 ] || [ "${_TNX_SCHEDULE_JOB_FIELDS[1]}" != "$id" ]; then
    echo "Ternux schedule job record is malformed; inspect $file." >&2
    _TNX_SCHEDULE_JOB_FIELDS=()
    return 1
  fi
}

# Lists every valid job record's ID under the registry directory, skipping
# (not crashing on) any single malformed entry -- enumeration degrades
# gracefully per-entry. A symlinked registry root itself is not "empty," it
# is tampered state, so that specific case fails closed (nonzero return)
# the same way the write path does, rather than being silently reported as
# zero jobs; a registry directory that simply does not exist yet (the
# ordinary "nothing enabled so far" case) returns success with no output.
_tnx_schedule_job_ids() {
  local dir entry id
  dir="$(_tnx_schedule_jobs_dir)"
  [ -e "$dir" ] || [ -L "$dir" ] || return 0
  [ ! -L "$dir" ] && [ -d "$dir" ] || { echo "Unsafe Ternux schedule job directory; inspect $dir." >&2; return 1; }
  while IFS= read -r entry; do
    id="$(basename -- "$entry")"
    [ -f "$entry" ] && [ ! -L "$entry" ] && printf '%s\n' "$id"
  done < <(find "$dir" -mindepth 1 -maxdepth 1 -type f 2>/dev/null)
}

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
  local job="$1" marker existing line daemon_warning="" now created_at read_rc
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron enable --job backup-create (the only supported job)"; return 2; }
  tnx_has_cmd crontab || { tnx_fail "crontab is not installed. Install it with: pkg install cronie"; return 69; }
  _tnx_manager_cron_ensure_daemon || daemon_warning="$?"
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  now="$( __tnx_ts )"
  _tnx_schedule_read_job "$job"; read_rc=$?
  case "$read_rc" in
    0) created_at="${_TNX_SCHEDULE_JOB_FIELDS[7]}" ;;
    2) created_at="$now" ;;
    *) tnx_fail "Ternux's own schedule job record for '$job' is unsafe or malformed; inspect it before re-enabling."; return 1 ;;
  esac
  _tnx_schedule_write_job "$job" "${TNX_CRON_JOB_NAME[$job]}" "${TNX_SCHEDULE_PROVIDER_OPERATION[$job]}" "${TNX_CRON_JOB_SCHEDULE[$job]}" "$(tnx_detect_timezone)" true "$created_at" "$now" ||
    { tnx_fail "Could not write Ternux's own schedule job record for '$job'."; return 1; }
  if printf '%s\n' "$existing" | grep -qxF "$marker"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "yes" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
    else tnx_ok "Cron job '$job' is already enabled."; fi
    return 0
  fi
  line="${TNX_CRON_JOB_SCHEDULE[$job]} ${PREFIX:-/data/data/com.termux/files/usr}/bin/ternux ${TNX_CRON_JOB_COMMAND[$job]} >>${TERNUX_LOG_DIR}/cron-${job}.log 2>&1"
  { [ -n "$existing" ] && printf '%s\n' "$existing"; printf '%s\n%s\n' "$marker" "$line"; } | crontab - || {
    tnx_fail "Could not update the crontab."
    return 1
  }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "no" "schedule" "${TNX_CRON_JOB_SCHEDULE[$job]}" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
  else
    tnx_ok "Cron job '$job' enabled (${TNX_CRON_JOB_SCHEDULE[$job]})."
    [ -z "$daemon_warning" ] || tnx_info "cronie's crond is not running, so this job will not execute until it is."
  fi
}

tnx_manager_cron_disable() {
  local job="$1" marker existing filtered now read_rc
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  now="$( __tnx_ts )"
  _tnx_schedule_read_job "$job"; read_rc=$?
  [ "$read_rc" -eq 0 ] || [ "$read_rc" -eq 2 ] || { tnx_fail "Ternux's own schedule job record for '$job' is unsafe or malformed; inspect it before disabling."; return 1; }
  # Only touch the record if one already exists; disabling a job that was
  # never enabled must not conjure a fresh record out of nothing.
  if [ "$read_rc" -eq 0 ]; then
    _tnx_schedule_write_job "$job" "${TNX_CRON_JOB_NAME[$job]}" "${TNX_SCHEDULE_PROVIDER_OPERATION[$job]}" "${TNX_CRON_JOB_SCHEDULE[$job]}" "$(tnx_detect_timezone)" false "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" ||
      { tnx_fail "Could not write Ternux's own schedule job record for '$job'."; return 1; }
  fi
  if ! printf '%s\n' "$existing" | grep -qxF "$marker"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "no"
    else tnx_info "Cron job '$job' was not enabled."; fi
    return 0
  fi
  filtered="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
  printf '%s\n' "$filtered" | crontab - || { tnx_fail "Could not update the crontab; the job remains enabled."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "yes"
  else tnx_ok "Cron job '$job' disabled."; fi
}

_tnx_schedule_jesc() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\t'/\\t}"
  value="${value//$'\r'/\\r}"
  printf '%s' "$value"
}

# manager.schedule.list (read-only; SCHED-001 first slice). Visibility only
# -- no plan/confirm/idempotency machinery, since nothing here mutates
# anything; create/update/enable/disable/run-now/cancel for a general
# multi-job model are later slices. Skips (does not crash the whole list
# on) any single malformed record, consistent with _tnx_schedule_job_ids.
tnx_manager_schedule_list() {
  local id jobs="[" first=1 fields_rc ids_output ids_rc
  ids_output="$(_tnx_schedule_job_ids)"; ids_rc=$?
  if [ "$ids_rc" -ne 0 ]; then
    tnx_fail "Ternux's own schedule job registry is unsafe or malformed; inspect it before listing jobs."
    return 1
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      _tnx_schedule_read_job "$id"; fields_rc=$?
      [ "$fields_rc" -eq 0 ] || continue
      [ "$first" -eq 1 ] || jobs+=","
      first=0
      jobs+="{\"id\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[1]}")\""
      jobs+=",\"name\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[2]}")\""
      jobs+=",\"operation_id\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[3]}")\""
      jobs+=",\"schedule\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[4]}")\""
      jobs+=",\"timezone\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[5]}")\""
      jobs+=",\"enabled\":${_TNX_SCHEDULE_JOB_FIELDS[6]}"
      jobs+=",\"created_at\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[7]}")\""
      jobs+=",\"updated_at\":\"$(_tnx_schedule_jesc "${_TNX_SCHEDULE_JOB_FIELDS[8]}")\"}"
    done <<< "$ids_output"
    jobs+="]"
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.schedule.list"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "jobs" "$jobs"
    tnx_json_end
  else
    tnx_header "Scheduled Jobs"
    local any=0
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      _tnx_schedule_read_job "$id"; fields_rc=$?
      [ "$fields_rc" -eq 0 ] || continue
      any=1
      tnx_print_field "${_TNX_SCHEDULE_JOB_FIELDS[2]}:" "${_TNX_SCHEDULE_JOB_FIELDS[4]} (${_TNX_SCHEDULE_JOB_FIELDS[5]}) -- enabled=${_TNX_SCHEDULE_JOB_FIELDS[6]}"
    done <<< "$ids_output"
    [ "$any" -eq 1 ] || echo "No scheduled jobs."
  fi
}
