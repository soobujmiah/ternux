#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" TERNUX_STATE_DIR="$TMP/state" PREFIX="$TMP/prefix"
mkdir -p "$HOME" "$TERNUX_STATE_DIR" "$PREFIX"
LOG="$TMP/proot-args"
: > "$LOG"

. "$ROOT/lib/core.sh"
. "$ROOT/lib/distro.sh"

tnx_distro() { printf 'debian\n'; }
tnx_proot_container_installed() { return 0; }
storage_calls=0
tnx_storage_guest_args() {
  local -n args="$1"
  storage_calls=$((storage_calls + 1))
  args+=(--bind "$TMP/sdcard:/sdcard")
}
proot-distro() { printf '<%s>\n' "$@" > "$LOG"; }

# The public exec option must reach the shared guest-login path and suppress
# both the canonical shared-storage mount and scoped storage grants.
tnx_cmd_distro exec debian --no-shared-storage -- printf bridge-safe
[ "$storage_calls" -eq 0 ]
! grep -Fq 'sdcard' "$LOG"
grep -Fqx '<debian>' "$LOG"
grep -Fqx '<printf>' "$LOG"
grep -Fqx '<bridge-safe>' "$LOG"

# Existing commands retain their previous default storage behavior.
tnx_cmd_distro exec debian -- printf legacy-default
[ "$storage_calls" -eq 1 ]
grep -Fq 'sdcard:/sdcard' "$LOG"

# The flag is exec-only, must precede the command delimiter, and rejects
# malformed/duplicate option placement rather than passing it to the guest.
if tnx_cmd_distro exec debian --no-shared-storage --no-shared-storage -- true >/dev/null 2>&1; then
  echo "FAIL: duplicate no-shared-storage option accepted" >&2
  exit 1
fi
if tnx_cmd_distro exec debian --no-shared-storage >/dev/null 2>&1; then
  echo "FAIL: missing guest command accepted" >&2
  exit 1
fi
if tnx_cmd_distro shell debian --no-shared-storage -- true >/dev/null 2>&1; then
  echo "FAIL: exec-only option accepted by shell command" >&2
  exit 1
fi

# The manager's human-readable capability registry exposes an exact,
# machine-detectable feature identifier for clients such as Termux Bridge.
. "$ROOT/lib/manager.sh"
capabilities="$(tnx_manager_capabilities)"
grep -Fq 'feature.guest_execution.no_shared_storage' <<< "$capabilities"
capabilities_json="$(TERNUX_JSON=1 tnx_manager_capabilities)"
grep -Fq '"features":["feature.guest_execution.no_shared_storage"]' <<< "$capabilities_json"

echo "PASS: guest exec can explicitly deny all shared-storage binds; legacy default is unchanged"
