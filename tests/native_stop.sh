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

# An identity-tracked process must actually be signalled, and the pidfile
# removed either way. Real process-group kill/wait timing is inherently
# fragile across sandboxes/CI (this repo's own distro_multi_guest.sh mocks
# tnx_cmd_stop entirely for the same reason), so this uses this test
# script's own PID (guaranteed alive, with a real, stable start identity)
# and mocks tnx_signal_process_group to confirm it's called with TERM and
# the right PID, without depending on real signal-delivery timing.
control_dir="$(_tnx_native_control_dir)"
mkdir -p "$control_dir"
stub_pid=$$
stub_start="$(tnx_process_start_identity "$stub_pid")"
printf '%s\n' "$stub_pid" > "$control_dir/native-xfce.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/native-xfce.pid.identity"
signal_calls="$TMP/signal-calls" mock_dead=0
tnx_signal_process_group() { printf '%s %s\n' "$1" "$2" >> "$signal_calls"; mock_dead=1; }
tnx_process_is_live() { [ "$mock_dead" -eq 0 ]; }
tnx_cmd_stop_impl native >/dev/null 2>&1
[ "$(cat "$signal_calls" 2>/dev/null)" = "TERM $stub_pid" ] ||
  fail "tx stop native did not signal the tracked native-desktop process with TERM" "$(cat "$signal_calls" 2>/dev/null)"
[ ! -e "$control_dir/native-xfce.pid" ] || fail "tx stop native left a stale pidfile behind" ""

# `tx stop --all` must include a running native session alongside guests,
# not just guests. Detect it (real liveness) before re-mocking to simulate
# a clean stop.
mock_dead=0
printf '%s\n' "$stub_pid" > "$control_dir/gui.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/gui.pid.identity"
_tnx_native_gui_running || fail "_tnx_native_gui_running did not detect the tracked gui.pid process" ""
: > "$signal_calls"
out="$(TERNUX_JSON=0 _tnx_stop_select all 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -qi "Stopped the Ternux Manager window" ||
  fail "tx stop --all did not stop the running native session" "$out"
[ "$(cat "$signal_calls" 2>/dev/null)" = "TERM $stub_pid" ] ||
  fail "tx stop --all did not signal the tracked native-desktop process with TERM" "$(cat "$signal_calls" 2>/dev/null)"

echo "tx stop native/--all manage the native (:0) desktop the same way guest desktops are managed"
