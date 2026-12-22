# =============================================================================
# Ternux manager: optional mutation idempotency (MANAGER-013)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

# ---------------------------------------------------------------------------
# A caller that wants replay-safety on a mutating manager operation supplies
# its own idempotency key (format mirrors lib/control_center.py's existing
# IDEMPOTENCY_KEY regex for its HTTP job layer, so both halves of the same
# contract agree on what a valid key looks like). Replaying the same key with
# the same canonical request returns the first call's stored result instead
# of running the operation again; reusing the key with a different request
# is a stable IDEMPOTENCY_CONFLICT. This store only ever holds a handful of
# small, short-lived records for fast synchronous operations -- it is not a
# general job queue or history.
# ---------------------------------------------------------------------------

_tnx_manager_idempotency_key_valid() {
  [[ "${1:-}" =~ ^[A-Za-z0-9._:-]{16,128}$ ]]
}

_tnx_manager_idempotency_dir() {
  printf '%s\n' "${TERNUX_STATE_DIR:?}/manager-idempotency"
}

# Looks up the record for ($operation, $key). Echoes the stored result and
# returns 0 on an exact $request_digest match (replay); returns 2 on a key
# match with a different $request_digest (conflict, echoes nothing); returns
# 1 if no record exists yet (echoes nothing).
_tnx_manager_idempotency_lookup() {
  local operation="$1" key="$2" request_digest="$3" dir lock_fd record_file
  local stored_digest="" stored_result=""
  dir="$(_tnx_manager_idempotency_dir)"
  mkdir -m 700 -p "$dir" || return 1
  [ ! -L "$dir" ] || return 1
  record_file="$dir/$(printf '%s\0%s' "$operation" "$key" | sha256sum | awk '{print $1}').record"
  exec {lock_fd}<"$dir" || return 1
  flock -x "$lock_fd" || { exec {lock_fd}>&-; return 1; }
  if [ -f "$record_file" ] && [ ! -L "$record_file" ]; then
    IFS= read -r stored_digest < "$record_file"
    stored_result="$(tail -n +2 "$record_file")"
  fi
  exec {lock_fd}>&-
  [ -n "$stored_digest" ] || return 1
  if [ "$stored_digest" = "$request_digest" ]; then
    printf '%s' "$stored_result"
    return 0
  fi
  return 2
}

# Persists the result for ($operation, $key, $request_digest) and prunes
# records older than 24h or beyond a 256-record cap (smaller than Control
# Center's own 512-record/30-day job retention since this only ever covers
# three fast guest-lifecycle operations, not a general job history).
_tnx_manager_idempotency_record() {
  local operation="$1" key="$2" request_digest="$3" result="$4"
  local dir lock_fd record_file temp now cutoff path mtime
  local -a records=()
  dir="$(_tnx_manager_idempotency_dir)"
  mkdir -m 700 -p "$dir" || return 1
  [ ! -L "$dir" ] || return 1
  record_file="$dir/$(printf '%s\0%s' "$operation" "$key" | sha256sum | awk '{print $1}').record"
  temp="$dir/.record.$$.$RANDOM.tmp"
  { printf '%s\n' "$request_digest"; printf '%s' "$result"; } > "$temp" || { rm -f "$temp"; return 1; }
  exec {lock_fd}<"$dir" || { rm -f "$temp"; return 1; }
  flock -x "$lock_fd" || { exec {lock_fd}>&-; rm -f "$temp"; return 1; }
  mv -f "$temp" "$record_file" || { exec {lock_fd}>&-; rm -f "$temp"; return 1; }
  now="$(date -u +%s)"
  cutoff=$((now - 86400))
  while IFS= read -r -d '' path; do
    mtime="$(stat -c %Y "$path" 2>/dev/null || echo 0)"
    [ "$mtime" -lt "$cutoff" ] && rm -f "$path"
  done < <(find "$dir" -maxdepth 1 -name '*.record' -print0 2>/dev/null)
  mapfile -d '' -t records < <(find "$dir" -maxdepth 1 -name '*.record' -printf '%T@ %p\0' 2>/dev/null | sort -zn)
  while [ "${#records[@]}" -gt 256 ]; do
    path="${records[0]#* }"
    rm -f "$path"
    records=("${records[@]:1}")
  done
  exec {lock_fd}>&-
}

# Shared wrapper for the three guest lifecycle operations: runs "$@" as-is
# when no idempotency key was supplied (TNX_MANAGER_IDEMPOTENCY_KEY empty,
# the default, so every existing caller is unaffected). Otherwise looks up
# ($operation, key, request) first -- a replay match returns the stored
# result without running "$@" again, a conflict fails closed -- and only
# persists a *successful* run (a failed attempt is left retryable rather
# than cached as a permanent failure).
_tnx_manager_guest_idempotent_run() {
  local operation="$1" name="$2" plan="$3"; shift 3
  if [ -z "$TNX_MANAGER_IDEMPOTENCY_KEY" ]; then
    "$@"
    return $?
  fi
  local digest cached rc output
  digest="$(printf '%s\n%s\n%s' "$operation" "$name" "$plan" | sha256sum | awk '{print $1}')"
  cached="$(_tnx_manager_idempotency_lookup "$operation" "$TNX_MANAGER_IDEMPOTENCY_KEY" "$digest")"
  rc=$?
  if [ "$rc" -eq 0 ]; then
    printf '%s\n' "$cached"
    return 0
  elif [ "$rc" -eq 2 ]; then
    tnx_manager_error "IDEMPOTENCY_CONFLICT" "An idempotency key was reused with a different guest or plan."
    return 2
  fi
  output="$("$@")"
  rc=$?
  printf '%s\n' "$output"
  [ "$rc" -eq 0 ] && _tnx_manager_idempotency_record "$operation" "$TNX_MANAGER_IDEMPOTENCY_KEY" "$digest" "$output"
  return "$rc"
}
