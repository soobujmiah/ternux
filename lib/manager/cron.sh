# =============================================================================
# Ternux manager: cron diagnostic and job lifecycle (manager.cron)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

# ---------------------------------------------------------------------------
# manager.cron (CONSOL-303, read-only). Reports whether cronie is installed and
# running and how many jobs Ternux itself has registered. Of a personal
# crontab it says only whether one exists: a user's own unrelated cron jobs
# are not Ternux's to inventory, for the same reason manager.ssh never reads
# authorized_keys content.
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
# manager.cron enable/disable (CONSOL-303 mutation). The original single named
# job, a daily `tx manager backup create`, kept as a shortcut. It is an
# ordinary scheduled job record: enabling it creates the record with the
# defaults below only when there is none, so a name or schedule changed with
# `tx manager schedule update` survives.
#
# Every Ternux-owned crontab line is paired with a preceding
# `# ternux:cron:JOB` marker comment, so it can be found and removed without
# touching any of the user's own entries.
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
# SCHED-001: durable, schema-validated job records. What a job may run is an
# explicit allowlist (docs/project/SCHEDULER-DESIGN.md section 2), deliberately
# not derived from the manager.capabilities catalog: a command does not become
# schedulable merely because it exists.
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
    [ -f "$entry" ] && [ ! -L "$entry" ] && _tnx_schedule_validate_id "$id" && printf '%s\n' "$id"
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
  local job="$1" daemon_warning="" now created_at read_rc already=no name schedule timezone
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron enable --job backup-create (the only supported job)"; return 2; }
  tnx_has_cmd crontab || { tnx_fail "crontab is not installed. Install it with: pkg install cronie"; return 69; }
  _tnx_manager_cron_ensure_daemon || daemon_warning="$?"
  now="$( __tnx_ts )"
  name="${TNX_CRON_JOB_NAME[$job]}"; schedule="${TNX_CRON_JOB_SCHEDULE[$job]}"; timezone="$(tnx_detect_timezone)"; created_at="$now"
  _tnx_schedule_read_job "$job"; read_rc=$?
  case "$read_rc" in
    0) name="${_TNX_SCHEDULE_JOB_FIELDS[2]}"; schedule="${_TNX_SCHEDULE_JOB_FIELDS[4]}"; timezone="${_TNX_SCHEDULE_JOB_FIELDS[5]}"; created_at="${_TNX_SCHEDULE_JOB_FIELDS[7]}" ;;
    2) ;;
    *) tnx_fail "Ternux's own schedule job record for '$job' is unsafe or malformed; inspect it before re-enabling."; return 1 ;;
  esac
  if crontab -l 2>/dev/null | grep -qxF "$(_tnx_manager_cron_marker "$job")"; then already=yes; fi
  # A line written before run history existed calls the operation directly.
  crontab -l 2>/dev/null | grep -qxF "$(_tnx_schedule_crontab_line "$job" "$schedule")" ||
    _tnx_schedule_install_crontab_line "$job" "$schedule" ||
    { tnx_fail "Could not update the crontab."; return 1; }
  _tnx_schedule_write_job "$job" "$name" "${TNX_SCHEDULE_PROVIDER_OPERATION[$job]}" "$schedule" "$timezone" true "$created_at" "$now" ||
    { tnx_fail "Could not write Ternux's own schedule job record for '$job'."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "$already" "schedule" "$schedule" "daemon_running" "$([ -z "$daemon_warning" ] && echo true || echo false)"
  elif [ "$already" = yes ]; then tnx_ok "Cron job '$job' is already enabled ($schedule)."
  else
    tnx_ok "Cron job '$job' enabled ($schedule)."
    [ -z "$daemon_warning" ] || tnx_info "cronie's crond is not running, so this job will not execute until it is."
  fi
}

tnx_manager_cron_disable() {
  local job="$1" now read_rc was_enabled=no
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
  now="$( __tnx_ts )"
  _tnx_schedule_read_job "$job"; read_rc=$?
  [ "$read_rc" -eq 0 ] || [ "$read_rc" -eq 2 ] || { tnx_fail "Ternux's own schedule job record for '$job' is unsafe or malformed; inspect it before disabling."; return 1; }
  if crontab -l 2>/dev/null | grep -qxF "$(_tnx_manager_cron_marker "$job")"; then was_enabled=yes; fi
  # The crontab line goes first: if it cannot be removed, the record must keep
  # saying the job is enabled, because it is.
  _tnx_schedule_remove_crontab_line "$job" || { tnx_fail "Could not update the crontab; the job remains enabled."; return 1; }
  # Disabling a job that was never enabled must not conjure a fresh record out
  # of nothing.
  if [ "$read_rc" -eq 0 ]; then
    _tnx_schedule_write_job "$job" "${_TNX_SCHEDULE_JOB_FIELDS[2]}" "${_TNX_SCHEDULE_JOB_FIELDS[3]}" "${_TNX_SCHEDULE_JOB_FIELDS[4]}" "${_TNX_SCHEDULE_JOB_FIELDS[5]}" false "${_TNX_SCHEDULE_JOB_FIELDS[7]}" "$now" ||
      { tnx_fail "Could not write Ternux's own schedule job record for '$job'."; return 1; }
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "$was_enabled"
  elif [ "$was_enabled" = yes ]; then tnx_ok "Cron job '$job' disabled."
  else tnx_info "Cron job '$job' was not enabled."; fi
}

# ---------------------------------------------------------------------------
# SCHED-001: general multi-job create/update/enable/disable/remove, on the same
# records and crontab markers as the backup-create shortcut above. A job may
# reference an operation from this allowlist or an approved script
# (`script:NAME.sh`, see "Script jobs" below), never an arbitrary command.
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
    elif [[ "$range" =~ ^[0-9]+$ ]] && [ -z "$step" ]; then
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
  local now read_rc daemon_warning=""

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  [ -n "$name" ] || { tnx_manager_error "INVALID_ARGUMENTS" "Job name is required."; return 2; }
  _tnx_schedule_operation_known "$operation_id" || { tnx_manager_error "INVALID_ARGUMENTS" "Unknown schedulable operation '$operation_id'."; return 2; }
  _tnx_schedule_operation_ready "$operation_id" || return 1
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
# of only the hardcoded backup-create dict.
tnx_manager_schedule_enable() {
  local id="$1" read_rc now daemon_warning=""

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists; create it first."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before enabling."; return 1 ;;
  esac
  _tnx_schedule_operation_known "${_TNX_SCHEDULE_JOB_FIELDS[3]}" || { tnx_manager_error "INVALID_STATE" "Job '$id' references an operation that is no longer schedulable."; return 1; }
  _tnx_schedule_operation_ready "${_TNX_SCHEDULE_JOB_FIELDS[3]}" || return 1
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
# and the durable record with its run history -- unlike disable, the job ceases
# to exist afterward. Refused while the job is running.
tnx_manager_schedule_remove() {
  local id="$1" read_rc dir file

  _tnx_schedule_validate_id "$id" || { tnx_manager_error "INVALID_ARGUMENTS" "Job id must be lowercase letters, digits and hyphens, starting with a letter."; return 2; }
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before removing."; return 1 ;;
  esac

  ! _tnx_schedule_job_locked "$id" || { tnx_manager_error "ALREADY_RUNNING" "Job '$id' is running. Cancel it first: tx manager schedule cancel --id $id"; return 1; }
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
# Script jobs (SCHED-001). A script is runnable only while its exact content is
# approved: it must be a plain file, owned by this user, directly inside one
# Ternux directory, and the approval stores its SHA-256. A run executes a
# private copy whose digest was just compared, so editing the file during that
# check changes nothing.
# ---------------------------------------------------------------------------
TNX_SCHEDULE_SCRIPT_BYTES=1048576
TNX_SCHEDULE_SCRIPT_SECONDS=21600

_tnx_schedule_scripts_dir() { printf '%s/.config/ternux/job-scripts' "$HOME"; }
_tnx_schedule_approvals_dir() { printf '%s/schedule/scripts' "$TERNUX_STATE_DIR"; }
_tnx_schedule_validate_script_name() { [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}\.sh$ ]]; }

_tnx_schedule_operation_known() {
  [ -n "${TNX_SCHEDULE_ALLOWED_OPERATIONS[$1]:-}" ] || { [[ "$1" == script:* ]] && _tnx_schedule_validate_script_name "${1#script:}"; }
}

# Reports why an operation cannot run right now; a built-in one always can.
_tnx_schedule_operation_ready() {
  local name="${1#script:}" state
  [ "$name" != "$1" ] || return 0
  state="$(_tnx_schedule_script_state "$name")"
  [ "${state%% *}" != approved ] || return 0
  tnx_manager_error "SCRIPT_NOT_APPROVED" "Script '$name' is ${state%% *}. Review it, then approve it with the digest from: tx manager schedule scripts" 1
}

# Copies one script to $2 and prints the digest of the copy. The script is
# opened once; everything after that is about the copy.
_tnx_schedule_copy_script() {
  local dir file="" copy="$2" owner mode
  dir="$(_tnx_schedule_scripts_dir)"; file="$dir/$1"
  [ ! -L "$HOME/.config/ternux" ] && [ ! -L "$dir" ] && [ -f "$file" ] && [ ! -L "$file" ] || return 1
  read -r owner mode < <(stat -c '%u %a' -- "$dir" 2>/dev/null) || return 1
  [ "$owner" = "$(id -u)" ] && (( (8#$mode & 022) == 0 )) || return 1
  read -r owner mode < <(stat -c '%u %a' -- "$file" 2>/dev/null) || return 1
  [ "$owner" = "$(id -u)" ] && (( (8#$mode & 022) == 0 )) || return 1
  head -c "$((TNX_SCHEDULE_SCRIPT_BYTES + 1))" < "$file" > "$copy" 2>/dev/null || return 1
  [ -s "$copy" ] && [ "$(wc -c < "$copy")" -le "$TNX_SCHEDULE_SCRIPT_BYTES" ] || return 1
  sha256sum < "$copy" | cut -d' ' -f1
}

_tnx_schedule_approved_digest() {
  local dir version name digest rest
  dir="$(_tnx_schedule_approvals_dir)"
  [ ! -L "$dir" ] && [ -f "$dir/$1" ] && [ ! -L "$dir/$1" ] || return 1
  IFS=$'\t' read -r version name digest rest < "$dir/$1" || return 1
  [ "$version" = 1 ] && [ "$name" = "$1" ] && [[ "$digest" =~ ^[a-f0-9]{64}$ ]] && printf '%s' "$digest"
}

# "approved DIGEST", "changed DIGEST", "unapproved DIGEST" or "unusable".
_tnx_schedule_script_state() {
  local copy digest approved=""
  copy="$(umask 077; mktemp "${TMPDIR:-/tmp}/ternux-script.XXXXXX")" || { echo unusable; return; }
  digest="$(_tnx_schedule_copy_script "$1" "$copy")" || digest=""
  rm -f -- "$copy"
  [ -n "$digest" ] || { echo unusable; return; }
  approved="$(_tnx_schedule_approved_digest "$1")" || approved=""
  if [ -z "$approved" ]; then echo "unapproved $digest"
  elif [ "$approved" = "$digest" ]; then echo "approved $digest"
  else echo "changed $digest"; fi
}

tnx_manager_schedule_scripts() {
  local dir file name state digest list="[" any=0
  dir="$(_tnx_schedule_scripts_dir)"
  [ "${TERNUX_JSON:-0}" = 1 ] || { tnx_header "Job Scripts"; printf '  %s\n' "$dir"; }
  if [ -d "$dir" ] && [ ! -L "$dir" ]; then
    for file in "$dir"/*.sh; do
      name="${file##*/}"
      { [ -e "$file" ] || [ -L "$file" ]; } && _tnx_schedule_validate_script_name "$name" || continue
      read -r state digest < <(_tnx_schedule_script_state "$name")
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        [ "$any" -eq 0 ] || list+=","
        list+="{\"name\":\"$name\",\"state\":\"$state\",\"digest\":$([ -n "$digest" ] && printf '"sha256:%s"' "$digest" || printf null)}"
      else
        # Unwrapped, so that the digest can be copied.
        printf '  %s  %s\n' "$name" "$state"
        [ -z "$digest" ] || printf '    sha256:%s\n' "$digest"
      fi
      any=1
    done
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.schedule.scripts"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "directory" "$dir"
    tnx_json_add_raw "scripts" "$list]"
    tnx_json_end
  elif [ "$any" -eq 0 ]; then echo "No scripts. Put a .sh file in that directory; only you may be able to write to it."
  else echo "Read a script before you approve it: tx manager schedule scripts approve NAME sha256:DIGEST"; fi
}

tnx_manager_schedule_script_approve() {
  local name="$1" expected="${2#sha256:}" state digest dir tmp
  read -r state digest < <(_tnx_schedule_script_state "$name")
  [ "$state" != unusable ] || { tnx_manager_error "NOT_FOUND" "No usable script '$name' in $(_tnx_schedule_scripts_dir). It must be your own plain file, up to 1 MiB, that nobody else can write to."; return 1; }
  [ "$digest" = "$expected" ] || { tnx_manager_error "PLAN_STALE" "Script '$name' is not the version you reviewed. Read it again, then approve its current digest."; return 1; }
  dir="$(_tnx_schedule_approvals_dir)"
  [ ! -L "$TERNUX_STATE_DIR/schedule" ] && [ ! -L "$dir" ] && install -d -m 0700 -- "$TERNUX_STATE_DIR" "$TERNUX_STATE_DIR/schedule" "$dir" &&
    tmp="$(umask 077; mktemp "$dir/.approval.XXXXXX")" || { tnx_manager_error "INTERNAL" "Could not store the approval."; return 1; }
  { printf '1\t%s\t%s\t%s\n' "$name" "$digest" "$(__tnx_ts)" > "$tmp" && mv -fT -- "$tmp" "$dir/$name"; } || { rm -f -- "$tmp"; tnx_manager_error "INTERNAL" "Could not store the approval."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.scripts.approve" "ok" "name" "$name" "digest" "sha256:$digest" "operation" "script:$name"
  else tnx_ok "Script '$name' approved. Schedule it with: tx manager schedule create --operation script:$name ..."; fi
}

tnx_manager_schedule_script_revoke() {
  local name="$1" dir
  dir="$(_tnx_schedule_approvals_dir)"
  [ ! -L "$dir" ] && [ -f "$dir/$name" ] || { tnx_manager_error "NOT_FOUND" "Script '$name' is not approved."; return 1; }
  rm -f -- "$dir/$name" || { tnx_manager_error "INTERNAL" "Could not withdraw the approval."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.scripts.revoke" "ok" "name" "$name"
  else tnx_ok "Approval of '$name' withdrawn. A job that uses it is disabled at its next run."; fi
}

# ---------------------------------------------------------------------------
# Preview (SCHED-001). Works out the next runs the way cronie does on this
# device's clock. When the clock jumps forward, a job set for a skipped time
# runs once right after the jump; when it goes back, a repeated time runs once.
# Jobs whose minute or hour starts with "*" follow the clock instead: nothing
# for the skipped hour, and both passes of the repeated one.
# ---------------------------------------------------------------------------
_tnx_schedule_field_values() {
  local part range step lo hi value
  local -a parts=()
  IFS=, read -r -a parts <<< "$1"
  for part in "${parts[@]}"; do
    range="${part%/*}"; step=1
    [[ "$part" != */* ]] || step="$((10#${part#*/}))"
    case "$range" in
      \*) lo="$2"; hi="$3" ;;
      *-*) lo="$((10#${range%-*}))"; hi="$((10#${range#*-}))" ;;
      *) lo="$((10#$range))"; hi="$lo" ;;
    esac
    for ((value=lo; value<=hi; value+=step)); do printf '%s\n' "$value"; done
  done | sort -nu
}

# Minutes the current TZ is ahead of UTC at one epoch minute.
_tnx_schedule_utc_offset() {
  local zone
  printf -v zone '%(%z)T' "$(($1 * 60))"
  _TNX_OFFSET=$((10#${zone:1:2} * 60 + 10#${zone:3:2}))
  [ "${zone:0:1}" != - ] || _TNX_OFFSET=$((-_TNX_OFFSET))
}

# Prints the epoch of the next COUNT runs after NOW. Uses the exported TZ.
_tnx_schedule_next_runs() {
  local expression="$1" count="$2" now=$(($3 / 60)) minute hour dom month dow wildcard=0 either=0
  local day first era doe yoe doy mp d m before after wall e1 e2 lo hi mid h n found=0 entry
  local -a minutes hours found_minutes; local -A doms=() months=() dows=()
  read -r minute hour dom month dow <<< "$expression"
  [[ "$minute" != \** && "$hour" != \** ]] || wildcard=1
  [[ "$dom" == \** || "$dow" == \** ]] || either=1
  mapfile -t minutes < <(_tnx_schedule_field_values "$minute" 0 59)
  mapfile -t hours < <(_tnx_schedule_field_values "$hour" 0 23)
  while read -r n; do doms[$n]=1; done < <(_tnx_schedule_field_values "$dom" 1 31)
  while read -r n; do months[$n]=1; done < <(_tnx_schedule_field_values "$month" 1 12)
  while read -r n; do dows[$((n % 7))]=1; done < <(_tnx_schedule_field_values "$dow" 0 7)
  _tnx_schedule_utc_offset "$now"
  first=$(((now + _TNX_OFFSET) / 1440))
  # Eight years: long enough for 29 February across a skipped leap year.
  for ((day=first; day<first+2923; day++)); do
    # The civil date of a day number, without starting a process for each day.
    era=$(((day + 719468) / 146097)); doe=$((day + 719468 - era * 146097))
    yoe=$(((doe - doe / 1460 + doe / 36524 - doe / 146096) / 365))
    doy=$((doe - (365 * yoe + yoe / 4 - yoe / 100))); mp=$(((5 * doy + 2) / 153))
    d=$((doy - (153 * mp + 2) / 5 + 1)); m=$((mp < 10 ? mp + 3 : mp - 9)); n=$(((day + 4) % 7))
    [ -n "${months[$m]:-}" ] || continue
    if [ "$either" -eq 1 ]; then [ -n "${doms[$d]:-}${dows[$n]:-}" ] || continue
    else [ -n "${doms[$d]:-}" ] && [ -n "${dows[$n]:-}" ] || continue; fi
    _tnx_schedule_utc_offset "$(((day - 1) * 1440))"; before="$_TNX_OFFSET"
    _tnx_schedule_utc_offset "$(((day + 2) * 1440))"; after="$_TNX_OFFSET"
    found_minutes=()
    for h in "${hours[@]}"; do for n in "${minutes[@]}"; do
      wall=$((day * 1440 + h * 60 + n)); e1=$((wall - before)); e2=$((wall - after))
      if [ "$before" -eq "$after" ]; then found_minutes+=("$e1"); continue; fi
      _tnx_schedule_utc_offset "$e1"; lo=$((_TNX_OFFSET == before))
      _tnx_schedule_utc_offset "$e2"; hi=$((_TNX_OFFSET == after))
      if [ "$lo" -eq 1 ]; then
        found_minutes+=("$e1")
        [ "$hi" -eq 0 ] || [ "$wildcard" -eq 0 ] || found_minutes+=("$e2")
      elif [ "$hi" -eq 1 ]; then found_minutes+=("$e2")
      elif [ "$wildcard" -eq 0 ]; then
        lo="$e2"; hi="$e1"
        while [ $((hi - lo)) -gt 1 ]; do
          mid=$(((lo + hi) / 2)); _tnx_schedule_utc_offset "$mid"
          if [ "$_TNX_OFFSET" -eq "$after" ]; then hi="$mid"; else lo="$mid"; fi
        done
        found_minutes+=("$hi")
      fi
    done; done
    while read -r entry; do
      [ -n "$entry" ] && [ "$entry" -gt "$now" ] || continue
      printf '%s\n' "$((entry * 60))"
      found=$((found + 1))
      [ "$found" -lt "$count" ] || return 0
    done < <(printf '%s\n' "${found_minutes[@]}" | sort -nu)
  done
}

tnx_manager_schedule_preview() {
  local expression="$1" timezone epoch local_time utc_time runs="[" any=0
  timezone="$(tnx_detect_timezone)"
  [ "${TERNUX_JSON:-0}" = 1 ] || { tnx_header "Next runs of '$expression'"; tnx_print_field 'Timezone:' "$timezone (this device)"; }
  while read -r epoch; do
    local_time="$(TZ="$timezone" date -d "@$epoch" '+%Y-%m-%dT%H:%M:%S%:z')"
    utc_time="$(date -u -d "@$epoch" '+%Y-%m-%dT%H:%M:%SZ')"
    if [ "${TERNUX_JSON:-0}" = 1 ]; then
      [ "$any" -eq 0 ] || runs+=","
      runs+="{\"local\":\"$local_time\",\"utc\":\"$utc_time\"}"
    else
      printf '  %s\n' "$(TZ="$timezone" date -d "@$epoch" '+%a %Y-%m-%d %H:%M %Z')"
    fi
    any=1
  done < <(export TZ="$timezone"; _tnx_schedule_next_runs "$expression" 5 "$(date +%s)")
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.schedule.preview"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "schedule" "$expression"
    tnx_json_add "timezone" "$timezone"
    tnx_json_add_raw "runs" "$runs]"
    tnx_json_end
  elif [ "$any" -eq 0 ]; then echo "  This schedule never matches a date."; fi
}

# ---------------------------------------------------------------------------
# Runs (SCHED-001). One tab-separated file per run, kept apart from the job
# record: schema_version run_id trigger state started_at finished_at
# exit_code. A per-job lock makes a second trigger a recorded SKIPPED run, and
# an unfinished record found while that lock is free belongs to a run that
# died. Two shared slots keep the phone from running every job at once; a run
# waits for one as QUEUED. The work gets a process group of its own, recorded
# in .active with its start time, which is the only thing a cancel ever ends.
# ---------------------------------------------------------------------------
TNX_SCHEDULE_RUN_LIMIT=50
TNX_SCHEDULE_SLOTS=2
TNX_SCHEDULE_QUEUE_SECONDS=1800

_tnx_schedule_runs_dir() { printf '%s/schedule/runs/%s' "$TERNUX_STATE_DIR" "$1"; }

_tnx_schedule_write_run() {
  local dir="$1" run="$2" tmp
  shift 2
  tmp="$(umask 077; mktemp "$dir/.run.XXXXXX")" || return 1
  { printf '1\t%s\t%s\t%s\t%s\t%s\t%s\n' "$run" "$@" > "$tmp" && mv -f -- "$tmp" "$dir/$run"; } || { rm -f -- "$tmp"; return 1; }
}

_tnx_schedule_run_ids() { find "$1" -mindepth 1 -maxdepth 1 -type f -name '[0-9]*' -printf '%f\n' 2>/dev/null | LC_ALL=C sort -r; }

_tnx_schedule_job_locked() {
  local dir
  dir="$(_tnx_schedule_runs_dir "$1")"
  tnx_has_cmd flock && [ ! -L "$dir" ] && [ -f "$dir/.lock" ] && [ ! -L "$dir/.lock" ] && ! flock -sn "$dir/.lock" true
}

# Records every unfinished run as ended in STATE. Only with the job lock held
# or known to be free.
_tnx_schedule_close_runs() {
  local dir="$1" state="$2" old
  local -a fields=()
  while IFS= read -r old; do
    IFS=$'\t' read -r -a fields < "$dir/$old" || continue
    case "${fields[3]:-}" in
      RUNNING|QUEUED) _tnx_schedule_write_run "$dir" "$old" "${fields[2]}" "$state" "${fields[4]}" "$(__tnx_ts)" - || true ;;
    esac
  done < <(_tnx_schedule_run_ids "$dir")
}

# Leaves the descriptor of the taken slot in _TNX_SCHEDULE_SLOT_FD.
_tnx_schedule_take_slot() {
  local base="$TERNUX_STATE_DIR/schedule" number
  for ((number=1; number<=TNX_SCHEDULE_SLOTS; number++)); do
    [ ! -L "$base/.slot-$number" ] && exec {_TNX_SCHEDULE_SLOT_FD}>"$base/.slot-$number" || return 2
    flock -xn "$_TNX_SCHEDULE_SLOT_FD" && return 0
    exec {_TNX_SCHEDULE_SLOT_FD}>&-
  done
  return 1
}

# Replaces the current process, so the group leader the run recorded is the
# time limit itself. The environment is this list and nothing else.
_tnx_schedule_exec_script() {
  local name
  local -a environment=(HOME="$HOME" PATH="${PREFIX:+$PREFIX/bin:}/usr/bin:/bin" LANG=C.UTF-8 TERNUX_JOB_ID="$1")
  for name in PREFIX TMPDIR LD_PRELOAD ANDROID_DATA ANDROID_ROOT; do [ -z "${!name:-}" ] || environment+=("$name=${!name}"); done
  cd "$HOME" || exit 1
  exec env -i "${environment[@]}" timeout --kill-after=10 "$TNX_SCHEDULE_SCRIPT_SECONDS" bash --noprofile --norc "$2"
}

tnx_manager_schedule_run() {
  local id="$1" trigger="$2" read_rc dir run started finished state=SUCCEEDED rc=0 operation lock_fd="" old kept=0
  local child="" stop=0 waited=0 script="" log="$TERNUX_LOG_DIR/cron-$1.log" slot_rc=0 _TNX_SCHEDULE_SLOT_FD=""
  local -a job=()
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it before running."; return 1 ;;
  esac
  job=("${_TNX_SCHEDULE_JOB_FIELDS[@]}")
  operation="${job[3]}"
  # The record is a file on disk: check the allowlist again at the moment of use.
  _tnx_schedule_operation_known "$operation" || { tnx_manager_error "INVALID_STATE" "Job '$id' names '$operation', which is not a schedulable operation."; return 1; }
  dir="$(_tnx_schedule_runs_dir "$id")"
  [ ! -L "${dir%/*}" ] && [ ! -L "$dir" ] || { tnx_manager_error "INVALID_STATE" "Unsafe Ternux schedule run directory; inspect $dir."; return 1; }
  mkdir -p -m 0700 -- "${dir%/*}" "$dir" "$TERNUX_LOG_DIR" || { tnx_manager_error "INTERNAL" "Could not prepare the run history for '$id'."; return 1; }
  started="$(__tnx_ts)"
  run="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  if tnx_has_cmd flock; then
    exec {lock_fd}>"$dir/.lock" || { tnx_manager_error "INTERNAL" "Could not lock job '$id'."; return 1; }
    # `list` and `history` take this lock for an instant to see if it is free.
    if ! flock -x -w 2 "$lock_fd"; then
      exec {lock_fd}>&-
      _tnx_schedule_write_run "$dir" "$run" "$trigger" SKIPPED "$started" "$started" 0 || true
      tnx_manager_error "ALREADY_RUNNING" "Job '$id' is still running; this run was skipped."
      return 1
    fi
    _tnx_schedule_close_runs "$dir" INTERRUPTED
  fi
  rm -f -- "$dir/.cancel" "$dir/.active" "$dir"/.script.*
  trap 'stop=1; [ -z "$child" ] || kill -TERM -- "-$child" 2>/dev/null' TERM INT HUP
  if [ -n "$lock_fd" ]; then
    while :; do
      _tnx_schedule_take_slot && break
      slot_rc=$?
      [ "$slot_rc" -eq 1 ] || { state=FAILED; rc=1; break; }
      [ "$waited" -gt 0 ] || _tnx_schedule_write_run "$dir" "$run" "$trigger" QUEUED "$started" - - || true
      if [ "$stop" -eq 1 ] || [ -e "$dir/.cancel" ]; then state=CANCELLED; rc=130; break; fi
      [ "$waited" -lt "$TNX_SCHEDULE_QUEUE_SECONDS" ] || { state=SKIPPED; rc=75; break; }
      sleep 1; waited=$((waited + 1))
    done
  fi
  if [ "$state" = SUCCEEDED ] && [[ "$operation" == script:* ]]; then
    # One private copy: what is compared here is what runs.
    if [ "$(id -u)" -eq 0 ]; then
      echo "Script jobs do not run as root." >>"$log"; state=FAILED; rc=77
    elif ! { script="$(umask 077; mktemp "$dir/.script.XXXXXX")" &&
             old="$(_tnx_schedule_copy_script "${operation#script:}" "$script")" &&
             [ "$old" = "$(_tnx_schedule_approved_digest "${operation#script:}")" ]; }; then
      echo "Script '${operation#script:}' is missing or no longer the approved version; the job was disabled." >>"$log"; state=FAILED; rc=78
      if [ "${job[6]}" = true ] && _tnx_schedule_remove_crontab_line "$id"; then
        _tnx_schedule_write_job "$id" "${job[2]}" "$operation" "${job[4]}" "${job[5]}" false "${job[7]}" "$(__tnx_ts)" || true
      fi
    fi
  fi
  if [ "$state" = SUCCEEDED ]; then
    _tnx_schedule_write_run "$dir" "$run" "$trigger" RUNNING "$started" - - || { trap - TERM INT HUP; tnx_manager_error "INTERNAL" "Could not record the run of '$id'."; return 1; }
    # Job control gives the background subshell its own process group. Being a
    # subshell, it also keeps the operation's JSON mode, idempotency key and
    # lock files out of this one. Its output belongs in the job's log.
    set -m
    ( trap - TERM INT HUP; set +m
      if [ -n "$script" ]; then _tnx_schedule_exec_script "$id" "$script"; fi
      TERNUX_JSON=0; tnx_manager_dispatch "$operation" cli ) >>"$log" 2>&1 </dev/null &
    child=$!
    set +m
    printf '%s %s %s\n' "$run" "$child" "$(tnx_process_start_identity "$child")" > "$dir/.active"
    # A signal or request that came before .active existed.
    if [ "$stop" -eq 1 ] || [ -e "$dir/.cancel" ]; then kill -TERM -- "-$child" 2>/dev/null; fi
    while :; do wait "$child" 2>/dev/null; rc=$?; kill -0 "$child" 2>/dev/null || break; done
    if [ "$rc" -ne 0 ]; then
      state=FAILED
      if [ "$stop" -eq 1 ] || [ -e "$dir/.cancel" ]; then state=CANCELLED; fi
    fi
  fi
  finished="$(__tnx_ts)"
  _tnx_schedule_write_run "$dir" "$run" "$trigger" "$state" "$started" "$finished" "$rc" || true
  rm -f -- "$dir/.active" "$dir/.cancel" ${script:+"$script"}
  trap - TERM INT HUP
  [ -z "$_TNX_SCHEDULE_SLOT_FD" ] || exec {_TNX_SCHEDULE_SLOT_FD}>&- 2>/dev/null || true
  [ -z "$lock_fd" ] || exec {lock_fd}>&-
  while IFS= read -r old; do
    kept=$((kept + 1))
    [ "$kept" -le "$TNX_SCHEDULE_RUN_LIMIT" ] || rm -f -- "$dir/$old"
  done < <(_tnx_schedule_run_ids "$dir")
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.schedule.run" "$([ "$rc" -eq 0 ] && echo ok || echo error)" "id" "$id" "run_id" "$run" "state" "$state" "exit_code" "$rc" "log_file" "$log"
  else
    case "$state" in
      SUCCEEDED) tnx_ok "Job '$id' finished." ;;
      CANCELLED) tnx_warn "Job '$id' was cancelled." ;;
      SKIPPED) tnx_warn "Job '$id' was skipped: other jobs kept both slots busy." ;;
      *) tnx_fail "Job '$id' failed (code $rc); see $log." ;;
    esac
  fi
  return "$rc"
}

# manager.schedule.cancel. Ends the process group the run recorded, after
# checking that it still is that process, and waits for the run to be over.
tnx_manager_schedule_cancel() {
  local id="$1" read_rc dir run="" pid="" start="" waited=0 leader
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it."; return 1 ;;
  esac
  tnx_has_cmd flock || { tnx_manager_error "DEPENDENCY_MISSING" "Cancelling a job needs flock; install util-linux." 69; return 69; }
  dir="$(_tnx_schedule_runs_dir "$id")"
  _tnx_schedule_job_locked "$id" || { tnx_manager_error "NOT_RUNNING" "Job '$id' is not running."; return 1; }
  : > "$dir/.cancel" || { tnx_manager_error "INTERNAL" "Could not request the cancellation of '$id'."; return 1; }
  while _tnx_schedule_job_locked "$id"; do
    # Read each time: a queued run gets its process only now, if at all.
    run=""; [ ! -f "$dir/.active" ] || read -r run pid start < "$dir/.active" || true
    if [ -n "$run" ] && [[ "$pid" =~ ^[0-9]+$ ]] && [ "$pid" -gt 1 ]; then
      leader="$(tnx_process_start_identity "$pid" 2>/dev/null || true)"
      # The leader may be gone while processes it started are not; a process
      # group ID cannot be reused as long as the group has members.
      if [ -z "$leader" ] || [ "$leader" = "$start" ]; then
        case "$waited" in
          0) kill -TERM -- "-$pid" 2>/dev/null ;;
          100) kill -KILL -- "-$pid" 2>/dev/null ;;
        esac
      fi
    fi
    [ "$waited" -lt 150 ] || { tnx_manager_error "INTERNAL" "Job '$id' did not stop."; return 1; }
    sleep 0.1; waited=$((waited + 1))
  done
  # The program that supervised the run may have been killed before it.
  _tnx_schedule_close_runs "$dir" CANCELLED
  rm -f -- "$dir/.cancel" "$dir/.active"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.schedule.cancel" "ok" "id" "$id"
  else tnx_ok "The run of '$id' was cancelled."; fi
}

tnx_manager_schedule_history() {
  local id="$1" read_rc dir run code runs="[" any=0 locked=0
  local -a fields=()
  _tnx_schedule_read_job "$id"; read_rc=$?
  case "$read_rc" in
    0) ;;
    2) tnx_manager_error "NOT_FOUND" "No scheduled job named '$id' exists."; return 1 ;;
    *) tnx_manager_error "INVALID_STATE" "Ternux's own schedule job record for '$id' is unsafe or malformed; inspect it."; return 1 ;;
  esac
  dir="$(_tnx_schedule_runs_dir "$id")"
  [ ! -L "$dir" ] || { tnx_manager_error "INVALID_STATE" "Unsafe Ternux schedule run directory; inspect $dir."; return 1; }
  ! _tnx_schedule_job_locked "$id" || locked=1
  [ "${TERNUX_JSON:-0}" = 1 ] || tnx_header "Runs of $id"
  while IFS= read -r run; do
    IFS=$'\t' read -r -a fields < "$dir/$run" || continue
    [ "${#fields[@]}" -eq 7 ] && [ "${fields[1]}" = "$run" ] || continue
    [ "$locked" -eq 1 ] || [[ ! "${fields[3]}" =~ ^(RUNNING|QUEUED)$ ]] || fields[3]=INTERRUPTED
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

# The next run of the enabled job in _TNX_SCHEDULE_JOB_FIELDS, or nothing.
_tnx_schedule_next_run() {
  local epoch
  [ "${_TNX_SCHEDULE_JOB_FIELDS[6]}" = true ] && _tnx_schedule_validate_cron_expr "${_TNX_SCHEDULE_JOB_FIELDS[4]}" || return 0
  export TZ; TZ="$(tnx_detect_timezone)"
  epoch="$(_tnx_schedule_next_runs "${_TNX_SCHEDULE_JOB_FIELDS[4]}" 1 "$(date +%s)")"
  [ -z "$epoch" ] || date -d "@$epoch" '+%Y-%m-%dT%H:%M:%S%:z'
}

# manager.schedule.list (read-only). Skips (does not crash the whole list on)
# any single malformed record, consistent with _tnx_schedule_job_ids.
tnx_manager_schedule_list() {
  local id jobs="[" first=1 fields_rc ids_output ids_rc next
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
      jobs+=",\"enabled\":${_TNX_SCHEDULE_JOB_FIELDS[6]},\"running\":$(_tnx_schedule_job_locked "$id" && echo true || echo false)"
      next="$(_tnx_schedule_next_run)"
      jobs+=",\"next_run_at\":$([ -n "$next" ] && printf '"%s"' "$next" || printf null)"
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
      next="$(_tnx_schedule_next_run)"
      tnx_print_field "${_TNX_SCHEDULE_JOB_FIELDS[2]} [$id]:" "${_TNX_SCHEDULE_JOB_FIELDS[4]} (${_TNX_SCHEDULE_JOB_FIELDS[5]}) -- enabled=${_TNX_SCHEDULE_JOB_FIELDS[6]}${next:+, next $next}"
    done <<< "$ids_output"
    [ "$any" -eq 1 ] || echo "No scheduled jobs."
  fi
}
