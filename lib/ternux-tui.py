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
import shlex
import subprocess
import sys
import threading
import time
import uuid

sys.dont_write_bytecode = True  # leaves no __pycache__ in the installed lib/ternux
import manager_actions
from manager_actions import cli_path

CLIENT_ID = "tui"
# Every CLI call this process makes names it, so the manager can refuse an
# operation that is not open to this client.
os.environ["TERNUX_MANAGER_CLIENT"] = CLIENT_ID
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
    """One selectable line. `action` returns (ok, message). `guest` names the
    guest the r/u keys act on; `local` marks a row that only changes the
    list, so nothing is read again."""

    def __init__(self, label: str, detail: str = "", action=None, operation: str | None = None,
                 guest: str = "", local: bool = False):
        self.label = label
        self.detail = detail
        self.action = action
        self.operation = operation
        self.guest = guest
        self.local = local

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
        self.quick_rows: list[Row] = []
        self.open_groups: set[str] = set()
        self.cursor = 0
        self.status = "Loading…"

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
                guest=name,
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

        self.quick_rows = rows
        self.compose()
        # Decided from this read alone, so the error clears once a read works.
        self.status = read_error or "Ready.  [↑/↓ or j/k] move  [enter] act  [R] refresh  [q] quit"

    def compose(self):
        """The rows above plus every operation of the shared table this
        client may run, one collapsible line per group."""
        rows = [*self.quick_rows, Separator("ALL OPERATIONS")]
        groups: dict[str, list] = {}
        for action in manager_actions.available(self.capabilities, CLIENT_ID):
            groups.setdefault(action.group, []).append(action)
        for group, actions in groups.items():
            opened = group in self.open_groups
            rows.append(Row(f"  {'▾' if opened else '▸'} {group}", f"{len(actions)} operations",
                            (lambda g=group: self.toggle(g)), local=True))
            if opened:
                rows += [Row(f"      {action.label}", manager_actions.command_text(action),
                             (lambda a=action: self.operate(a)), action.id) for action in actions]
        if not groups:
            rows.append(Row("  (operation list unavailable)", ""))
        self.rows = rows
        self.clamp_cursor()

    def toggle(self, group: str):
        self.open_groups ^= {group}
        self.compose()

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

    def operate(self, action) -> tuple[bool, str]:
        """Asks for the parameters, confirms a change, runs the operation and
        shows its reply."""
        values: dict[str, str] = {}
        prefill: dict[str, str] = {}
        chosen: list[dict] = []
        for param in action.params:
            if param.source == "plan":
                continue
            if param.source == "text":
                value = self.prompt(f"{param.label}{' (optional)' if param.optional else ''}",
                                    param.hint, prefill.get(param.name, ""))
                if value is None:
                    return True, "cancelled"
                values[param.name] = value
                continue
            if param.source == "secret":
                value = self.prompt(param.label, param.hint, secret=True)
                # Twice: a mistake in the startup password would lock every shell.
                again = value and self.prompt(f"Repeat: {param.label}", "", secret=True)
                if value is None or again is None:
                    return True, "cancelled"
                if value != again:
                    return False, "the two entries are not the same"
                values[param.name] = value
                continue
            try:
                options = manager_actions.fitting(manager_actions.choices(param.source, CLIENT_ID), chosen)
            except (OSError, RuntimeError, ValueError) as exc:
                return False, str(exc)
            if not options:
                if param.optional:
                    continue
                return False, f"nothing to choose for {param.label.lower()} right now"
            if param.many:
                items = self.pick_many(f"{action.label}: {param.label.lower()}", options)
                if items is None:
                    return True, "cancelled"
                values[param.name] = ",".join(item["value"] for item in items)
                continue
            item = self.pick(f"{action.label}: {param.label.lower()}", options)
            if item is None:
                return True, "cancelled"
            chosen.append(item)
            values[param.name] = item["value"]
            prefill.update(item.get("fill", {}))
            if item.get("plan"):
                values["plan"] = item["plan"]
        try:
            command = shlex.join(manager_actions.build_argv(action, values))
        except ValueError as exc:
            return False, str(exc)
        if action.risk != manager_actions.READ:
            notes = [action.warning, "", f"tx manager {command}"]
            if not self.confirm_screen(action.label, [line for line in notes if line or action.warning]):
                return True, "cancelled"
        result = self.wait_for(action, values)
        if result is None:
            return True, f"{action.label} is still running and will finish on its own"
        if result["cancelled"]:
            self.pager(f"{action.label}: stopped", result["lines"])
            return True, f"{action.label}: stopped"
        self.pager(f"{action.label}: {'done' if result['ok'] else 'FAILED'}", result["lines"])
        return result["ok"], f"{action.label}: {'done' if result['ok'] else 'see the reply above'}"

    def wait_for(self, action, values: dict) -> dict | None:
        """Runs the operation beside the screen. q stops waiting, not the
        operation: it runs in a session of its own. c ends the operation."""
        state: dict = {"phase": ""}
        control = manager_actions.Control(CLIENT_ID)

        def worker():
            try:
                state["result"] = manager_actions.run(
                    action.id, values, CLIENT_ID, progress=lambda phase: state.update(phase=phase), control=control)
            except (OSError, RuntimeError, ValueError) as exc:
                state["result"] = {"ok": False, "cancelled": False, "lines": [str(exc)]}

        thread = threading.Thread(target=worker, daemon=True)
        started = time.monotonic()
        thread.start()
        while thread.is_alive():
            seconds = int(time.monotonic() - started)
            keys = "stopping" if control.requested else "[c] cancel it  [q] stop waiting" if action.stoppable else "[q] stop waiting"
            self.status = f"{action.label}… {state['phase']} {seconds}s   {keys}"
            self.draw()
            thread.join(0.2)
            key = self.screen.getch()
            if key in (ord("q"), ord("Q")):
                return None
            if key in (ord("c"), ord("C")) and action.stoppable and not control.requested:
                control.cancel()
        return state["result"]

    # -- input / drawing --------------------------------------------------

    def screen_lines(self, title: str, lines: list[str], first: int, footer: str, marked: int = -1) -> int:
        """Draws a full-screen list and returns how many lines fit."""
        self.screen.erase()
        height, width = self.screen.getmaxyx()
        self.screen.addnstr(0, 0, title.ljust(width - 1), width - 1, curses.A_BOLD)
        visible = max(1, height - 3)
        for offset, line in enumerate(lines[first:first + visible]):
            attribute = curses.A_REVERSE if first + offset == marked else curses.A_NORMAL
            self.screen.addnstr(offset + 1, 0, line, width - 1, attribute)
        self.screen.addnstr(height - 1, 0, footer.ljust(width - 1), width - 1, curses.A_REVERSE)
        self.screen.refresh()
        return visible

    def wait_key(self):
        self.screen.nodelay(False)
        try:
            return self.screen.get_wch()
        except curses.error:
            return ""
        finally:
            self.screen.nodelay(True)

    def pager(self, title: str, lines: list[str]) -> None:
        first = 0
        while True:
            width = max(10, self.screen.getmaxyx()[1] - 1)
            wrapped = [line[start:start + width] for line in lines or ["Done."]
                       for start in range(0, max(1, len(line)), width)]
            visible = self.screen_lines(title, wrapped, first, "[↑/↓ or j/k] scroll  [space] page  [q] close")
            last = max(0, len(wrapped) - visible)
            key = self.wait_key()
            if key in ("q", "Q", "\x1b", "\n", "\r", curses.KEY_ENTER):
                return
            step = {"j": 1, curses.KEY_DOWN: 1, "k": -1, curses.KEY_UP: -1, " ": visible,
                    curses.KEY_NPAGE: visible, curses.KEY_PPAGE: -visible}.get(key, 0)
            first = max(0, min(last, first + step))

    def pick(self, title: str, options: list[dict]) -> dict | None:
        index = 0
        labels = [f"  {item['label']}" for item in options]
        while True:
            visible = max(1, self.screen.getmaxyx()[0] - 3)
            first = max(0, min(index - visible // 2, len(labels) - visible))
            self.screen_lines(title, labels, first, "[↑/↓ or j/k] move  [enter] choose  [q] cancel", index)
            key = self.wait_key()
            if key in ("q", "Q", "\x1b"):
                return None
            if key in ("\n", "\r", curses.KEY_ENTER):
                return options[index]
            step = {"j": 1, curses.KEY_DOWN: 1, "k": -1, curses.KEY_UP: -1}.get(key, 0)
            index = max(0, min(len(options) - 1, index + step))

    def pick_many(self, title: str, options: list[dict]) -> list[dict] | None:
        index, marked = 0, set()
        while True:
            labels = [f"  [{'x' if place in marked else ' '}] {item['label']}" for place, item in enumerate(options)]
            visible = max(1, self.screen.getmaxyx()[0] - 3)
            first = max(0, min(index - visible // 2, len(labels) - visible))
            self.screen_lines(title, labels, first, "[space] mark  [enter] continue, with none marked too  [q] cancel", index)
            key = self.wait_key()
            if key in ("q", "Q", "\x1b"):
                return None
            if key in ("\n", "\r", curses.KEY_ENTER):
                return [options[place] for place in sorted(marked)]
            if key == " ":
                marked ^= {index}
            step = {"j": 1, curses.KEY_DOWN: 1, "k": -1, curses.KEY_UP: -1,
                    curses.KEY_NPAGE: visible, curses.KEY_PPAGE: -visible}.get(key, 0)
            index = max(0, min(len(options) - 1, index + step))

    def confirm_screen(self, title: str, lines: list[str]) -> bool:
        width = max(10, self.screen.getmaxyx()[1] - 1)
        wrapped = [line[start:start + width] for line in lines for start in range(0, max(1, len(line)), width)]
        self.screen_lines(title, wrapped, 0, "Go ahead?  [y] yes  [any other key] no")
        curses.flushinp()  # a key typed earlier is not an answer
        return self.wait_key() in ("y", "Y")

    def prompt(self, label: str, hint: str, text: str = "", secret: bool = False) -> str | None:
        """One line of input; None when cancelled with Escape. A secret is
        shown as stars and kept exactly as typed."""
        while True:
            height, width = self.screen.getmaxyx()
            typed = "*" * len(text) if secret else text
            shown = f"{label}: {typed}_" if text or not hint else f"{label}: _   {'' if secret else 'e.g. '}{hint}"
            # The end of a long value matters more than its label.
            shown = shown if len(shown) < width else "…" + shown[-(width - 2):]
            self.screen.addnstr(height - 1, 0, shown.ljust(width - 1), width - 1, curses.A_REVERSE)
            self.screen.refresh()
            key = self.wait_key()
            if key == "\x1b":
                return None
            if key in ("\n", "\r", curses.KEY_ENTER):
                return text if secret else text.strip()
            if key in ("\x7f", "\b", curses.KEY_BACKSPACE):
                text = text[:-1]
            elif isinstance(key, str) and key.isprintable():
                text += key

    def ask(self, question: str) -> bool:
        height, width = self.screen.getmaxyx()
        prompt = f"{question}  [y/N] "
        self.screen.addnstr(height - 1, 0, prompt.ljust(width - 1), width - 1, curses.A_REVERSE)
        self.screen.refresh()
        self.screen.nodelay(False)
        curses.flushinp()  # a key typed earlier is not an answer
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
        self.status = "Working…"
        self.draw()
        ok, message = action()
        self.reload()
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
            key = self.screen.getch()
            if key == -1:
                # Wait only when idle, so held keys move at full speed.
                curses.napms(100)
                countdown -= 1
                if countdown <= 0:
                    self.reload()
                    countdown = REFRESH_SECONDS * 10
                continue
            if key in (ord("q"), ord("Q")):
                return
            if key in (curses.KEY_DOWN, ord("j")):
                self.move(1)
            elif key in (curses.KEY_UP, ord("k")):
                self.move(-1)
            elif key in (curses.KEY_NPAGE, curses.KEY_PPAGE):
                for _ in range(10):
                    self.move(1 if key == curses.KEY_NPAGE else -1)
            elif key in (ord("R"),):
                self.reload()
                countdown = REFRESH_SECONDS * 10
            elif key in (curses.KEY_ENTER, 10, 13):
                row = self.selected()
                if row and row.local:
                    row.action()
                elif row and row.action and self.allowed(row):
                    self.activate(row.action)
                    countdown = REFRESH_SECONDS * 10
            elif key in (ord("r"), ord("u")):
                row = self.selected()
                if row and row.guest:
                    name = row.guest
                    if key == ord("r") and operation_allowed(self.capabilities, "manager.guest.restart"):
                        self.activate(lambda n=name: self.guest_action(n, "restart"))
                    elif key == ord("u") and operation_allowed(self.capabilities, "manager.guest.uninstall"):
                        self.activate(lambda n=name: self.guest_uninstall(n))
                    countdown = REFRESH_SECONDS * 10


def main():
    curses.wrapper(lambda screen: TernuxTUI(screen).loop())


if __name__ == "__main__":
    main()
