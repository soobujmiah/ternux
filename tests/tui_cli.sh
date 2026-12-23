#!/usr/bin/env bash
# Dependency-check, usage-validation and contract coverage for `tx tui`.
# Actual curses rendering is exercised through a real PTY below -- unlike
# the X11 clients, a terminal UI can be driven headlessly here, so this
# suite does verify that it draws and exits rather than deferring all of
# it to on-device evidence.
set -uo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export TERNUX_STATE_DIR="$TMP/state" HOME="$TMP/home" PREFIX="$TMP/prefix"
mkdir -p "$HOME" "$TERNUX_STATE_DIR" "$PREFIX"
. "$ROOT/lib/manager.sh"
. "$ROOT/lib/help.sh"

fail() { echo "FAIL: $1" >&2; printf '%s\n' "${2:-}" >&2; exit 1; }

declare -F tnx_cmd_tui >/dev/null 2>&1 || fail "tnx_cmd_tui is missing"
declare -F tnx_help_tui >/dev/null 2>&1 || fail "tnx_help_tui is missing; tx tui -h must have help text"

if _TNX_LIB_DIR="$ROOT/lib" tnx_cmd_tui extra-arg >/dev/null 2>&1; then
  fail "tx tui must reject extra arguments"
fi

mkdir -p "$TMP/empty-lib"
out="$(_TNX_LIB_DIR="$TMP/empty-lib" tnx_cmd_tui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "Terminal UI is missing" ||
  fail "missing-script case did not fail cleanly" "$out"

mkdir -p "$TMP/bin-no-python"
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-python" tnx_cmd_tui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "needs Python 3" ||
  fail "missing-python3 case did not fail cleanly" "$out"

mkdir -p "$TMP/bin-no-curses"
cat > "$TMP/bin-no-curses/python3" <<'EOF'
#!/bin/sh
exit 1
EOF
chmod +x "$TMP/bin-no-curses/python3"
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-curses" tnx_cmd_tui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "curses module" ||
  fail "missing-curses case did not fail cleanly" "$out"

python3 -c "import ast; ast.parse(open('$ROOT/lib/ternux-tui.py').read())" ||
  fail "lib/ternux-tui.py failed to parse as valid Python" ""

# Capture first: `grep -q` closes the pipe on its first match, which under
# `set -o pipefail` makes the whole pipeline report the writer's SIGPIPE.
help_text="$(tnx_help 2>&1)"
printf '%s' "$help_text" | grep -qE "^  tui " ||
  fail "tx -h's command tree does not list 'tui'" ""

# The terminal client must reach guest state only through the same typed
# manager operations every other client uses -- never proot-distro, the
# state directory or a desktop launcher directly. This is the property
# that keeps CLI/TUI/GTK/web honest about sharing one management API.
python3 - "$ROOT/lib/ternux-tui.py" <<'PY'
import re
import sys

source = open(sys.argv[1]).read()
forbidden = ("proot-distro", "TERNUX_STATE_DIR", "startxfce4", "termux-x11")
found = [name for name in forbidden if name in source]
if found:
    print(f"FAIL: the terminal UI reaches past the manager API: {', '.join(found)}")
    sys.exit(1)
# Every command runs through the runner the other clients use as well.
if "subprocess" in source or "os.system" in source or "manager_actions.run(" not in source:
    print("FAIL: the terminal UI starts commands by itself")
    sys.exit(1)
PY
[ $? -eq 0 ] || fail "the terminal UI bypasses the manager API" ""

# The wordmark must stay byte-identical to the installer's own
# (lib/ui.sh's _tnx_frame_paint_logo), so the two brand marks cannot drift.
python3 - "$ROOT/lib/ui.sh" "$ROOT/lib/ternux-tui.py" <<'PY'
import re
import sys

shell = open(sys.argv[1]).read()
block = re.search(r"_tnx_frame_paint_logo\(\)\s*\{.*?local -a logo=\((.*?)\n\s*\)", shell, re.S)
if not block:
    print("FAIL: could not find the installer wordmark in lib/ui.sh")
    sys.exit(1)
shell_rows = re.findall(r"^\s*'(.*)'\s*$", block.group(1), re.M)

tui = open(sys.argv[2]).read()
tui_block = re.search(r"WORDMARK = \((.*?)\n\)", tui, re.S)
if not tui_block:
    print("FAIL: could not find WORDMARK in lib/ternux-tui.py")
    sys.exit(1)
tui_rows = [
    row.encode().decode("unicode_escape")
    for row in re.findall(r"^\s*'(.*)',\s*$", tui_block.group(1), re.M)
]

if shell_rows != tui_rows:
    print("FAIL: the terminal UI wordmark has drifted from the installer's")
    for a, b in zip(shell_rows, tui_rows):
        if a != b:
            print(f"  installer: {a!r}")
            print(f"  tui:       {b!r}")
    sys.exit(1)
PY
[ $? -eq 0 ] || fail "the tx tui wordmark drifted from the installer wordmark in lib/ui.sh" ""

# Drive the real curses app in a PTY: it must draw the wordmark and the
# section headings, then exit cleanly when sent 'q'.
frame="$(python3 - "$ROOT" <<'PY'
import os, pty, re, select, sys, time

root = sys.argv[1]
pid, fd = pty.fork()
if pid == 0:
    os.environ.update(TERM="xterm-256color", LINES="40", COLUMNS="100")
    os.execvp("bash", ["bash", f"{root}/bin/ternux", "tui"])

os.set_blocking(fd, False)
# One tab after another, then out.
chunks, deadline, keys = [], time.time() + 20, [(3, b"5"), (6, b"8"), (7, b"q")]
start = time.time()
while time.time() < deadline:
    ready, _, _ = select.select([fd], [], [], 0.5)
    if ready:
        try:
            data = os.read(fd, 65536)
        except OSError:
            break
        if not data:
            break
        chunks.append(data)
    if keys and time.time() > start + keys[0][0]:
        try:
            os.write(fd, keys.pop(0)[1])
        except OSError:
            break
os.close(fd)
try:
    os.waitpid(pid, 0)
except ChildProcessError:
    pass
text = b"".join(chunks).decode("utf-8", "replace")
print(re.sub(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b[()][B0]", "", text))
PY
)"
for needle in 'WORKSTATION IN YOUR POCKET' '1 Desktops' 'GUESTS' '5 Services' 'LOCAL SERVICE' 'SSH server' 'ALL OPERATIONS' '▸ Overview'; do
  printf '%s' "$frame" | grep -q "$needle" ||
    fail "the terminal UI did not render '$needle'" "$(printf '%s' "$frame" | tail -c 600)"
done

# Without a terminal it says what to use instead of failing in curses.
out="$(python3 "$ROOT/lib/ternux-tui.py" 2>&1 </dev/null)" && fail "tx tui without a terminal reported success"
[[ "$out" == *"needs a terminal"* ]] || fail "tx tui without a terminal did not say so" "$out"

python3 "$ROOT/tests/tui_screen.py" || fail "the terminal UI's own behaviour tests failed"

echo "tx tui dependency checks, usage validation and help entry passed"
echo "tx tui reaches guest state only through the typed manager API"
echo "tx tui's wordmark matches the installer's, and it renders and exits cleanly in a real PTY"
