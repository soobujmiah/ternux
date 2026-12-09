# =============================================================================
# Ternux native manager snapshots and staged display migration
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================
. "$(dirname "${BASH_SOURCE[0]}")/core.sh"
. "$(dirname "${BASH_SOURCE[0]}")/desktop.sh"
. "$(dirname "${BASH_SOURCE[0]}")/detect.sh"

TNX_MANAGER_GUESTS=()
TNX_MANAGER_DISPLAY_ENTRY_JSON=""
TNX_MANAGER_PLAN_INPUT=""
TNX_MANAGER_PLAN_ID=""
TNX_MANAGER_MOVE_NAMES=()
TNX_MANAGER_BLOCKED_NAMES=()
TNX_MANAGER_PLAN_BLOCKED=false
declare -Ag TNX_MANAGER_MOVE_TO=()
TNX_MANAGER_BACKUP_ITEMS_JSON=""
TNX_MANAGER_BACKUP_FIRST=1
declare -ag TNX_MANAGER_BACKUP_LINES=()

declare -Ag TNX_MANAGER_OPERATION_HANDLER=(
  [manager.adb]=tnx_manager_adb
  [manager.backup]=tnx_manager_backup
  [manager.capabilities]=tnx_manager_capabilities
  [manager.cron]=tnx_manager_cron
  [manager.displays]=tnx_manager_displays
  [manager.guests]=tnx_manager_guests
  [manager.ssh]=tnx_manager_ssh
  [manager.status]=tnx_manager_status
)
declare -Ag TNX_MANAGER_OPERATION_DESCRIPTION=(
  [manager.adb]="Read-only, loopback-only ADB server diagnostic (host:version probe; never invokes adb, never starts or stops a server)."
  [manager.backup]="Read-only inventory of allowlisted configuration state and any existing backup archives; creates or restores nothing."
  [manager.capabilities]="List implemented manager operations."
  [manager.cron]="Read-only cron daemon diagnostic (install/running state, a ternux-owned job registry inventory, and whether a personal crontab exists); never reads crontab job content."
  [manager.displays]="Read current and planned workspace display assignments."
  [manager.guests]="List installed PRoot guests and their desktop profiles."
  [manager.ssh]="Read-only OpenSSH diagnostic (install/running state, effective port and listen addresses, host-key and authorized_keys presence); never reads key or credential content."
  [manager.migrate]="Apply or recover a staged display migration plan (tx manager migrate --apply sha256:PLAN_ID | --recover)."
  [manager.status]="Read Native Termux manager and desktop status."
  [manager.start]="Start the optional manager service under a crash-restart supervisor (tx manager start)."
  [manager.stop]="Stop the supervised manager service (tx manager stop)."
  [manager.restart]="Restart the supervised manager service (tx manager restart)."
  [manager.boot]="Enable, disable, or report Termux:Boot autostart for the manager service (tx manager boot enable|disable|status)."
)
# manager.migrate/start/stop/restart/boot take their own flag/subaction-based
# arguments (or none) and are dispatched directly from tnx_cmd_manager rather
# than through TNX_MANAGER_OPERATION_HANDLER's uniform zero-arg read-only
# shape, so their access level and argument count are listed separately here
# rather than assumed from the handler table. Anything not listed defaults to
# read-only/0 args, matching every operation actually in the handler table.
declare -Ag TNX_MANAGER_OPERATION_ACCESS=(
  [manager.migrate]="mutating"
  [manager.start]="mutating"
  [manager.stop]="mutating"
  [manager.restart]="mutating"
  [manager.boot]="mutating"
  [manager.backup]="mutating"
  [manager.ssh]="mutating"
  [manager.cron]="mutating"
)
declare -Ag TNX_MANAGER_OPERATION_ARGUMENT_COUNT=(
  [manager.migrate]="variable"
  [manager.start]=0
  [manager.stop]=0
  [manager.restart]=0
  [manager.boot]="variable"
  [manager.backup]="variable"
  [manager.ssh]="variable"
  [manager.cron]="variable"
)

tnx_manager_load_guests() {
  local listing="" name
  tnx_has_cmd proot-distro || return 69
  listing="$(proot-distro list --quiet 2>/dev/null)" || return 1
  TNX_MANAGER_GUESTS=()
  while IFS= read -r name; do
    [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || continue
    TNX_MANAGER_GUESTS+=("$name")
  done < <(printf '%s\n' "$listing" | LC_ALL=C sort -u)
}

tnx_manager_guest_json() {
  local name="$1" profile=false display=null qualification="no-desktop-profile"
  if tnx_distro_known "$name"; then
    profile=true
    display="$(tnx_distro_display "$name" 2>/dev/null || true)"
    [[ "$display" =~ ^[0-9]{1,2}$ ]] || display=null
    if tnx_distro_verified "$name"; then qualification="device-qualified"; else qualification="not-device-qualified"; fi
  fi
  printf '{"name":"%s","state":"installed","desktop_profile":%s,"display":%s,"qualification":"%s"}' \
    "$name" "$profile" "$display" "$qualification"
}

tnx_manager_display_entry_json() {
  local name="$1" current target socket_present=false lock_present=false server_running=false running=false
  local target_conflict=false migration_required=false occupied=false target_owner=null target_owner_kind=unoccupied
  local migration_action=initialize migration_blockers="[" blocker_first=1 blocker other_active=0 candidate
  local -a blockers=()
  local registry_display=null registry_lifecycle=unregistered registry_rc=0
  local -n running_guest_ref="$2"
  current="$(tnx_distro_state_get "$name" display 2>/dev/null || true)"
  [[ "$current" =~ ^[0-9]{1,2}$ ]] || current=null
  local registry_value
  if registry_value="$(tnx_workspace_registry_get "$name" display 2>/dev/null)"; then
    [[ "$registry_value" =~ ^[0-9]{1,2}$ ]] && registry_display="$registry_value"
    registry_lifecycle="$(tnx_workspace_registry_get "$name" lifecycle 2>/dev/null || echo invalid)"
  else
    registry_rc=$?
    [ "$registry_rc" -eq 2 ] && registry_lifecycle=invalid
  fi
  target="$(tnx_distro_target_display "$name" 2>/dev/null || true)"
  [[ "$target" =~ ^[0-9]{1,2}$ ]] || return 1
  [ "${running_guest_ref[$name]:-0}" = 1 ] && running=true
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" ]]; then
    socket_present=true; occupied=true
  fi
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" ]]; then
    lock_present=true; occupied=true
  fi
  if tnx_x11_server_running_on_display "$target"; then server_running=true; occupied=true; fi
  if [ "$current" = null ]; then migration_action=initialize
  elif [ "$current" = "$target" ]; then migration_action=keep
  else migration_action=move; migration_required=true; fi
  if [ "$occupied" = true ] && ! { [ "$current" = "$target" ] && [ "$running" = true ] && [ "$server_running" = true ]; }; then target_conflict=true; fi
  if [ "$occupied" = true ]; then
    local candidate candidate_display owner_count=0
    local -a owners=()
    for candidate in "${!running_guest_ref[@]}"; do
      candidate_display="$(tnx_distro_state_get "$candidate" display 2>/dev/null || true)"
      [ "$candidate_display" = "$target" ] && owners+=("$candidate")
    done
    owner_count="${#owners[@]}"
    if [ "$owner_count" -gt 1 ]; then target_conflict=true; fi
    if [ "$owner_count" -eq 1 ]; then
      target_owner="\"${owners[0]}\""
      target_owner_kind=active-guest-assignment
    elif [ "$target" = "$TERNUX_NATIVE_DISPLAY" ]; then
      # The reservation is known; this does not claim the native UI owns it.
      target_owner_kind=reserved-native-slot
    else
      target_owner_kind=unidentified
    fi
  fi
  for candidate in "${!running_guest_ref[@]}"; do
    if [ "$candidate" != "$name" ]; then other_active=1; break; fi
  done
  if [ "$migration_action" = move ]; then
    if [ "$running" = true ]; then blockers+=("active-session")
    elif [ "$other_active" -eq 1 ]; then blockers+=("other-active-session"); fi
    if [ "$target_conflict" = true ]; then blockers+=("target-conflict"); fi
    if [ "$registry_lifecycle" = invalid ]; then blockers+=("invalid-registry")
    elif [ "$registry_display" != null ] && [ "$registry_display" != "$current" ]; then blockers+=("registry-mismatch"); fi
    if [ "$registry_lifecycle" != unregistered ] && [ "$registry_lifecycle" != STOPPED ] && [ "$registry_lifecycle" != invalid ]; then blockers+=("lifecycle-not-stopped"); fi
  fi
  for blocker in "${blockers[@]}"; do
    [ "$blocker_first" -eq 1 ] || migration_blockers+=","; blocker_first=0
    migration_blockers+="\"$blocker\""
  done
  migration_blockers+="]"
  TNX_MANAGER_PLAN_INPUT+="$(printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$name" "$current" "$target" "$registry_display" "$registry_lifecycle" "$running" "$target_conflict" "$socket_present" "$lock_present" "$server_running")"
  if [ "$migration_action" = move ]; then
    TNX_MANAGER_MOVE_NAMES+=("$name")
    TNX_MANAGER_MOVE_TO["$name"]="$target"
    [ "${#blockers[@]}" -eq 0 ] || { TNX_MANAGER_BLOCKED_NAMES+=("$name"); TNX_MANAGER_PLAN_BLOCKED=true; }
  fi
  TNX_MANAGER_DISPLAY_ENTRY_JSON="$(printf '{"name":"%s","current_display":%s,"target_display":%s,"registry_display":%s,"registry_lifecycle":"%s","running":%s,"target_socket_present":%s,"target_lock_present":%s,"target_server_running":%s,"target_conflict":%s,"migration_required":%s,"target_owner":%s,"target_owner_kind":"%s","migration_action":"%s","migration_blockers":%s}' \
    "$name" "$current" "$target" "$registry_display" "$registry_lifecycle" "$running" "$socket_present" "$lock_present" "$server_running" "$target_conflict" "$migration_required" "$target_owner" "$target_owner_kind" "$migration_action" "$migration_blockers")"
}

tnx_manager_displays_json_impl() {
  local name first=1 native_socket=false native_lock=false native_server=false native_occupied=false count=0
  local guests_json="[" plan_hash=""
  local -a running_names=()
  local -A running_map=()
  mapfile -t running_names < <(_tnx_running_guest_sessions)
  for name in "${running_names[@]}"; do [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running_map["$name"]=1; done
  TNX_MANAGER_PLAN_INPUT="$(printf 'ternux-display-migration-plan-v1\n')"
  TNX_MANAGER_PLAN_ID=""
  TNX_MANAGER_MOVE_NAMES=()
  TNX_MANAGER_BLOCKED_NAMES=()
  TNX_MANAGER_PLAN_BLOCKED=false
    TNX_MANAGER_MOVE_TO=()
  for name in "${TNX_MANAGER_GUESTS[@]}"; do
    tnx_distro_known "$name" || continue
    [ "$first" -eq 1 ] || guests_json+=","; first=0
    tnx_manager_display_entry_json "$name" running_map || return 1
    guests_json+="$TNX_MANAGER_DISPLAY_ENTRY_JSON"
    count=$((count+1))
  done
  guests_json+="]"
  if ! command -v sha256sum >/dev/null 2>&1; then return 1; fi
  plan_hash="$(printf '%s' "$TNX_MANAGER_PLAN_INPUT" | sha256sum | awk '{print $1}')" || return 1
  [[ "$plan_hash" =~ ^[a-f0-9]{64}$ ]] || return 1
  TNX_MANAGER_PLAN_ID="$plan_hash"
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" ]]; then native_socket=true; native_occupied=true; fi
  if [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$TERNUX_NATIVE_DISPLAY-lock" || -L "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$TERNUX_NATIVE_DISPLAY-lock" ]]; then native_lock=true; native_occupied=true; fi
  if tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then native_server=true; native_occupied=true; fi
  tnx_json_init
  tnx_json_add "schema_version" "1.3.0"
  tnx_json_add "command" "manager.displays"
  tnx_json_add "status" "ok"
  tnx_json_add "timestamp" "$( __tnx_ts )"
  tnx_json_add_raw "native_display" "$TERNUX_NATIVE_DISPLAY"
  tnx_json_add_raw "native_socket_present" "$native_socket"
  tnx_json_add_raw "native_lock_present" "$native_lock"
  tnx_json_add_raw "native_server_running" "$native_server"
  tnx_json_add_raw "native_occupied" "$native_occupied"
  tnx_json_add_raw "count" "$count"
  tnx_json_add_raw "guests" "$guests_json"
  local plan_ready=false
  [ "${#TNX_MANAGER_MOVE_NAMES[@]}" -gt 0 ] && [ "$TNX_MANAGER_PLAN_BLOCKED" = false ] && plan_ready=true
  tnx_json_add_raw "migration_preview" "{\"status\":\"preview-only\",\"executor_implemented\":true,\"ready_to_execute\":$plan_ready,\"plan_id\":\"sha256:$plan_hash\"}"
  tnx_json_end
}


tnx_manager_displays_json() {
  tnx_display_migration_shared_call tnx_manager_displays_json_impl "$@"
}

tnx_manager_running_json() {
  local name first=1 output="["
  local -a running=()
  while IFS= read -r name; do
    [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running+=("$name")
  done < <(_tnx_running_guest_sessions)
  for name in "${running[@]}"; do
    [ "$first" -eq 1 ] || output+=","; first=0
    output+="\"$name\""
  done
  output+="]"
  printf '%s' "$output"
}

_tnx_manager_action() {
  local action="${1:-}" name guests_json="[" first=1 rc count guest_manager=true running_json
  [ "$#" -ge 1 ] || { tnx_fail "Usage: tx manager status|guests|displays|capabilities [--json]"; return 2; }
  shift
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager status|guests|displays|capabilities [--json]"; return 2; }
  case "$action" in
    status)
      rc=0
      tnx_manager_load_guests || rc=$?
      if [ "$rc" -eq 69 ]; then guest_manager=false; count=null
      elif [ "$rc" -ne 0 ]; then
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.status"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          tnx_json_add "code" "GUEST_LIST_FAILED"
          tnx_json_add "message" "Could not read the installed PRoot guest list."
          tnx_json_end
        else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      else count="${#TNX_MANAGER_GUESTS[@]}"; fi
      running_json="$(tnx_manager_running_json)"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_json_init
        tnx_json_add "schema_version" "1.0.0"
        tnx_json_add "command" "manager.status"
        tnx_json_add "status" "available"
        tnx_json_add "timestamp" "$( __tnx_ts )"
        tnx_json_add "version" "$TERNUX_VERSION"
        tnx_json_add "runtime" "termux"
        tnx_json_add "management_mode" "direct-cli"
        tnx_json_add_raw "guest_manager_available" "$guest_manager"
        tnx_json_add_raw "installed_guest_count" "$count"
        tnx_json_add_raw "running_desktops" "$running_json"
        tnx_json_end
      else
        tnx_header "Native Manager"
        local -a running=()
        while IFS= read -r name; do [[ "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] && running+=("$name"); done < <(_tnx_running_guest_sessions)
        tnx_print_field 'CLI:' 'available (direct mode)'
        tnx_print_field 'Guest manager:' "$([ "$guest_manager" = true ] && echo available || echo unavailable)"
        tnx_print_field 'Installed guests:' "$count"
        tnx_print_field 'Running desktops:' "${running[*]:-none}"
      fi
      ;;
    guests)
      tnx_manager_load_guests || {
        rc=$?
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.guests"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          if [ "$rc" -eq 69 ]; then
            tnx_json_add "code" "GUEST_MANAGER_UNAVAILABLE"
            tnx_json_add "message" "proot-distro is not installed."
          else
            tnx_json_add "code" "GUEST_LIST_FAILED"
            tnx_json_add "message" "Could not read the installed PRoot guest list."
          fi
          tnx_json_end
        elif [ "$rc" -eq 69 ]; then tnx_fail "proot-distro is not installed."; else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      }
      for name in "${TNX_MANAGER_GUESTS[@]}"; do
        [ "$first" -eq 1 ] || guests_json+=","; first=0
        guests_json+="$(tnx_manager_guest_json "$name")"
      done
      guests_json+="]"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_json_init
        tnx_json_add "schema_version" "1.0.0"
        tnx_json_add "command" "manager.guests"
        tnx_json_add "status" "ok"
        tnx_json_add "timestamp" "$( __tnx_ts )"
        tnx_json_add_raw "count" "${#TNX_MANAGER_GUESTS[@]}"
        tnx_json_add_raw "guests" "$guests_json"
        tnx_json_end
      else
        tnx_header "Installed Guests"
        if [ "${#TNX_MANAGER_GUESTS[@]}" -eq 0 ]; then printf '  No PRoot guests installed.\n'
        else
          for name in "${TNX_MANAGER_GUESTS[@]}"; do
            if tnx_distro_known "$name"; then tnx_print_two_col "$name" "desktop profile · display :$(tnx_distro_display "$name")" "$TNX_CC"
            else tnx_print_two_col "$name" 'shell guest' "$TNX_CC"; fi
          done
        fi
      fi
      ;;
    displays)
      tnx_manager_load_guests || {
        rc=$?
        if [ "${TERNUX_JSON:-0}" = 1 ]; then
          tnx_json_init
          tnx_json_add "schema_version" "1.0.0"
          tnx_json_add "command" "manager.displays"
          tnx_json_add "status" "error"
          tnx_json_add "timestamp" "$( __tnx_ts )"
          if [ "$rc" -eq 69 ]; then
            tnx_json_add "code" "GUEST_MANAGER_UNAVAILABLE"
            tnx_json_add "message" "proot-distro is not installed."
          else
            tnx_json_add "code" "GUEST_LIST_FAILED"
            tnx_json_add "message" "Could not read the installed PRoot guest list."
          fi
          tnx_json_end
        elif [ "$rc" -eq 69 ]; then tnx_fail "proot-distro is not installed."; else tnx_fail "Could not read the installed PRoot guest list."; fi
        return 1
      }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then
        tnx_manager_displays_json
      else
        tnx_header "Workspace Displays"
        tnx_print_field 'Native workspace:' ":$TERNUX_NATIVE_DISPLAY reserved · $(if tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY" || [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$TERNUX_NATIVE_DISPLAY" ]]; then printf occupied; else printf available; fi)"
        printf '\n'
        for name in "${TNX_MANAGER_GUESTS[@]}"; do
          tnx_distro_known "$name" || continue
          local current target status
          current="$(tnx_distro_state_get "$name" display 2>/dev/null || true)"; [[ "$current" =~ ^[0-9]{1,2}$ ]] || current=unset
          target="$(tnx_distro_target_display "$name")"
          status=ready
          if [ "$current" != unset ] && [ "$current" != "$target" ]; then status=migration-required; fi
          if { tnx_x11_server_running_on_display "$target" || [[ -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X11-unix/X$target" || -e "${TMPDIR:-/data/data/com.termux/files/usr/tmp}/.X$target-lock" ]]; } && [ "$current" != "$target" ]; then status=target-occupied; fi
          tnx_print_two_col "$name" "current=:$current · target=:$target · $status" "$TNX_CC"
        done
      fi
      ;;
    *) tnx_fail "Usage: tx manager status|guests|displays|capabilities [--json]"; return 2 ;;
  esac
}

tnx_manager_error() {
  local code="$1" message="$2" status="${3:-2}"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.error"
    tnx_json_add "status" "error"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "code" "$code"
    tnx_json_add "message" "$message"
    tnx_json_end
  else
    tnx_fail "$message"
  fi
  return "$status"
}

tnx_manager_status() { _tnx_manager_action status; }
tnx_manager_guests() { _tnx_manager_action guests; }
tnx_manager_displays() { tnx_display_migration_shared_call _tnx_manager_action displays; }

tnx_manager_capabilities() {
  local operation first=1 operations="[" access arg_count
  local -a ids=()
  mapfile -t ids < <(printf '%s\n' "${!TNX_MANAGER_OPERATION_HANDLER[@]}" "manager.migrate" "manager.start" "manager.stop" "manager.restart" "manager.boot" | LC_ALL=C sort)
  for operation in "${ids[@]}"; do
    [ "$first" -eq 1 ] || operations+=","; first=0
    access="${TNX_MANAGER_OPERATION_ACCESS[$operation]:-read-only}"
    arg_count="${TNX_MANAGER_OPERATION_ARGUMENT_COUNT[$operation]:-0}"
    [[ "$arg_count" =~ ^(0|[1-9][0-9]*|variable)$ ]] || arg_count=0
    if [ "$arg_count" = "variable" ]; then arg_count='"variable"'; fi
    operations+="{\"id\":\"$operation\",\"access\":\"$access\",\"argument_count\":${arg_count},\"description\":\"${TNX_MANAGER_OPERATION_DESCRIPTION[$operation]}\"}"
  done
  operations+="]"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.capabilities"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "count" "${#ids[@]}"
    tnx_json_add_raw "operations" "$operations"
    tnx_json_end
  else
    tnx_header "Native Manager Operations"
    for operation in "${ids[@]}"; do tnx_print_two_col "$operation" "${TNX_MANAGER_OPERATION_DESCRIPTION[$operation]}" "$TNX_CC"; done
  fi
}

# Bash port of the same bounded-probe idea audited in ternuxx's lib/adb_diagnostics.py
# (CONSOL-301): query only ADB's "host:version" protocol frame on loopback,
# never invoke the adb executable itself (which can auto-start a server as a
# side effect), request no device list, send no device command. Unlike that
# Python version, bash's /dev/tcp gives no distinguishable errno on connect
# failure, so "connection refused" and any other connect failure are both
# reported as not_observed rather than split into a separate "unknown" state.
tnx_manager_adb() {
  local host="127.0.0.1" port=5037 request="host:version" prefix status="not_observed" version_hex=null
  local resp_status resp_len_hex resp_len version
  prefix="$(printf '%04x' "${#request}")"
  if { exec 9<>"/dev/tcp/$host/$port"; } 2>/dev/null; then
    status=protocol_error
    if printf '%s%s' "$prefix" "$request" >&9 2>/dev/null \
       && IFS= read -r -t 1.5 -N 4 resp_status <&9 2>/dev/null && [ "$resp_status" = "OKAY" ] \
       && IFS= read -r -t 1.5 -N 4 resp_len_hex <&9 2>/dev/null && [[ "$resp_len_hex" =~ ^[0-9a-fA-F]{4}$ ]]; then
      resp_len=$((16#$resp_len_hex))
      if [ "$resp_len" -ge 1 ] && [ "$resp_len" -le 8 ] \
         && IFS= read -r -t 1.5 -N "$resp_len" version <&9 2>/dev/null && [[ "$version" =~ ^[0-9a-fA-F]+$ ]]; then
        status=available
        version_hex="\"$(printf '%s' "$version" | LC_ALL=C tr '[:upper:]' '[:lower:]')\""
      fi
    fi
    exec 9<&- 2>/dev/null
    exec 9>&- 2>/dev/null
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.adb"
    tnx_json_add "status" "$status"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "host" "$host"
    tnx_json_add_raw "port" "$port"
    tnx_json_add_raw "server_protocol_version_hex" "$version_hex"
    tnx_json_add_raw "safety" '{"read_only":true,"adb_executable_invoked":false,"server_started_or_stopped":false,"device_list_requested":false,"device_command_sent":false}'
    tnx_json_end
  else
    tnx_header "ADB Server Diagnostics"
    tnx_print_field 'Probe:' "$host:$port (host:version only; never invokes adb, never starts or stops a server)"
    tnx_print_field 'Status:' "$status"
    if [ "$version_hex" != null ]; then tnx_print_field 'Protocol version:' "0x${version_hex//\"/}"; fi
  fi
}

# ---------------------------------------------------------------------------
# manager.backup. Reports, creates, and restores an allowlisted inventory of
# ternux's own small configuration/identity files under TERNUX_STATE_DIR --
# never a guest's actual PRoot rootfs content, which stays owned by
# proot-distro and is out of scope per the owner's own no-reinstall/
# no-redownload directive. Mirrors the scope of ternuxx's config_recovery.py
# ("allowlisted, integrity-checked configuration"), re-implemented natively
# rather than copied. config-backups/ itself is excluded from the allowlist
# walk below, so a backup is never backed up into itself.
#
# _tnx_manager_backup_walk is the single source of truth for which files are
# in scope, called with a callback function name so the inventory (read),
# create (copy-out), and restore (copy-in) paths can never drift from each
# other about what "allowlisted" means.
# ---------------------------------------------------------------------------
_tnx_manager_backup_walk() {
  local callback="$1" name
  "$callback" state file
  "$callback" phases file
  "$callback" storage-allowlist file
  if [ -d "$TERNUX_STATE_DIR/profiles" ]; then
    while IFS= read -r name; do "$callback" "profiles/$name" file; done \
      < <(find "$TERNUX_STATE_DIR/profiles" -mindepth 1 -maxdepth 1 -type f -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
  if [ -d "$TERNUX_STATE_DIR/distros" ]; then
    while IFS= read -r name; do "$callback" "distros/$name/profile" file; done \
      < <(find "$TERNUX_STATE_DIR/distros" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
  if [ -d "$TERNUX_STATE_DIR/managed-guests" ]; then
    while IFS= read -r name; do "$callback" "managed-guests/$name" marker; done \
      < <(find "$TERNUX_STATE_DIR/managed-guests" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
}

_tnx_manager_backup_emit() {
  local path="$1" kind="$2" full="$TERNUX_STATE_DIR/$1" present=false size=0 sha=null hash
  if [ "$kind" = file ] && [ -f "$full" ]; then
    present=true
    size="$(wc -c < "$full" 2>/dev/null || echo 0)"
    hash="$(sha256sum "$full" 2>/dev/null | awk '{print $1}')"
    [ -n "$hash" ] && sha="\"$hash\""
  elif [ "$kind" = marker ] && [ -e "$full" ]; then
    present=true
  fi
  [ "$TNX_MANAGER_BACKUP_FIRST" -eq 1 ] || TNX_MANAGER_BACKUP_ITEMS_JSON+=","
  TNX_MANAGER_BACKUP_FIRST=0
  TNX_MANAGER_BACKUP_ITEMS_JSON+="{\"path\":\"$path\",\"kind\":\"$kind\",\"present\":$present,\"size\":$size,\"sha256\":$sha}"
  if [ "$present" = true ] && [ "$kind" = file ]; then TNX_MANAGER_BACKUP_LINES+=("$path  present ($size bytes)")
  elif [ "$present" = true ]; then TNX_MANAGER_BACKUP_LINES+=("$path  present")
  else TNX_MANAGER_BACKUP_LINES+=("$path  missing"); fi
}

_tnx_manager_backup_list_json() {
  local dir backup_dir="$TERNUX_STATE_DIR/config-backups" first=1 id hash=null
  TNX_MANAGER_BACKUP_LIST_JSON="["
  TNX_MANAGER_BACKUP_LIST_COUNT=0
  [ -d "$backup_dir" ] || { TNX_MANAGER_BACKUP_LIST_JSON+="]"; return 0; }
  while IFS= read -r dir; do
    id="$(basename "$dir")"
    hash=null
    [ -f "$dir/manifest.sha256" ] && hash="\"sha256:$(cat "$dir/manifest.sha256" 2>/dev/null)\""
    [ "$first" -eq 1 ] || TNX_MANAGER_BACKUP_LIST_JSON+=","
    first=0
    TNX_MANAGER_BACKUP_LIST_JSON+="{\"id\":\"$id\",\"manifest_hash\":$hash}"
    TNX_MANAGER_BACKUP_LIST_COUNT=$((TNX_MANAGER_BACKUP_LIST_COUNT+1))
  done < <(find "$backup_dir" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | LC_ALL=C sort)
  TNX_MANAGER_BACKUP_LIST_JSON+="]"
}

tnx_manager_backup() {
  local backup_dir="$TERNUX_STATE_DIR/config-backups" latest=null latest_name name
  TNX_MANAGER_BACKUP_ITEMS_JSON="["
  TNX_MANAGER_BACKUP_FIRST=1
  TNX_MANAGER_BACKUP_LINES=()
  _tnx_manager_backup_walk _tnx_manager_backup_emit
  TNX_MANAGER_BACKUP_ITEMS_JSON+="]"

  _tnx_manager_backup_list_json
  if [ -d "$backup_dir" ]; then
    latest_name="$(find "$backup_dir" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %f\n' 2>/dev/null | LC_ALL=C sort -rn | head -n1 | cut -d' ' -f2-)"
    [ -n "$latest_name" ] && latest="\"$latest_name\""
  fi

  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.1.0"
    tnx_json_add "command" "manager.backup"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add_raw "config_items" "$TNX_MANAGER_BACKUP_ITEMS_JSON"
    tnx_json_add "backup_directory" "$backup_dir"
    tnx_json_add_raw "backup_count" "$TNX_MANAGER_BACKUP_LIST_COUNT"
    tnx_json_add_raw "latest_backup" "$latest"
    tnx_json_add_raw "backups" "$TNX_MANAGER_BACKUP_LIST_JSON"
    tnx_json_end
  else
    tnx_header "Configuration Backup Inventory"
    tnx_print_field 'Backup directory:' "$backup_dir"
    tnx_print_field 'Existing backups:' "$TNX_MANAGER_BACKUP_LIST_COUNT"
    printf '\n'
    for name in "${TNX_MANAGER_BACKUP_LINES[@]}"; do printf '  %s\n' "$name"; done
  fi
}

# ---------------------------------------------------------------------------
# manager.backup create (CONSOL-302 mutation, part 1). Purely additive --
# copies present allowlisted files into a new backup directory and never
# touches an existing file, so unlike migrate/restore this does not need the
# full preview+confirm+journal treatment reserved for operations that could
# destroy or overwrite current state: the only failure mode is "a partial
# backup directory left behind if interrupted," handled by staging under a
# temp name and renaming into place atomically, the same idiom lib/core.sh's
# tnx_state_set already uses for the single-file case.
# ---------------------------------------------------------------------------
_tnx_manager_backup_copy_item() {
  local path="$1" kind="$2" src="$TERNUX_STATE_DIR/$1" dest hash
  if [ "$kind" = file ] && [ -f "$src" ]; then
    dest="$TNX_MANAGER_BACKUP_STAGING/$path"
    mkdir -p "$(dirname "$dest")" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    cp -p "$src" "$dest" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    hash="$(sha256sum "$src" 2>/dev/null | awk '{print $1}')"
    printf '%s\t%s\t%s\n' "$path" "$kind" "$hash" >> "$TNX_MANAGER_BACKUP_STAGING/manifest"
  elif [ "$kind" = marker ] && [ -e "$src" ]; then
    dest="$TNX_MANAGER_BACKUP_STAGING/$path"
    mkdir -p "$(dirname "$dest")" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    : > "$dest" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    printf '%s\t%s\t-\n' "$path" "$kind" >> "$TNX_MANAGER_BACKUP_STAGING/manifest"
  fi
}

tnx_manager_backup_create() {
  local lock_fd backup_root="$TERNUX_STATE_DIR/config-backups" backup_id staging manifest_hash
  [ ! -L "$backup_root" ] || { tnx_fail "Backup directory path must not be a symlink."; return 1; }
  mkdir -p "$backup_root" || { tnx_fail "Could not create $backup_root."; return 1; }
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "Another manager operation is in progress; retry after it finishes."; return 1; }
  backup_id="$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  staging="$backup_root/.staging-$backup_id"
  if [ -e "$staging" ] || [ -e "$backup_root/$backup_id" ]; then
    exec {lock_fd}>&-
    tnx_fail "A backup with this identifier already exists; retry."
    return 1
  fi
  mkdir -m 700 "$staging" || { exec {lock_fd}>&-; tnx_fail "Could not create the backup staging directory."; return 1; }
  : > "$staging/manifest"
  TNX_MANAGER_BACKUP_STAGING="$staging"
  TNX_MANAGER_BACKUP_COPY_FAILED=0
  _tnx_manager_backup_walk _tnx_manager_backup_copy_item
  if [ "$TNX_MANAGER_BACKUP_COPY_FAILED" -ne 0 ]; then
    rm -rf "$staging"
    exec {lock_fd}>&-
    tnx_fail "Could not copy one or more configuration files into the backup."
    return 1
  fi
  manifest_hash="$(sha256sum "$staging/manifest" 2>/dev/null | awk '{print $1}')"
  [[ "$manifest_hash" =~ ^[a-f0-9]{64}$ ]] || { rm -rf "$staging"; exec {lock_fd}>&-; tnx_fail "Could not compute the backup manifest hash."; return 1; }
  printf '%s' "$manifest_hash" > "$staging/manifest.sha256" || { rm -rf "$staging"; exec {lock_fd}>&-; return 1; }
  sync
  mv -T "$staging" "$backup_root/$backup_id" || { rm -rf "$staging"; exec {lock_fd}>&-; tnx_fail "Could not finalize the backup directory."; return 1; }
  sync
  exec {lock_fd}>&-
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.backup.create"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "backup_id" "$backup_id"
    tnx_json_add "manifest_hash" "sha256:$manifest_hash"
    tnx_json_end
  else
    tnx_ok "Created configuration backup '$backup_id' (manifest sha256:$manifest_hash). Restore with: tx manager backup restore --apply sha256:$manifest_hash"
  fi
}

# ---------------------------------------------------------------------------
# manager.backup restore (CONSOL-302 mutation, part 2). Mirrors
# tnx_manager_migration_apply's exact discipline: the caller must pass the
# manifest hash shown by `tx manager backup --json` for the specific backup
# being restored (a stale or wrong hash is refused, same as a stale display
# migration plan_id), every file about to be overwritten is journaled first
# so a failure partway can roll back, and any guest whose distros/NAME/profile
# would be overwritten must be stopped or unregistered first -- overwriting
# a running guest's profile out from under it is exactly the kind of
# inconsistency migrate's own precondition already guards against elsewhere.
# ---------------------------------------------------------------------------
# Restore's precheck and pre-mutation journal must be scoped to what the
# chosen BACKUP's manifest actually lists, never to _tnx_manager_backup_walk
# (today's live state) -- a guest removed since the backup was taken simply
# would not appear in a live walk, so a live-state-based precheck would
# never even consider it for the skip list, and the restore loop would then
# blindly recreate it from the manifest regardless. Equally, a guest
# installed *after* the backup (not in the manifest at all) must not be
# precheck-blocked just because it happens to exist live today -- it was
# never part of what's being restored.
_tnx_manager_backup_manifest_walk() {
  local manifest="$1" callback="$2" path kind hash
  while IFS=$'\t' read -r path kind hash; do
    [ -n "$path" ] || continue
    "$callback" "$path" "$kind"
  done < "$manifest"
}

_tnx_manager_backup_restore_precheck() {
  local path="$1" kind="$2" name lifecycle
  [[ "$path" =~ ^distros/([^/]+)/profile$ ]] || return 0
  name="${BASH_REMATCH[1]}"
  [ -d "$TERNUX_STATE_DIR/distros/$name" ] || { TNX_MANAGER_BACKUP_RESTORE_SKIP+=("$path"); return 0; }
  lifecycle="$(tnx_workspace_registry_get "$name" lifecycle 2>/dev/null || true)"
  [ -z "$lifecycle" ] || [ "$lifecycle" = STOPPED ] || TNX_MANAGER_BACKUP_RESTORE_BLOCKED+=("$name:$lifecycle")
}

_tnx_manager_backup_restore_journal_current() {
  local path="$1" kind="$2" src="$TERNUX_STATE_DIR/$1" dest
  [ -f "$src" ] || return 0
  dest="$TNX_MANAGER_BACKUP_RESTORE_JOURNAL/before/$path"
  mkdir -p "$(dirname "$dest")" || { TNX_MANAGER_BACKUP_RESTORE_FAILED=1; return 1; }
  cp -p "$src" "$dest" || { TNX_MANAGER_BACKUP_RESTORE_FAILED=1; return 1; }
}

tnx_manager_backup_restore() {
  local expected="$1" lock_fd backup_root="$TERNUX_STATE_DIR/config-backups" backup_id="" manifest_hash=""
  local journal line path kind hash src dest rc=0
  [[ "$expected" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_fail "Usage: tx manager backup restore --apply sha256:MANIFEST_HASH"; return 2; }
  manifest_hash="${expected#sha256:}"
  tnx_has_cmd flock || { tnx_fail "Backup restore needs flock; install util-linux."; return 69; }
  [ -d "$backup_root" ] || { tnx_fail "No backups exist yet. Create one with 'tx manager backup create'."; return 1; }

  while IFS= read -r line; do
    if [ -f "$backup_root/$line/manifest.sha256" ] && [ "$(cat "$backup_root/$line/manifest.sha256" 2>/dev/null)" = "$manifest_hash" ]; then
      backup_id="$line"; break
    fi
  done < <(find "$backup_root" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  [ -n "$backup_id" ] || { tnx_fail "No backup matches that manifest hash. Re-run 'tx manager backup --json' and review the current backups list."; return 1; }

  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "Another manager operation is in progress; retry after it finishes."; return 1; }

  TNX_MANAGER_BACKUP_RESTORE_SKIP=()
  TNX_MANAGER_BACKUP_RESTORE_BLOCKED=()
  _tnx_manager_backup_manifest_walk "$backup_root/$backup_id/manifest" _tnx_manager_backup_restore_precheck
  if [ "${#TNX_MANAGER_BACKUP_RESTORE_BLOCKED[@]}" -gt 0 ]; then
    exec {lock_fd}>&-
    tnx_fail "Restore blocked: ${TNX_MANAGER_BACKUP_RESTORE_BLOCKED[*]}. Stop managed sessions before retrying."
    return 1
  fi

  journal="$TERNUX_STATE_DIR/config-backups/.restoring-$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  mkdir -m 700 "$journal" || { exec {lock_fd}>&-; return 1; }
  TNX_MANAGER_BACKUP_RESTORE_JOURNAL="$journal"
  TNX_MANAGER_BACKUP_RESTORE_FAILED=0
  _tnx_manager_backup_manifest_walk "$backup_root/$backup_id/manifest" _tnx_manager_backup_restore_journal_current
  if [ "$TNX_MANAGER_BACKUP_RESTORE_FAILED" -ne 0 ]; then
    rm -rf "$journal"
    exec {lock_fd}>&-
    tnx_fail "Could not journal current configuration before restoring; nothing was changed."
    return 1
  fi
  printf 'restoring\n' > "$journal/status" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  sync

  while IFS=$'\t' read -r path kind hash; do
    [ -n "$path" ] || continue
    for skip in "${TNX_MANAGER_BACKUP_RESTORE_SKIP[@]}"; do [ "$skip" = "$path" ] && continue 2; done
    src="$backup_root/$backup_id/$path"
    dest="$TERNUX_STATE_DIR/$path"
    [ -f "$src" ] || continue
    mkdir -p "$(dirname "$dest")" && cp -p "$src" "$dest.tmp.$$" && mv -f "$dest.tmp.$$" "$dest" || { rc=1; break; }
  done < "$backup_root/$backup_id/manifest"

  if [ "$rc" -ne 0 ]; then
    while IFS= read -r path; do
      path="${path#"$journal"/before/}"
      dest="$TERNUX_STATE_DIR/$path"
      cp -p "$journal/before/$path" "$dest" 2>/dev/null || true
    done < <(find "$journal/before" -type f 2>/dev/null)
    rm -rf "$journal"
    exec {lock_fd}>&-
    tnx_fail "Restore failed; original configuration files were put back."
    return 1
  fi

  rm -rf "$journal"
  sync
  exec {lock_fd}>&-
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_init
    tnx_json_add "schema_version" "1.0.0"
    tnx_json_add "command" "manager.backup.restore"
    tnx_json_add "status" "ok"
    tnx_json_add "timestamp" "$( __tnx_ts )"
    tnx_json_add "backup_id" "$backup_id"
    local skipped_json="[" sfirst=1 s
    for s in "${TNX_MANAGER_BACKUP_RESTORE_SKIP[@]}"; do [ "$sfirst" -eq 1 ] || skipped_json+=","; sfirst=0; skipped_json+="\"$s\""; done
    skipped_json+="]"
    tnx_json_add_raw "skipped_items" "$skipped_json"
    tnx_json_end
  else
    tnx_ok "Restored configuration from backup '$backup_id'."
    [ "${#TNX_MANAGER_BACKUP_RESTORE_SKIP[@]}" -eq 0 ] || tnx_info "Skipped (guest no longer installed): ${TNX_MANAGER_BACKUP_RESTORE_SKIP[*]}"
  fi
}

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
# ---------------------------------------------------------------------------
declare -Ag TNX_CRON_JOB_COMMAND=(
  [backup-create]="manager backup create"
)
declare -Ag TNX_CRON_JOB_SCHEDULE=(
  [backup-create]="0 3 * * *"
)

_tnx_manager_cron_marker() { printf '# ternux:cron:%s' "$1"; }

tnx_manager_cron_enable() {
  local job="$1" marker existing line registry_dir="$TERNUX_STATE_DIR/cron"
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron enable --job backup-create (the only supported job)"; return 2; }
  tnx_has_cmd crontab || { tnx_fail "crontab is not installed. Install it with: pkg install cronie"; return 69; }
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  mkdir -p "$registry_dir" || { tnx_fail "Could not create $registry_dir."; return 1; }
  if printf '%s\n' "$existing" | grep -qxF "$marker"; then
    : > "$registry_dir/$job" 2>/dev/null || true
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "yes"
    else tnx_ok "Cron job '$job' is already enabled."; fi
    return 0
  fi
  line="${TNX_CRON_JOB_SCHEDULE[$job]} ${PREFIX:-/data/data/com.termux/files/usr}/bin/ternux ${TNX_CRON_JOB_COMMAND[$job]} >>${TERNUX_LOG_DIR}/cron-${job}.log 2>&1"
  { [ -n "$existing" ] && printf '%s\n' "$existing"; printf '%s\n%s\n' "$marker" "$line"; } | crontab - || {
    tnx_fail "Could not update the crontab."
    return 1
  }
  : > "$registry_dir/$job" || true
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.enable" "ok" "job" "$job" "already_enabled" "no" "schedule" "${TNX_CRON_JOB_SCHEDULE[$job]}"
  else tnx_ok "Cron job '$job' enabled (${TNX_CRON_JOB_SCHEDULE[$job]})."; fi
}

tnx_manager_cron_disable() {
  local job="$1" marker existing filtered registry_dir="$TERNUX_STATE_DIR/cron"
  [ -n "${TNX_CRON_JOB_COMMAND[$job]:-}" ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
  marker="$(_tnx_manager_cron_marker "$job")"
  existing="$(crontab -l 2>/dev/null)"
  rm -f "$registry_dir/$job"
  if ! printf '%s\n' "$existing" | grep -qxF "$marker"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "no"
    else tnx_info "Cron job '$job' was not enabled."; fi
    return 0
  fi
  filtered="$(printf '%s\n' "$existing" | awk -v m="$marker" '$0==m{skip=1;next} skip==1{skip=0;next} {print}')"
  printf '%s\n' "$filtered" | crontab - || { tnx_fail "Could not update the crontab."; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.cron.disable" "ok" "job" "$job" "was_enabled" "yes"
  else tnx_ok "Cron job '$job' disabled."; fi
}

tnx_manager_dispatch() {
  local operation="$1" handler="${TNX_MANAGER_OPERATION_HANDLER[${1:-}]:-}"
  shift || true
  [ -n "$handler" ] || { tnx_manager_error "UNKNOWN_OPERATION" "Unsupported manager operation '${operation:-}'."; return $?; }
  [ "$#" -eq 0 ] || { tnx_manager_error "INVALID_ARGUMENTS" "Manager operation '$operation' accepts no arguments."; return $?; }
  "$handler"
}

# ---------------------------------------------------------------------------
# Manager service supervision (MANAGER-003) and Termux:Boot autostart
# (MANAGER-004). The service itself (managerd.py) stays a required-nothing,
# foreground-only transport per ADR-0001; this layer is strictly opt-in and
# wraps it from the outside with the same setsid+identity-file pattern
# lib/desktop.sh already uses for detached desktop launchers, instead of
# inventing a second one.
# ---------------------------------------------------------------------------

_tnx_manager_control_dir() {
  printf '%s\n' "${PREFIX:-/data/data/com.termux/files/usr}/var/lib/ternux/control"
}

# Prints the live, identity-verified supervisor PID and returns 0, or returns
# 1 with no output if nothing verified is running.
tnx_manager_supervisor_running() {
  local pid_file="$(_tnx_manager_control_dir)/managerd-supervisor.pid"
  local identity_file="$pid_file.identity" pid identity_pid="" identity_start="" identity_pgid=""
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] || return 1
  [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid" || return 1
  printf '%s\n' "$pid"
}

tnx_cmd_manager_start() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager start"; return 2; }
  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local pid_file="$control_dir/managerd-supervisor.pid"
  local supervisor_script="$control_dir/managerd-supervisor.sh"
  local daemon="${_TNX_LIB_DIR}/managerd.py"
  local log_file="$TERNUX_LOG_DIR/managerd-supervisor.log"
  local existing; existing="$(tnx_manager_supervisor_running)"
  if [ -n "$existing" ]; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "ok" "already_running" "yes" "pid" "$existing"
    else tnx_ok "Manager service is already running under supervision (pid $existing)."; fi
    return 0
  fi
  [ -f "$daemon" ] || { tnx_fail "Manager service is missing: $daemon"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The optional manager service needs Python 3. Install it with: pkg install python"
    return 69
  fi
  mkdir -p "$control_dir" "$TERNUX_LOG_DIR" || { tnx_fail "Could not prepare manager service directories."; return 1; }
  rm -f "$pid_file" "$pid_file.identity"
  cat > "$supervisor_script.tmp" <<'TNXMANAGERDSUPERVISOR'
#!/data/data/com.termux/files/usr/bin/bash
# Generated by `tx manager start`. Respawns managerd.py on crash with a
# bounded restart window; stops cleanly (no respawn) once managerd.py exits
# 0, which it only does after a deliberate SIGTERM/SIGINT (tx manager stop).
#
# TERM/INT are trapped rather than left at their default disposition: a
# raw process-group signal would hit this script and managerd.py at the
# same instant, and a plain bash with no trap dies from the default
# disposition immediately, possibly before it has reaped the child it
# just signalled -- in a container without a reaping init, that leaves a
# zombie `tx manager stop` cannot distinguish from "still running" for an
# indeterminate time. Trapping and explicitly `wait`-ing makes this
# script the one that reaps its own child before it exits, every time.
proc_start_identity() { awk '{ sub(/^.*\) /, ""); print $20 }' "/proc/$1/stat" 2>/dev/null; }
start_id="$(proc_start_identity "$$")"
pgid="$(ps -o pgid= -p "$$" 2>/dev/null | tr -d '[:space:]')"
printf '%s\n' "$$" > "$TNX_PID_FILE" 2>/dev/null || true
if [ -n "$start_id" ] && [ "$pgid" = "$$" ]; then
  printf '%s %s %s\n' "$$" "$start_id" "$pgid" > "${TNX_PID_FILE}.identity.tmp" &&
    mv -f "${TNX_PID_FILE}.identity.tmp" "${TNX_PID_FILE}.identity" || true
fi
child_pid=""
stopping=0
on_stop_signal() {
  stopping=1
  [ -n "$child_pid" ] && kill -TERM "$child_pid" 2>/dev/null
}
trap on_stop_signal TERM INT
run_daemon_once() {
  python3 "$TNX_DAEMON" serve &
  child_pid=$!
  local rc=0
  while :; do
    wait "$child_pid"
    rc=$?
    kill -0 "$child_pid" 2>/dev/null || break
  done
  child_pid=""
  return "$rc"
}
restarts=0
window_start="$(date +%s)"
while :; do
  run_daemon_once
  rc=$?
  [ "$rc" -eq 0 ] && break
  [ "$stopping" -eq 1 ] && break
  now="$(date +%s)"
  if [ "$((now - window_start))" -gt 60 ]; then restarts=0; window_start="$now"; fi
  restarts=$((restarts + 1))
  if [ "$restarts" -gt 5 ]; then
    printf '[%s] managerd crashed %s times within 60s; supervisor giving up\n' "$(date -Iseconds 2>/dev/null || date)" "$restarts"
    break
  fi
  printf '[%s] managerd exited %s; restarting (attempt %s)\n' "$(date -Iseconds 2>/dev/null || date)" "$rc" "$restarts"
  sleep 1
done
rm -f "$TNX_PID_FILE" "${TNX_PID_FILE}.identity"
TNXMANAGERDSUPERVISOR
  chmod 0700 "$supervisor_script.tmp" && mv -f "$supervisor_script.tmp" "$supervisor_script" || {
    tnx_fail "Could not write manager supervisor script."
    rm -f "$supervisor_script.tmp"
    return 1
  }
  setsid env TNX_PID_FILE="$pid_file" TNX_DAEMON="$daemon" nohup bash "$supervisor_script" >>"$log_file" 2>&1 </dev/null &
  disown "$!" 2>/dev/null || true
  local waited=0 pid=""
  while [ "$waited" -lt 50 ]; do
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    [[ "$pid" =~ ^[0-9]+$ ]] && [ -r "$pid_file.identity" ] && break
    sleep 0.1
    waited=$((waited + 1))
  done
  if [[ "$pid" =~ ^[0-9]+$ ]] && tnx_process_is_live "$pid"; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "ok" "already_running" "no" "pid" "$pid"
    else tnx_ok "Manager service started under supervision (pid $pid); logs: $log_file"; fi
    return 0
  fi
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.start" "error" "reason" "supervisor_did_not_start"
  else tnx_fail "Manager service supervisor did not start; check $log_file"; fi
  return 1
}

tnx_cmd_manager_stop() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager stop"; return 2; }
  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local pid_file="$control_dir/managerd-supervisor.pid"
  local identity_file="$pid_file.identity"
  local socket_file="$control_dir/manager.sock"
  local pid identity_pid="" identity_start="" identity_pgid="" found=0
  pid="$(cat "$pid_file" 2>/dev/null || true)"
  [ -r "$identity_file" ] && read -r identity_pid identity_start identity_pgid < "$identity_file" || true
  if [[ "$pid" =~ ^[0-9]+$ ]] && [ "$identity_pid" = "$pid" ] && [ "$identity_pgid" = "$pid" ] && [ -n "$identity_start" ] &&
     [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; then
    tnx_signal_process_group TERM "$pid"
    # Wait on the socket file, not just the supervisor's own liveness: a
    # plain bash supervisor with no SIGTERM trap dies near-instantly on the
    # group signal, but managerd.py's signal handler only sets a flag and can
    # take up to its 0.5s select() timeout plus cleanup to actually exit and
    # remove the socket. Polling the supervisor alone raced ahead of that.
    local waited=0
    while [ "$waited" -lt 50 ] && { [ -e "$socket_file" ] ||
      { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; }; do
      sleep 0.1
      waited=$((waited + 1))
    done
    if [ -e "$socket_file" ] || { [ "$(tnx_process_start_identity "$pid" 2>/dev/null || true)" = "$identity_start" ] && tnx_process_is_live "$pid"; }; then
      tnx_signal_process_group KILL "$pid"
      waited=0
      while [ "$waited" -lt 20 ] && [ -e "$socket_file" ]; do
        sleep 0.1
        waited=$((waited + 1))
      done
    fi
    found=1
  fi
  rm -f "$pid_file" "$identity_file" "$socket_file"
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    tnx_json_object "manager.stop" "ok" "stopped" "$([ "$found" -eq 1 ] && echo yes || echo no)"
  else
    [ "$found" -eq 1 ] && tnx_ok "Manager service stopped." || tnx_info "Manager service was not running under supervision."
  fi
  return 0
}

tnx_cmd_manager_restart() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager restart"; return 2; }
  tnx_cmd_manager_stop
  sleep 1
  tnx_cmd_manager_start
}

_tnx_manager_boot_script_path() { printf '%s\n' "$HOME/.termux/boot/10-ternux-manager.sh"; }

tnx_cmd_manager_boot() {
  local action="${1:-}"
  [ "$#" -eq 1 ] && [[ "$action" =~ ^(enable|disable|status)$ ]] || {
    tnx_fail "Usage: tx manager boot enable|disable|status"
    return 2
  }
  local script; script="$(_tnx_manager_boot_script_path)"
  case "$action" in
    enable)
      mkdir -p "$(dirname "$script")" || { tnx_fail "Could not create $(dirname "$script")."; return 1; }
      cat > "$script.tmp" <<'TNXMANAGERBOOT'
#!/data/data/com.termux/files/usr/bin/bash
# Ternux: optional Termux:Boot autostart for the manager service.
# Generated by `tx manager boot enable`; removed by `tx manager boot disable`.
# A safe no-op if the Termux:Boot app is not installed (nothing calls this
# file in that case) or if Ternux is missing/broken (checked explicitly
# below rather than only relying on exec's own failure).
export PREFIX="/data/data/com.termux/files/usr"
export HOME="/data/data/com.termux/files/home"
export PATH="$PREFIX/bin:$PATH"
log_dir="$PREFIX/tmp/ternux"
mkdir -p "$log_dir" 2>/dev/null
[ -x "$PREFIX/bin/ternux" ] || exit 0
exec "$PREFIX/bin/ternux" manager start >>"$log_dir/managerd-boot.log" 2>&1
TNXMANAGERBOOT
      chmod 0700 "$script.tmp" && mv -f "$script.tmp" "$script" || {
        tnx_fail "Could not write boot script."
        rm -f "$script.tmp"
        return 1
      }
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "enable" "enabled" "yes"
      else tnx_ok "Manager service will start automatically after reboot (requires the Termux:Boot app). Script: $script"; fi
      ;;
    disable)
      rm -f "$script"
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "disable" "enabled" "no"
      else tnx_ok "Manager service autostart disabled."; fi
      ;;
    status)
      local enabled=no
      [ -x "$script" ] && enabled=yes
      if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.boot" "ok" "action" "status" "enabled" "$enabled"
      elif [ "$enabled" = yes ]; then tnx_ok "Manager service autostart is enabled."
      else tnx_info "Manager service autostart is disabled."; fi
      ;;
  esac
  return 0
}

tnx_cmd_control() {
  local script="${_TNX_LIB_DIR}/control_center.py"
  [ "$#" -le 1 ] || { tnx_fail "Usage: tx control [--no-open]"; return 2; }
  [ "$#" -eq 0 ] || [ "$1" = "--no-open" ] || { tnx_fail "Usage: tx control [--no-open]"; return 2; }
  [ -f "$script" ] || { tnx_fail "Control Center is missing: $script"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The Control Center needs Python 3. Install it with: pkg install python"
    return 69
  fi
  exec python3 "$script" "$@"
}

# ---------------------------------------------------------------------------
# Native GUI (GUI-001). ADR-0005 reserves display :0 for the native Termux
# workspace: a real native XFCE session (window manager, panel, desktop),
# not just one bare undecorated window, so the Ternux Manager app and other
# installed native GTK apps (Thunar, etc.) can coexist there like a normal
# desktop -- matching how guest desktops work, just without a guest. Starts
# Termux:X11 on :0 (mirroring the guest launcher's tagged-window pattern at
# the smaller scope one reserved slot actually needs), then XFCE itself if
# neither is already running, then opens the Manager window. Each stage is
# idempotent and detached (setsid+nohup, same as the guest launcher), so the
# native desktop outlives this command and `tx gui` run again just reuses it.
# ---------------------------------------------------------------------------
tnx_cmd_gui() {
  [ "$#" -eq 0 ] || { tnx_fail "Usage: tx gui"; return 2; }
  local script="${_TNX_LIB_DIR}/ternux-gui.py"
  [ -f "$script" ] || { tnx_fail "Native GUI is missing: $script"; return 69; }
  if ! command -v python3 >/dev/null 2>&1; then
    tnx_fail "The native GUI needs Python 3. Install it with: pkg install python"
    return 69
  fi
  if ! python3 -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk' >/dev/null 2>&1; then
    tnx_fail "The native GUI needs GTK3 Python bindings. Install them with: pkg install pygobject gtk3"
    return 69
  fi
  if ! tnx_has_cmd termux-x11; then
    tnx_fail "The native GUI needs the Termux:X11 client. Install it with: pkg install termux-x11-nightly"
    return 69
  fi
  if ! tnx_has_cmd startxfce4; then
    tnx_fail "The native GUI needs a native XFCE session. Install it with: pkg install xfce4-session xfwm4"
    return 69
  fi
  if ! tnx_has_cmd xterm; then
    tnx_fail "The native desktop needs a terminal app. Install it with: pkg install xterm"
    return 69
  fi
  # Termux's own xfce4-terminal build fails to map a window on this display
  # (it links libgtk-layer-shell, a Wayland-only helper, and exits cleanly
  # with no window under X11); xterm has no such dependency and is what
  # the native desktop's menu entry below launches instead.
  local apps_dir="${PREFIX:-/data/data/com.termux/files/usr}/share/applications"
  local term_desktop="$apps_dir/ternux-native-terminal.desktop"
  if [ ! -f "$term_desktop" ]; then
    mkdir -p "$apps_dir" 2>/dev/null || true
    cat > "$term_desktop.tmp" <<'EOF'
[Desktop Entry]
Type=Application
Name=Terminal
Comment=Open a terminal on the native Ternux desktop
Exec=xterm
Icon=utilities-terminal
Terminal=false
Categories=System;TerminalEmulator;
EOF
    mv -f "$term_desktop.tmp" "$term_desktop"
  fi

  # Give the Manager window itself a panel/menu launcher too, so closing it
  # doesn't strand the user at a terminal to get it back -- it reopens (or
  # reuses the live one) exactly like running `tx gui` again, since that's
  # literally what this launches.
  local icon_dir="${PREFIX:-/data/data/com.termux/files/usr}/share/icons/hicolor/scalable/apps"
  local icon_src="${_TNX_LIB_DIR}/ternux-assets/icons/Ternux/scalable/apps/ternux.svg"
  if [ -f "$icon_src" ] && [ ! -f "$icon_dir/ternux.svg" ]; then
    mkdir -p "$icon_dir" 2>/dev/null || true
    install -m 0644 "$icon_src" "$icon_dir/ternux.svg" 2>/dev/null || true
    tnx_has_cmd gtk-update-icon-cache && gtk-update-icon-cache -f "${PREFIX:-/data/data/com.termux/files/usr}/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  local manager_desktop="$apps_dir/ternux-manager.desktop"
  if [ ! -f "$manager_desktop" ]; then
    mkdir -p "$apps_dir" 2>/dev/null || true
    cat > "$manager_desktop.tmp" <<'EOF'
[Desktop Entry]
Type=Application
Name=Ternux Manager
Comment=Manage Ternux guest desktops
Exec=tx gui
Icon=ternux
Terminal=false
Categories=System;
EOF
    mv -f "$manager_desktop.tmp" "$manager_desktop"
    tnx_has_cmd update-desktop-database && update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
  fi

  local control_dir; control_dir="$(_tnx_manager_control_dir)"
  local gui_pid_file="$control_dir/gui.pid"
  mkdir -p "$control_dir" 2>/dev/null || true

  # ternux-gui.py has no in-app singleton guard of its own, so re-running
  # `tx gui` while one is already open has to be caught here instead, or
  # every invocation stacks up another duplicate Manager window.
  local existing_pid="" existing_start="" existing_pgid=""
  if [[ "$(cat "$gui_pid_file" 2>/dev/null || true)" =~ ^[0-9]+$ ]] && [ -r "$gui_pid_file.identity" ]; then
    read -r existing_pid existing_start existing_pgid < "$gui_pid_file.identity" || true
    if [ -n "$existing_pid" ] && [ "$(tnx_process_start_identity "$existing_pid" 2>/dev/null || true)" = "$existing_start" ] && tnx_process_is_live "$existing_pid"; then
      tnx_ok "The Ternux Manager window is already open (pid $existing_pid)."
      return 0
    fi
  fi
  rm -f "$gui_pid_file" "$gui_pid_file.identity"

  local tmp="${TMPDIR:-/data/data/com.termux/files/usr/tmp}"
  local display=":$TERNUX_NATIVE_DISPLAY" tag="ternux-gui"
  local socket="$tmp/.X11-unix/X$TERNUX_NATIVE_DISPLAY" lock="$tmp/.X$TERNUX_NATIVE_DISPLAY-lock"
  local display_reused=0
  # A socket/lock can outlive its server (e.g. a killed termux-x11 leaves
  # them behind), so a path check alone is not proof the display is live --
  # same reasoning as the guest desktop launcher's own stale-socket check.
  if [[ -e "$socket" || -L "$socket" || -e "$lock" || -L "$lock" ]] || tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then
    if { [ -S "$socket" ] || [ -f "$lock" ]; } && tnx_remove_stale_x11_socket "$TERNUX_NATIVE_DISPLAY"; then
      tnx_info "Removed the stale socket and lock for the unused native display."
    elif [ -S "$socket" ] || tnx_x11_server_running_on_display "$TERNUX_NATIVE_DISPLAY"; then
      display_reused=1
    fi
  fi
  if [ "$display_reused" -eq 1 ]; then
    tnx_info "Reusing the already-running native display ($display)."
  else
    tnx_info "Starting Termux:X11 on the native display ($display)..."
    setsid nohup termux-x11 "$display" -tag "$tag" -ac >/dev/null 2>&1 &
    local waited=0
    while [ ! -S "$socket" ]; do
      if [ "$waited" -ge 100 ]; then
        tnx_fail "Timed out waiting for the Termux:X11 native display."
        return 1
      fi
      sleep 0.1
      waited=$((waited + 1))
    done
    am start --user 0 -n com.termux.x11/com.termux.x11.MainActivity -d "$tag" >/dev/null 2>&1 || true
  fi

  if pgrep -x xfwm4 >/dev/null 2>&1; then
    tnx_info "Reusing the already-running native desktop."
  else
    # Give the native :0 desktop the same GPU route a guest would get
    # (ADR-0005: :0 is a real desktop, not just a window), with the same
    # Zink/VirGL/llvmpipe precedence tnx_gpu_backend_auto applies to guests.
    local backend; backend="$(tnx_canonical_backend "$(tnx_state_get backend 2>/dev/null || true)")"
    case "$backend" in
      zink|virgl) ;;
      *) if [ -e "${TERNUX_KGSL_DEVICE:-/dev/kgsl-3d0}" ]; then backend=zink; else backend=virgl; fi ;;
    esac
    # mfac-mesa (tur-repo, https://github.com/lfdevs/mesa-for-android-container)
    # is an unofficial but Termux-native (bionic) Mesa build that tracks newer
    # upstream Freedreno/Turnip hardware support than Termux's own packaged
    # Mesa -- not a required dependency, just used opportunistically when the
    # user has already installed it and it actually works on this chip.
    local mfac_dir="${PREFIX:-/data/data/com.termux/files/usr}/opt/mfac-mesa"
    local mfac_icd="$mfac_dir/share/vulkan/icd.d/freedreno_icd.aarch64.json"
    local mfac_egl="$mfac_dir/share/glvnd/egl_vendor.d/50_mfac.json"
    local use_mfac=0
    if [ "$backend" = zink ]; then
      if [ -f "$mfac_icd" ] && [ -d "$mfac_dir/lib" ]; then
        local mfac_probe
        mfac_probe="$(VK_DRIVER_FILES="$mfac_icd" LD_LIBRARY_PATH="$mfac_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" timeout 10s vulkaninfo --summary 2>&1)"
        tnx_vulkan_probe_has_hardware "$mfac_probe" && use_mfac=1
      fi
      if [ "$use_mfac" -eq 0 ]; then
        # The KGSL device node existing only means the kernel driver is present,
        # not that this exact chip's Turnip build actually works -- reuse the
        # same host Vulkan probe tx doctor/tx gpu already trust (lib/detect.sh)
        # instead of a second, weaker check here.
        local vulkan_probe; vulkan_probe="$(tnx_vulkan_probe_host 2>/dev/null || true)"
        if ! tnx_vulkan_probe_has_hardware "$vulkan_probe"; then
          tnx_warn "This device's native Mesa Zink/Freedreno Vulkan driver cannot enumerate a real GPU; using VirGL for the native desktop instead."
          backend=virgl
        fi
      fi
    fi
    unset GALLIUM_DRIVER MESA_LOADER_DRIVER_OVERRIDE TU_DEBUG MESA_VK_WSI_DEBUG \
      MESA_GL_VERSION_OVERRIDE MESA_GLES_VERSION_OVERRIDE MESA_NO_ERROR LIBGL_DRI3_DISABLE \
      LIBGL_ALWAYS_SOFTWARE __GLX_VENDOR_LIBRARY_NAME __EGL_VENDOR_LIBRARY_FILENAMES VK_DRIVER_FILES
    if [ "$backend" = zink ] && [ "$use_mfac" -eq 1 ]; then
      export MESA_LOADER_DRIVER_OVERRIDE=kgsl __GLX_VENDOR_LIBRARY_NAME=mfac \
        __EGL_VENDOR_LIBRARY_FILENAMES="$mfac_egl" VK_DRIVER_FILES="$mfac_icd" \
        LD_LIBRARY_PATH="$mfac_dir/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    elif [ "$backend" = zink ]; then
      export MESA_LOADER_DRIVER_OVERRIDE=zink TU_DEBUG=noconform MESA_VK_WSI_DEBUG=sw
    else
      # Termux's own Mesa already defaults the vtest client socket to
      # $PREFIX/tmp/.virgl_test (unlike upstream Mesa's /tmp, which Android
      # does not let this app write to), so virgl_test_server_android needs
      # no proot-style bind-mount here the way the guest launcher does.
      local virgl_socket="${PREFIX:-/data/data/com.termux/files/usr}/tmp/.virgl_test"
      if ! pgrep -x virgl_test_server_android >/dev/null 2>&1 || [ ! -S "$virgl_socket" ]; then
        rm -f "$virgl_socket"
        setsid nohup virgl_test_server_android >/dev/null 2>&1 &
        local virgl_waited=0
        while [ ! -S "$virgl_socket" ]; do
          if [ "$virgl_waited" -ge 30 ]; then
            tnx_warn "VirGL server did not start; using Mesa software rendering (llvmpipe) for the native desktop instead."
            backend=llvmpipe
            break
          fi
          sleep 0.1
          virgl_waited=$((virgl_waited + 1))
        done
      fi
      if [ "$backend" = virgl ]; then
        export GALLIUM_DRIVER=virpipe MESA_GL_VERSION_OVERRIDE=4.3COMPAT \
          MESA_GLES_VERSION_OVERRIDE=3.2 MESA_NO_ERROR=1 LIBGL_DRI3_DISABLE=1
      else
        export GALLIUM_DRIVER=llvmpipe LIBGL_ALWAYS_SOFTWARE=1 MESA_LOADER_DRIVER_OVERRIDE=llvmpipe
      fi
    fi

    tnx_info "Starting the native XFCE desktop ($display, $backend)..."
    DISPLAY="$display" setsid nohup startxfce4 >/dev/null 2>&1 &
    local waited=0
    while ! { pgrep -x xfwm4 >/dev/null 2>&1 && pgrep -x xfdesktop >/dev/null 2>&1; }; do
      if [ "$waited" -ge 150 ]; then
        tnx_fail "Timed out waiting for the native XFCE desktop to start."
        return 1
      fi
      sleep 0.1
      waited=$((waited + 1))
    done
  fi

  tnx_info "Opening the Ternux Manager window..."
  DISPLAY="$display" setsid nohup python3 "$script" >/dev/null 2>&1 &
  local gui_pid=$! gui_start=""
  gui_start="$(tnx_process_start_identity "$gui_pid" 2>/dev/null || true)"
  if [ -n "$gui_start" ]; then
    printf '%s\n' "$gui_pid" > "$gui_pid_file.tmp" && mv -f "$gui_pid_file.tmp" "$gui_pid_file"
    printf '%s %s %s\n' "$gui_pid" "$gui_start" "$gui_pid" > "$gui_pid_file.identity.tmp" &&
      mv -f "$gui_pid_file.identity.tmp" "$gui_pid_file.identity"
  fi
  tnx_ok "Ternux Manager is open on the native desktop ($display)."
}

tnx_cmd_manager() {
  local action="${1:-}"
  [ -n "$action" ] || { tnx_fail "Usage: tx manager status|guests|displays|capabilities [--json]"; return 2; }
  shift
  if [ "$action" = migrate ]; then
    if [ "$#" -eq 1 ] && [ "$1" = --recover ]; then
      tnx_manager_migration_recover_locked
      return $?
    fi
    [ "$#" -eq 2 ] && [ "$1" = --apply ] || { tnx_fail "Usage: tx manager migrate --apply sha256:PLAN_ID | --recover"; return 2; }
    shift
    tnx_manager_migration_apply "$1"
    return $?
  fi
  if [ "$action" = backup ] && [ "$#" -gt 0 ]; then
    case "$1" in
      create)
        [ "$#" -eq 1 ] || { tnx_fail "Usage: tx manager backup create"; return 2; }
        tnx_manager_backup_create
        return $?
        ;;
      restore)
        [ "$#" -eq 3 ] && [ "$2" = --apply ] || { tnx_fail "Usage: tx manager backup restore --apply sha256:MANIFEST_HASH"; return 2; }
        tnx_manager_backup_restore "$3"
        return $?
        ;;
      *) tnx_fail "Usage: tx manager backup [create|restore --apply sha256:MANIFEST_HASH]"; return 2 ;;
    esac
  fi
  if [ "$action" = ssh ] && [ "$#" -gt 0 ]; then
    case "$1" in
      start)
        [ "$#" -eq 1 ] || { tnx_fail "Usage: tx manager ssh start"; return 2; }
        tnx_cmd_manager_ssh_start
        return $?
        ;;
      stop)
        [ "$#" -eq 1 ] || { tnx_fail "Usage: tx manager ssh stop"; return 2; }
        tnx_cmd_manager_ssh_stop
        return $?
        ;;
      enroll)
        [ "$#" -eq 3 ] && [ "$2" = --key ] || { tnx_fail 'Usage: tx manager ssh enroll --key "ssh-ed25519 AAAA... [comment]"'; return 2; }
        tnx_manager_ssh_enroll "$3"
        return $?
        ;;
      *) tnx_fail 'Usage: tx manager ssh [start|stop|enroll --key "..."]'; return 2 ;;
    esac
  fi
  if [ "$action" = cron ] && [ "$#" -gt 0 ]; then
    case "$1" in
      enable)
        [ "$#" -eq 3 ] && [ "$2" = --job ] || { tnx_fail "Usage: tx manager cron enable --job backup-create"; return 2; }
        tnx_manager_cron_enable "$3"
        return $?
        ;;
      disable)
        [ "$#" -eq 3 ] && [ "$2" = --job ] || { tnx_fail "Usage: tx manager cron disable --job backup-create"; return 2; }
        tnx_manager_cron_disable "$3"
        return $?
        ;;
      *) tnx_fail "Usage: tx manager cron [enable|disable] --job backup-create"; return 2 ;;
    esac
  fi
  if [ "$action" = serve ]; then
    [ "$#" -eq 0 ] || { tnx_fail "Usage: tx manager serve"; return 2; }
    local daemon="${_TNX_LIB_DIR}/managerd.py"
    [ -f "$daemon" ] || { tnx_fail "Manager service is missing: $daemon"; return 69; }
    if ! command -v python3 >/dev/null 2>&1; then
      tnx_fail "The optional manager service needs Python 3. Install it with: pkg install python"
      return 69
    fi
    exec python3 "$daemon" serve
  fi
  case "$action" in
    start) tnx_cmd_manager_start "$@"; return $? ;;
    stop) tnx_cmd_manager_stop "$@"; return $? ;;
    restart) tnx_cmd_manager_restart "$@"; return $? ;;
    boot) tnx_cmd_manager_boot "$@"; return $? ;;
  esac
  tnx_manager_dispatch "manager.$action" "$@"
}

# Journal phase changes use atomic replacement so recovery never observes a
# truncated marker between preparing, applying, and committed.
tnx_manager_journal_status() {
  local journal="$1" status="$2" temp="$1/.status.tmp.$$"
  case "$status" in preparing|applying|committed) ;; *) return 2 ;; esac
  printf '%s\n' "$status" > "$temp" && chmod 0600 "$temp" && mv -f "$temp" "$journal/status" || { rm -f "$temp"; return 1; }
}

# Apply a display plan only when its exact snapshot remains current. Every
# changed file is backed up before the journal enters the applying state.
tnx_manager_migration_restore() {
  local journal="$1" registry name state_dir temp existed count=0
  local -A seen=()
  [ -d "$journal" ] && [ ! -L "$journal" ] || return 1
  if [ ! -e "$journal/status" ]; then
    [ ! -e "$journal/guests" ] && [ ! -e "$journal/registry_existed" ] || return 1
    rm -rf "$journal"
    return $?
  fi
  [ -f "$journal/status" ] && [ ! -L "$journal/status" ] || return 1
  case "$(cat "$journal/status" 2>/dev/null || true)" in
    committed|preparing) rm -rf "$journal"; return $? ;;
    *) ;;
  esac
  [ -f "$journal/guests" ] && [ ! -L "$journal/guests" ] || return 1
  [ -f "$journal/registry_existed" ] && [ ! -L "$journal/registry_existed" ] || return 1
  existed="$(cat "$journal/registry_existed" 2>/dev/null || true)"
  case "$existed" in yes) [ -f "$journal/workspaces.tsv" ] && [ ! -L "$journal/workspaces.tsv" ] || return 1 ;; no) ;; *) return 1 ;; esac
  while IFS= read -r name || [ -n "$name" ]; do
    [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || return 1
    [ -z "${seen[$name]:-}" ] || return 1
    seen["$name"]=1; count=$((count + 1))
    state_dir="$(tnx_distro_state_dir "$name")" || return 1
    [ -d "$state_dir" ] && [ ! -L "$state_dir" ] || return 1
    [ -f "$journal/$name.profile" ] && [ ! -L "$journal/$name.profile" ] || return 1
  done < "$journal/guests"
  [ "$count" -gt 0 ] || return 1
  registry="$(tnx_workspace_registry_path)"
  while IFS= read -r name || [ -n "$name" ]; do
    state_dir="$(tnx_distro_state_dir "$name")"
    temp="$state_dir/.profile.rollback.$$"
    cp -p "$journal/$name.profile" "$temp" && mv -f "$temp" "$state_dir/profile" || { rm -f "$temp"; return 1; }
  done < "$journal/guests"
  if [ "$existed" = yes ]; then
    temp="${registry}.rollback.$$"
    cp -p "$journal/workspaces.tsv" "$temp" && mv -f "$temp" "$registry" || { rm -f "$temp"; return 1; }
  else
    rm -f "$registry" || return 1
  fi
  rm -rf "$journal"
}

tnx_manager_migration_recover_locked() {
  local lock_fd
  [ ! -L "$TERNUX_STATE_DIR/migrations" ] || { tnx_fail "Migration journal path must not be a symlink."; return 1; }
  mkdir -p "$TERNUX_STATE_DIR/migrations" || return 1
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "A guest start/stop or another migration is in progress; retry recovery after it finishes."; return 1; }
  tnx_manager_migration_recover || { exec {lock_fd}>&-; tnx_fail "Display migration recovery could not restore the journal."; return 1; }
  exec {lock_fd}>&-
  tnx_ok "Interrupted display migration journals recovered. Review 'tx manager displays --json'."
}

tnx_manager_migration_recover() {
  local root="$TERNUX_STATE_DIR/migrations" item
  [ -e "$root" ] || return 0
  [ -d "$root" ] && [ ! -L "$root" ] || return 1
  for item in "$root"/*; do
    { [ -e "$item" ] || [ -L "$item" ]; } || continue
    tnx_manager_migration_restore "$item" || return 1
  done
}

tnx_manager_migration_pending() {
  local item
  [ -d "$TERNUX_STATE_DIR/migrations" ] || return 1
  for item in "$TERNUX_STATE_DIR"/migrations/*; do
    [ -e "$item" ] || continue
    case "$(cat "$item/status" 2>/dev/null || true)" in committed) ;; *) return 0 ;; esac
  done
  return 1
}

tnx_manager_migration_apply() {
  local expected="$1" lock_fd journal registry name state_dir rc=0 current_lifecycle
  local -a names=()
  [[ "$expected" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_fail "Usage: tx manager migrate --apply sha256:PLAN_ID"; return 2; }
  tnx_has_cmd flock || { tnx_fail "Display migration needs flock; install util-linux."; return 69; }
  [ ! -L "$TERNUX_STATE_DIR/migrations" ] || { tnx_fail "Migration journal path must not be a symlink."; return 1; }
  mkdir -p "$TERNUX_STATE_DIR/migrations" || return 1
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "A guest start/stop or another migration is in progress; retry after it finishes."; return 1; }
  tnx_manager_migration_recover || { exec {lock_fd}>&-; tnx_fail "Interrupted migration recovery failed; no new migration was started."; return 1; }
  tnx_manager_load_guests || { rc=$?; exec {lock_fd}>&-; tnx_fail "Could not read installed guests (code $rc)."; return 1; }
  TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_manager_displays_json >/dev/null || { exec {lock_fd}>&-; tnx_fail "Could not compute the current migration plan."; return 1; }
  [ "sha256:$TNX_MANAGER_PLAN_ID" = "$expected" ] || { exec {lock_fd}>&-; tnx_fail "Migration plan is stale. Re-run 'tx manager displays --json' and review the new plan_id."; return 1; }
  [ "${#TNX_MANAGER_MOVE_NAMES[@]}" -gt 0 ] || { exec {lock_fd}>&-; tnx_fail "No saved display assignments need migration."; return 1; }
  [ "${#TNX_MANAGER_BLOCKED_NAMES[@]}" -eq 0 ] || { exec {lock_fd}>&-; tnx_fail "Migration is blocked for: ${TNX_MANAGER_BLOCKED_NAMES[*]}. Stop managed sessions and clear blockers before retrying."; return 1; }
  names=("${TNX_MANAGER_MOVE_NAMES[@]}")
  for name in "${names[@]}"; do
    current_lifecycle="$(tnx_workspace_registry_get "$name" lifecycle 2>/dev/null || true)"
    [ -z "$current_lifecycle" ] || [ "$current_lifecycle" = STOPPED ] || {
      exec {lock_fd}>&-
      tnx_fail "Guest '$name' registry lifecycle is '$current_lifecycle'; only STOPPED or unregistered guests can migrate."
      return 1
    }
  done
  journal="$TERNUX_STATE_DIR/migrations/applying-$(date -u '+%Y%m%dT%H%M%SZ')-$$"
  mkdir -m 700 "$journal" || { exec {lock_fd}>&-; return 1; }
  tnx_manager_journal_status "$journal" preparing || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  registry="$(tnx_workspace_registry_path)"
  if [ -f "$registry" ]; then
    cp -p "$registry" "$journal/workspaces.tsv" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
    printf yes > "$journal/registry_existed" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  else
    printf no > "$journal/registry_existed" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  fi
  printf '%s\n' "${names[@]}" > "$journal/guests" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  for name in "${names[@]}"; do
    state_dir="$(tnx_distro_state_dir "$name")"
    [ -f "$state_dir/profile" ] && cp -p "$state_dir/profile" "$journal/$name.profile" || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  done
  tnx_manager_journal_status "$journal" applying || { rm -rf "$journal"; exec {lock_fd}>&-; return 1; }
  sync
  for name in "${names[@]}"; do
    TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_distro_state_set "$name" display "${TNX_MANAGER_MOVE_TO[$name]}" &&
      TERNUX_DISPLAY_MIGRATION_LOCK_HELD=1 tnx_workspace_registry_update "$name" STOPPED "${TNX_MANAGER_MOVE_TO[$name]}" || { rc=1; break; }
  done
  if [ "$rc" -ne 0 ]; then
    if tnx_manager_migration_restore "$journal"; then
      tnx_fail "Migration failed; original profile and registry files were restored."
    else
      tnx_fail "Migration failed and rollback is incomplete. Journal retained at $journal; guest starts must remain blocked until recovery."
    fi
    exec {lock_fd}>&-
    return 1
  fi
  tnx_manager_journal_status "$journal" committed && sync || {
    exec {lock_fd}>&-
    tnx_fail "Assignments were written but commit marker failed. Journal retained for recovery."
    return 1
  }
  rm -rf "$journal"
  exec {lock_fd}>&-
  tnx_ok "Migrated ${#names[@]} stopped guest assignment(s). Review with 'tx manager displays --json'."
}
