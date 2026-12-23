#!/usr/bin/python3
"""Ternux Manager: the native GTK3 management window (not a browser tab).

Runs natively in Termux on the reserved native display (ADR-0005: display
:0 is reserved for the native Termux workspace and Control Center; guest
desktops start at :1). This is a local GTK front-end over the same `tx
manager` CLI the user could type themselves -- there is no network
listener and so no CSRF/bearer-token concern the way the
loopback browser Control Center has; the trust boundary is just "whoever
can run commands in this Termux session," same as any other desktop app.

Colors follow the Green colorway (ADR theme setting). This can't import
tools/ternux_palette.py: the installed layout is flat
($PREFIX/lib/ternux/*.py, no tools/ sibling), same constraint as
lib/ternux-welcome-gui.py, so the small PALETTES subset below is kept
inline and checked against the canonical table by
tests/palette_consistency.py instead of imported.
"""
import json
import os
import subprocess
import sys
import threading
import uuid

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk

sys.dont_write_bytecode = True  # leaves no __pycache__ in the installed lib/ternux
import manager_actions
from manager_actions import cli_path

CLIENT_ID = "gtk"
# Every CLI call this window makes names it, so the manager can refuse an
# operation that is not open to this client.
os.environ["TERNUX_MANAGER_CLIENT"] = CLIENT_ID

PALETTES = {
    "green": dict(
        bg="#101816", surface="#17221e", fg="#e4f3eb", muted="#a4b8ad",
        accent="#39e68c", accent_dark="#08784c", border="#34483e",
    ),
}


def active_colorway():
    return "green"


def run_cli_json(*args: str, timeout: int = 15) -> dict:
    completed = subprocess.run(
        [str(cli_path()), *args, "--json"], stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=timeout, check=False,
        start_new_session=True,
    )
    return json.loads(completed.stdout.decode("utf-8"))


def fetch_capabilities() -> dict | None:
    """Returns {operation_id: descriptor} from `manager.capabilities`, or
    None if the catalog could not be fetched (fail-open below, not
    fail-closed, so a transient CLI error doesn't disable every button)."""
    try:
        payload = run_cli_json("manager", "capabilities")
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
        return None
    operations = payload.get("operations")
    if not isinstance(operations, list):
        return None
    result = {}
    for descriptor in operations:
        if isinstance(descriptor, dict) and isinstance(descriptor.get("id"), str):
            result[descriptor["id"]] = descriptor
    return result


def operation_allowed(capabilities: dict | None, operation_id: str) -> bool:
    """True if `operation_id` is registered with "gtk" as an allowed
    client. capabilities=None (catalog fetch failed) fails open -- treat
    as allowed rather than disabling every action on a transient error.
    A successfully-fetched catalog that is simply missing the operation,
    or declares it without "gtk", fails closed."""
    if capabilities is None:
        return True
    descriptor = capabilities.get(operation_id)
    if descriptor is None:
        return False
    clients = descriptor.get("clients")
    return isinstance(clients, list) and "gtk" in clients


def install_job(response: dict) -> dict | None:
    """The job record inside a `manager.job.status` reply, or None when the
    job is unknown. The record sits under the reply's `result` key."""
    result = response.get("result")
    if not isinstance(result, dict) or result.get("found") is not True:
        return None
    job = result.get("job")
    return job if isinstance(job, dict) else None


def current_guest_plan_id(name: str) -> str | None:
    """Fetches a guest's current manager.guest.* plan_id fresh (never
    cached), since the typed CLI operation rejects a stale one."""
    try:
        snapshot = run_cli_json("manager", "guests")
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
        return None
    for row in snapshot.get("guests") or []:
        if isinstance(row, dict) and row.get("name") == name:
            plan_id = row.get("plan_id")
            return plan_id if isinstance(plan_id, str) else None
    return None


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

        self.restart_button = Gtk.Button(label="⟳")
        self.restart_button.set_tooltip_text("Restart")
        self.restart_button.get_style_context().add_class("ternux-restart")
        self.restart_button.connect("clicked", self.on_restart_clicked)
        self.pack_start(self.restart_button, False, False, 0)

        self.action_button = Gtk.Button(label="Start")
        self.action_button.get_style_context().add_class("ternux-action")
        self.action_button.connect("clicked", self.on_action_clicked)
        self.pack_start(self.action_button, False, False, 0)

        self.uninstall_button = Gtk.Button(label="🗑")
        self.uninstall_button.set_tooltip_text("Uninstall")
        self.uninstall_button.get_style_context().add_class("ternux-uninstall")
        self.uninstall_button.connect("clicked", self.on_uninstall_clicked)
        self.pack_start(self.uninstall_button, False, False, 0)

        self.running = False

    def update(self, running: bool, current_display):
        self.running = running
        self.status_dot.get_style_context().remove_class("status-running")
        self.status_dot.get_style_context().remove_class("status-stopped")
        self.status_dot.get_style_context().add_class("status-running" if running else "status-stopped")
        self.detail_label.set_text(f"display :{current_display}" if current_display is not None else "")
        self.action_button.set_label("Stop" if running else "Start")
        action_operation = "manager.guest.stop" if running else "manager.guest.start"
        action_allowed = operation_allowed(self.window.capabilities, action_operation)
        self.action_button.set_sensitive(action_allowed)
        self.action_button.set_tooltip_text(None if action_allowed else "Not available to the native Manager")
        restart_allowed = operation_allowed(self.window.capabilities, "manager.guest.restart")
        self.restart_button.set_sensitive(restart_allowed)
        self.restart_button.set_tooltip_text("Restart" if restart_allowed else "Not available to the native Manager")
        uninstall_allowed = operation_allowed(self.window.capabilities, "manager.guest.uninstall")
        self.uninstall_button.set_sensitive(uninstall_allowed)
        self.uninstall_button.set_tooltip_text("Uninstall" if uninstall_allowed else "Not available to the native Manager")

    def _run_action(self, operation: str, busy_label: str, timeout: int):
        self.action_button.set_sensitive(False)
        self.restart_button.set_sensitive(False)
        self.uninstall_button.set_sensitive(False)
        self.action_button.set_label(busy_label)

        def worker():
            plan_id = current_guest_plan_id(self.name)
            ok = plan_id is not None and run_cli_action(
                "manager", "guest", operation, self.name, plan_id,
                "--idempotency-key", uuid.uuid4().hex, timeout=timeout
            )
            GLib.idle_add(self.window.on_action_done, self.name, operation, ok)

        threading.Thread(target=worker, daemon=True).start()

    def on_action_clicked(self, _button):
        operation = "stop" if self.running else "start"
        busy_label = "Stopping…" if self.running else "Starting…"
        timeout = 130 if operation == "stop" else 310
        self._run_action(operation, busy_label, timeout)

    def on_uninstall_clicked(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self.window,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text=f"Permanently delete '{self.name}'?",
        )
        dialog.format_secondary_text(
            "This removes the guest and all of its files. This cannot be undone."
        )
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        delete_button = dialog.add_button("Delete", Gtk.ResponseType.OK)
        delete_button.get_style_context().add_class("destructive-action")
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.OK:
            return
        self.action_button.set_sensitive(False)
        self.restart_button.set_sensitive(False)
        self.uninstall_button.set_sensitive(False)
        self.uninstall_button.set_label("…")

        def worker():
            plan_id = current_guest_plan_id(self.name)
            ok = plan_id is not None and run_cli_action(
                "manager", "guest", "uninstall", self.name, plan_id,
                "--idempotency-key", uuid.uuid4().hex, timeout=130
            )
            GLib.idle_add(self.window.on_action_done, self.name, "uninstall", ok)

        threading.Thread(target=worker, daemon=True).start()

    def on_restart_clicked(self, _button):
        # `tx restart` is stop + a short delay + start, so it needs at least
        # as long as a plain start -- bounding it any tighter would make a
        # legitimate restart look like a failure.
        self._run_action("restart", "Restarting…", timeout=310)


class ManagerServiceSection(Gtk.Box):
    """Wraps `tx manager start/stop/boot` -- the optional, always-opt-in
    managerd.py supervisor and its Termux:Boot autostart toggle (MANAGER-003/004).
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")
        self.boot_enabled = False

        header = Gtk.Label(label="Manager service")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        self.pack_start(header, False, False, 0)

        self.boot_label = Gtk.Label(label="")
        self.boot_label.set_xalign(0)
        self.boot_label.get_style_context().add_class("body-copy")
        self.pack_start(self.boot_label, False, False, 0)

        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.start_button = Gtk.Button(label="Start")
        self.start_button.connect("clicked", lambda *_: self._run(["manager", "start"], "start", 30))
        row.pack_start(self.start_button, False, False, 0)
        self.stop_button = Gtk.Button(label="Stop")
        self.stop_button.connect("clicked", lambda *_: self._run(["manager", "stop"], "stop", 30))
        row.pack_start(self.stop_button, False, False, 0)
        self.boot_button = Gtk.Button(label="Enable boot")
        self.boot_button.connect("clicked", self._on_boot_clicked)
        row.pack_start(self.boot_button, False, False, 0)
        self.pack_start(row, False, False, 0)

        self.refresh()

    def _on_boot_clicked(self, _button):
        action = "disable" if self.boot_enabled else "enable"
        self._run(["manager", "boot", action], f"boot {action}", 15)

    def _run(self, args: list, label: str, timeout: int):
        for button in (self.start_button, self.stop_button, self.boot_button):
            button.set_sensitive(False)

        def worker():
            ok = run_cli_action(*args, timeout=timeout)
            GLib.idle_add(self._on_done, label, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, label: str, ok: bool):
        for button in (self.start_button, self.stop_button, self.boot_button):
            button.set_sensitive(True)
        if not ok:
            self.window.status_label.set_text(f"Manager {label} failed; check `tx manager {label}` for details.")
        self.refresh()
        return False

    def refresh(self):
        def worker():
            try:
                boot = run_cli_json("manager", "boot", "status")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                boot = None
            GLib.idle_add(self._apply_refresh, boot)

        threading.Thread(target=worker, daemon=True).start()

    def _apply_refresh(self, boot: dict | None):
        self.boot_enabled = bool(boot) and boot.get("enabled") == "yes"
        self.boot_label.set_text(f"Boot autostart: {'enabled' if self.boot_enabled else 'disabled'}")
        self.boot_button.set_label("Disable boot" if self.boot_enabled else "Enable boot")
        capabilities = self.window.capabilities
        self.start_button.set_sensitive(operation_allowed(capabilities, "manager.start"))
        self.stop_button.set_sensitive(operation_allowed(capabilities, "manager.stop"))
        boot_operation = "manager.boot.disable" if self.boot_enabled else "manager.boot.enable"
        self.boot_button.set_sensitive(operation_allowed(capabilities, boot_operation))
        return False


class SSHSection(Gtk.Box):
    """Wraps `tx manager ssh`/`.enroll`/`.start`/`.stop` (GUI-004) --
    loopback-only SSH, the same CLI operations `lib/manager/ssh.sh`
    already exposes, modeled on ManagerServiceSection's pattern.
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")

        header = Gtk.Label(label="SSH")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        self.pack_start(header, False, False, 0)

        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0)
        self.status_label.set_line_wrap(True)
        self.status_label.get_style_context().add_class("body-copy")
        self.pack_start(self.status_label, False, False, 0)

        start_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.start_button = Gtk.Button(label="Start")
        self.start_button.connect("clicked", lambda *_: self._run_lifecycle("start"))
        start_row.pack_start(self.start_button, False, False, 0)
        self.stop_button = Gtk.Button(label="Stop")
        self.stop_button.connect("clicked", lambda *_: self._run_lifecycle("stop"))
        start_row.pack_start(self.stop_button, False, False, 0)
        self.pack_start(start_row, False, False, 0)

        enroll_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.key_entry = Gtk.Entry()
        self.key_entry.set_placeholder_text("ssh-ed25519 AAAA... [comment]")
        self.key_entry.set_hexpand(True)
        enroll_row.pack_start(self.key_entry, True, True, 0)
        self.enroll_button = Gtk.Button(label="Enroll key")
        self.enroll_button.connect("clicked", self._on_enroll_clicked)
        enroll_row.pack_start(self.enroll_button, False, False, 0)
        self.pack_start(enroll_row, False, False, 0)

        self.refresh()

    def _buttons(self):
        return (self.start_button, self.stop_button, self.enroll_button)

    def _run_lifecycle(self, verb: str):
        for button in self._buttons():
            button.set_sensitive(False)

        def worker():
            ok = run_cli_action("manager", "ssh", verb, timeout=15)
            GLib.idle_add(self._on_done, verb, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_enroll_clicked(self, _button):
        key = self.key_entry.get_text().strip()
        if not key:
            return
        for button in self._buttons():
            button.set_sensitive(False)

        def worker():
            ok = run_cli_action("manager", "ssh", "enroll", "--key", key, timeout=15)
            GLib.idle_add(self._on_done, "enroll", ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, label: str, ok: bool):
        if ok and label == "enroll":
            self.key_entry.set_text("")
        if not ok:
            self.window.status_label.set_text(f"SSH {label} failed; check `tx manager ssh {label}` for details.")
        self.refresh()
        return False

    def refresh(self):
        def worker():
            try:
                status = run_cli_json("manager", "ssh")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                status = {}
            GLib.idle_add(self._apply_refresh, status)

        threading.Thread(target=worker, daemon=True).start()

    def _apply_refresh(self, status: dict):
        installed = status.get("sshd_installed")
        running = status.get("sshd_running")
        port = status.get("port")
        keys = status.get("authorized_keys_entry_count")
        if installed is None:
            self.status_label.set_text("SSH status unavailable; check `tx manager ssh`.")
        else:
            self.status_label.set_text(
                f"sshd: {'installed' if installed else 'not installed'} · "
                f"{'running' if running else 'stopped'}"
                + (f" · port {port}" if running and port else "")
                + (f" · {keys} enrolled key(s)" if keys is not None else "")
            )
        capabilities = self.window.capabilities
        self.start_button.set_sensitive(operation_allowed(capabilities, "manager.ssh.start"))
        self.stop_button.set_sensitive(operation_allowed(capabilities, "manager.ssh.stop"))
        self.enroll_button.set_sensitive(operation_allowed(capabilities, "manager.ssh.enroll"))
        return False


class BackendSection(Gtk.Box):
    """Wraps `tx manager backend show/set/update` -- the GPU route guests and the
    native :0 desktop (GUI-001) both read from the same stored state.
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")

        header = Gtk.Label(label="GPU backend")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        self.pack_start(header, False, False, 0)

        self.info_label = Gtk.Label(label="")
        self.info_label.set_xalign(0)
        self.info_label.get_style_context().add_class("body-copy")
        self.pack_start(self.info_label, False, False, 0)

        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.combo = Gtk.ComboBoxText()
        for option in ("auto", "zink", "virgl"):
            self.combo.append_text(option)
        self.combo.set_active(0)
        row.pack_start(self.combo, False, False, 0)
        self.set_button = Gtk.Button(label="Set")
        self.set_button.connect("clicked", self._on_set_clicked)
        row.pack_start(self.set_button, False, False, 0)
        self.update_button = Gtk.Button(label="Update driver")
        self.update_button.connect(
            "clicked", lambda *_: self._run(["manager", "backend", "update"], "update", 7200),
        )
        row.pack_start(self.update_button, False, False, 0)
        self.pack_start(row, False, False, 0)

        self.refresh()

    def _on_set_clicked(self, _button):
        choice = self.combo.get_active_text() or "auto"
        self._run(["manager", "backend", "set", choice], "set", 60)

    def _run(self, args: list, label: str, timeout: int):
        for button in (self.set_button, self.update_button):
            button.set_sensitive(False)

        def worker():
            ok = run_cli_action(*args, timeout=timeout)
            GLib.idle_add(self._on_done, label, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, label: str, ok: bool):
        for button in (self.set_button, self.update_button):
            button.set_sensitive(True)
        if not ok:
            self.window.status_label.set_text(f"Backend {label} failed; check `tx backend {label}` for details.")
        self.refresh()
        return False

    def refresh(self):
        def worker():
            try:
                info = run_cli_json("manager", "backend", "show")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                info = {}
            GLib.idle_add(self._apply_refresh, info)

        threading.Thread(target=worker, daemon=True).start()

    def _apply_refresh(self, info: dict):
        backend, gpu = info.get("backend", "?"), info.get("gpu", "?")
        self.info_label.set_text(f"Current: {backend} ({gpu})")
        self.set_button.set_sensitive(operation_allowed(self.window.capabilities, "manager.backend.set"))
        self.update_button.set_sensitive(operation_allowed(self.window.capabilities, "manager.backend.update"))
        return False


class DiagnosticsSection(Gtk.Box):
    """Wraps `tx manager doctor` -- the same read-only checks as `tx
    doctor`, surfaced in the native GUI (GUI-002 Phase E). No category,
    guest, --quick or --strict filtering here; that stays CLI-only via
    `tx doctor` directly.
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")

        header = Gtk.Label(label="Diagnostics")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        self.pack_start(header, False, False, 0)

        self.summary_label = Gtk.Label(label="Not run yet.")
        self.summary_label.set_xalign(0)
        self.summary_label.get_style_context().add_class("body-copy")
        self.pack_start(self.summary_label, False, False, 0)

        self.run_button = Gtk.Button(label="Run diagnostics")
        self.run_button.connect("clicked", self._on_run_clicked)
        self.pack_start(self.run_button, False, False, 0)

        self.issues_label = Gtk.Label(label="")
        self.issues_label.set_xalign(0)
        self.issues_label.set_line_wrap(True)
        self.issues_label.get_style_context().add_class("body-copy")
        self.pack_start(self.issues_label, False, False, 0)

        self.refresh()

    def _on_run_clicked(self, _button):
        self.run_button.set_sensitive(False)
        self.summary_label.set_text("Running...")

        def worker():
            try:
                result = run_cli_json("manager", "doctor", timeout=60)
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                result = None
            GLib.idle_add(self._on_done, result)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, result: dict | None):
        self.refresh()
        if result is None:
            self.summary_label.set_text("Diagnostics failed; check `tx doctor` for details.")
            self.issues_label.set_text("")
            return False
        summary = result.get("summary") or {}
        status = result.get("status", "?")
        self.summary_label.set_text(
            f"Status: {status} · ok {summary.get('ok', 0)} · warn {summary.get('warn', 0)} · fail {summary.get('fail', 0)}"
        )
        issues = result.get("issues") or []
        self.issues_label.set_text("\n".join(str(issue) for issue in issues) if issues else "No issues found.")
        return False

    def refresh(self):
        self.run_button.set_sensitive(operation_allowed(self.window.capabilities, "manager.doctor"))


# The 4 maintained desktop profiles (docs/project/IMPLEMENTATION-STATUS.md);
# other named recipes and generic OCI images stay CLI-only for now (`tx
# distro search`/`image-install`), matching this wizard's deliberately
# narrow v1 scope -- a full profile/workload picker is a separate,
# larger piece of work, not this slice's job.
INSTALL_DISTROS = ["debian", "ubuntu", "kali", "alpine"]


class NewScheduleDialog(Gtk.Dialog):
    """New scheduled job dialog for ScheduleSection's "New job..." button,
    wrapping manager.schedule.create (SCHED-001 second slice). The
    operation dropdown only offers the same allowlisted operation IDs
    lib/manager/cron.sh's TNX_SCHEDULE_ALLOWED_OPERATIONS enforces
    server-side -- this dialog cannot submit anything that allowlist
    would reject anyway, it just avoids a round-trip rejection for the
    common case. This is a fast, synchronous CLI call (unlike guest
    install), so there is no job-status polling: success closes the
    dialog immediately, failure keeps it open with an error.
    """

    OPERATIONS = ["manager.backup.create"]

    def __init__(self, window: "ManagerWindow"):
        super().__init__(title="New scheduled job", transient_for=window, modal=True)
        # Not `self.window`: GtkDialog's C struct already has a `window`
        # field (its parent GtkWindow), which PyGObject exposes read-only,
        # so assigning it raises RuntimeError: field is not writable. The
        # Gtk.Box-based sections are unaffected, which is why only the two
        # Gtk.Dialog subclasses broke -- and because the exception was
        # raised inside a GTK signal handler, PyGObject printed it and
        # carried on, so the buttons simply looked dead.
        self.manager = window
        self.set_default_size(340, 0)

        box = self.get_content_area()
        box.set_spacing(6)
        box.set_border_width(12)

        box.pack_start(Gtk.Label(label="Job ID (lowercase letters, digits, hyphens):", xalign=0), False, False, 0)
        self.id_entry = Gtk.Entry()
        self.id_entry.set_placeholder_text("e.g. weekly-report")
        box.pack_start(self.id_entry, False, False, 0)

        box.pack_start(Gtk.Label(label="Name:", xalign=0), False, False, 0)
        self.name_entry = Gtk.Entry()
        box.pack_start(self.name_entry, False, False, 0)

        box.pack_start(Gtk.Label(label="Operation:", xalign=0), False, False, 0)
        self.operation_combo = Gtk.ComboBoxText()
        for operation_id in self.OPERATIONS:
            self.operation_combo.append(operation_id, operation_id)
        self.operation_combo.set_active(0)
        box.pack_start(self.operation_combo, False, False, 0)

        box.pack_start(Gtk.Label(label="Schedule (five-field cron expression):", xalign=0), False, False, 0)
        self.schedule_entry = Gtk.Entry()
        self.schedule_entry.set_text("0 3 * * *")
        box.pack_start(self.schedule_entry, False, False, 0)

        box.pack_start(Gtk.Label(label="Timezone (blank = device's current zone):", xalign=0), False, False, 0)
        self.timezone_entry = Gtk.Entry()
        box.pack_start(self.timezone_entry, False, False, 0)

        self.enabled_check = Gtk.CheckButton(label="Enable immediately")
        box.pack_start(self.enabled_check, False, False, 0)

        self.status_label = Gtk.Label(label="", xalign=0)
        self.status_label.set_line_wrap(True)
        box.pack_start(self.status_label, False, False, 0)

        self.cancel_button = self.add_button("Cancel", Gtk.ResponseType.CANCEL)
        self.create_button = self.add_button("Create", Gtk.ResponseType.OK)
        self.create_button.get_style_context().add_class("suggested-action")
        self.connect("response", self._on_response)
        self.show_all()

    def run_and_destroy(self):
        self.run()
        self.destroy()

    def _fields(self):
        return (
            self.id_entry, self.name_entry, self.operation_combo,
            self.schedule_entry, self.timezone_entry, self.enabled_check,
            self.cancel_button, self.create_button,
        )

    def _on_response(self, _dialog, response):
        if response != Gtk.ResponseType.OK:
            return
        job_id = self.id_entry.get_text().strip()
        name = self.name_entry.get_text().strip()
        operation_id = self.operation_combo.get_active_id()
        schedule = self.schedule_entry.get_text().strip()
        timezone = self.timezone_entry.get_text().strip()
        if not job_id or not name or not schedule or not operation_id:
            self.status_label.set_text("Job ID, name, and schedule are required.")
            return
        for field in self._fields():
            field.set_sensitive(False)
        self.create_button.set_label("Creating…")

        def worker():
            args = [
                "manager", "schedule", "create",
                "--id", job_id, "--name", name,
                "--operation", operation_id, "--schedule", schedule,
            ]
            if timezone:
                args += ["--timezone", timezone]
            if self.enabled_check.get_active():
                args.append("--enabled")
            ok = run_cli_action(*args, timeout=15)
            GLib.idle_add(self._on_done, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, ok: bool):
        if ok:
            self.destroy()
            return False
        self.status_label.set_text("Could not create the job; check `tx manager schedule create` for details.")
        self.create_button.set_label("Create")
        for field in self._fields():
            field.set_sensitive(True)
        return False


class ScheduleRow(Gtk.Box):
    def __init__(self, window: "ManagerWindow", section: "ScheduleSection", job: dict):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.window = window
        self.section = section
        self.job_id = job.get("id", "")
        enabled = bool(job.get("enabled"))

        label = Gtk.Label(
            label=(
                f"{job.get('name', self.job_id)} — {job.get('schedule', '')} "
                f"({job.get('timezone', '')}) · {'enabled' if enabled else 'disabled'}"
            ),
            xalign=0,
        )
        label.set_line_wrap(True)
        self.pack_start(label, True, True, 0)

        self.toggle_button = Gtk.Button(label="Disable" if enabled else "Enable")
        self.toggle_button.connect("clicked", self._on_toggle)
        self.pack_start(self.toggle_button, False, False, 0)

        self.remove_button = Gtk.Button(label="Remove")
        self.remove_button.connect("clicked", self._on_remove)
        self.pack_start(self.remove_button, False, False, 0)

        capabilities = window.capabilities
        self.toggle_button.set_sensitive(operation_allowed(
            capabilities, "manager.schedule.disable" if enabled else "manager.schedule.enable"
        ))
        self.remove_button.set_sensitive(operation_allowed(capabilities, "manager.schedule.remove"))

    def _busy(self):
        self.toggle_button.set_sensitive(False)
        self.remove_button.set_sensitive(False)

    def _on_toggle(self, _button):
        verb = "disable" if self.toggle_button.get_label() == "Disable" else "enable"
        self._busy()

        def worker():
            run_cli_action("manager", "schedule", verb, "--id", self.job_id, timeout=15)
            GLib.idle_add(self.section.refresh)

        threading.Thread(target=worker, daemon=True).start()

    def _on_remove(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self.window,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text=f"Remove scheduled job '{self.job_id}'?",
        )
        dialog.format_secondary_text(
            "This deletes the crontab trigger (if enabled) and the job's record. This cannot be undone."
        )
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        remove_button = dialog.add_button("Remove", Gtk.ResponseType.OK)
        remove_button.get_style_context().add_class("destructive-action")
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.OK:
            return
        self._busy()

        def worker():
            run_cli_action("manager", "schedule", "remove", "--id", self.job_id, timeout=15)
            GLib.idle_add(self.section.refresh)

        threading.Thread(target=worker, daemon=True).start()


class BackupRow(Gtk.Box):
    def __init__(self, window: "ManagerWindow", section: "BackupSection", backup: dict):
        super().__init__(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.window = window
        self.section = section
        self.backup_id = backup.get("id", "?")
        self.manifest_hash = backup.get("manifest_hash")

        label = Gtk.Label(label=self.backup_id, xalign=0)
        label.set_line_wrap(True)
        self.pack_start(label, True, True, 0)

        self.restore_button = Gtk.Button(label="Restore")
        self.restore_button.connect("clicked", self._on_restore)
        self.pack_start(self.restore_button, False, False, 0)
        if not self.manifest_hash:
            self.restore_button.set_sensitive(False)
        else:
            self.restore_button.set_sensitive(
                operation_allowed(window.capabilities, "manager.backup.restore")
            )

        self.remove_button = Gtk.Button(label="Remove")
        self.remove_button.connect("clicked", self._on_remove)
        self.pack_start(self.remove_button, False, False, 0)
        self.remove_button.set_sensitive(operation_allowed(window.capabilities, "manager.backup.remove"))

    def _on_remove(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self.window,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text=f"Permanently delete backup '{self.backup_id}'?",
        )
        dialog.format_secondary_text("This cannot be undone.")
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        remove_button = dialog.add_button("Delete", Gtk.ResponseType.OK)
        remove_button.get_style_context().add_class("destructive-action")
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.OK:
            return
        self.restore_button.set_sensitive(False)
        self.remove_button.set_sensitive(False)

        def worker():
            ok = run_cli_action("manager", "backup", "remove", self.backup_id, timeout=15)
            GLib.idle_add(self._on_remove_done, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_remove_done(self, ok: bool):
        if not ok:
            self.window.status_label.set_text(
                "Backup removal failed; check `tx manager backup remove` for details."
            )
        self.section.refresh()
        return False

    def _on_restore(self, _button):
        dialog = Gtk.MessageDialog(
            transient_for=self.window,
            modal=True,
            message_type=Gtk.MessageType.WARNING,
            buttons=Gtk.ButtonsType.NONE,
            text=f"Restore backup '{self.backup_id}'?",
        )
        dialog.format_secondary_text(
            "This overwrites ternux's current configuration with this backup's contents. "
            "It is refused if it would overwrite a running guest's profile."
        )
        dialog.add_button("Cancel", Gtk.ResponseType.CANCEL)
        restore_button = dialog.add_button("Restore", Gtk.ResponseType.OK)
        restore_button.get_style_context().add_class("destructive-action")
        response = dialog.run()
        dialog.destroy()
        if response != Gtk.ResponseType.OK:
            return
        self.restore_button.set_sensitive(False)

        def worker():
            ok = run_cli_action("manager", "backup", "restore", "--apply", self.manifest_hash, timeout=30)
            GLib.idle_add(self._on_done, ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_done(self, ok: bool):
        if not ok:
            self.window.status_label.set_text(
                "Backup restore failed; check `tx manager backup restore` for details."
            )
        self.section.refresh()
        return False


class BackupSection(Gtk.Box):
    """Native GTK panel wrapping `tx manager backup`'s read-only inventory,
    `backup create`, `backup restore --apply`, and `backup recover`.
    Mirrors ScheduleSection's list-of-rows pattern. Restore is confirmed
    through a modal dialog since it overwrites ternux's own configuration
    state (never a guest's actual PRoot rootfs, which stays out of scope --
    see lib/manager/backup.sh's own allowlist).
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")

        header_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        header = Gtk.Label(label="Backup")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        header_row.pack_start(header, True, True, 0)
        self.recover_button = Gtk.Button(label="Recover")
        self.recover_button.connect("clicked", self._on_recover_clicked)
        header_row.pack_start(self.recover_button, False, False, 0)
        self.create_button = Gtk.Button(label="Create backup")
        self.create_button.connect("clicked", self._on_create_clicked)
        header_row.pack_start(self.create_button, False, False, 0)
        self.pack_start(header_row, False, False, 0)

        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0)
        self.status_label.set_line_wrap(True)
        self.status_label.get_style_context().add_class("body-copy")
        self.pack_start(self.status_label, False, False, 0)

        self.backup_list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.pack_start(self.backup_list, False, False, 0)

        self.refresh()

    def _buttons(self):
        return (self.recover_button, self.create_button)

    def _on_create_clicked(self, _button):
        for button in self._buttons():
            button.set_sensitive(False)
        self.create_button.set_label("Creating…")

        def worker():
            ok = run_cli_action("manager", "backup", "create", timeout=30)
            GLib.idle_add(self._on_action_done, "create", ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_recover_clicked(self, _button):
        for button in self._buttons():
            button.set_sensitive(False)

        def worker():
            ok = run_cli_action("manager", "backup", "recover", timeout=30)
            GLib.idle_add(self._on_action_done, "recover", ok)

        threading.Thread(target=worker, daemon=True).start()

    def _on_action_done(self, label: str, ok: bool):
        self.create_button.set_label("Create backup")
        if not ok:
            self.window.status_label.set_text(
                f"Backup {label} failed; check `tx manager backup {label}` for details."
            )
        self.refresh()
        return False

    def refresh(self):
        def worker():
            try:
                result = run_cli_json("manager", "backup")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                result = {}
            GLib.idle_add(self._apply_refresh, result)

        threading.Thread(target=worker, daemon=True).start()

    def _apply_refresh(self, result: dict):
        backups = result.get("backups") if isinstance(result.get("backups"), list) else None

        for child in list(self.backup_list.get_children()):
            self.backup_list.remove(child)
        if backups is None:
            self.status_label.set_text("Backup status unavailable; check `tx manager backup`.")
        elif not backups:
            self.status_label.set_text("No backups yet.")
        else:
            self.status_label.set_text(f"{len(backups)} backup(s); newest last.")
            for backup in backups:
                self.backup_list.pack_start(BackupRow(self.window, self, backup), False, False, 0)
        self.backup_list.show_all()

        capabilities = self.window.capabilities
        self.create_button.set_sensitive(operation_allowed(capabilities, "manager.backup.create"))
        self.recover_button.set_sensitive(operation_allowed(capabilities, "manager.backup.recover"))
        return False


class ScheduleSection(Gtk.Box):
    """Native GTK panel for the general multi-job scheduler (SCHED-001
    second slice). Lists every job `manager.schedule.list` reports --
    whether created here or through the legacy `cron enable --job
    backup-create` path -- with per-job enable/disable/remove and a "New
    job..." dialog wrapping manager.schedule.create. Mirrors SSHSection's
    CLI-wrapping pattern: this panel never parses cron syntax or writes
    crontab itself, it only calls the same typed CLI operations `tx
    manager schedule` already validates and executes.
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.get_style_context().add_class("gui-section")

        header_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        header = Gtk.Label(label="Scheduled Jobs")
        header.set_xalign(0)
        header.get_style_context().add_class("section-title")
        header_row.pack_start(header, True, True, 0)
        self.new_button = Gtk.Button(label="New job…")
        self.new_button.connect("clicked", self._on_new_clicked)
        header_row.pack_start(self.new_button, False, False, 0)
        self.pack_start(header_row, False, False, 0)

        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0)
        self.status_label.set_line_wrap(True)
        self.status_label.get_style_context().add_class("body-copy")
        self.pack_start(self.status_label, False, False, 0)

        self.job_list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.pack_start(self.job_list, False, False, 0)

        self.refresh()

    def _on_new_clicked(self, _button):
        dialog = NewScheduleDialog(self.window)
        dialog.run_and_destroy()
        self.refresh()

    def refresh(self):
        def worker():
            try:
                result = run_cli_json("manager", "schedule", "list")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                result = {}
            GLib.idle_add(self._apply_refresh, result)

        threading.Thread(target=worker, daemon=True).start()

    def _apply_refresh(self, result: dict):
        jobs = result.get("jobs") if isinstance(result.get("jobs"), list) else None

        for child in list(self.job_list.get_children()):
            self.job_list.remove(child)
        if jobs is None:
            self.status_label.set_text("Scheduled-job status unavailable; check `tx manager schedule list`.")
        elif not jobs:
            self.status_label.set_text("No scheduled jobs.")
        else:
            self.status_label.set_text(f"{len(jobs)} scheduled job(s).")
            for job in jobs:
                self.job_list.pack_start(ScheduleRow(self.window, self, job), False, False, 0)
        self.job_list.show_all()

        capabilities = self.window.capabilities
        self.new_button.set_sensitive(operation_allowed(capabilities, "manager.schedule.create"))
        return False


class InstallWizardDialog(Gtk.Dialog):
    """GUI-002 Phase D: the install wizard. Wraps manager.guest.install
    --background the same way GuestRow.on_uninstall_clicked wraps
    manager.guest.uninstall -- this dialog's own Install button is the
    real confirmation gate, matching that operation's model. Unlike
    uninstall, install is multi-minute and network-dependent, so it
    always runs through --background and polls manager.job.status for
    progress instead of blocking synchronously.
    """

    def __init__(self, window: "ManagerWindow"):
        super().__init__(title="Install a guest", transient_for=window, modal=True)
        # See NewScheduleDialog: `self.window` collides with GtkDialog's
        # own read-only `window` struct field.
        self.manager = window
        self.job_id: str | None = None
        self._poll_source: int | None = None
        # A worker may answer after the dialog is destroyed.
        self._closed = False
        self.set_default_size(320, 0)

        box = self.get_content_area()
        box.set_spacing(8)
        box.set_border_width(12)

        box.pack_start(Gtk.Label(label="Choose a distro to install:", xalign=0), False, False, 0)
        self.distro_combo = Gtk.ComboBoxText()
        for name in INSTALL_DISTROS:
            self.distro_combo.append(name, name.capitalize())
        self.distro_combo.set_active(0)
        box.pack_start(self.distro_combo, False, False, 0)

        self.status_label = Gtk.Label(label="", xalign=0)
        self.status_label.set_line_wrap(True)
        box.pack_start(self.status_label, False, False, 0)

        self.cancel_button = self.add_button("Cancel", Gtk.ResponseType.CANCEL)
        self.install_button = self.add_button("Install", Gtk.ResponseType.OK)
        self.install_button.get_style_context().add_class("suggested-action")
        self.connect("response", self._on_response)
        self.show_all()

    def run_and_destroy(self):
        # Install answers with OK, which would end run() and destroy the
        # progress view just as the job starts.
        while self.run() == Gtk.ResponseType.OK:
            pass
        self._closed = True
        if self._poll_source is not None:
            GLib.source_remove(self._poll_source)
        self.destroy()

    def _on_response(self, _dialog, response):
        if response != Gtk.ResponseType.OK or self.job_id is not None:
            return
        distro = self.distro_combo.get_active_id()
        if not distro:
            return
        self.distro_combo.set_sensitive(False)
        self.cancel_button.set_sensitive(False)
        self.install_button.set_sensitive(False)
        self.install_button.set_label("Starting…")
        self.status_label.set_text(f"Starting {distro} install…")

        def worker():
            try:
                result = run_cli_json(
                    "manager", "guest", "install", distro,
                    "--idempotency-key", uuid.uuid4().hex, "--background", timeout=15,
                )
                job_id = result.get("job_id") if result.get("status") == "accepted" else None
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                job_id = None
            GLib.idle_add(self._on_started, job_id)

        threading.Thread(target=worker, daemon=True).start()

    def _on_started(self, job_id: str | None):
        if job_id is None:
            self.status_label.set_text("Could not start the install; check `tx manager guest install` for details.")
            self.cancel_button.set_sensitive(True)
            self.cancel_button.set_label("Close")
            return False
        self.job_id = job_id
        # The install runs as its own durable job, so closing this window
        # never stops it; leaving Close disabled only trapped the user.
        self.cancel_button.set_sensitive(True)
        self.cancel_button.set_label("Close")
        self.status_label.set_text(f"Install job {job_id[:8]}… queued.")
        self._poll_source = GLib.timeout_add_seconds(2, self._poll)
        return False

    def _poll(self):
        """One-shot timer: reads the job off the GTK thread; _apply_poll
        schedules the next read only once this one has answered."""
        self._poll_source = None

        def worker():
            try:
                job = install_job(run_cli_json("manager", "job", "status", self.job_id, timeout=10))
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
                job = None
            GLib.idle_add(self._apply_poll, job)

        threading.Thread(target=worker, daemon=True).start()
        return False

    def _apply_poll(self, job: dict | None):
        if self._closed:
            return False
        if job is None:
            self.status_label.set_text(f"Install job {self.job_id[:8]}… status unavailable; check `tx manager job status {self.job_id}`.")
            self._poll_source = GLib.timeout_add_seconds(2, self._poll)
            return False
        state, phase = job.get("state"), job.get("phase", "")
        self.status_label.set_text(f"Install job {self.job_id[:8]}…: {state} ({phase})")
        if state in ("SUCCEEDED", "FAILED", "CANCELLED", "INTERRUPTED"):
            self.manager.refresh()
            return False
        self._poll_source = GLib.timeout_add_seconds(2, self._poll)
        return False


class OperationDialog(Gtk.Dialog):
    """Form, confirmation and result for one row of the shared operation
    table. A change needs a press of its own button, whose label says so; a
    read without parameters runs as soon as the dialog opens."""

    def __init__(self, window: "ManagerWindow", action: manager_actions.Action):
        super().__init__(title=action.label, transient_for=window, modal=True)
        # See NewScheduleDialog for why this is not called `window`.
        self.manager = window
        self.action = action
        self.inputs: dict = {}
        self.options: dict[str, list] = {}
        self._closed = False
        self.set_default_size(420, 0)

        box = self.get_content_area()
        box.set_spacing(8)
        box.set_border_width(12)
        command = Gtk.Label(label=manager_actions.command_text(action), xalign=0)
        command.set_line_wrap(True)
        command.set_selectable(True)
        box.pack_start(command, False, False, 0)
        self.form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        box.pack_start(self.form, False, False, 0)
        if action.warning:
            warning = Gtk.Label(label=action.warning, xalign=0)
            warning.set_line_wrap(True)
            box.pack_start(warning, False, False, 0)
        self.status = Gtk.Label(label="", xalign=0)
        self.status.set_line_wrap(True)
        box.pack_start(self.status, False, False, 0)
        self.output = Gtk.TextView()
        self.output.set_editable(False)
        self.output.set_monospace(True)
        self.output.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        scroller = Gtk.ScrolledWindow()
        scroller.set_min_content_height(200)
        scroller.add(self.output)
        box.pack_start(scroller, True, True, 0)

        self.add_button("Close", Gtk.ResponseType.CANCEL)
        self.run_button = self.add_button(
            {"read": "Run", "change": "Confirm", "danger": "Yes, do it"}[action.risk], Gtk.ResponseType.OK,
        )
        if action.risk == manager_actions.DANGER:
            self.run_button.get_style_context().add_class("destructive-action")
        self.run_button.set_sensitive(False)
        self.connect("response", self._on_response)
        self.show_all()

        self.params = [param for param in action.params if param.source != "plan"]
        if any(param.source != "text" for param in self.params):
            self.status.set_text("Reading the current choices…")
            threading.Thread(target=self._load_choices, daemon=True).start()
        else:
            self._build_form({}, "")

    def run_and_destroy(self):
        # Run answers with OK, which would otherwise end the dialog before
        # its result arrives.
        while self.run() == Gtk.ResponseType.OK:
            pass
        self._closed = True
        self.destroy()

    def _load_choices(self):
        options, error = {}, ""
        try:
            for param in self.params:
                if param.source != "text":
                    options[param.name] = manager_actions.choices(param.source, CLIENT_ID)
                    if not options[param.name]:
                        error = f"Nothing to choose for “{param.label}” right now."
        except (OSError, RuntimeError, ValueError) as exc:
            error = str(exc)
        GLib.idle_add(self._build_form, options, error)

    def _build_form(self, options: dict, error: str):
        if self._closed:
            return False
        self.status.set_text(error)
        if error:
            return False
        self.options = options
        for param in self.params:
            label = f"{param.label} (optional)" if param.optional else param.label
            self.form.pack_start(Gtk.Label(label=label, xalign=0), False, False, 0)
            if param.name in options:
                combo = Gtk.ComboBoxText()
                for item in options[param.name]:
                    combo.append(item["value"], item["label"])
                combo.connect("changed", self._fill_from_choice)
                widget = combo
            else:
                widget = Gtk.Entry(placeholder_text=param.hint)
            self.inputs[param.name] = widget
            self.form.pack_start(widget, False, False, 0)
        # Only now, so a choice can fill in the fields that follow it.
        for name in options:
            self.inputs[name].set_active(0)
        self.form.show_all()
        self.run_button.set_sensitive(True)
        if self.action.risk == manager_actions.READ and not self.params:
            self._start()
        return False

    def _chosen(self, name: str) -> dict:
        value = self.inputs[name].get_active_id()
        return next((item for item in self.options[name] if item["value"] == value), {})

    def _fill_from_choice(self, _combo):
        for name in self.options:
            for target, value in self._chosen(name).get("fill", {}).items():
                if target in self.inputs:
                    self.inputs[target].set_text(value)

    def _on_response(self, _dialog, response):
        if response == Gtk.ResponseType.OK:
            self._start()

    def _start(self):
        values = {}
        for name, widget in self.inputs.items():
            if name in self.options:
                values[name] = widget.get_active_id() or ""
                plan = self._chosen(name).get("plan")
                if plan:
                    values["plan"] = plan
            else:
                values[name] = widget.get_text()
        self.run_button.set_sensitive(False)
        self.status.set_text("Running…")

        def worker():
            try:
                result = manager_actions.run(
                    self.action.id, values, CLIENT_ID,
                    progress=lambda phase: GLib.idle_add(self._on_progress, phase),
                )
            except (OSError, RuntimeError, ValueError) as exc:
                result = {"ok": False, "lines": [str(exc)]}
            GLib.idle_add(self._on_result, result)

        threading.Thread(target=worker, daemon=True).start()

    def _on_progress(self, phase: str):
        if not self._closed:
            self.status.set_text(f"Running: {phase}…")
        return False

    def _on_result(self, result: dict):
        outcome = "Done." if result["ok"] else "Failed."
        if self.action.risk != manager_actions.READ:
            self.manager.refresh(f"{self.action.label}: {outcome}")
        if self._closed:
            return False
        self.status.set_text(outcome)
        self.output.get_buffer().set_text("\n".join(result["lines"]))
        self.run_button.set_sensitive(True)
        return False


class OperationsPage(Gtk.Box):
    """Every operation this window may run, by group, from the same table the
    terminal UI and the browser use."""

    def __init__(self, window: "ManagerWindow"):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.window = window
        self.shown: list[str] = []

    def update(self, capabilities: dict | None):
        actions = manager_actions.available(capabilities, CLIENT_ID)
        names = [action.id for action in actions]
        if capabilities is None or names == self.shown:
            return
        self.shown = names
        for child in self.get_children():
            child.destroy()
        groups: dict[str, Gtk.Box] = {}
        for action in actions:
            if action.group not in groups:
                expander = Gtk.Expander(label=action.group)
                groups[action.group] = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
                expander.add(groups[action.group])
                self.pack_start(expander, False, False, 0)
            button = Gtk.Button(label=action.label)
            button.set_tooltip_text(manager_actions.command_text(action))
            button.connect("clicked", lambda _button, chosen=action: OperationDialog(self.window, chosen).run_and_destroy())
            groups[action.group].pack_start(button, False, False, 0)
        self.show_all()


class ManagerWindow(Gtk.Window):
    def __init__(self):
        super().__init__(title="Ternux Manager")
        self.get_style_context().add_class("ternux-manager")
        self.set_default_size(460, 620)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.connect("destroy", lambda *_: Gtk.main_quit())
        self.capabilities: dict | None = None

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

        summary_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        summary_row.set_margin_start(12)
        summary_row.set_margin_top(8)
        self.summary_label = Gtk.Label(label="")
        self.summary_label.set_xalign(0)
        self.summary_label.get_style_context().add_class("body-copy")
        summary_row.pack_start(self.summary_label, True, True, 0)
        self.install_button = Gtk.Button(label="Install guest…")
        self.install_button.connect("clicked", self.on_install_clicked)
        summary_row.pack_start(self.install_button, False, False, 0)
        outer.pack_start(summary_row, False, False, 0)

        self.guest_list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.guest_list.set_margin_start(12)
        self.guest_list.set_margin_end(12)
        self.guest_list.set_margin_top(8)
        outer.pack_start(self.guest_list, False, False, 0)
        self.rows: dict[str, GuestRow] = {}

        # Management sections are categorized behind a sidebar+stack instead
        # of one long always-visible column -- with Backup and Schedule
        # added alongside the original sections, stacking everything
        # vertically made the window grow taller than many phone screens'
        # work area, which also made dialogs opened from a section deep in
        # that overflow (e.g. the schedule "New job..." dialog) hard to
        # reach. Only one category's sections render at a time now, and the
        # whole stack sits in a scrolled window as a safety net regardless.
        stack = Gtk.Stack()
        stack.set_transition_type(Gtk.StackTransitionType.SLIDE_UP_DOWN)
        stack.set_transition_duration(120)

        services_page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        services_page.set_margin_start(12)
        services_page.set_margin_end(12)
        self.service_section = ManagerServiceSection(self)
        services_page.pack_start(self.service_section, False, False, 0)
        self.ssh_section = SSHSection(self)
        services_page.pack_start(self.ssh_section, False, False, 0)
        self.backup_section = BackupSection(self)
        services_page.pack_start(self.backup_section, False, False, 0)
        self.schedule_section = ScheduleSection(self)
        services_page.pack_start(self.schedule_section, False, False, 0)
        stack.add_titled(services_page, "services", "Services")

        system_page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        system_page.set_margin_start(12)
        system_page.set_margin_end(12)
        system_page.pack_start(BackendSection(self), False, False, 0)
        self.diagnostics_section = DiagnosticsSection(self)
        system_page.pack_start(self.diagnostics_section, False, False, 0)
        stack.add_titled(system_page, "system", "System")

        self.operations_page = OperationsPage(self)
        self.operations_page.set_margin_start(12)
        self.operations_page.set_margin_end(12)
        self.operations_page.set_margin_top(8)
        stack.add_titled(self.operations_page, "operations", "Operations")

        sidebar = Gtk.StackSidebar()
        sidebar.set_stack(stack)

        scroller = Gtk.ScrolledWindow()
        scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroller.add(stack)

        stack_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        stack_row.pack_start(sidebar, False, False, 0)
        stack_row.pack_start(scroller, True, True, 0)
        outer.pack_start(stack_row, True, True, 0)

        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0)
        self.status_label.get_style_context().add_class("body-copy")
        self.status_label.set_margin_start(12)
        self.status_label.set_margin_bottom(8)
        outer.pack_start(self.status_label, False, False, 0)

        self.refresh()
        GLib.timeout_add_seconds(5, self.periodic_refresh)

    def apply_css(self):
        palette = PALETTES[active_colorway()]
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
            button.ternux-restart {{ background: transparent; color: {muted}; border: 1px solid {border}; border-radius: 6px; padding: 2px 6px; font-size: 11px; margin-right: 4px; }}
            button.ternux-restart:hover {{ color: {fg}; border-color: {accent}; }}
            button.ternux-uninstall {{ background: transparent; color: {muted}; border: 1px solid {border}; border-radius: 6px; padding: 2px 6px; font-size: 11px; }}
            button.ternux-uninstall:hover {{ color: {fg}; border-color: #cc4433; }}
            button.destructive-action {{ color: #cc4433; font-weight: 700; }}
            .gui-section {{ border-top: 1px solid {border}; padding: 8px 0; }}
            .section-title {{ color: {fg}; font-size: 11px; font-weight: 700; }}
            button:focus {{ outline: 2px solid {accent}; outline-offset: 1px; }}
            stacksidebar {{ background-color: {surface}; border-right: 1px solid {border}; }}
            stacksidebar row {{ color: {muted}; padding: 8px 12px; }}
            stacksidebar row:selected {{ background-color: {accent_dark}; color: {fg}; }}
        """.format(**palette)).encode("utf-8"))
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )

    def periodic_refresh(self):
        self.refresh()
        return True

    def refresh(self, message: str = ""):
        """`message` is the result of the change that caused this refresh; it
        stays on the status line until the next one."""
        def worker():
            capabilities = fetch_capabilities()
            try:
                status = run_cli_json("manager", "status")
                displays = run_cli_json("manager", "displays")
            except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError) as exc:
                GLib.idle_add(self._apply_refresh_error, capabilities, str(exc))
                return
            GLib.idle_add(self._apply_refresh, capabilities, status, displays, message)

        threading.Thread(target=worker, daemon=True).start()

    def _refresh_sections(self):
        self.operations_page.update(self.capabilities)
        self.service_section.refresh()
        self.ssh_section.refresh()
        self.backup_section.refresh()
        self.schedule_section.refresh()
        self.diagnostics_section.refresh()

    def _apply_refresh_error(self, capabilities: dict | None, message: str):
        self.capabilities = capabilities
        self.install_button.set_sensitive(operation_allowed(self.capabilities, "manager.guest.install"))
        self._refresh_sections()
        self.status_label.set_text(f"Could not read manager state: {message}")
        return False

    def _apply_refresh(self, capabilities: dict | None, status: dict, displays: dict, message: str = ""):
        self.capabilities = capabilities
        self.install_button.set_sensitive(operation_allowed(self.capabilities, "manager.guest.install"))
        self._refresh_sections()
        running = status.get("running_desktops", [])
        self.summary_label.set_text(
            f"{status.get('installed_guest_count', 0)} guest(s) installed · {len(running)} running"
        )
        # Order rows by assigned display number, not by the CLI's own
        # alphabetical guest ordering -- a list reading "alpine :4, debian
        # :1, kali :3, ubuntu :2" looks mis-numbered to anyone scanning the
        # display column. A guest with no assigned display sorts last.
        entries = sorted(
            (entry for entry in displays.get("guests", []) if entry.get("name")),
            key=lambda entry: (
                entry.get("target_display") is None,
                entry.get("target_display") or 0,
                entry.get("name"),
            ),
        )
        current_names = set()
        for position, entry in enumerate(entries):
            name = entry["name"]
            current_names.add(name)
            row = self.rows.get(name)
            if row is None:
                row = GuestRow(self, name)
                self.rows[name] = row
                self.guest_list.pack_start(row, False, False, 0)
                row.show_all()
            self.guest_list.reorder_child(row, position)
            busy = row.action_button.get_label() in ("Starting…", "Stopping…", "Restarting…") or row.uninstall_button.get_label() == "…"
            if not busy:
                row.update(bool(entry.get("running")), entry.get("current_display"))
        # A guest can disappear (uninstall) between refreshes; nothing
        # previously removed a row once its guest was gone, since nothing
        # used to make a guest vanish while the window was open.
        for stale_name in [name for name in self.rows if name not in current_names]:
            self.rows.pop(stale_name).destroy()
        self.status_label.set_text(message)
        return False

    def on_action_done(self, name: str, operation: str, ok: bool):
        if not ok:
            self.status_label.set_text(f"Could not {operation} {name}; check `tx manager guest {operation} {name}` for details.")
        self.refresh()
        return False

    def on_install_clicked(self, _button):
        InstallWizardDialog(self).run_and_destroy()


def main():
    ManagerWindow().show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
