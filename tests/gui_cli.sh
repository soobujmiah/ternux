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
export TERNUX_STATE_DIR="$TMP/state" HOME="$TMP/home" PREFIX="$TMP/prefix"
# Pin the GPU probe inputs so the missing-package list below is the clean
# no-GPU list on every runner (a real Adreno device legitimately adds the
# Freedreno ICD + vulkan-tools; tests/password_mode.sh covers that case).
export TERNUX_KGSL_DEVICE="$TMP/no-kgsl-device"
mkdir -p "$HOME" "$TERNUX_STATE_DIR" "$PREFIX"
. "$ROOT/lib/manager.sh"
# The install assertions below stub the pkg installer; availability must
# judge by the same stub world, not this machine's apt indexes.
_tnx_package_available() { return 0; }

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
for stub in python3 termux-x11 startxfce4 xfwm4 xfdesktop; do
  cat > "$TMP/bin-no-terminal/$stub" <<'EOF'
#!/bin/sh
exit 0
EOF
  chmod +x "$TMP/bin-no-terminal/$stub"
done
out="$(_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-terminal" tnx_cmd_gui 2>&1)"; rc=$?
[ "$rc" -eq 69 ] && printf '%s' "$out" | grep -q "needs a terminal app" ||
  fail "missing-xterm case did not fail cleanly with the expected message" "$out"

# A clean Termux has none of it, and apt only recommends xfdesktop with
# xfce4-session: both the installer phase and `tx gui` must name every package
# the launch below waits for, and add x11-repo before asking for them.
if ! (
  PATH="$TMP/bin-empty"
  missing="$(tnx_native_gui_missing_packages | /usr/bin/tr '\n' ' ')"
  [ "$missing" = "python pygobject gtk3 termux-x11-nightly xfce4-session xfwm4 xfdesktop xfce4-panel xfce4-settings xterm xfce4-terminal ibus cjs dbus mesa-demos " ] || exit 1
  installs=""
  tnx_termux_pkg() { installs+="$*;"; }
  tnx_native_gui_install_packages xfdesktop xterm
  [ "$installs" = "install -y x11-repo;install -y xfdesktop xterm;" ]
); then fail "a clean Termux would not get every package the native GUI needs" ""; fi

# On an Adreno device the native desktop must take Zink unconditionally: the
# saved backend state is the guest launcher's last resolution, and inheriting
# a guest's VirGL (or downgrading on a failed host probe) kept setting VirGL
# on healthy phones. The probe downgrade now applies only without KGSL.
grep -q "An Adreno device always gets the native Zink route" "$ROOT/lib/manager.sh" ||
  fail "native backend resolution no longer forces Zink on KGSL devices" ""
grep -q 'use_mfac" -eq 0 ] && \[ ! -e "${TERNUX_KGSL_DEVICE' "$ROOT/lib/manager.sh" ||
  fail "the VirGL probe downgrade is no longer gated to non-KGSL devices" ""

# The Manager window must not outlive the desktop session hosting it: it runs
# in its own session, so a supervisor watches xfce4-session and closes the
# Manager (and the native X server) when the session ends (logout).
grep -q 'pgrep -x xfce4-session' "$ROOT/lib/manager.sh" ||
  fail "tx gui no longer watches xfce4-session to close the Manager on logout" ""
grep -q 'while kill -0 "$mgr_pid"' "$ROOT/lib/manager.sh" ||
  fail "the Manager supervisor loop is missing from tx gui" ""

# The native desktop's About dialog must name the real GPU: tx gui shadows
# xfce4-about with the Ternux dialog (upstream's GL probe is empty on
# Termux:X11), and the host probe behind tx info falls back to host
# glxinfo when no guest can name a renderer.
grep -q "tnx_install_native_about" "$ROOT/lib/manager.sh" ||
  fail "tx gui no longer installs the Ternux About dialog shadow" ""
grep -q "tnx_install_native_about" "$ROOT/lib/phases.sh" ||
  fail "the native_gui phase no longer installs the Ternux About dialog shadow" ""
grep -q "_tnx_host_glx_renderer" "$ROOT/lib/detect.sh" ||
  fail "the host glxinfo renderer fallback is missing from detect.sh" ""
grep -q "mesa-demos" "$ROOT/lib/core.sh" ||
  fail "the native GUI package offer no longer includes mesa-demos (host glxinfo)" ""

# `tx gui` itself must reach that install: it once called an installer-only
# helper that does not exist here, so the offer it made never did anything.
tnx_termux_pkg() { printf '%s\n' "$*" >> "$TMP/gui-pkg-calls"; }
_TNX_LIB_DIR="$ROOT/lib" PATH="$TMP/bin-no-xfce" tnx_cmd_gui >/dev/null 2>&1
unset -f tnx_termux_pkg
. "$ROOT/lib/core.sh"
[ "$(cat "$TMP/gui-pkg-calls" 2>/dev/null)" = "install -y x11-repo
install -y xfce4-session xfwm4 xfdesktop xfce4-panel xfce4-settings xterm xfce4-terminal ibus cjs dbus mesa-demos
install -y firefox
install -y synaptic" ] ||
  fail "tx gui does not install the packages it offers to install" "$(cat "$TMP/gui-pkg-calls" 2>/dev/null)"

# The script installer must leave every file under lib/ in place, or a client
# exists in the checkout and not on the device.
if ! (
  export PREFIX="$TMP/clean" HOME="$TMP/clean/home" TMPDIR="$TMP/clean/tmp"
  export TERNUX_STATE_DIR="$HOME/.local/share/ternux"
  mkdir -p "$PREFIX/bin" "$HOME" "$TMPDIR"
  cd "$ROOT" && bash -c '. lib/core.sh; . lib/phases.sh; tnx_phase_cli' >"$TMP/clean.log" 2>&1 &&
    diff <(cd "$ROOT/lib" && find . -type f ! -path "*__pycache__*" | sort) <(cd "$PREFIX/lib/ternux" && find . -type f | sort)
); then fail "a clean script install does not contain every file under lib/" "$(tail -5 "$TMP/clean.log")"; fi

python3 -c "import ast; ast.parse(open('$ROOT/lib/ternux-gui.py').read())" ||
  fail "lib/ternux-gui.py failed to parse as valid Python" ""

grep -q "class DiagnosticsSection" "$ROOT/lib/ternux-gui.py" ||
  fail "lib/ternux-gui.py is missing the GUI-002 Phase E DiagnosticsSection" ""
grep -q 'operation_allowed(self.window.capabilities, "manager.doctor")' "$ROOT/lib/ternux-gui.py" ||
  fail "DiagnosticsSection does not gate its run button on manager.doctor's capability entry" ""

grep -q 'operation_allowed(self.window.capabilities, "manager.guest.uninstall")' "$ROOT/lib/ternux-gui.py" ||
  fail "GuestRow does not gate its uninstall button on manager.guest.uninstall's capability entry" ""
grep -q "Gtk.MessageDialog(" "$ROOT/lib/ternux-gui.py" ||
  fail "GuestRow's uninstall action must confirm through a modal dialog before removing a guest" ""

grep -q "class ScheduleSection" "$ROOT/lib/ternux-gui.py" ||
  fail "lib/ternux-gui.py is missing the SCHED-001 ScheduleSection panel" ""
# Install and New job open the shared form, not a second list of distributions
# or operations that can fall behind the registry.
for operation in manager.guest.install manager.schedule.create; do
  grep -qF "manager_actions.BY_ID[\"$operation\"]).run_and_destroy()" "$ROOT/lib/ternux-gui.py" ||
    fail "the GTK window does not open the shared form for $operation" ""
done
grep -q 'operation_allowed(capabilities, "manager.schedule.create")' "$ROOT/lib/ternux-gui.py" ||
  fail "ScheduleSection does not gate its new-job button on manager.schedule.create's capability entry" ""
grep -q '"manager.schedule.disable" if enabled else "manager.schedule.enable"' "$ROOT/lib/ternux-gui.py" ||
  fail "ScheduleRow does not gate its enable/disable toggle on the matching capability entry" ""
grep -q 'operation_allowed(capabilities, "manager.schedule.remove")' "$ROOT/lib/ternux-gui.py" ||
  fail "ScheduleRow does not gate its remove button on manager.schedule.remove's capability entry" ""
grep -q "Remove scheduled job" "$ROOT/lib/ternux-gui.py" ||
  fail "ScheduleRow's remove action must confirm through a modal dialog before removing a job" ""

grep -q "class BackupSection" "$ROOT/lib/ternux-gui.py" ||
  fail "lib/ternux-gui.py is missing a BackupSection panel" ""
grep -q "class BackupRow" "$ROOT/lib/ternux-gui.py" ||
  fail "lib/ternux-gui.py is missing a BackupRow" ""
grep -q 'operation_allowed(capabilities, "manager.backup.create")' "$ROOT/lib/ternux-gui.py" ||
  fail "BackupSection does not gate its create-backup button on manager.backup.create's capability entry" ""
grep -q 'operation_allowed(capabilities, "manager.backup.recover")' "$ROOT/lib/ternux-gui.py" ||
  fail "BackupSection does not gate its recover button on manager.backup.recover's capability entry" ""
grep -q 'operation_allowed(window.capabilities, "manager.backup.restore")' "$ROOT/lib/ternux-gui.py" ||
  fail "BackupRow does not gate its restore button on manager.backup.restore's capability entry" ""
grep -q "Restore backup" "$ROOT/lib/ternux-gui.py" ||
  fail "BackupRow's restore action must confirm through a modal dialog before restoring" ""
grep -q 'operation_allowed(window.capabilities, "manager.backup.remove")' "$ROOT/lib/ternux-gui.py" ||
  fail "BackupRow does not gate its remove button on manager.backup.remove's capability entry" ""
grep -q "Permanently delete backup" "$ROOT/lib/ternux-gui.py" ||
  fail "BackupRow's remove action must confirm through a modal dialog before deleting" ""

# GtkDialog's own C struct exposes a read-only `window` field (its parent
# GtkWindow), so `self.window = ...` inside a Gtk.Dialog subclass raises
# RuntimeError: field is not writable. PyGObject prints that from inside a
# signal handler and then carries on, so the Install guest / New job
# buttons silently did nothing with no error anywhere -- a real bug found
# on the reference device. Gtk.Box-based sections are unaffected.
python3 - "$ROOT/lib/ternux-gui.py" <<'PY'
import ast
import sys

tree = ast.parse(open(sys.argv[1]).read())
errors = []

for class_node in ast.walk(tree):
    if not isinstance(class_node, ast.ClassDef):
        continue
    bases = {
        f"{base.value.id}.{base.attr}"
        for base in class_node.bases
        if isinstance(base, ast.Attribute) and isinstance(base.value, ast.Name)
    }
    if "Gtk.Dialog" not in bases:
        continue
    for node in ast.walk(class_node):
        if not isinstance(node, ast.Assign):
            continue
        for target in node.targets:
            if (
                isinstance(target, ast.Attribute)
                and target.attr == "window"
                and isinstance(target.value, ast.Name)
                and target.value.id == "self"
            ):
                errors.append(
                    f"{class_node.name} assigns self.window, which collides with "
                    "GtkDialog's read-only `window` struct field"
                )

if errors:
    for error in errors:
        print(f"FAIL: {error}")
    sys.exit(1)
PY
[ $? -eq 0 ] || fail "a Gtk.Dialog subclass assigns self.window, which raises RuntimeError at construction" ""

# Every periodic section refresh must fetch CLI data off the GTK main
# thread (threading.Thread + GLib.idle_add), not block it synchronously --
# a real responsiveness regression found on the reference device once
# enough sections accumulated blocking run_cli_json calls in one
# 5-second periodic_refresh tick. Each refresh() that calls a CLI helper
# must hand off to a worker() thread.
python3 - "$ROOT/lib/ternux-gui.py" <<'PY'
import ast
import sys

tree = ast.parse(open(sys.argv[1]).read())
errors = []


def calls_cli_helper(node):
    for sub in ast.walk(node):
        if isinstance(sub, ast.Call) and isinstance(sub.func, ast.Name) and sub.func.id in (
            "run_cli_json", "fetch_capabilities",
        ):
            return True
        if isinstance(sub, ast.Attribute) and isinstance(sub.value, ast.Name) and sub.value.id == "manager_actions" \
                and sub.attr in ("run", "choices", "call"):
            return True
    return False


def spawns_worker_thread(node):
    for sub in ast.walk(node):
        if isinstance(sub, ast.Call) and isinstance(sub.func, ast.Attribute) and sub.func.attr == "Thread":
            return True
    return False


for class_node in ast.walk(tree):
    if not isinstance(class_node, ast.ClassDef):
        continue
    for item in class_node.body:
        if isinstance(item, ast.FunctionDef) and item.name in ("refresh", "__init__", "_start", "update"):
            if calls_cli_helper(item) and not spawns_worker_thread(item):
                errors.append(f"{class_node.name}.{item.name}() calls a CLI helper directly without a worker thread")

if errors:
    for error in errors:
        print(f"FAIL: {error}")
    sys.exit(1)
PY
[ $? -eq 0 ] || fail "a section's refresh() blocks the GTK main thread with a direct CLI call instead of a worker thread" ""

# `tx gui stop` with nothing tracked must report cleanly, not error.
out="$(_TNX_LIB_DIR="$ROOT/lib" tnx_cmd_gui stop 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q "was not running" ||
  fail "tx gui stop with nothing tracked did not report cleanly" "$out"

# An identity-tracked process must actually be signalled, and the pidfile
# removed either way. Real process-group kill/wait timing is inherently
# fragile across sandboxes/CI (this repo's own distro_multi_guest.sh mocks
# tnx_cmd_stop entirely for the same reason), so this uses this test
# script's own PID (guaranteed alive, with a real, stable start identity)
# and mocks tnx_signal_process_group to confirm it's called with TERM and
# the right PID, without depending on real signal-delivery timing.
control_dir="$(_tnx_manager_control_dir)"
mkdir -p "$control_dir"
stub_pid=$$
stub_start="$(tnx_process_start_identity "$stub_pid")"
printf '%s\n' "$stub_pid" > "$control_dir/gui.pid"
printf '%s %s %s\n' "$stub_pid" "$stub_start" "$stub_pid" > "$control_dir/gui.pid.identity"
signal_calls="$TMP/signal-calls" mock_dead=0
tnx_signal_process_group() { printf '%s %s\n' "$1" "$2" >> "$signal_calls"; mock_dead=1; }
tnx_process_is_live() { [ "$mock_dead" -eq 0 ]; }
tnx_cmd_gui_stop >/dev/null 2>&1
[ "$(cat "$signal_calls" 2>/dev/null)" = "TERM $stub_pid" ] ||
  fail "tx gui stop did not signal the tracked GUI process with TERM" "$(cat "$signal_calls" 2>/dev/null)"
[ ! -e "$control_dir/gui.pid" ] || fail "tx gui stop left a stale pidfile behind" ""

# `tx web` is the browser Control Center's primary name; `tx control` is the
# older published spelling and must keep working, since it appears in
# released documentation and in the pinned installer's own docs.
. "$ROOT/lib/help.sh"
declare -F tnx_cmd_web >/dev/null 2>&1 ||
  fail "tnx_cmd_web is missing; tx web is the browser Control Center's primary command" ""
declare -F tnx_cmd_control >/dev/null 2>&1 ||
  fail "tnx_cmd_control is missing; the older tx control spelling must keep working" ""
declare -F tnx_help_web >/dev/null 2>&1 ||
  fail "tnx_help_web is missing; tx web -h must have help text" ""
declare -F tnx_help_gui >/dev/null 2>&1 ||
  fail "tnx_help_gui is missing; tx gui -h reported no help available" ""
for alias_cmd in web control; do
  out="$(_TNX_LIB_DIR="$ROOT/lib" "tnx_cmd_${alias_cmd}" bogus-argument 2>&1)"; rc=$?
  [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -q "Usage: tx web" ||
    fail "tx $alias_cmd did not reject an unknown argument with the shared usage line" "$out"
done
tx_help_all="$(tnx_help 2>&1)"
for listed in gui web control; do
  printf '%s' "$tx_help_all" | grep -qE "^  ${listed} " ||
    fail "tx -h's command tree does not list '$listed'" ""
done

echo "tx gui dependency checks (script, Python 3, GTK3 bindings, Termux:X11 client, native XFCE session, terminal app) and usage validation passed"
echo "tx gui stop signals a tracked process and reports cleanly when nothing is running"
echo "tx web / tx control alias, their shared help, and tx -h's gui/web/control tree rows are present"
