#!/usr/bin/env python3
"""Ternux About dialog for the native Termux:X11 XFCE desktop.

Mirrors the upstream xfce4-about window (System / About / Credits /
Copyright tabs) because the upstream binary cannot name the GPU on
Termux:X11: its GL probe comes back empty there, so its System tab reads
"GPU: Unknown" while the desktop is rendering through Zink/Turnip. Every
field here is read from the same live sources Ternux itself verifies:
hostname, /proc/cpuinfo, /proc/meminfo, uname, /etc/os-release, the
xfce4-session version, and -- for the GPU -- glxinfo's renderer string,
then vulkaninfo's device name. When GTK is unavailable the upstream
binary kept beside the wrapper (xfce4-about.real) is run instead.

Installed by tnx_install_native_about() in lib/core.sh, which shadows
$PREFIX/bin/xfce4-about with a small wrapper; set
TERNUX_XFCE_ABOUT_REAL=1 to run the upstream dialog directly.
"""

import os
import platform
import re
import shutil
import subprocess
import sys
import threading
import traceback


def parse_cpu_model(cpuinfo_text):
    """CPU model from /proc/cpuinfo: model name, else Hardware, else CPU."""
    fields = {}
    for line in cpuinfo_text.splitlines():
        if ":" not in line:
            continue
        key, _, value = line.partition(":")
        fields.setdefault(key.strip().lower(), value.strip())
    for key in ("model name", "hardware", "cpu", "model"):
        if fields.get(key):
            return fields[key]
    return ""


def cpu_summary(cpuinfo_text, machine=""):
    cores = sum(1 for line in cpuinfo_text.splitlines()
                if line.lower().startswith("processor"))
    if not cores:
        cores = os.cpu_count() or 0
    model = parse_cpu_model(cpuinfo_text)
    if model and cores:
        return f"{model} ({cores} Cores)"
    if model:
        return model
    if cores:
        return f"{cores} Cores"
    return machine or "Unknown"


def memory_summary(meminfo_text):
    match = re.search(r"^MemTotal:\s+(\d+)\s*kB", meminfo_text, re.M)
    if not match:
        return "Unknown"
    return f"{int(match.group(1)) / 1024 / 1024:.1f} GiB"


def parse_os_release_name(text):
    for line in text.splitlines():
        if line.startswith("NAME="):
            return line[5:].strip().strip('"')
    return ""


def parse_glx_renderer(text):
    for line in text.splitlines():
        if line.startswith("OpenGL renderer string:"):
            renderer = line.split(":", 1)[1].strip()
            if renderer:
                return renderer
    return ""


def parse_vulkan_device(text):
    match = re.search(r"deviceName\s*=\s*(.+)", text)
    return match.group(1).strip() if match else ""


def _run_text(argv, timeout=6, env=None):
    try:
        proc = subprocess.run(argv, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, timeout=timeout,
                              text=True, errors="replace", env=env)
    except (OSError, subprocess.SubprocessError):
        return ""
    return proc.stdout or ""


def _run_ok(argv, timeout=6, env=None):
    try:
        proc = subprocess.run(argv, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=timeout,
                              env=env)
    except (OSError, subprocess.SubprocessError):
        return False
    return proc.returncode == 0


def parse_kgsl_model(text):
    """GPU model name from the KGSL sysfs file, verbatim when present."""
    value = text.strip()
    return value if value else ""


def _tx_info_renderer(timeout=25):
    """The renderer Ternux itself verified, via `tx info --json`.

    The guest probe behind it uses the guest's newer Mesa, so this can
    name the GPU on devices whose host Turnip build rejects the chip
    outright -- the case where every host probe above comes back empty.
    Best-effort: any failure is simply no answer."""
    tx = shutil.which("tx") or shutil.which("ternux")
    if not tx:
        return ""
    env = dict(os.environ)
    env["TERNUX_JSON"] = "1"
    # Replicate the context `tx doctor` probes from: no DISPLAY of our
    # own. With this session's DISPLAY=:0, the probe inside `tx info`
    # targets the native display directly and answers "unknown" on
    # chips the host driver rejects; with no DISPLAY it takes the
    # guest-display branch that successfully names the GPU here.
    env.pop("DISPLAY", None)
    out = _run_text([tx, "info"], timeout=timeout, env=env)
    if not out:
        return ""
    try:
        import json
        value = json.loads(out).get("renderer") or ""
        if isinstance(value, str) and value:
            return value
    except Exception:
        pass
    match = re.search(r'"renderer"\s*:\s*"([^"]+)"', out)
    if match:
        return match.group(1)
    match = re.search(r"^Renderer:\s*(.+)$", out, re.M)
    return match.group(1).strip() if match else ""


def _is_software_renderer(renderer):
    text = renderer.lower()
    return "llvmpipe" in text or "softpipe" in text or "software" in text


def gpu_name(environ=None, timeout=6, diag=None):
    """The GPU name a user can check: real renderer first, then fallbacks.

    The probe timeout is the caller's budget: the dialog's worker thread
    passes a generous one because a cold Mesa/Zink probe on a phone can
    take well over the interactive 6s. A software renderer (llvmpipe and
    friends, Mesa's fallback when the real driver rejects the chip) is
    never reported as the GPU. When `diag` is a list, short per-probe
    notes are appended so an "Unknown" result arrives with evidence."""
    environ = os.environ if environ is None else environ

    def note(text):
        if diag is not None:
            diag.append(text)

    if shutil.which("glxinfo") and environ.get("DISPLAY"):
        renderer = parse_glx_renderer(_run_text(["glxinfo", "-B"], timeout=timeout))
        if renderer and not _is_software_renderer(renderer):
            return renderer
        note(f"glxinfo: {renderer or 'no renderer line'}")
    else:
        note("glxinfo: unavailable or no DISPLAY")
    if shutil.which("vulkaninfo"):
        device = parse_vulkan_device(_run_text(["vulkaninfo", "--summary"], timeout=timeout))
        if device and not _is_software_renderer(device):
            return device
        note(f"vulkaninfo: {device or 'no device line'}")
    else:
        note("vulkaninfo: unavailable")
    model = parse_kgsl_model(_read("/sys/class/kgsl/kgsl-3d0/gpu_model"))
    if not model:
        # Same file read doctor's way, in case this build/reachability
        # of sysfs treats a plain open differently than `cat`.
        for _cat in ("cat", os.path.join(os.environ.get("PREFIX", ""), "bin", "cat")):
            if _cat == "cat" or os.path.isfile(_cat):
                model = parse_kgsl_model(_run_text(
                    [_cat, "/sys/class/kgsl/kgsl-3d0/gpu_model"], timeout=3))
                if model:
                    break
    if model:
        # Doctor names this "Adreno (Adreno825)"; a model that already
        # carries its vendor prefix in full ("Adreno (TM) 830") stays
        # verbatim.
        if "(" in model or model.lower().startswith("adreno "):
            return model
        return f"Adreno ({model})"
    note(f"kgsl gpu_model: {model or 'absent'}")
    renderer = _tx_info_renderer(timeout=45)
    if (renderer and renderer != "unknown"
            and not renderer.startswith("not running")
            and not _is_software_renderer(renderer)):
        return renderer
    note(f"tx info: {renderer or 'unavailable'}")
    getprop = shutil.which("getprop") or ""
    if not getprop:
        for candidate in ("/system/bin/getprop", "/vendor/bin/getprop"):
            if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
                getprop = candidate
                break
    if getprop:
        for prop in ("ro.hardware.vulkan", "ro.hardware.egl"):
            value = _run_text([getprop, prop], timeout=3).strip().lower()
            note(f"getprop {prop}: {value or 'empty'}")
            if value in ("adreno", "qcom"):
                return "Adreno"
        chip = _run_text([getprop, "ro.hardware.chipname"],
                         timeout=3).strip().lower()
        note(f"getprop ro.hardware.chipname: {chip or 'empty'}")
        if "adreno" in chip or "qcom" in chip:
            return "Adreno"
    else:
        note("getprop: unavailable")
    if os.path.exists("/dev/kgsl-3d0") or _run_ok(["test", "-e", "/dev/kgsl-3d0"]):
        return "Adreno"
    note("kgsl device: absent")
    return "Unknown"


def xfce_version():
    text = _run_text(["xfce4-session", "--version"], timeout=3)
    match = re.search(r"(\d+\.\d+(?:\.\d+)?)\s*\(Xfce", text)
    if match:
        return match.group(1)
    parts = text.split()
    if len(parts) >= 2 and re.fullmatch(r"\d+(\.\d+)+", parts[1]):
        return parts[1]
    return ""


def _read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        return ""


def system_rows(gtk_version="", gpu=None):
    uname = platform.uname()
    machine_64 = uname.machine.lower() in (
        "aarch64", "arm64", "x86_64", "amd64", "ppc64", "ppc64le", "s390x",
        "mips64", "riscv64", "loongarch64")
    if os.environ.get("WAYLAND_DISPLAY"):
        windowing = "Wayland"
    elif os.environ.get("DISPLAY"):
        windowing = "X11"
    else:
        windowing = "Unknown"
    return [
        ("Device", platform.node() or "Unknown"),
        ("OS Name", f"{uname.system} {uname.release}".strip()),
        ("OS Type", "64-bit" if machine_64 else "32-bit"),
        ("Distributor", parse_os_release_name(
            _read("/etc/os-release") or
            _read(os.path.join(os.environ.get("PREFIX", ""), "etc/os-release")))
            or "Unknown"),
        ("Xfce Version", xfce_version() or "Unknown"),
        ("GTK Version", gtk_version or "Unknown"),
        ("Kernel Version", uname.version or uname.release),
        ("Windowing System", windowing),
        ("CPU", cpu_summary(_read("/proc/cpuinfo"), uname.machine)),
        ("Memory", memory_summary(_read("/proc/meminfo"))),
        ("GPU", gpu_name() if gpu is None else gpu),
    ]


def _upstream_real():
    here = os.path.dirname(os.path.abspath(__file__))
    prefix = os.environ.get("PREFIX") or os.path.join(here, "..", "..")
    for candidate in (os.path.join(here, "..", "bin", "xfce4-about.real"),
                      os.path.join(prefix, "bin", "xfce4-about.real"),
                      os.path.join(os.path.dirname(sys.argv[0]),
                                   "xfce4-about.real"),
                      shutil.which("xfce4-about.real") or ""):
        if not candidate:
            continue
        candidate = os.path.normpath(candidate)
        if os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return ""


def _log_gui_failure(text):
    try:
        cache = os.environ.get("XDG_CACHE_HOME") or os.path.join(
            os.path.expanduser("~"), ".cache")
        path = os.path.join(cache, "ternux", "ternux-about-error.log")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a", encoding="utf-8") as handle:
            handle.write(text + "\n")
    except OSError:
        pass


def _fallback(argv):
    """GTK unavailable or the dialog failed to build: never leave the
    user with no About window at all."""
    real = _upstream_real()
    if real:
        try:
            os.execv(real, [real] + argv)
        except OSError:
            _log_gui_failure(f"could not exec the upstream About dialog: {real}")
    text = "".join(f"{label}: {value}\n" for label, value in system_rows())
    print(text, end="")
    _log_gui_failure("About dialog fallback rows:\n" + text)
    return 0


def _run_gui(Gtk, GLib):
    gtk_version = f"{Gtk.get_major_version()}.{Gtk.get_minor_version()}.{Gtk.get_micro_version()}"

    window = Gtk.Window(title="About the Xfce Desktop Environment")
    window.set_default_size(760, 540)
    window.set_border_width(10)
    window.connect("destroy", Gtk.main_quit)

    outer = Gtk.VBox(spacing=8)
    window.add(outer)
    body = Gtk.HBox(spacing=8)
    outer.pack_start(body, True, True, 0)

    icon = Gtk.Image()
    icon_found = False
    try:
        theme = Gtk.IconTheme.get_default()
        for icon_name in ("org.xfce.about", "xfce4-about", "help-about"):
            theme_icon = theme.lookup_icon(
                icon_name, 64, Gtk.IconLookupFlags.USE_BUILTIN)
            if theme_icon:
                icon.set_from_pixbuf(theme_icon.load_icon(64, 0))
                icon_found = True
                break
    except Exception:
        icon_found = False
    if not icon_found:
        icon.set_from_icon_name("help-about", Gtk.IconSize.DIALOG)
    body.pack_start(icon, False, False, 0)

    notebook = Gtk.Notebook()
    body.pack_start(notebook, True, True, 0)

    def tab_label(text):
        return Gtk.Label(label=text)

    # System tab: label column right-aligned, values beside it, exactly
    # the fields (and order) the upstream dialog shows. The GPU row starts
    # as a placeholder filled in from a worker thread: glxinfo/vulkaninfo
    # probes can take seconds on a phone, and the window must appear at
    # once instead of looking like the click did nothing.
    grid = Gtk.Grid(row_spacing=5, column_spacing=12)
    grid.set_border_width(12)
    gpu_field = None
    for row, (label, value) in enumerate(
            system_rows(gtk_version, gpu="Detecting\u2026")):
        name = Gtk.Label(label=label)
        name.set_halign(Gtk.Align.END)
        name.set_line_wrap(False)
        field = Gtk.Label(label=value)
        field.set_halign(Gtk.Align.START)
        field.set_line_wrap(False)
        field.set_selectable(True)
        if label == "GPU":
            gpu_field = field
        grid.attach(name, 0, row, 1, 1)
        grid.attach(field, 1, row, 1, 1)
    notebook.append_page(grid, tab_label("System"))

    def _fill_gpu():
        diag = []
        value = gpu_name(timeout=20, diag=diag)
        if value == "Unknown":
            _log_gui_failure("GPU probe found no name; probes: " + "; ".join(diag))

        def apply():
            try:
                gpu_field.set_text(value)
            except Exception:
                pass
            return False

        GLib.idle_add(apply)

    threading.Thread(target=_fill_gpu, daemon=True).start()

    def text_page(text):
        label = Gtk.Label(label=text)
        label.set_line_wrap(True)
        label.set_halign(Gtk.Align.START)
        label.set_valign(Gtk.Align.START)
        label.set_border_width(12)
        return label

    notebook.append_page(text_page(
        "Xfce is a lightweight desktop environment for Unix-like operating "
        "systems. It aims to be fast and low on system resources, while "
        "still being visually appealing and user friendly.\n\n"
        "Xfce embodies the traditional Unix philosophy of modularity and "
        "reusability. It consists of several components that together "
        "provide the full desktop experience, and each component can be "
        "used on its own.\n\n"
        "This native-desktop variant is provided by Ternux so the hardware "
        "fields on the System tab are read from the running device; the "
        "upstream dialog cannot name the GPU under Termux:X11 (run it any "
        "time with TERNUX_XFCE_ABOUT_REAL=1 xfce4-about)."), tab_label("About"))

    notebook.append_page(text_page(
        "Xfce is developed by a worldwide team of volunteers.\n\n"
        "The Xfce development team thanks every contributor who has "
        "reported bugs, suggested features, written documentation and "
        "translations, and helped users \u2014 past and present \u2014 for making "
        "Xfce what it is."), tab_label("Credits"))

    notebook.append_page(text_page(
        "Copyright \u00a9 The Xfce contributors.\n\n"
        "This program is free software: you can redistribute it and/or "
        "modify it under the terms of the GNU General Public License as "
        "published by the Free Software Foundation, either version 2 of "
        "the License, or (at your option) any later version.\n\n"
        "Translations are copyright \u00a9 their respective owners."), tab_label("Copyright"))

    buttons = Gtk.HBox(spacing=8)
    outer.pack_start(buttons, False, False, 0)
    help_button = Gtk.Button(label="Help")
    help_button.set_image(Gtk.Image.new_from_icon_name("help-contents", Gtk.IconSize.BUTTON))

    def open_docs(*_args):
        try:
            subprocess.Popen(["xdg-open", "https://docs.xfce.org/"],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            pass

    help_button.connect("clicked", open_docs)
    buttons.pack_start(help_button, False, False, 0)
    close_button = Gtk.Button(label="Close")
    close_button.set_image(Gtk.Image.new_from_icon_name("window-close", Gtk.IconSize.BUTTON))
    close_button.connect("clicked", lambda *_args: Gtk.main_quit())
    buttons.pack_end(close_button, False, False, 0)

    window.show_all()
    Gtk.main()
    return 0


def main(argv):
    if "--version" in argv or "-v" in argv:
        print(f"xfce4-about {xfce_version() or 'unknown'} (Ternux native-desktop dialog)")
        return 0
    if "--help" in argv or "-h" in argv:
        print("Usage: xfce4-about [options]\n"
              "Show the Xfce About dialog (Ternux native-desktop variant).\n"
              "  -v, --version  Print the Xfce version and exit\n"
              "  -h, --help     Print this help and exit")
        return 0
    try:
        import gi
        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk, GLib
        Gtk.init()
    except Exception:
        _log_gui_failure(traceback.format_exc())
        try:
            return _fallback(argv)
        except Exception:
            _log_gui_failure(traceback.format_exc())
            return 1
    try:
        return _run_gui(Gtk, GLib)
    except Exception:
        # A click that appears to do nothing is the worst possible
        # failure here: log it for the next bug report and still show
        # the user an About window (the upstream one).
        _log_gui_failure(traceback.format_exc())
        try:
            return _fallback(argv)
        except Exception:
            _log_gui_failure(traceback.format_exc())
            return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
