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

# Writes the result for ($record_file, $request_digest) and prunes records
# older than 24h or beyond a 256-record cap (smaller than Control Center's
# own 512-record/30-day job retention since this only ever covers three fast
# guest-lifecycle operations, not a general job history). Caller must already
# hold the exclusive lock of this key. Its own lock file goes the same way a
# day later, long after any caller that could still be waiting for it.
_tnx_manager_idempotency_write_record_locked() {
  local dir="$1" record_file="$2" request_digest="$3" result="$4"
  local temp now cutoff path mtime
  local -a records=()
  temp="$dir/.record.$$.$RANDOM.tmp"
  { printf '%s\n' "$request_digest"; printf '%s' "$result"; } > "$temp" || { rm -f "$temp"; return 1; }
  mv -f "$temp" "$record_file" || { rm -f "$temp"; return 1; }
  now="$(date -u +%s)"
  cutoff=$((now - 86400))
  while IFS= read -r -d '' path; do
    mtime="$(stat -c %Y "$path" 2>/dev/null || echo 0)"
    [ "$mtime" -lt "$cutoff" ] && rm -f "$path"
  done < <(find "$dir" -maxdepth 1 \( -name '*.record' -o -name '*.lock' \) -print0 2>/dev/null)
  mapfile -d '' -t records < <(find "$dir" -maxdepth 1 -name '*.record' -printf '%T@ %p\0' 2>/dev/null | sort -zn)
  while [ "${#records[@]}" -gt 256 ]; do
    path="${records[0]#* }"
    rm -f "$path"
    records=("${records[@]:1}")
  done
  return 0
}

# Core primitive any mutation can use for optional replay-safety. Runs "$@"
# as-is when no idempotency key was supplied (TNX_MANAGER_IDEMPOTENCY_KEY
# empty, the default, so every existing caller is unaffected). "$@" must
# perform its own staleness/validation check (if any) immediately before its
# side effect -- this primitive only manages the idempotency cache itself,
# never an operation's own preconditions.
#
# When a key is supplied, that key's exclusive lock is held across the
# *entire* lookup, "$@" execution and record sequence for a miss, not
# released and reacquired between steps: a concurrent request sharing the
# same key would otherwise be able to also observe a miss and run the real
# operation a second time before either call finishes recording its result.
# A replay match is checked, and returned, *before* "$@" ever runs: a
# successful mutation can change the exact state its own staleness check
# re-validates (e.g. a guest's running state, or a migration's remaining
# move set), so calling "$@" again on a replay -- even just to let it
# re-validate and fail -- would reject a legitimate retry instead of ever
# reaching the cached result. Only a successful run is persisted, so a
# failed attempt stays retryable rather than being cached as a permanent
# failure.
_tnx_manager_idempotent_call() {
  local operation="$1" digest_seed="$2"; shift 2
  [ "${1:-}" = "--" ] && shift
  if [ -z "$TNX_MANAGER_IDEMPOTENCY_KEY" ]; then
    "$@"
    return $?
  fi
  local dir lock_fd record_file digest stored_digest="" stored_result="" rc output
  dir="$(_tnx_manager_idempotency_dir)"
  mkdir -m 700 -p "$dir" || return 1
  [ ! -L "$dir" ] || return 1
  digest="$(printf '%s\n%s' "$operation" "$digest_seed" | sha256sum | awk '{print $1}')"
  record_file="$dir/$(printf '%s\0%s' "$operation" "$TNX_MANAGER_IDEMPOTENCY_KEY" | sha256sum | awk '{print $1}').record"
  # One lock per key: an install can hold its own for an hour, and no other
  # operation should have to wait for that.
  [ ! -L "$record_file.lock" ] && exec {lock_fd}>"$record_file.lock" || return 1
  flock -x "$lock_fd" || { exec {lock_fd}>&-; return 1; }
  if [ -f "$record_file" ] && [ ! -L "$record_file" ]; then
    IFS= read -r stored_digest < "$record_file"
    stored_result="$(tail -n +2 "$record_file")"
  fi
  if [ -n "$stored_digest" ]; then
    exec {lock_fd}>&-
    if [ "$stored_digest" = "$digest" ]; then
      printf '%s\n' "$stored_result"
      return 0
    fi
    tnx_manager_error "IDEMPOTENCY_CONFLICT" "An idempotency key was reused with a different request."
    return 2
  fi
  output="$("$@")"
  rc=$?
  if [ "$rc" -eq 0 ] && ! _tnx_manager_idempotency_write_record_locked "$dir" "$record_file" "$digest" "$output"; then
    # The operation itself already succeeded (its side effect happened), but
    # its result could not be saved for replay -- reporting plain success
    # here would silently defeat the caller's reason for supplying a key at
    # all (a crash before seeing this response, followed by a retry, would
    # run the operation again). Fail closed with a distinct code instead of
    # printing the successful output, so the caller knows to check actual
    # state directly rather than trust a replay that can't be honored.
    exec {lock_fd}>&-
    tnx_manager_error "IDEMPOTENCY_RECORD_FAILED" "The operation completed but its result could not be saved for replay; check state directly before retrying."
    return 1
  fi
  exec {lock_fd}>&-
  printf '%s\n' "$output"
  return "$rc"
}

# Guest-lifecycle wrapper: name+plan form the digest seed, and the plan
# check runs as part of the command passed to the core primitive (so it is
# only ever evaluated on a cache miss, inside the held lock, immediately
# before the real start/stop/restart -- never on a replay).
_tnx_manager_guest_idempotent_checked() {
  local name="$1" plan="$2"; shift 2
  _tnx_manager_guest_plan_check "$name" "$plan" || {
    tnx_manager_error "PLAN_STALE" "Guest plan is stale; re-run 'tx manager guests --json' for the current plan_id."
    return 1
  }
  "$@"
}
_tnx_manager_guest_idempotent_run() {
  local operation="$1" name="$2" plan="$3"; shift 3
  _tnx_manager_idempotent_call "$operation" "$(printf '%s\n%s' "$name" "$plan")" -- \
    _tnx_manager_guest_idempotent_checked "$name" "$plan" "$@"
}
