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
  [[ "$timezone" =~ ^[A-Za-z][A-Za-z0-9_+-]*(/[A-Za-z0-9_+-]+){0,2}$ ]] || { echo "Ternux schedule job timezone must look like a valid IANA zone name." >&2; return 2; }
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
  local job="$1" marker existing daemon_warning="" now created_at read_rc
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
    # A line written before run history existed calls the operation directly.
    printf '%s\n' "$existing" | grep -qxF "$(_tnx_schedule_crontab_line "$job" "${TNX_CRON_JOB_SCHEDULE[$job]}")" ||
      _tnx_schedule_install_crontab_line "$job" "${TNX_CRON_JOB_SCHEDULE[$job]}" ||
      { tnx_fail "Could not update the crontab."; return 1; }
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "yes" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
    else tnx_ok "Cron job '$job' is already enabled."; fi
    return 0
  fi
  _tnx_schedule_install_crontab_line "$job" "${TNX_CRON_JOB_SCHEDULE[$job]}" || {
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
  local job="$1" marker existing filtered now read_rc was_enabled=no
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  now="$( __tnx_ts )"
  _tnx_schedule_read_job "$job"; read_rc=$?
  [ "$read_rc" -eq 0 ] || [ "$read_rc" -eq 2 ] || { tnx_fail "Ternux's own schedule job record for '$job' is unsafe or malformed; inspect it before disabling."; return 1; }
  # The crontab line goes first: if it cannot be removed, the record must keep
  # saying the job is enabled, because it is.
  if printf '%s\n' "$existing" | grep -qxF "$marker"; then
    was_enabled=yes
    filtered="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
    printf '%s\n' "$filtered" | crontab - || { tnx_fail "Could not update the crontab; the job remains enabled."; return 1; }
  fi
  # Only touch the record if one already exists; disabling a job that was
  # never enabled must not conjure a fresh record out of nothing.
  if [ "$read_rc" -eq 0 ]; then
    _tnx_schedule_write_job "$job" "${TNX_CRON_JOB_NAME[$job]}" "${TNX_SCHEDULE_PROVIDER_OPERATION[$job]}" "${TNX_CRON_JOB_SCHEDULE[$job]}" "$(tnx_detect_timezone)" false "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" ||
      { tnx_fail "Could not write Ternux's own schedule job record for '$job'."; return 1; }
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "$was_enabled"
  elif [ "$was_enabled" = yes ]; then tnx_ok "Cron job '$job' disabled."
  else tnx_info "Cron job '$job' was not enabled."; fi
}

# ---------------------------------------------------------------------------
# SCHED-001 (second slice): general multi-job create/update/enable/disable/
# remove, built on the exact same durable record (_tnx_schedule_write_job/
# _tnx_schedule_read_job) and crontab-marker convention the single hardcoded
# backup-create job above already uses -- so a legacy job enabled through
# `tx manager cron enable` and a job created through `tx manager schedule
# create` are indistinguishable records, and either CLI surface can act on
# either job. Still scoped to the "Built-in Ternux operations" provider
# family from SCHEDULER-DESIGN.md section 2: a job may only reference an
# operation_id from this explicit allowlist, never an arbitrary command.
# Concurrency/missed-run policy, run-now/cancel, run history, script-job
# providers and real cronie execution evidence remain open; see SCHED-001 in
# REQUIREMENTS-TRACKER.md.
# ---------------------------------------------------------------------------
declare -Ag TNX_SCHEDULE_ALLOWED_OPERATIONS=(
  [manager.backup.create]="manager backup create"
  [manager.doctor]="manager doctor"
  [manager.update.check]="manager update check"
)

_tnx_schedule_validate_id() {
  [[ "$1" =~ ^[a-z][a-z0-9-]{0,63}$ ]]
}

# Validates one five-field cron position against its numeric range. Accepts
# '*', a bare number, a 'lo-hi' range, a '/step' divisor on either form, and
# comma-separated lists of the above -- the documented grammar from
# SCHEDULER-DESIGN.md section 4, deliberately not the full vixie-cron
# extension set (no names, no '@reboot', no six-field seconds).
_tnx_schedule_validate_cron_field() {
  local field="$1" min="$2" max="$3" part step range lo hi
  local -a parts=()
  IFS=',' read -r -a parts <<< "$field"
  [ "${#parts[@]}" -ge 1 ] || return 1
  for part in "${parts[@]}"; do
    step=""; range="$part"
    if [[ "$part" == */* ]]; then
      range="${part%/*}"; step="${part#*/}"
      [[ "$step" =~ ^[0-9]+$ ]] && [ "$step" -ge 1 ] || return 1
    fi
    if [ "$range" = "*" ]; then
      continue
    elif [[ "$range" =~ ^[0-9]+-[0-9]+$ ]]; then
      lo="${range%-*}"; hi="${range#*-}"
      [ "$lo" -ge "$min" ] && [ "$lo" -le "$max" ] && [ "$hi" -ge "$min" ] && [ "$hi" -le "$max" ] && [ "$lo" -le "$hi" ] || return 1
    elif [[ "$range" =~ ^[0-9]+$ ]]; then
      [ "$range" -ge "$min" ] && [ "$range" -le "$max" ] || return 1
    else
      return 1
    fi
  done
  return 0
}

_tnx_schedule_validate_cron_expr() {
  local expr="$1" minute hour dom month dow extra
  read -r minute hour dom month dow extra <<< "$expr" || return 1
  [ -n "${minute:-}" ] && [ -n "${hour:-}" ] && [ -n "${dom:-}" ] && [ -n "${month:-}" ] && [ -n "${dow:-}" ] && [ -z "${extra:-}" ] || return 1
  _tnx_schedule_validate_cron_field "$minute" 0 59 || return 1
  _tnx_schedule_validate_cron_field "$hour" 0 23 || return 1
  _tnx_schedule_validate_cron_field "$dom" 1 31 || return 1
  _tnx_schedule_validate_cron_field "$month" 1 12 || return 1
  _tnx_schedule_validate_cron_field "$dow" 0 7 || return 1
  return 0
}

# Shape-checks the timezone the same way _tnx_schedule_write_job already
# does, then also checks it against a real zoneinfo database when one is
# present on this system -- true validation where possible (every CI runner
# and most real devices with tzdata installed), a tolerant shape-only check
# when no zoneinfo database is available at all (a bare Termux install
# without tzdata), never a hard failure for a zone this function simply
# cannot look up.
_tnx_schedule_validate_timezone() {
  local tz="$1" db
  [[ "$tz" =~ ^[A-Za-z][A-Za-z0-9_+-]*(/[A-Za-z0-9_+-]+){0,2}$ ]] || return 1
  [ "$tz" = UTC ] && return 0
  for db in /usr/share/zoneinfo "${PREFIX:-}/usr/share/zoneinfo" "${PREFIX:-}/share/zoneinfo"; do
    [ -n "$db" ] && [ -d "$db" ] || continue
    [ -f "$db/$tz" ]
    return $?
  done
  return 0
}

# cronie runs every managed line on the device clock. A per-job CRON_TZ line is
# not written: cron applies it to every line that follows, so it would move the
# user's own entries too. Until that is solved, say plainly when the stored
# timezone is not the one cron will use.
_tnx_schedule_timezone_applied() {
  [ "$1" = "$(tnx_detect_timezone)" ] && echo true || echo false
}
_tnx_schedule_warn_timezone() {
  [ "$(_tnx_schedule_timezone_applied "$1")" = true ] ||
    tnx_warn "cron runs on this device's clock ($(tnx_detect_timezone)); '$1' is recorded but not applied to the schedule."
}

# cron starts the job through `schedule run`, never the operation itself, so
# every trigger gets the same overlap lock and run history.
_tnx_schedule_crontab_line() {
  printf '%s %s/bin/ternux manager schedule run --id %s --scheduled >>%s/cron-%s.log 2>&1' \
    "$2" "${PREFIX:-/data/data/com.termux/files/usr}" "$1" "$TERNUX_LOG_DIR" "$1"
}

# Installs (or replaces) one job's managed crontab line, preserving every
# unrelated line byte-for-byte -- mirrors tnx_manager_cron_enable's own
# install step but keyed on any job id, not just backup-create, and replaces
# an existing managed line in place instead of only ever appending, so
# `schedule update`/re-enabling with a new schedule does not leave a stale
# duplicate marker behind.
_tnx_schedule_install_crontab_line() {
  local id="$1" schedule="$2" marker existing line
  marker="$(_tnx_manager_cron_marker "$id")"
  existing="$(crontab -l 2>/dev/null)"
  if printf '%s\n' "$existing" | grep -qxF "$marker"; then
    existing="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
  fi
  line="$(_tnx_schedule_crontab_line "$id" "$schedule")"
  { [ -n "$existing" ] && printf '%s\n' "$existing"; printf '%s\n%s\n' "$marker" "$line"; } | crontab -
}

_tnx_schedule_remove_crontab_line() {
  local id="$1" marker existing filtered
  marker="$(_tnx_manager_cron_marker "$id")"
  existing="$(crontab -l 2>/dev/null)"
  printf '%s\n' "$existing" | grep -qxF "$marker" || return 0
  filtered="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
  printf '%s\n' "$filtered" | crontab -
}

# manager.schedule.create (mutating). Creates a brand-new job record; fails
# with ALREADY_EXISTS rather than silently overwriting one that already has
# the same id -- `schedule update` is the explicit path for changing an
# existing job. A freshly created job only touches the real crontab when
# --enabled is given; an unenabled draft never reaches cron at all.
tnx_manager_schedule_create() {
  local id="$1" name="$2" operation_id="$3" schedule="$4" timezone="${5:-}" enabled="${6:-false}"
  local now read_rc command daemon_warning=""

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  [ -n "$name" ] || { tnx_manager_error "INVALID_ARGUMENTS" "Job name is required."; return 2; }
  command="${TNX_SCHEDULE_ALLOWED_OPERATIONS[$operation_id]:-}"
  [ -n "$command" ] || { tnx_manager_error "INVALID_ARGUMENTS" "Unknown schedulable operation '$operation_id'."; return 2; }
  _tnx_schedule_validate_cron_expr "$schedule" || { tnx_manager_error "INVALID_ARGUMENTS" "Schedule must be a valid five-field cron expression."; return 2; }
  [ -n "$timezone" ] || timezone="$(tnx_detect_timezone)"
  _tnx_schedule_validate_timezone "$timezone" || { tnx_manager_error "INVALID_ARGUMENTS" "Unknown IANA timezone '$timezone'."; return 2; }
  case "$enabled" in true|false) ;; *) tnx_manager_error "INVALID_ARGUMENTS" "enabled must be true or false."; return 2 ;; esac

  _tnx_schedule_read_job "$id"; read_rc=$?
  [ "$read_rc" -eq 2 ] || { tnx_manager_error "ALREADY_EXISTS" "A scheduled job named '$id' already exists; use 'tx manager schedule update' instead."; return 1; }

  # Checked before anything is written: a record saying enabled=true for a job
  # that never reached cron would claim a backup runs when it does not.
  [ "$enabled" != true ] || tnx_has_cmd crontab || { tnx_manager_error "DEPENDENCY_MISSING" "crontab is not installed. Install it with: pkg install cronie" 69; return 69; }

  now="$( __tnx_ts )"
  _tnx_schedule_write_job "$id" "$name" "$operation_id" "$schedule" "$timezone" "$enabled" "$now" "$now" ||
    { tnx_manager_error "INTERNAL" "Could not write the scheduled job record for '$id'."; return 1; }

  if [ "$enabled" = true ]; then
    _tnx_manager_cron_ensure_daemon || daemon_warning=1
    _tnx_schedule_install_crontab_line "$id" "$schedule" || {
      _tnx_schedule_write_job "$id" "$name" "$operation_id" "$schedule" "$timezone" false "$now" "$now" || true
      tnx_manager_error "INTERNAL" "Could not update the crontab for job '$id'."
      return 1
    }
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.schedule.create" "ok" "id" "$id" "enabled" "$enabled" "timezone_applied" "$(_tnx_schedule_timezone_applied "$timezone")" "daemon_running" "$(pgrep -x crond >/dev/null 2>&1 && echo true || echo false)"
  else
    tnx_ok "Scheduled job '$id' created ($schedule, $timezone)."
    _tnx_schedule_warn_timezone "$timezone"
    [ "$enabled" != true ] || [ -z "$daemon_warning" ] || tnx_info "cronie's crond is not running, so this job will not execute until it is."
  fi
}

# manager.schedule.update (mutating). Changes name/schedule/timezone on an
# existing job; the operation_id and enabled state are deliberately
# immutable here (per SCHEDULER-DESIGN.md's "immutable reviewed definition"
# -- switching what a job runs is a new job, not an edit; flipping enabled
# state is schedule enable/disable's job, not update's). If the job is
# currently enabled, its crontab line is reinstalled with the new schedule
# so an enabled job can never keep running on a schedule the record no
# longer reflects.
tnx_manager_schedule_update() {
  local id="$1" name="$2" schedule="$3" timezone="${4:-}"
  local now read_rc

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  [ -n "$name" ] || { tnx_manager_error "INVALID_ARGUMENTS" "Job name is required."; return 2; }
  _tnx_schedule_validate_cron_expr "$schedule" || { tnx_manager_error "INVALID_ARGUMENTS" "Schedule must be a valid five-field cron expression."; return 2; }

  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists; create it first."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before updating."; return 1 ;;
  esac

  [ -n "$timezone" ] || timezone="${_TNX_SCHEDULE_JOB_FIELDS[5]}"
  _tnx_schedule_validate_timezone "$timezone" || { tnx_manager_error "INVALID_ARGUMENTS" "Unknown IANA timezone '$timezone'."; return 2; }

  now="$( __tnx_ts )"
  # cron first: if either write fails, the record still describes the line that
  # is really installed.
  if [ "${_TNX_SCHEDULE_JOB_FIELDS[6]}" = true ]; then
    _tnx_schedule_install_crontab_line "$id" "$schedule" || {
      tnx_manager_error "INTERNAL" "Could not update the crontab for job '$id'."
      return 1
    }
  fi
  _tnx_schedule_write_job "$id" "$name" "${_TNX_SCHEDULE_JOB_FIELDS[3]}" "$schedule" "$timezone" "${_TNX_SCHEDULE_JOB_FIELDS[6]}" "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" || {
    [ "${_TNX_SCHEDULE_JOB_FIELDS[6]}" != true ] || _tnx_schedule_install_crontab_line "$id" "${_TNX_SCHEDULE_JOB_FIELDS[4]}" || true
    tnx_manager_error "INTERNAL" "Could not write the scheduled job record for '$id'."
    return 1
  }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.update" "ok" "id" "$id" "schedule" "$schedule" "timezone" "$timezone" "timezone_applied" "$(_tnx_schedule_timezone_applied "$timezone")"
  else
    tnx_ok "Scheduled job '$id' updated ($schedule, $timezone)."
    _tnx_schedule_warn_timezone "$timezone"
  fi
}

# manager.schedule.enable / manager.schedule.disable (mutating). Generalize
# tnx_manager_cron_enable/disable above to any existing job record instead
# of only the hardcoded backup-create dict -- the command to install is
# resolved from the job's own stored operation_id via
# TNX_SCHEDULE_ALLOWED_OPERATIONS, not from caller input.
tnx_manager_schedule_enable() {
  local id="$1" read_rc command now daemon_warning=""

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists; create it first."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before enabling."; return 1 ;;
  esac
  command="${TNX_SCHEDULE_ALLOWED_OPERATIONS[${_TNX_SCHEDULE_JOB_FIELDS[3]}]:-}"
  [ -n "$command" ] || { tnx_manager_error "INVALID_STATE" "Job '$id' references an operation that is no longer schedulable."; return 1; }
  tnx_has_cmd crontab || { tnx_manager_error "DEPENDENCY_MISSING" "crontab is not installed. Install it with: pkg install cronie" 69; return 69; }
  _tnx_manager_cron_ensure_daemon || daemon_warning=1

  # The crontab line goes in first, so a failure here leaves the record
  # describing what is really installed.
  _tnx_schedule_install_crontab_line "$id" "${_TNX_SCHEDULE_JOB_FIELDS[4]}" || {
    tnx_manager_error "INTERNAL" "Could not update the crontab for job '$id'."
    return 1
  }
  now="$( __tnx_ts )"
  _tnx_schedule_write_job "$id" "${_TNX_SCHEDULE_JOB_FIELDS[2]}" "${_TNX_SCHEDULE_JOB_FIELDS[3]}" "${_TNX_SCHEDULE_JOB_FIELDS[4]}" "${_TNX_SCHEDULE_JOB_FIELDS[5]}" true "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" ||
    { tnx_manager_error "INTERNAL" "Could not write the scheduled job record for '$id'."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.schedule.enable" "ok" "id" "$id" "timezone_applied" "$(_tnx_schedule_timezone_applied "${_TNX_SCHEDULE_JOB_FIELDS[5]}")" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
  else
    tnx_ok "Scheduled job '$id' enabled."
    _tnx_schedule_warn_timezone "${_TNX_SCHEDULE_JOB_FIELDS[5]}"
    [ -z "$daemon_warning" ] || tnx_info "cronie's crond is not running, so this job will not execute until it is."
  fi
}

tnx_manager_schedule_disable() {
  local id="$1" read_rc now

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists." ; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before disabling."; return 1 ;;
  esac

  _tnx_schedule_remove_crontab_line "$id" || { tnx_manager_error "INTERNAL" "Could not update the crontab; job '$id' remains enabled."; return 1; }
  now="$( __tnx_ts )"
  _tnx_schedule_write_job "$id" "${_TNX_SCHEDULE_JOB_FIELDS[2]}" "${_TNX_SCHEDULE_JOB_FIELDS[3]}" "${_TNX_SCHEDULE_JOB_FIELDS[4]}" "${_TNX_SCHEDULE_JOB_FIELDS[5]}" false "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" ||
    { tnx_manager_error "INTERNAL" "Could not write the scheduled job record for '$id'."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.disable" "ok" "id" "$id"
  else tnx_ok "Scheduled job '$id' disabled."; fi
}

# manager.schedule.remove (mutating). Removes both the crontab line (if any)
# and the durable record -- unlike disable, the job ceases to exist
# afterward; a later create with the same id starts a fresh job, not a
# revival of history this slice does not keep anyway.
tnx_manager_schedule_remove() {
  local id="$1" read_rc dir file

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before removing."; return 1 ;;
  esac

  _tnx_schedule_remove_crontab_line "$id" || { tnx_manager_error "INTERNAL" "Could not update the crontab while removing job '$id'."; return 1; }
  dir="$(_tnx_schedule_jobs_dir)"; file="$dir/$id"
  [ ! -L "$file" ] && { [ ! -e "$file" ] || [ -f "$file" ]; } || { tnx_manager_error "INTERNAL" "Unsafe scheduled job record path for '$id'."; return 1; }
  rm -f -- "$file" || { tnx_manager_error "INTERNAL" "Could not remove the scheduled job record for '$id'."; return 1; }
  dir="$(_tnx_schedule_runs_dir "$id")"
  if [ ! -L "$dir" ] && [ -d "$dir" ]; then rm -rf -- "$dir" || true; fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.remove" "ok" "id" "$id"
  else tnx_ok "Scheduled job '$id' removed."; fi
}

# ---------------------------------------------------------------------------
# Run history (SCHED-001). One tab-separated file per run, kept apart from the
# job record: schema_version run_id trigger state started_at finished_at
# exit_code. A per-job lock makes a second trigger a recorded SKIPPED run, and
# a RUNNING record found while that lock is free belongs to a run that died.
# ---------------------------------------------------------------------------
TNX_SCHEDULE_RUN_LIMIT=50

_tnx_schedule_runs_dir() { printf '%s/schedule/runs/%s' "$TERNUX_STATE_DIR" "$1"; }

_tnx_schedule_write_run() {
  local dir="$1" run="$2" tmp
  shift 2
  tmp="$(umask 077; mktemp "$dir/.run.XXXXXX")" || return 1
  { printf '1\t%s\t%s\t%s\t%s\t%s\t%s\n' "$run" "$@" > "$tmp" && mv -f -- "$tmp" "$dir/$run"; } || { rm -f -- "$tmp"; return 1; }
}

_tnx_schedule_run_ids() { find "$1" -mindepth 1 -maxdepth 1 -type f -name '[0-9]*' -printf '%f\n' 2>/dev/null | LC_ALL=C sort -r; }

tnx_manager_schedule_run() {
  local id="$1" trigger="$2" read_rc dir run started finished state=SUCCEEDED rc operation lock_fd old kept=0
  local -a fields=()
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before running."; return 1 ;;
  esac
  operation="${_TNX_SCHEDULE_JOB_FIELDS[3]}"
  # The record is a file on disk: check the allowlist again at the moment of use.
  [ -n "${TNX_SCHEDULE_ALLOWED_OPERATIONS[$operation]:-}" ] || { tnx_manager_error "INVALID_STATE" "Job '$id' names '$operation', which is not a schedulable operation."; return 1; }
  dir="$(_tnx_schedule_runs_dir "$id")"
  [ ! -L "${dir%/*}" ] && [ ! -L "$dir" ] || { tnx_manager_error "INVALID_STATE" "Unsafe Ternux schedule run directory; inspect $dir."; return 1; }
  mkdir -p -m 0700 -- "${dir%/*}" "$dir" "$TERNUX_LOG_DIR" || { tnx_manager_error "INTERNAL" "Could not prepare the run history for '$id'."; return 1; }
  started="$(__tnx_ts)"
  run="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  if tnx_has_cmd flock; then
    exec {lock_fd}>"$dir/.lock" || { tnx_manager_error "INTERNAL" "Could not lock job '$id'."; return 1; }
    if ! flock -xn "$lock_fd"; then
      exec {lock_fd}>&-
      _tnx_schedule_write_run "$dir" "$run" "$trigger" SKIPPED "$started" "$started" 0 || true
      tnx_manager_error "ALREADY_RUNNING" "Job '$id' is still running; this run was skipped."
      return 1
    fi
    while IFS= read -r old; do
      IFS=$'\t' read -r -a fields < "$dir/$old" || continue
      [ "${fields[3]:-}" != RUNNING ] || _tnx_schedule_write_run "$dir" "$old" "${fields[2]}" INTERRUPTED "${fields[4]}" "$started" 0 || true
    done < <(_tnx_schedule_run_ids "$dir")
  fi
  _tnx_schedule_write_run "$dir" "$run" "$trigger" RUNNING "$started" - - || { tnx_manager_error "INTERNAL" "Could not record the run of '$id'."; return 1; }
  # A subshell, so the operation's own JSON mode, idempotency key and lock files
  # cannot leak into this one. Its output belongs in the job's log.
  ( TERNUX_JSON=0; tnx_manager_dispatch "$operation" cli ) >>"$TERNUX_LOG_DIR/cron-$id.log" 2>&1 </dev/null
  rc=$?
  [ "$rc" -eq 0 ] || state=FAILED
  finished="$(__tnx_ts)"
  _tnx_schedule_write_run "$dir" "$run" "$trigger" "$state" "$started" "$finished" "$rc" || true
  [ -z "${lock_fd:-}" ] || exec {lock_fd}>&-
  while IFS= read -r old; do
    kept=$((kept + 1))
    [ "$kept" -le "$TNX_SCHEDULE_RUN_LIMIT" ] || rm -f -- "$dir/$old"
  done < <(_tnx_schedule_run_ids "$dir")
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.schedule.run" "$([ "$rc" -eq 0 ] && echo ok || echo error)" "id" "$id" "run_id" "$run" "state" "$state" "exit_code" "$rc" "log_file" "$TERNUX_LOG_DIR/cron-$id.log"
  elif [ "$rc" -eq 0 ]; then tnx_ok "Job '$id' finished."
  else tnx_fail "Job '$id' failed (code $rc); see $TERNUX_LOG_DIR/cron-$id.log."; fi
  return "$rc"
}

tnx_manager_schedule_history() {
  local id="$1" read_rc dir run code runs="[" any=0
  local -a fields=()
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it."; return 1 ;;
  esac
  dir="$(_tnx_schedule_runs_dir "$id")"
  [ ! -L "$dir" ] || { tnx_manager_error "INVALID_STATE" "Unsafe Ternux schedule run directory; inspect $dir."; return 1; }
  [ "${TERNUX_JSON:-0}" = 1 ] || tnx_header "Runs of $id"
  while IFS= read -r run; do
    IFS=$'\t' read -r -a fields < "$dir/$run" || continue
    [ "${#fields[@]}" -eq 7 ] && [ "${fields[1]}" = "$run" ] || continue
    if [ "${TERNUX_JSON:-0}" = 1 ]; then
      [ "$any" -eq 0 ] || runs+=","
      code="${fields[6]}"; [[ "$code" =~ ^[0-9]+$ ]] || code=null
      runs+="{\"run_id\":\"$(_tnx_schedule_jesc "$run")\",\"trigger\":\"$(_tnx_schedule_jesc "${fields[2]}")\",\"state\":\"$(_tnx_schedule_jesc "${fields[3]}")\",\"started_at\":\"$(_tnx_schedule_jesc "${fields[4]}")\",\"finished_at\":\"$(_tnx_schedule_jesc "${fields[5]}")\",\"exit_code\":$code}"
    else
      tnx_print_field "${fields[4]}:" "${fields[3]} (${fields[2]}, code ${fields[6]})"
    fi
    any=1
  done < <(_tnx_schedule_run_ids "$dir")
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.schedule.history"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "id" "$id"
    tnx_json_add_raw "runs" "$runs]"
    tnx_json_end
  else
    [ "$any" -eq 1 ] || echo "This job has not run yet."
  fi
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
