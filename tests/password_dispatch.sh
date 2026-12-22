#!/usr/bin/env bash
# `tx password ...` only ever loaded lib/password.sh, never lib/auth.sh.
# lib/password.sh calls _tnx_auth_lock, _tnx_auth_guest_ready,
# _tnx_auth_prepare_guests, and _tnx_auth_password_within_limit, all of
# which are defined in lib/auth.sh -- so `tx password startup` failed with
# "_tnx_auth_lock: command not found" on a real device even though
# lib/password.sh itself was perfectly fine. `tx auth ...` never hit this
# because its own command maps straight to lib/auth.sh. Nothing in CI
# exercised the real bin/ternux dispatcher for the `password` command, so
# this shipped silently until a real run on a real device hit it.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() { printf 'not ok - %s\n' "$1" >&2; exit 1; }
pass() { printf 'ok - %s\n' "$1"; }

grep -Fq '_tnx_use "auth"' "$ROOT/bin/ternux" || fail "bin/ternux must load auth.sh for a command that depends on it"

_TNX_LIB_DIR="$ROOT/lib"
declare -A _TNX_LOADED
_tnx_use() {
  local lib="$1"
  [ -n "${_TNX_LOADED[$lib]:-}" ] && return 0
  local f="$_TNX_LIB_DIR/${lib}.sh"
  [ -f "$f" ] || return 1
  . "$f"
  _TNX_LOADED["$lib"]=1
}

# Reproduce the bug: loading only lib/password.sh leaves _tnx_auth_lock
# undefined.
( _tnx_use "password" && ! declare -F _tnx_auth_lock >/dev/null ) ||
  fail "test setup: _tnx_auth_lock should not be defined by lib/password.sh alone"

# Reproduce the fix: the dispatcher's `password` case arm loads auth.sh
# before lib_map is set to "password" and used.
_tnx_use "auth" 2>/dev/null
_tnx_use "password" 2>/dev/null
declare -F _tnx_auth_lock >/dev/null || fail "_tnx_auth_lock must be defined once the password command's dependencies are loaded"
declare -F _tnx_auth_guest_ready >/dev/null || fail "_tnx_auth_guest_ready must be defined once the password command's dependencies are loaded"
declare -F _tnx_auth_prepare_guests >/dev/null || fail "_tnx_auth_prepare_guests must be defined once the password command's dependencies are loaded"
declare -F _tnx_auth_password_within_limit >/dev/null || fail "_tnx_auth_password_within_limit must be defined once the password command's dependencies are loaded"
declare -F tnx_cmd_password >/dev/null || fail "lib/password.sh itself must still load correctly"

pass "tx password dispatch loads auth.sh so _tnx_auth_lock and friends resolve"
