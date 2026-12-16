#!/usr/bin/env bash
# Dependency-check and usage-validation coverage for `tx gui` (GUI-001).
# Actual GTK window rendering on the reserved native display (ADR-0005)
# needs a real Termux:X11 companion app and is evidenced on-device, not
# here -- this only exercises the shell-level guard clauses, matching how
# the rest of this suite treats X11/GUI rendering as real-device evidence.
set -uo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export TERNUX_STATE_DIR="$TMP/state" HOME="$TMP/home"
mkdir -p "$HOME" "$TERNUX_STATE_DIR"
. "$ROOT/lib/manager.sh"

fail() { echo "FAIL: $1" >&2; printf '%s\n' "$2" >&2; exit 1; }

if _TNX_LIB_DIR="$ROOT/lib" tnx_cmd_gui extra-arg >/dev/null 2>&1; then
  echo "FAIL: tx gui must reject extra arguments" >&2
  exit 1
fi

mkdir -p "$TMP/empty-lib"
out="$(_TNX_LIB_DIR="$TMP/empty-lib" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "Native GUI is missing" ||
  fail "missing-script case did not fail cleanly with the expected message" "$out"

mkdir -p "$TMP/bin-no-python"
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-python" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "needs Python 3" ||
  fail "missing-python3 case did not fail cleanly with the expected message" "$out"

mkdir -p "$TMP/bin-no-gtk"
cat > "$TMP/bin-no-gtk/python3" <<'EOF'
#!/bin/sh
exit 1
EOF
chmod +x "$TMP/bin-no-gtk/python3"
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-gtk" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "GTK3 Python bindings" ||
  fail "missing-GTK-bindings case did not fail cleanly with the expected message" "$out"

mkdir -p "$TMP/bin-no-x11"
cat > "$TMP/bin-no-x11/python3" <<'EOF'
#!/bin/sh
exit 0
EOF
chmod +x "$TMP/bin-no-x11/python3"
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-x11" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "Termux:X11 client" ||
  fail "missing-termux-x11 case did not fail cleanly with the expected message" "$out"

mkdir -p "$TMP/bin-no-xfce"
for stub in python3 termux-x11; do
  cat > "$TMP/bin-no-xfce/$stub" <<'EOF'
#!/bin/sh
exit 0
EOF
  chmod +x "$TMP/bin-no-xfce/$stub"
done
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-xfce" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "native XFCE session" ||
  fail "missing-startxfce4 case did not fail cleanly with the expected message" "$out"

mkdir -p "$TMP/bin-no-terminal"
for stub in python3 termux-x11 startxfce4; do
  cat > "$TMP/bin-no-terminal/$stub" <<'EOF'
#!/bin/sh
exit 0
EOF
  chmod +x "$TMP/bin-no-terminal/$stub"
done
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-terminal" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "needs a terminal app" ||
  fail "missing-xterm case did not fail cleanly with the expected message" "$out"

python3 -c "import ast; ast.parse(open('$ROOT/lib/ternux-gui.py').read())" ||
  fail "lib/ternux-gui.py failed to parse as valid Python" ""

# `tx gui stop` with nothing tracked must report cleanly, not error.
out="$(_TNX_LIB_DIR="$ROOT/lib" tnx_cmd_gui stop 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q "was not running" ||
  fail "tx gui stop with nothing tracked did not report cleanly" "$out"

# A real, identity-tracked background process must actually be stopped, and
# a stale pidfile pointing at a dead/mismatched PID must be left alone (not
# used to signal some unrelated, reused PID).
control_dir="$(_tnx_manager_control_dir)"
mkdir -p "$control_dir"
setsid sleep 60 & stub_pid=$!
disown "$stub_pid" 2>/dev/null || true
stub_start="$(tnx_process_start_identity "$stub_pid")"
printf '%s\n' "$stub_pid" > "$control_dir/gui.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/gui.pid.identity"
tnx_cmd_gui_stop >/dev/null 2>&1
if tnx_process_is_live "$stub_pid"; then
  kill -9 "$stub_pid" 2>/dev/null || true
  fail "tx gui stop did not actually stop the tracked GUI process" ""
fi
[ ! -e "$control_dir/gui.pid" ] || fail "tx gui stop left a stale pidfile behind" ""

echo "tx gui dependency checks (script, Python 3, GTK3 bindings, Termux:X11 client, native XFCE session, terminal app) and usage validation passed"
echo "tx gui stop stops a real tracked process and reports cleanly when nothing is running"
