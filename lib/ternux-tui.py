#!/usr/bin/python3
"""Ternux Manager: the terminal UI client (`tx tui`).

The fourth client over the same typed Management API the CLI, the native
GTK window and the browser Control Center all use (MANAGER-013). Like
them, this process never touches guest state itself -- every action here
shells out to the exact `tx manager ...` operation a user could type, so
the TUI cannot do anything the CLI does not already allow, and the
operation registry stays the single place where validation, plan
staleness and idempotency live.

Uses curses from the Python standard library, so it adds no dependency
beyond the Python that `tx control`/`tx web` already needs, and it works
over a plain SSH session where neither X11 client can run.
"""
import curses
import json
import os
import subprocess
import uuid
from pathlib import Path

CLIENT_ID = "tui"
REFRESH_SECONDS = 5

# The same five-row FIGlet-style TERNUX wordmark the installer paints
# (lib/ui.sh's _tnx_frame_paint_logo). Kept byte-identical to that one so
# the installer and the terminal UI show the same brand mark; the shell
# copy stays the source of truth, and tests/tui_cli.sh asserts the two
# have not drifted apart.
WORDMARK = (
    '  ________________  _   ____  ___  __',
    ' /_  __/ ____/ __ \\/ | / / / / / |/ /',
    '  / / / __/ / /_/ /  |/ / / / /|   /',
    ' / / / /___/ _, _/ /|  / /_/ //   |',
    '/_/ /_____/_/ |_/_/ |_/\\____//_/|_|',
)
TAGLINE = "~ WORKSTATION IN YOUR POCKET ~"


def cli_path() -> Path:
    prefix = Path(os.environ.get("PREFIX", "/data/data/com.termux/files/usr"))
    for candidate in (Path(__file__).resolve().parent.parent / "bin/ternux", prefix / "bin/ternux"):
        if candidate.is_file():
            return candidate
    raise RuntimeError("ternux CLI not found")


def run_cli_json(*args: str, timeout: int = 15) -> dict:
    completed = subprocess.run(
        [str(cli_path()), *args, "--json"], stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=timeout, check=False,
        start_new_session=True,
    )
    return json.loads(completed.stdout.decode("utf-8"))


def run_cli_action(*args: str, timeout: int) -> tuple[bool, str]:
    """Runs a mutating operation. Returns (ok, message). stderr is kept
    (unlike the GTK client's fire-and-forget) because a terminal has
    somewhere sensible to show it."""
    try:
        completed = subprocess.run(
            [str(cli_path()), *args], stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout, check=False,
            start_new_session=True,
        )
    except subprocess.TimeoutExpired:
        return False, "timed out"
    except OSError as exc:
        return False, str(exc)
    text = completed.stdout.decode("utf-8", "replace").strip().splitlines()
    return completed.returncode == 0, (text[-1] if text else "")


def fetch_capabilities() -> dict | None:
    """{operation_id: descriptor}, or None when the catalog can't be read.

    Fails *open* on a fetch error, matching the native GTK client rather
    than the browser Control Center: this is a local terminal app with no
    network surface, where the only consequence of a wrongly-enabled key
    is the underlying CLI refusing the operation itself."""
    try:
        payload = run_cli_json("manager", "capabilities")
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
        return None
    operations = payload.get("operations")
    if not isinstance(operations, list):
        return None
    return {
        item["id"]: item
        for item in operations
        if isinstance(item, dict) and isinstance(item.get("id"), str)
    }


def operation_allowed(capabilities: dict | None, operation_id: str) -> bool:
    if capabilities is None:
        return True
    descriptor = capabilities.get(operation_id)
    if descriptor is None:
        return False
    clients = descriptor.get("clients")
    return isinstance(clients, list) and CLIENT_ID in clients


def current_guest_plan_id(name: str) -> str | None:
    """Fetches the guest's plan_id fresh, never from a cached screen --
    the same discipline the GTK client and Control Center follow, so a
    stale plan is rejected by the CLI rather than silently acted on."""
    try:
        payload = run_cli_json("manager", "guests")
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
        return None
    for guest in payload.get("guests", []):
        if isinstance(guest, dict) and guest.get("name") == name:
            plan_id = guest.get("plan_id")
            return plan_id if isinstance(plan_id, str) else None
    return None


class Row:
    """One selectable line. `action` returns (ok, message)."""

    def __init__(self, label: str, detail: str = "", action=None, operation: str | None = None):
        self.label = label
        self.detail = detail
        self.action = action
        self.operation = operation

    def selectable(self) -> bool:
        return self.action is not None


class Separator(Row):
    def __init__(self, label: str):
        super().__init__(label)

    def selectable(self) -> bool:
        return False


class TernuxTUI:
    def __init__(self, screen):
        self.screen = screen
        self.capabilities: dict | None = None
        self.rows: list[Row] = []
        self.cursor = 0
        self.status = "Loading…"
        self.busy = False

    # -- data -------------------------------------------------------------

    def reload(self):
        self.capabilities = fetch_capabilities()
        rows: list[Row] = []
        read_error = ""

        try:
            guests = run_cli_json("manager", "guests").get("guests", [])
            displays = run_cli_json("manager", "displays").get("guests", [])
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError) as exc:
            read_error = f"Could not read manager state: {exc}"
            guests, displays = [], []

        display_by_name = {
            entry.get("name"): entry for entry in displays if isinstance(entry, dict)
        }
        ordered = sorted(
            (g for g in guests if isinstance(g, dict) and g.get("name")),
            key=lambda g: (g.get("display") is None, g.get("display") or 0, g.get("name")),
        )

        rows.append(Separator("GUESTS"))
        for guest in ordered:
            name = guest["name"]
            entry = display_by_name.get(name, {})
            running = bool(entry.get("running", guest.get("running")))
            display = guest.get("display")
            state = "running" if running else "stopped"
            verb = "stop" if running else "start"
            rows.append(Row(
                f"  {name}",
                f"display :{display}  {state}   [enter] {verb}  [r] restart  [u] uninstall",
                action=(lambda n=name, v=verb: self.guest_action(n, v)),
                operation=f"manager.guest.{verb}",
            ))
        if not ordered:
            rows.append(Row("  (no guests installed)", ""))

        rows.append(Separator("MANAGER SERVICE"))
        try:
            boot = run_cli_json("manager", "boot", "status")
            boot_on = boot.get("enabled") == "yes"
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
            boot_on = False
        rows.append(Row("  Start service", "", lambda: self.simple(["manager", "start"], 30), "manager.start"))
        rows.append(Row("  Stop service", "", lambda: self.simple(["manager", "stop"], 30), "manager.stop"))
        rows.append(Row(
            f"  Boot autostart: {'enabled' if boot_on else 'disabled'}",
            "[enter] toggle",
            (lambda on=boot_on: self.simple(["manager", "boot", "disable" if on else "enable"], 15)),
            "manager.boot.disable" if boot_on else "manager.boot.enable",
        ))

        rows.append(Separator("SSH"))
        try:
            ssh = run_cli_json("manager", "ssh")
            ssh_line = (
                f"{'installed' if ssh.get('sshd_installed') else 'not installed'} · "
                f"{'running' if ssh.get('sshd_running') else 'stopped'}"
            )
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
            ssh_line = "status unavailable"
        rows.append(Row(f"  sshd: {ssh_line}", ""))
        rows.append(Row("  Start sshd", "", lambda: self.simple(["manager", "ssh", "start"], 20), "manager.ssh.start"))
        rows.append(Row("  Stop sshd", "", lambda: self.simple(["manager", "ssh", "stop"], 20), "manager.ssh.stop"))

        rows.append(Separator("BACKUP"))
        try:
            backup = run_cli_json("manager", "backup")
            backups = backup.get("backups") or []
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
            backups = []
        rows.append(Row("  Create backup", "", lambda: self.simple(["manager", "backup", "create"], 60), "manager.backup.create"))
        rows.append(Row("  Recover interrupted restore", "", lambda: self.simple(["manager", "backup", "recover"], 60), "manager.backup.recover"))
        for item in backups[-5:]:
            if not isinstance(item, dict):
                continue
            backup_id = item.get("id", "?")
            rows.append(Row(
                f"  {backup_id}",
                "[enter] delete",
                (lambda b=backup_id: self.confirmed(
                    f"Delete backup {b}?", ["manager", "backup", "remove", b], 20)),
                "manager.backup.remove",
            ))
        if not backups:
            rows.append(Row("  (no backups yet)", ""))

        rows.append(Separator("SCHEDULED JOBS"))
        try:
            jobs = run_cli_json("manager", "schedule", "list").get("jobs") or []
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError):
            jobs = []
        for job in jobs:
            if not isinstance(job, dict):
                continue
            job_id = job.get("id", "?")
            enabled = bool(job.get("enabled"))
            verb = "disable" if enabled else "enable"
            rows.append(Row(
                f"  {job.get('name', job_id)}",
                f"{job.get('schedule', '')} ({job.get('timezone', '')}) "
                f"{'enabled' if enabled else 'disabled'}   [enter] {verb}",
                (lambda j=job_id, v=verb: self.simple(["manager", "schedule", v, "--id", j], 20)),
                f"manager.schedule.{verb}",
            ))
        if not jobs:
            rows.append(Row("  (no scheduled jobs)", ""))

        rows.append(Separator("DIAGNOSTICS"))
        rows.append(Row("  Run diagnostics", "", self.run_doctor, "manager.doctor"))

        self.rows = rows
        # Decided from this read alone, so the error clears once a read works.
        self.status = read_error or "Ready.  [↑/↓ or j/k] move  [enter] act  [R] refresh  [q] quit"
        self.clamp_cursor()

    def clamp_cursor(self):
        if not self.rows:
            self.cursor = 0
            return
        self.cursor = max(0, min(self.cursor, len(self.rows) - 1))
        if not self.rows[self.cursor].selectable():
            self.move(1) or self.move(-1)

    # -- actions ----------------------------------------------------------

    def allowed(self, row: Row) -> bool:
        return row.operation is None or operation_allowed(self.capabilities, row.operation)

    def simple(self, args: list[str], timeout: int) -> tuple[bool, str]:
        return run_cli_action(*args, timeout=timeout)

    def confirmed(self, question: str, args: list[str], timeout: int) -> tuple[bool, str]:
        if not self.ask(question):
            return True, "cancelled"
        return run_cli_action(*args, timeout=timeout)

    def guest_action(self, name: str, verb: str) -> tuple[bool, str]:
        plan_id = current_guest_plan_id(name)
        if plan_id is None:
            return False, f"could not read a current plan id for {name}"
        return run_cli_action(
            "manager", "guest", verb, name, plan_id,
            "--idempotency-key", uuid.uuid4().hex,
            timeout=310 if verb in ("start", "restart") else 130,
        )

    def guest_uninstall(self, name: str) -> tuple[bool, str]:
        if not self.ask(f"Permanently delete guest '{name}' and all its files?"):
            return True, "cancelled"
        plan_id = current_guest_plan_id(name)
        if plan_id is None:
            return False, f"could not read a current plan id for {name}"
        return run_cli_action(
            "manager", "guest", "uninstall", name, plan_id,
            "--idempotency-key", uuid.uuid4().hex, timeout=130,
        )

    def run_doctor(self) -> tuple[bool, str]:
        try:
            result = run_cli_json("manager", "doctor", timeout=90)
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError, RuntimeError) as exc:
            return False, str(exc)
        summary = result.get("summary") or {}
        return True, (
            f"{result.get('status', '?')} · ok {summary.get('ok', 0)} "
            f"· warn {summary.get('warn', 0)} · fail {summary.get('fail', 0)}"
        )

    # -- input / drawing --------------------------------------------------

    def ask(self, question: str) -> bool:
        height, width = self.screen.getmaxyx()
        prompt = f"{question}  [y/N] "
        self.screen.addnstr(height - 1, 0, prompt.ljust(width - 1), width - 1, curses.A_REVERSE)
        self.screen.refresh()
        self.screen.nodelay(False)
        try:
            key = self.screen.getch()
        finally:
            self.screen.nodelay(True)
        return key in (ord("y"), ord("Y"))

    def move(self, step: int) -> bool:
        index = self.cursor
        for _ in range(len(self.rows)):
            index += step
            if index < 0 or index >= len(self.rows):
                return False
            if self.rows[index].selectable():
                self.cursor = index
                return True
        return False

    def selected(self) -> Row | None:
        if 0 <= self.cursor < len(self.rows):
            return self.rows[self.cursor]
        return None

    def activate(self, action) -> None:
        self.busy = True
        self.status = "Working…"
        self.draw()
        ok, message = action()
        self.reload()
        self.busy = False
        self.status = (message or ("done" if ok else "failed")) if not ok or message else "Done."
        if not ok:
            self.status = f"Failed: {message or 'see the CLI for details'}"

    def header_height(self, height: int, width: int) -> int:
        """The wordmark only earns its space on a terminal that can show it
        without crowding the list; a small phone terminal gets one plain
        title line instead."""
        if width >= len(WORDMARK[0]) + 2 and height >= len(WORDMARK) + 10:
            return len(WORDMARK) + 2
        return 1

    def draw_header(self, height: int, width: int) -> int:
        lines = self.header_height(height, width)
        brand = curses.color_pair(1) | curses.A_BOLD if curses.has_colors() else curses.A_BOLD
        if lines == 1:
            self.screen.addnstr(
                0, 0, " TERNUX — terminal UI ".ljust(width - 1), width - 1, curses.A_REVERSE
            )
            return 1
        for index, row in enumerate(WORDMARK):
            self.screen.addnstr(index, max(0, (width - len(row)) // 2), row[: width - 1], width - 1, brand)
        self.screen.addnstr(
            len(WORDMARK), max(0, (width - len(TAGLINE)) // 2), TAGLINE[: width - 1], width - 1, curses.A_BOLD
        )
        return lines

    def draw(self):
        self.screen.erase()
        height, width = self.screen.getmaxyx()
        top = self.draw_header(height, width)

        visible = height - top - 2
        first = max(0, min(self.cursor - visible // 2, max(0, len(self.rows) - visible)))
        for offset in range(visible):
            index = first + offset
            if index >= len(self.rows):
                break
            row = self.rows[index]
            y = offset + top
            if isinstance(row, Separator):
                self.screen.addnstr(y, 0, row.label[: width - 1], width - 1, curses.A_BOLD)
                continue
            gated = row.selectable() and not self.allowed(row)
            text = f"{row.label:<34}{row.detail}"
            if gated:
                text = f"{row.label:<34}not available to the terminal client"
            attribute = curses.A_NORMAL
            if index == self.cursor:
                attribute = curses.A_REVERSE
            elif gated:
                attribute = curses.A_DIM
            self.screen.addnstr(y, 0, text[: width - 1], width - 1, attribute)

        self.screen.addnstr(height - 1, 0, self.status[: width - 1].ljust(width - 1), width - 1, curses.A_REVERSE)
        self.screen.refresh()

    def loop(self):
        self.screen.nodelay(True)
        try:
            curses.curs_set(0)
        except curses.error:
            # Some terminals refuse to hide the cursor; harmless.
            pass
        if curses.has_colors():
            curses.start_color()
            curses.use_default_colors()
            # The Ternux Green colorway's accent, matching the installer's
            # own brand color for the same wordmark.
            curses.init_pair(1, curses.COLOR_GREEN, -1)
        self.reload()
        countdown = REFRESH_SECONDS * 10
        while True:
            self.draw()
            curses.napms(100)
            countdown -= 1
            if countdown <= 0 and not self.busy:
                self.reload()
                countdown = REFRESH_SECONDS * 10
            key = self.screen.getch()
            if key == -1:
                continue
            if key in (ord("q"), ord("Q")):
                return
            if key in (curses.KEY_DOWN, ord("j")):
                self.move(1)
            elif key in (curses.KEY_UP, ord("k")):
                self.move(-1)
            elif key in (ord("R"),):
                self.reload()
                countdown = REFRESH_SECONDS * 10
            elif key in (curses.KEY_ENTER, 10, 13):
                row = self.selected()
                if row and row.action and self.allowed(row):
                    self.activate(row.action)
                    countdown = REFRESH_SECONDS * 10
            elif key in (ord("r"), ord("u")):
                row = self.selected()
                if row and row.label.strip() and row.operation and row.operation.startswith("manager.guest."):
                    name = row.label.strip()
                    if key == ord("r") and operation_allowed(self.capabilities, "manager.guest.restart"):
                        self.activate(lambda n=name: self.guest_action(n, "restart"))
                    elif key == ord("u") and operation_allowed(self.capabilities, "manager.guest.uninstall"):
                        self.activate(lambda n=name: self.guest_uninstall(n))
                    countdown = REFRESH_SECONDS * 10


def main():
    curses.wrapper(lambda screen: TernuxTUI(screen).loop())


if __name__ == "__main__":
    main()
