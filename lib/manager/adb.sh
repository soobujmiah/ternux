# =============================================================================
# Ternux manager: ADB diagnostic (manager.adb)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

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
