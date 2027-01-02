#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export TERNUX_STATE_DIR="$TMP/state"
export HOME="$TMP/home"
export TEST_SDCARD="$TMP/sdcard"
mkdir -p "$TERNUX_STATE_DIR" "$HOME" "$TEST_SDCARD/Models" "$TEST_SDCARD/Documents"

tnx_has_cmd() { return 1; }
tnx_help_storage() { echo "storage help"; }

realpath() {
  if [ "${1:-}" = "-e" ] && [ "${2:-}" = "/sdcard" ]; then
    [ "${TEST_SDCARD_UNAVAILABLE:-0}" = 0 ] || return 1
    printf '%s\n' "$TEST_SDCARD"
    return 0
  fi
  if [ "${1:-}" = "-e" ] && [ "${2:-}" = "--" ] && [[ "${3:-}" == /sdcard/* ]]; then
    command realpath -e -- "$TEST_SDCARD/${3#/sdcard/}"
    return $?
  fi
  command realpath "$@"
}

source "$ROOT/lib/core.sh"
source "$ROOT/lib/storage.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }
assert_mode() {
  local expected="$1" actual
  actual="$(_tnx_storage_policy_mode)" || fail "policy read failed"
  [ "$actual" = "$expected" ] || fail "expected mode $expected, got $actual"
}
assert_no_binds() {
  local -a args=()
  tnx_storage_guest_args args || fail "guest storage argument resolution failed"
  [ "${#args[@]}" -eq 0 ] || fail "expected no binds, got: ${args[*]}"
}
assert_bind() {
  local expected="$1" joined
  local -a args=()
  tnx_storage_guest_args args || fail "guest storage argument resolution failed"
  joined="${args[*]}"
  [[ "$joined" == *"$expected"* ]] || fail "expected bind $expected, got: $joined"
}

assert_mode none
assert_no_binds

tnx_cmd_storage allow-all >/dev/null
assert_mode full
assert_bind "$TEST_SDCARD:/sdcard"
[ "$(stat -c '%a' "$TERNUX_STATE_DIR/storage-policy")" = 600 ] || fail "policy file permissions are not 0600"
TEST_SDCARD_UNAVAILABLE=1
local_args=()
if tnx_storage_guest_args local_args; then fail "full mode accepted unavailable Android storage"; fi
[ "${#local_args[@]}" -eq 0 ] || fail "unavailable full mode created a storage bind"
TEST_SDCARD_UNAVAILABLE=0

tnx_cmd_storage deny-all >/dev/null
assert_mode none
assert_no_binds

tnx_cmd_storage grant /sdcard/Models >/dev/null
assert_mode scoped
assert_bind "$TEST_SDCARD/Models:/sdcard/Models"
local_args=()
tnx_storage_guest_args local_args || fail "scoped grant resolution failed"
[[ " ${local_args[*]} " != *"$TEST_SDCARD:/sdcard"* ]] || fail "scoped mode exposed the complete shared-storage root"

tnx_cmd_storage deny-all >/dev/null
assert_no_binds
[ -s "$TERNUX_STATE_DIR/storage-allowlist" ] || fail "deny-all deleted the saved explicit grant"
tnx_cmd_storage grant /sdcard/Models >/dev/null
assert_mode scoped
assert_bind "$TEST_SDCARD/Models:/sdcard/Models"
tnx_cmd_storage deny-all >/dev/null
assert_no_binds
tnx_cmd_storage scoped-only >/dev/null
assert_mode scoped
assert_bind "$TEST_SDCARD/Models:/sdcard/Models"

tnx_cmd_storage revoke /sdcard/Models >/dev/null
assert_no_binds

rm -f "$TERNUX_STATE_DIR/storage-policy"
printf '%s\t%s\n' "$TEST_SDCARD/Documents" "/sdcard/Documents" > "$TERNUX_STATE_DIR/storage-allowlist"
assert_mode scoped
assert_bind "$TEST_SDCARD/Documents:/sdcard/Documents"

rm -f "$TERNUX_STATE_DIR/storage-policy"
ln -s /dev/null "$TERNUX_STATE_DIR/storage-policy"
local_args=()
if tnx_storage_guest_args local_args; then fail "symlink policy was accepted"; fi
[ "${#local_args[@]}" -eq 0 ] || fail "symlink policy created a storage bind"
rm -f "$TERNUX_STATE_DIR/storage-policy"
printf 'permissive\n' > "$TERNUX_STATE_DIR/storage-policy"
chmod 0600 "$TERNUX_STATE_DIR/storage-policy"
local_args=()
if tnx_storage_guest_args local_args; then fail "unknown policy value was accepted"; fi
[ "${#local_args[@]}" -eq 0 ] || fail "malformed policy created a storage bind"

# allow-all must fail closed (without writing the full policy) when Android
# shared storage is unavailable even after the setup prompt, and must run
# that prompt when storage becomes available through it.
tnx_cmd_storage deny-all >/dev/null
assert_mode none
TEST_SDCARD_UNAVAILABLE=1
tnx_has_cmd() { [ "${1:-}" = termux-setup-storage ]; }
termux-setup-storage() { :; }
if tnx_cmd_storage allow-all >/dev/null 2>&1; then fail "allow-all accepted unavailable Android storage"; fi
assert_mode none
termux-setup-storage() { TEST_SDCARD_UNAVAILABLE=0; : > "$TMP/termux-setup-storage.marker"; }
tnx_cmd_storage allow-all >/dev/null
[ -e "$TMP/termux-setup-storage.marker" ] || fail "allow-all did not request Android storage permission"
assert_mode full
assert_bind "$TEST_SDCARD:/sdcard"

echo "PASS: storage defaults to deny-all, preserves explicit scoped grants, and fails closed"