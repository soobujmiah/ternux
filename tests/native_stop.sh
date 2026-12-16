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

# `tx stop --json native` must emit a JSON result, not silent failure (the
# underlying tnx_ok/tnx_info helpers suppress output and return nonzero
# under TERNUX_JSON=1, so tnx_cmd_gui_stop must report through JSON itself).
rm -f "$control_dir"/*.pid "$control_dir"/*.pid.identity
mock_dead=0
out="$(TERNUX_JSON=1 tnx_cmd_stop_impl native 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["command"] == "gui.stop" and d["status"] == "ok", d
assert d["gui_stopped"] is False and d["native_virgl"] == "not_running", d
' 2>/dev/null || fail "tx stop --json native did not emit a valid JSON result" "$out"

# A running guest must protect a shared VirGL server from being killed by
# `tx stop native` -- the guest launcher binds the same $PREFIX/tmp/.virgl_test
# socket with no reference count of its own, so killing it here would break
# that guest even though only the native session was asked to stop.
printf '%s\n' "$stub_pid" > "$control_dir/native-virgl.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/native-virgl.pid.identity"
guest_session="$(tnx_distro_session_dir debian)"
mkdir -p "$guest_session"
printf 'READY\n' > "$guest_session/desktop.state"
printf '%s\n' "$stub_pid" > "$guest_session/desktop.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$guest_session/desktop.pid.identity"
printf 'debian\n' > "$guest_session/distro"
: > "$signal_calls"
out="$(TERNUX_JSON=1 tnx_cmd_gui_stop 2>&1)"
printf '%s' "$out" | grep -q '"native_virgl":"skipped_shared_with_guest"' ||
  fail "tx stop native did not skip the VirGL server while a guest is running" "$out"
[ ! -s "$signal_calls" ] ||
  fail "tx stop native signalled the shared VirGL server despite a running guest" "$(cat "$signal_calls")"
[ ! -e "$control_dir/native-virgl.pid" ] || fail "VirGL pidfile tracking was not cleared after the skip" ""

# A process with no (or a stale) tracked pidfile -- e.g. a termux-x11 left
# over from a ternux version before pidfile tracking existed -- must still
# be found and stopped by pattern, not silently reported as "not running."
# Re-source to restore the real tnx_signal_process_group/tnx_process_is_live
# (overridden by mocks above); this exercises the real kill path.
. "$ROOT/lib/desktop.sh"
rm -f "$control_dir"/*.pid "$control_dir"/*.pid.identity
# argv[0] renaming (exec -a) doesn't survive this host's busybox-style
# coreutils (sleep dispatches on argv[0] and rejects an unrecognized name),
# so this matches on a distinctive argument instead -- pgrep -f matches the
# full command line either way, which is exactly what the production
# patterns (xfwm4, termux-x11 ... -tag ternux-gui, etc.) rely on too.
setsid sleep 54321 &
fallback_pid=$!
disown "$fallback_pid" 2>/dev/null || true
waited=0
while [ "$waited" -lt 30 ] && ! pgrep -f 'sleep 54321' >/dev/null 2>&1; do sleep 0.1; waited=$((waited + 1)); done
pgrep -f 'sleep 54321' >/dev/null 2>&1 || fail "could not start the untracked-process test fixture" ""
out="$(TERNUX_JSON=0 _tnx_native_stop_fallback 'sleep 54321' 'test fixture' 0 2>&1)"; rc=$?
if [ "$rc" -ne 0 ] || pgrep -f 'sleep 54321' >/dev/null 2>&1; then
  kill -9 "$fallback_pid" 2>/dev/null || true
  fail "_tnx_native_stop_fallback did not stop an untracked matching process" "$out"
fi

echo "tx stop native/--all manage the native (:0) desktop the same way guest desktops are managed"
