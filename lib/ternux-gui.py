#!/usr/bin/python3
"""Ternux Manager: the native GTK3 management window (not a browser tab).

Runs natively in Termux on the reserved native display (ADR-0005: display
:0 is reserved for the native Termux workspace and Control Center; guest
desktops start at :1). This is a local GTK front-end over the same `tx
manager`/`tx start`/`tx stop` CLI the user could type themselves -- there is
no network listener and so no CSRF/bearer-token concern the way the
loopback browser Control Center has; the trust boundary is just "whoever
can run commands in this Termux session," same as any other desktop app.

Colors follow Ternux's Green palette. This can't import
tools/ternux_palette.py: the installed layout is flat
($PREFIX/lib/ternux/*.py, no tools/ sibling), same constraint as
lib/ternux-welcome-gui.py, so the small PALETTES subset below is kept
inline and checked against the canonical table by
tests/palette_consistency.py instead of imported.
"""
import json
import subprocess
import threading
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk

PALETTES = {
    "green": dict(
        bg="#101816", surface="#17221e", fg="#e4f3eb", muted="#a4b8ad",
        accent="#39e68c", accent_dark="#08784c", border="#34483e",
    ),
    "crimson": dict(
        bg="#190f12", surface="#241419", fg="#f7e8eb", muted="#bfa0a6",
        accent="#e2425c", accent_dark="#c23350", border="#4a2a30",
    ),
}


def cli_path() -> Path:
    import os
    prefix = Path(os.environ.get("PREFIX", "/data/data/com.termux/files/usr"))
    for candidate in (Path(__file__).resolve().parent.parent / "bin/ternux", prefix / "bin/ternux"):
        if candidate.is_file():
            return candidate
    raise RuntimeError("ternux CLI not found")


def run_cli_json(*args: str) -> dict:
    completed = subprocess.run(
        [str(cli_path()), *args, "--json"], stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=15, check=False,
        start_new_session=True,
    )
    return json.loads(completed.stdout.decode("utf-8"))


def run_cli_action(*args: str, timeout: int) -> bool:
    try:
        completed = subprocess.run(
            [str(cli_path()), *args], stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=timeout, check=False,
            # Without this, the child inherits our controlling terminal, so
            # lib/auth.sh's startup-password prompt can still open /dev/tty
            # and block on a read nothing will ever answer (same fix as
            # lib/control_center.py's guest-start subprocess).
            start_new_session=True,
        )
        return completed.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


class GuestRow(Gtk.Box):
    def __init__(self, window: "ManagerWindow", name: str):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.window = window
        self.name = name
        self.get_style_context().add_class("guest-row")
        self.set_margin_top(4)
        self.set_margin_bottom(4)

        self.status_dot = Gtk.Label(label="●")
        self.status_dot.get_style_context().add_class("status-dot")
        self.pack_start(self.status_dot, False, False, 4)

        self.name_label = Gtk.Label(label=name.capitalize())
        self.name_label.set_xalign(0)
        self.name_label.get_style_context().add_class("guest-name")
        self.pack_start(self.name_label, True, True, 0)

        self.detail_label = Gtk.Label(label="")
        self.detail_label.set_xalign(1)
        self.detail_label.get_style_context().add_class("guest-detail")
        self.pack_start(self.detail_label, False, False, 4)

        self.action_button = Gtk.Button(label="Start")
        self.action_button.get_style_context().add_class("ternux-action")
        self.action_button.connect("clicked", self.on_action_clicked)
        self.pack_start(self.action_button, False, False, 0)

        self.running = False

    def update(self, running: bool, current_display):
        self.running = running
        self.status_dot.get_style_context().remove_class("status-running")
        self.status_dot.get_style_context().remove_class("status-stopped")
        self.status_dot.get_style_context().add_class("status-running" if running else "status-stopped")
        self.detail_label.set_text(f"display :{current_display}" if current_display is not None else "")
        self.action_button.set_label("Stop" if running else "Start")
        self.action_button.set_sensitive(True)

    def on_action_clicked(self, _button):
        self.action_button.set_sensitive(False)
        self.action_button.set_label("Stopping…" if self.running else "Starting…")
        operation = "stop" if self.running else "start"
        timeout = 130 if operation == "stop" else 310

        def worker():
            ok = run_cli_action(operation, self.name, timeout=timeout)
            GLib.idle_add(self.window.on_action_done, self.name, operation, ok)

        threading.Thread(target=worker, daemon=True).start()


class ManagerWindow(Gtk.Window):
    def __init__(self):
        super().__init__(title="Ternux Manager")
        self.get_style_context().add_class("ternux-manager")
        self.set_default_size(360, 420)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.connect("destroy", lambda *_: Gtk.main_quit())

        self.apply_css()

        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.add(outer)

        header = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        header.get_style_context().add_class("hero")
        title = Gtk.Label(label="Ternux")
        title.get_style_context().add_class("hero-title")
        title.set_xalign(0)
        header.pack_start(title, True, True, 0)
        refresh = Gtk.Button(label="⟳")
        refresh.get_style_context().add_class("close-action")
        refresh.connect("clicked", lambda *_: self.refresh())
        header.pack_start(refresh, False, False, 0)
        outer.pack_start(header, False, False, 0)

        self.summary_label = Gtk.Label(label="")
        self.summary_label.set_xalign(0)
        self.summary_label.get_style_context().add_class("body-copy")
        self.summary_label.set_margin_start(12)
        self.summary_label.set_margin_top(8)
        outer.pack_start(self.summary_label, False, False, 0)

        self.guest_list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.guest_list.set_margin_start(12)
        self.guest_list.set_margin_end(12)
        self.guest_list.set_margin_top(8)
        outer.pack_start(self.guest_list, True, True, 0)
        self.rows: dict[str, GuestRow] = {}

        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0)
        self.status_label.get_style_context().add_class("body-copy")
        self.status_label.set_margin_start(12)
        self.status_label.set_margin_bottom(8)
        outer.pack_start(self.status_label, False, False, 0)

        self.refresh()
        GLib.timeout_add_seconds(5, self.periodic_refresh)

    def apply_css(self):
        palette = PALETTES["green"]
        css = Gtk.CssProvider()
        css.load_from_data(("""
            window.ternux-manager {{ background-color: {bg}; color: {fg}; }}
            .hero {{ background-color: {surface}; padding: 10px 12px; }}
            .hero-title {{ color: {fg}; font-size: 16px; font-weight: 700; }}
            button.close-action {{ background: transparent; border: 0; color: {fg}; font-size: 16px; padding: 2px 8px; }}
            button.close-action:hover {{ background-color: rgba(255,255,255,.12); }}
            .body-copy {{ color: {muted}; font-size: 10px; }}
            .guest-row {{ border-bottom: 1px solid {border}; padding: 4px 0; }}
            .guest-name {{ color: {fg}; font-size: 12px; font-weight: 600; }}
            .guest-detail {{ color: {muted}; font-size: 9px; }}
            .status-dot {{ font-size: 10px; }}
            .status-running {{ color: {accent}; }}
            .status-stopped {{ color: {muted}; }}
            button.ternux-action {{ background-color: {accent}; color: {bg}; border: 0; border-radius: 6px; padding: 4px 10px; font-size: 10px; font-weight: 700; }}
            button.ternux-action:hover {{ background-color: {accent_dark}; color: {fg}; }}
        """.format(**palette)).encode("utf-8"))
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )

    def periodic_refresh(self):
        self.refresh()
        return True

    def refresh(self):
        try:
            status = run_cli_json("manager", "status")
            displays = run_cli_json("manager", "displays")
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError) as exc:
            self.status_label.set_text(f"Could not read manager state: {exc}")
            return
        running = status.get("running_desktops", [])
        self.summary_label.set_text(
            f"{status.get('installed_guest_count', 0)} guest(s) installed · {len(running)} running"
        )
        for entry in displays.get("guests", []):
            name = entry.get("name")
            if not name:
                continue
            row = self.rows.get(name)
            if row is None:
                row = GuestRow(self, name)
                self.rows[name] = row
                self.guest_list.pack_start(row, False, False, 0)
                row.show_all()
            if row.action_button.get_sensitive() or row.action_button.get_label() not in ("Starting…", "Stopping…"):
                row.update(bool(entry.get("running")), entry.get("current_display"))
        self.status_label.set_text("")

    def on_action_done(self, name: str, operation: str, ok: bool):
        if not ok:
            self.status_label.set_text(f"Could not {operation} {name}; check `tx {operation} {name}` for details.")
        self.refresh()
        return False


def main():
    ManagerWindow().show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
