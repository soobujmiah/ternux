# =============================================================================
# Ternux manager: configuration backup/restore (manager.backup)
#
# Copyright (c) 2026 Sobuj Miah (@soobujmiah)
# Licensed under the GNU General Public License v3.0 or later.
# =============================================================================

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
  "$callback" storage-policy file
  if [ -d "$TERNUX_STATE_DIR/profiles" ]; then
    while IFS= read -r name; do [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || continue; "$callback" "profiles/$name" file; done \
      < <(find "$TERNUX_STATE_DIR/profiles" -mindepth 1 -maxdepth 1 -type f -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
  if [ -d "$TERNUX_STATE_DIR/distros" ]; then
    while IFS= read -r name; do [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || continue; "$callback" "distros/$name/profile" file; done \
      < <(find "$TERNUX_STATE_DIR/distros" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
  if [ -d "$TERNUX_STATE_DIR/managed-guests" ]; then
    while IFS= read -r name; do [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || continue; "$callback" "managed-guests/$name" marker; done \
      < <(find "$TERNUX_STATE_DIR/managed-guests" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | LC_ALL=C sort)
  fi
}

_tnx_manager_backup_emit() {
  local path="$1" kind="$2" full="$TERNUX_STATE_DIR/$1" present=false size=0 sha=null hash
  if [ "$kind" = file ] && [ -f "$full" ] && [ ! -L "$full" ]; then
    present=true
    size="$(wc -c < "$full" 2>/dev/null || echo 0)"
    hash="$(sha256sum "$full" 2>/dev/null | awk '{print $1}')"
    [ -n "$hash" ] && sha="\"$hash\""
  elif [ "$kind" = marker ] && [ -e "$full" ] && [ ! -L "$full" ]; then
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
  done < <(find "$backup_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' 2>/dev/null | LC_ALL=C sort)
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
    latest_name="$(find "$backup_dir" -mindepth 1 -maxdepth 1 -type d ! -name '.*' -printf '%T@ %f\n' 2>/dev/null | LC_ALL=C sort -rn | head -n1 | cut -d' ' -f2-)"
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
  if [ "$kind" = file ] && [ -f "$src" ] && [ ! -L "$src" ]; then
    dest="$TNX_MANAGER_BACKUP_STAGING/$path"
    mkdir -p "$(dirname "$dest")" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    cp -p "$src" "$dest" || { TNX_MANAGER_BACKUP_COPY_FAILED=1; return 1; }
    hash="$(sha256sum "$src" 2>/dev/null | awk '{print $1}')"
    printf '%s\t%s\t%s\n' "$path" "$kind" "$hash" >> "$TNX_MANAGER_BACKUP_STAGING/manifest"
  elif [ "$kind" = marker ] && [ -e "$src" ] && [ ! -L "$src" ]; then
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
  # A cancelled or killed run leaves its staging directory behind. This process
  # holds the lock, so none of them is in use.
  find "$backup_root" -mindepth 1 -maxdepth 1 -type d -name '.staging-*' -exec rm -rf -- {} + 2>/dev/null || true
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

tnx_manager_backup_restore_pending() {
  local backup_root="$TERNUX_STATE_DIR/config-backups"
  [ -d "$backup_root" ] && [ ! -L "$backup_root" ] || return 1
  compgen -G "$backup_root/.restoring-*" >/dev/null 2>&1
}

tnx_manager_backup_recover_pending() {
  local quiet="${1:-0}" helper="$(dirname "${BASH_SOURCE[0]}")/backup_restore.py" result
  tnx_has_cmd python3 || { tnx_fail "Python 3 is required to recover an interrupted secure backup restore."; return 69; }
  [ -f "$helper" ] && [ ! -L "$helper" ] || { tnx_fail "Secure backup restore helper is unavailable."; return 69; }
  result="$(python3 "$helper" "$TERNUX_STATE_DIR" --recover-only 2>&1)" || { tnx_fail "$result"; return 1; }
  if [ "$quiet" != 1 ]; then
    if [ "${TERNUX_JSON:-0}" = 1 ]; then printf '%s\n' "$result"; else tnx_ok "Interrupted backup restore journals recovered."; fi
  fi
}

tnx_manager_backup_restore() {
  local expected="${1:-}" helper="$(dirname "${BASH_SOURCE[0]}")/backup_restore.py" result
  [[ "$expected" =~ ^sha256:[a-f0-9]{64}$ ]] || { tnx_fail "Usage: tx manager backup restore --apply sha256:MANIFEST_HASH"; return 2; }
  tnx_has_cmd python3 || { tnx_fail "Python 3 is required for secure backup restore."; return 69; }
  [ -f "$helper" ] && [ ! -L "$helper" ] || { tnx_fail "Secure backup restore helper is unavailable."; return 69; }
  result="$(python3 "$helper" "$TERNUX_STATE_DIR" "$expected" 2>&1)" || { tnx_fail "$result"; return 1; }
  if [ "${TERNUX_JSON:-0}" = 1 ]; then
    printf '%s\n' "$result"
  else
    tnx_ok "Restored configuration from the selected backup."
    local skipped
    skipped="$(printf '%s' "$result" | python3 -c 'import json,sys; print(" ".join(json.load(sys.stdin).get("skipped_items", [])))')" || return 1
    [ -z "$skipped" ] || tnx_info "Skipped (guest no longer installed): $skipped"
  fi
}

# ---------------------------------------------------------------------------
# manager.backup remove (mutation). Permanently deletes one backup archive
# by its exact ID (the directory name under config-backups/, the same
# identifier `tx manager backup --json`'s `backups[].id` reports -- this is
# NOT the manifest hash `restore --apply` takes). Does not touch any other
# backup or any guest's live configuration; it only ever removes the one
# named archive directory, under the same flock discipline `backup create`
# already uses so a concurrent create/restore can't race it.
# ---------------------------------------------------------------------------
tnx_manager_backup_remove() {
  local id="$1" backup_root="$TERNUX_STATE_DIR/config-backups" target lock_fd
  [[ "$id" =~ ^[0-9]{8}T[0-9]{6}Z-[0-9]+$ ]] || {
    tnx_fail "Usage: tx manager backup remove BACKUP_ID (an id from 'tx manager backup --json')"
    return 2
  }
  [ ! -L "$backup_root" ] && [ -d "$backup_root" ] || {
    tnx_fail "Unsafe or missing backup directory; inspect $backup_root."
    return 1
  }
  target="$backup_root/$id"
  [ ! -L "$target" ] && [ -d "$target" ] || { tnx_fail "No such backup: '$id'."; return 1; }
  exec {lock_fd}<"$TERNUX_STATE_DIR" || return 1
  flock -xn "$lock_fd" || { exec {lock_fd}>&-; tnx_fail "Another manager operation is in progress; retry after it finishes."; return 1; }
  rm -rf -- "$target" || { exec {lock_fd}>&-; tnx_fail "Could not remove backup '$id'."; return 1; }
  exec {lock_fd}>&-
  if [ "${TERNUX_JSON:-0}" = 1 ]; then tnx_json_object "manager.backup.remove" "ok" "backup_id" "$id"
  else tnx_ok "Removed backup '$id'."; fi
}
