#!/usr/bin/env bash
# Native-desktop About dialog and host renderer naming.
#  - ternux-about.py field helpers read /proc/cpuinfo, meminfo, os-release,
#    glxinfo and vulkaninfo exactly as the device presents them
#  - tnx_install_native_about() shadows xfce4-about (real binary kept as
#    .real, bypass env works, re-shadows after a package upgrade)
#  - _tnx_host_glx_renderer() names the native renderer's GPU for tx info
#    when no guest probe can
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/state" "$TMP/prefix/bin" "$TMP/prefix/lib/ternux" "$TMP/fakebin" "$TMP/tmp"
export HOME="$TMP/home" TERNUX_STATE_DIR="$TMP/state" PREFIX="$TMP/prefix" TMPDIR="$TMP/tmp"
export NO_COLOR=1 TERM=dumb

python3 -m py_compile "$ROOT/lib/ternux-about.py" || { echo "ternux-about.py does not compile" >&2; exit 1; }
rm -rf "$ROOT/lib/__pycache__" 2>/dev/null || true

python3 - "$ROOT" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

arm = "\n".join([f"processor\t: {i}" for i in range(8)] + ["Hardware\t: Qcom Sun"])
assert m.cpu_summary(arm) == "Qcom Sun (8 Cores)", m.cpu_summary(arm)
x86 = "processor\t: 0\nmodel name\t: Intel(R) Core(TM) i7\n"
assert m.cpu_summary(x86) == "Intel(R) Core(TM) i7 (1 Cores)", m.cpu_summary(x86)
assert m.memory_summary("MemTotal:       11534336 kB\n") == "11.0 GiB"
assert m.memory_summary("") == "Unknown"
assert m.parse_os_release_name('NAME="Termux"\nID=termux\n') == "Termux"
assert m.parse_glx_renderer("OpenGL renderer string: Adreno (TM) 825\n") == "Adreno (TM) 825"
assert m.parse_glx_renderer("nothing here") == ""
vk = "deviceName                = Adreno (TM) 825\ndriverName                = Turnip\n"
assert m.parse_vulkan_device(vk) == "Adreno (TM) 825"
assert m.parse_kgsl_model("Adreno (TM) 830\n") == "Adreno (TM) 830"
assert m.parse_kgsl_model("  \n") == ""
print("about helpers ok")
PY

# GPU naming: glxinfo wins when a display is set; vulkaninfo answers otherwise.
cat > "$TMP/fakebin/glxinfo" <<'EOF'
#!/bin/sh
printf 'OpenGL renderer string: Adreno (TM) 825 (Turnip)\n'
EOF
chmod +x "$TMP/fakebin/glxinfo"
DISPLAY=:0 PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.gpu_name() == "Adreno (TM) 825 (Turnip)", m.gpu_name()
' _ "$ROOT"
rm -f "$TMP/fakebin/glxinfo"
cat > "$TMP/fakebin/vulkaninfo" <<'EOF'
#!/bin/sh
printf "deviceName                = Adreno (TM) 825\n"
EOF
chmod +x "$TMP/fakebin/vulkaninfo"
env -u DISPLAY PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.gpu_name() == "Adreno (TM) 825", m.gpu_name()
' _ "$ROOT"
rm -f "$TMP/fakebin/vulkaninfo"

# A cold Mesa probe can outlast the interactive budget: the worker
# thread's generous timeout must actually reach the subprocess.
cat > "$TMP/fakebin/glxinfo" <<'EOF'
#!/bin/sh
sleep 3
printf 'OpenGL renderer string: Adreno (TM) 825 (Turnip)\n'
EOF
chmod +x "$TMP/fakebin/glxinfo"
DISPLAY=:0 PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.gpu_name(timeout=10) == "Adreno (TM) 825 (Turnip)", m.gpu_name(timeout=10)
' _ "$ROOT" || { echo "slow glxinfo probe must survive the thread timeout" >&2; exit 1; }
rm -f "$TMP/fakebin/glxinfo"

# Mesa's software fallback (llvmpipe) must never be reported as the GPU:
# when the real driver rejects the chip, glxinfo answers llvmpipe and
# the dialog must fall through to the other probes and say Unknown.
cat > "$TMP/fakebin/glxinfo" <<'EOF'
#!/bin/sh
printf 'OpenGL renderer string: llvmpipe (LLVM 19.1.0, 128 bits)\n'
EOF
chmod +x "$TMP/fakebin/glxinfo"
DISPLAY=:0 PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
diag = []
assert m.gpu_name(timeout=10, diag=diag) == "Unknown", diag
assert any("llvmpipe" in note for note in diag), diag
print("gpu diag:", "; ".join(diag))
' _ "$ROOT" || { echo "software renderer must not be named as the GPU" >&2; exit 1; }
rm -f "$TMP/fakebin/glxinfo"

# Host probes empty (driver rejects the chip): `tx info --json`'s
# verified renderer (guest probe, newer Mesa) still names the GPU.
cat > "$TMP/fakebin/tx" <<'EOF'
#!/bin/sh
printf '{"renderer":"Adreno (TM) 825 (Turnip)"}\n'
EOF
chmod +x "$TMP/fakebin/tx"
env -u DISPLAY PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
diag = []
assert m.gpu_name(timeout=10, diag=diag) == "Adreno (TM) 825 (Turnip)", diag
print("gpu diag:", "; ".join(diag))
' _ "$ROOT" || { echo "tx info fallback must name the GPU when host probes fail" >&2; exit 1; }
rm -f "$TMP/fakebin/tx"

# Same fallback through the human-readable output shape.
cat > "$TMP/fakebin/tx" <<'EOF'
#!/bin/sh
printf 'Renderer:  Adreno (TM) 825 (Turnip)\n'
EOF
chmod +x "$TMP/fakebin/tx"
env -u DISPLAY PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.gpu_name(timeout=10) == "Adreno (TM) 825 (Turnip)"
' _ "$ROOT" || { echo "tx info human-format fallback must name the GPU" >&2; exit 1; }
rm -f "$TMP/fakebin/tx"

# tx-info fallback must replicate doctor's context: no DISPLAY of its
# own (the guest-display probe branch), not the native session's :0.
cat > "$TMP/fakebin/tx" <<'EOF'
#!/bin/sh
if [ -n "${DISPLAY:-}" ]; then printf '{"renderer":"unknown"}\n'; else printf '{"renderer":"Adreno (TM) 825 (Turnip)"}\n'; fi
EOF
chmod +x "$TMP/fakebin/tx"
DISPLAY=:0 PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.gpu_name(timeout=10) == "Adreno (TM) 825 (Turnip)", m.gpu_name(timeout=10)
' _ "$ROOT" || { echo "tx info fallback must drop DISPLAY (doctor branch)" >&2; exit 1; }
rm -f "$TMP/fakebin/tx"

# KGSL gpu_model read doctor's way (cat) when a plain open yields
# nothing, and named the way doctor names it.
cat > "$TMP/fakebin/cat" <<'EOF'
#!/bin/sh
case "$1" in
  *gpu_model) echo Adreno825 ;;
  *) exec /bin/cat "$@" ;;
esac
EOF
chmod +x "$TMP/fakebin/cat"
env -u DISPLAY PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
m._read = lambda path: ""
assert m.gpu_name(timeout=10) == "Adreno (Adreno825)", m.gpu_name(timeout=10)
' _ "$ROOT" || { echo "KGSL cat fallback must name the GPU" >&2; exit 1; }
rm -f "$TMP/fakebin/cat"

# getprop vendor spellings beyond exactly "adreno".
cat > "$TMP/fakebin/getprop" <<'EOF'
#!/bin/sh
case "$1" in
  ro.hardware.vulkan) echo qcom ;;
  *) echo "" ;;
esac
EOF
chmod +x "$TMP/fakebin/getprop"
env -u DISPLAY PATH="$TMP/fakebin:$PATH" python3 -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
diag = []
assert m.gpu_name(timeout=10, diag=diag) == "Adreno", diag
' _ "$ROOT" || { echo "getprop qcom spelling must name Adreno" >&2; exit 1; }
rm -f "$TMP/fakebin/getprop"

# The shadow itself: upstream kept, wrapper installed, idempotent, bypassed
# by env, and re-applied after a package upgrade restores the real binary.
cp "$ROOT/lib/ternux-about.py" "$PREFIX/lib/ternux/ternux-about.py"
printf '#!/bin/sh\necho UPSTREAM_ABOUT_RAN "$@"\n' > "$PREFIX/bin/xfce4-about"
chmod +x "$PREFIX/bin/xfce4-about"
bash -c '. "$1/lib/core.sh"; tnx_install_native_about' _ "$ROOT"
grep -q 'TERNUX_XFCE_ABOUT_WRAPPER=2' "$PREFIX/bin/xfce4-about"
grep -q 'UPSTREAM_ABOUT_RAN' "$PREFIX/bin/xfce4-about.real"
bash -c '. "$1/lib/core.sh"; tnx_install_native_about' _ "$ROOT"
[ "$(TERNUX_XFCE_ABOUT_REAL=1 "$PREFIX/bin/xfce4-about" --version)" = 'UPSTREAM_ABOUT_RAN --version' ] || { echo 'TERNUX_XFCE_ABOUT_REAL bypass failed' >&2; exit 1; }
"$PREFIX/bin/xfce4-about" --version | grep -q 'Ternux native-desktop dialog'
printf '#!/bin/sh\necho UPSTREAM_V2\n' > "$PREFIX/bin/xfce4-about"
chmod +x "$PREFIX/bin/xfce4-about"
bash -c '. "$1/lib/core.sh"; tnx_install_native_about' _ "$ROOT"
grep -q 'UPSTREAM_V2' "$PREFIX/bin/xfce4-about.real"
grep -q 'TERNUX_XFCE_ABOUT_WRAPPER=2' "$PREFIX/bin/xfce4-about"

# A v1 wrapper (the previous release's) is refreshed in place: the new
# wrapper logs python's stderr and falls back to xfce4-about.real when
# the dialog script is unreachable, and the kept upstream binary is
# untouched. A missing dialog script is named and leaves the upstream
# binary unshadowed instead of dead-clicking quietly.
sed -i 's/TERNUX_XFCE_ABOUT_WRAPPER=2/TERNUX_XFCE_ABOUT_WRAPPER=1/' "$PREFIX/bin/xfce4-about"
bash -c '. "$1/lib/core.sh"; tnx_install_native_about' _ "$ROOT"
grep -q 'TERNUX_XFCE_ABOUT_WRAPPER=2' "$PREFIX/bin/xfce4-about" ||
  { echo 'v1 wrapper was not refreshed to v2' >&2; exit 1; }
grep -q 'ternux-about-error.log' "$PREFIX/bin/xfce4-about" ||
  { echo 'v2 wrapper does not keep python stderr for diagnosis' >&2; exit 1; }
grep -q 'UPSTREAM_V2' "$PREFIX/bin/xfce4-about.real" ||
  { echo 'wrapper refresh disturbed the kept upstream binary' >&2; exit 1; }
out="$(PREFIX="$TMP/prefix-nodialog" bash -c '
  mkdir -p "$PREFIX/bin"
  printf "#!/bin/sh\necho UPSTREAM_NODIALOG\n" > "$PREFIX/bin/xfce4-about"
  chmod +x "$PREFIX/bin/xfce4-about"
  . "$1/lib/core.sh"; tnx_install_native_about
' _ "$ROOT" 2>&1)"
printf '%s' "$out" | grep -q 'Ternux About dialog is missing' ||
  { echo "a missing dialog script was not named: $out" >&2; exit 1; }
[ "$(PREFIX="$TMP/prefix-nodialog" "$TMP/prefix-nodialog/bin/xfce4-about")" = 'UPSTREAM_NODIALOG' ] ||
  { echo 'upstream binary was shadowed without a dialog script' >&2; exit 1; }
[ ! -e "$TMP/prefix-nodialog/bin/xfce4-about.real" ] ||
  { echo 'upstream binary was moved aside without a dialog script' >&2; exit 1; }

# Host uninstall restores the upstream binary (source-level contract; the
# full uninstall flow is covered by the uninstall suites).
grep -q 'xfce4-about.real' "$ROOT/lib/uninstall.sh" ||
  { echo 'host-cli uninstall does not restore xfce4-about.real' >&2; exit 1; }

# tx info's renderer fallback: host glxinfo over the live native display.
cat > "$TMP/fakebin/glxinfo" <<'EOF'
#!/bin/sh
printf 'OpenGL renderer string: Adreno (TM) 825\nOpenGL vendor string: Qualcomm\n'
EOF
chmod +x "$TMP/fakebin/glxinfo"
PATH="$TMP/fakebin:$PATH" bash -c '
  . "$1/lib/core.sh"
  . "$1/lib/detect.sh"
  pgrep() { return 0; }
  out="$(_tnx_host_glx_renderer :0 zink)"
  [ "$out" = "Adreno (TM) 825" ] || { echo "host renderer probe: $out" >&2; exit 1; }
  pgrep() { return 1; }
  out="$(_tnx_host_glx_renderer :0 zink)"
  [ -z "$out" ] || { echo "host renderer probe must skip without a server: $out" >&2; exit 1; }
' _ "$ROOT"

# tx info's renderer fallback without an X server: host vulkaninfo names
# the GPU even when Termux:X11 is stopped and glxinfo cannot run. A
# hardware device wins over a software one listed first; software-only
# stacks still report their own name (graphics_state judges it honestly).
cat > "$TMP/fakebin/vulkaninfo" <<'EOF'
#!/bin/sh
printf 'GPU0:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_CPU\n\tdeviceName = llvmpipe (LLVM 19.1.0, 128 bits)\n\tdriverName = llvmpipe\nGPU1:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_INTEGRATED_GPU\n\tdeviceName = Adreno (TM) 825\n\tdriverName = freedreno\n'
EOF
chmod +x "$TMP/fakebin/vulkaninfo"
PATH="$TMP/fakebin:$PATH" bash -c '
  . "$1/lib/core.sh"
  . "$1/lib/detect.sh"
  out="$(_tnx_host_vulkan_renderer)"
  [ "$out" = "Adreno (TM) 825" ] || { echo "host vulkan renderer must prefer hardware: $out" >&2; exit 1; }
' _ "$ROOT"
cat > "$TMP/fakebin/vulkaninfo" <<'EOF'
#!/bin/sh
printf 'GPU0:\n\tdeviceType = PHYSICAL_DEVICE_TYPE_CPU\n\tdeviceName = llvmpipe (LLVM 19.1.0, 128 bits)\n\tdriverName = llvmpipe\n'
EOF
chmod +x "$TMP/fakebin/vulkaninfo"
PATH="$TMP/fakebin:$PATH" bash -c '
  . "$1/lib/core.sh"
  . "$1/lib/detect.sh"
  out="$(_tnx_host_vulkan_renderer)"
  case "$out" in "llvmpipe"*) ;; *) echo "software-only vulkan renderer must report itself: $out" >&2; exit 1 ;; esac
' _ "$ROOT"

# Regression: system_rows() itself must build (a uname attribute typo once
# made every About click do nothing on device), and a GUI-construction
# failure must still end in a visible About window -- the upstream dialog
# when present, the text rows otherwise -- never a silent dead click.
python3 - "$ROOT" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("ternux_about", sys.argv[-1] + "/lib/ternux-about.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
rows = m.system_rows("4.16.0")
labels = [label for label, _ in rows]
assert labels[:3] == ["Device", "OS Name", "OS Type"], labels
assert labels[-1] == "GPU", labels
assert dict(rows)["OS Name"], rows
assert dict(rows)["CPU"], rows
print("system_rows ok")
PY
mkdir -p "$TMP/fakegi/gi" "$TMP/aboutcase/lib" "$TMP/aboutcase/bin" "$TMP/cache"
cat > "$TMP/fakegi/gi/__init__.py" <<'EOF'
def require_version(name, version):
    pass
EOF
cat > "$TMP/fakegi/gi/repository.py" <<'EOF'
class _Gtk:
    @staticmethod
    def init():
        pass
    @staticmethod
    def get_major_version():
        return 3
    @staticmethod
    def get_minor_version():
        return 0
    @staticmethod
    def get_micro_version():
        return 0
    @staticmethod
    def Window(*args, **kwargs):
        raise RuntimeError("simulated construction failure")
Gtk = _Gtk

class _GLib:
    @staticmethod
    def idle_add(fn):
        return 0
GLib = _GLib
EOF
cp "$ROOT/lib/ternux-about.py" "$TMP/aboutcase/lib/ternux-about.py"
printf '#!/bin/sh\necho REAL_ABOUT_RAN\n' > "$TMP/aboutcase/bin/xfce4-about.real"
chmod +x "$TMP/aboutcase/bin/xfce4-about.real"
out="$(XDG_CACHE_HOME="$TMP/cache" PYTHONPATH="$TMP/fakegi" python3 "$TMP/aboutcase/lib/ternux-about.py" 2>/dev/null)"
[ "$out" = "REAL_ABOUT_RAN" ] || { echo "GUI failure must fall back to the upstream dialog: $out" >&2; exit 1; }
grep -q "simulated construction failure" "$TMP/cache/ternux/ternux-about-error.log" ||
  { echo "GUI failure was not logged for the next bug report" >&2; exit 1; }
out="$(PREFIX="$TMP/no-prefix-bin" XDG_CACHE_HOME="$TMP/cache" PYTHONPATH="$TMP/fakegi" python3 "$ROOT/lib/ternux-about.py" 2>/dev/null)"
printf '%s' "$out" | grep -q "^GPU: " || { echo "GUI failure without upstream must print the rows: $out" >&2; exit 1; }

printf 'native About dialog and host renderer checks passed\n'
