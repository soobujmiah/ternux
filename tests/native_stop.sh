#!/usr/bin/env bash
# `tx stop native`/`tx stop --all` must manage the native (:0) desktop the
# same way they already manage guest desktops (:1-:4) -- lib/desktop.sh
# alone must support this without depending on lib/manager.sh.
set -uo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export TERNUX_STATE_DIR="$TMP/state" HOME="$TMP/home" PREFIX="$TMP/prefix"
mkdir -p "$HOME" "$TERNUX_STATE_DIR" "$PREFIX"
. "$ROOT/lib/desktop.sh"

fail() { echo "FAIL: $1" >&2; printf '%s\n' "${2:-}" >&2; exit 1; }

declare -F tnx_cmd_gui_stop >/dev/null 2>&1 ||
  fail "tnx_cmd_gui_stop must be defined by lib/desktop.sh alone (no lib/manager.sh sourced)" ""

# Nothing tracked: must report cleanly, not error.
out="$(tnx_cmd_stop_impl native 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q "was not running" ||
  fail "tx stop native with nothing tracked did not report cleanly" "$out"

# A real, identity-tracked background process must actually be stopped.
control_dir="$(_tnx_native_control_dir)"
mkdir -p "$control_dir"
setsid sleep 60 & stub_pid=$!
disown "$stub_pid" 2>/dev/null || true
stub_start="$(tnx_process_start_identity "$stub_pid")"
printf '%s\n' "$stub_pid" > "$control_dir/native-xfce.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/native-xfce.pid.identity"
tnx_cmd_stop_impl native >/dev/null 2>&1
if tnx_process_is_live "$stub_pid"; then
  kill -9 "$stub_pid" 2>/dev/null || true
  fail "tx stop native did not actually stop the tracked native-desktop process" ""
fi
[ ! -e "$control_dir/native-xfce.pid" ] || fail "tx stop native left a stale pidfile behind" ""

# `tx stop --all` must include a running native session alongside guests,
# not just guests.
setsid sleep 60 & stub_pid=$!
disown "$stub_pid" 2>/dev/null || true
stub_start="$(tnx_process_start_identity "$stub_pid")"
printf '%s\n' "$stub_pid" > "$control_dir/gui.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/gui.pid.identity"
_tnx_native_gui_running || fail "_tnx_native_gui_running did not detect the tracked gui.pid process" ""
out="$(TERNUX_JSON=0 _tnx_stop_select all 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -qi "Stopped the Ternux Manager window" ||
  fail "tx stop --all did not stop the running native session" "$out"
if tnx_process_is_live "$stub_pid"; then
  kill -9 "$stub_pid" 2>/dev/null || true
  fail "tx stop --all left the tracked native-desktop process running" ""
fi

echo "tx stop native/--all manage the native (:0) desktop the same way guest desktops are managed"
