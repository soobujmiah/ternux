#!/usr/bin/python3
"""Ternux Manager: the terminal UI client (`tx tui`).

The fourth client over the same operations the CLI, the native GTK window and
the browser Control Center use (MANAGER-013). It never touches guest state
itself: every read and every action is one `tx ...` command a user could type,
run by lib/manager_actions.py, so validation, stale plans and repeated requests
are handled in one place.

The screen never waits for a command. Reads run beside it and fill in as they
arrive, only for the tab that is open; an operation shows its progress and can
be left running. Uses curses from the Python standard library, so it adds no
dependency beyond Python and works over a plain SSH session.
"""
import curses
import locale
import os
import shlex
import sys
import textwrap
import threading
import time

sys.dont_write_bytecode = True  # leaves no __pycache__ in the installed lib/ternux
import manager_actions

CLIENT_ID = "tui"
REFRESH_SECONDS = 10
# With nobody at the keyboard the reads stop: on a phone each costs battery.
IDLE_SECONDS = 180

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

# What a tab reads, and the reply key it needs.
SOURCES = {
    "capabilities": (("capabilities",), "operations"),
    "guests": (("guests",), "guests"),
    "apps": (("app", "list"), "apps"),
    "backup": (("backup",), "backups"),
    "jobs": (("schedule", "list"), "jobs"),
    "ssh": (("ssh",), None),
    "boot": (("boot", "status"), None),
    "service": (("service", "status"), None),
}
# Name, its reads, and the groups of the shared operation table it shows below
# them. Every group has a tab; "All" finds any operation by typing.
TABS = (
    ("Desktops", ("guests",), ("Guests", "Displays")),
    ("Apps", ("apps",), ("Termux apps",)),
    ("Backups", ("backup",), ("Backups",)),
    ("Jobs", ("jobs",), ("Schedule",)),
    ("Services", ("ssh", "boot", "service"), ("SSH", "Manager service")),
    ("Setup", (), ("Appearance", "Graphics", "Extensions", "Storage", "Device profiles", "Blender")),
    ("Health", (), ("Overview", "Logs", "Updates")),
    ("All", (), ()),
)
HELP = (
    "Move:  up/down or j/k, PgUp/PgDn, g first, G last",
    "Tabs:  left/right, Tab, or the number of the tab",
    "Act:   Enter opens the actions of a line, or runs it",
    "Find:  / searches every operation, Escape clears it",
    "Guest: s start or stop, r restart, u uninstall",
    "Also:  R read again, o last reply, q quit",
    "",
    "The line above the status bar is the command behind the selected line. It does the same when you type it in a shell.",
    "",
    "Leaving a running operation with q does not stop it. The top line shows what still runs, and o shows the reply once it is done.",
)


def operation_allowed(capabilities: dict | None, operation_id: str) -> bool:
    """Open while the list could not be read: the CLI refuses an operation
    that is not for this client anyway."""
    if capabilities is None:
        return True
    clients = (capabilities.get(operation_id) or {}).get("clients")
    return isinstance(clients, list) and CLIENT_ID in clients


class Data:
    """The latest reply of each source, read in threads of their own."""

    def __init__(self):
        self.lock = threading.Lock()
        self.slots = threading.Semaphore(2)  # a phone is slower with more at once
        self.replies: dict[str, dict] = {}
        self.errors: dict[str, str] = {}
        self.read_at: dict[str, float] = {}
        self.pending: dict[str, int] = {}
        self.generation = 0
        self.changed = True

    def request(self, name: str, max_age: float = 0):
        with self.lock:
            if name in self.pending or (name in self.read_at and time.monotonic() - self.read_at[name] < max_age):
                return
            self.pending[name] = self.generation
            self.changed = True
            generation = self.generation
        threading.Thread(target=self._read, args=(name, generation), daemon=True).start()

    def _read(self, name: str, generation: int):
        args, key = SOURCES[name]
        reply, error = {}, ""
        try:
            with self.slots:
                _, reply = manager_actions.call(CLIENT_ID, args)
            if reply.get("code"):
                error = str(reply.get("message") or reply["code"])
            elif key and not isinstance(reply.get(key), list):
                error = "The manager returned an unexpected reply."
        except (OSError, RuntimeError) as exc:
            error = str(exc)
        with self.lock:
            # An operation ended while this ran: the reply may be from before it.
            if self.pending.get(name) != generation:
                return
            del self.pending[name]
            self.read_at[name] = time.monotonic()
            self.changed = True
            if error:
                self.errors[name] = error
            else:
                self.errors.pop(name, None)
                self.replies[name] = reply

    def outdated(self):
        with self.lock:
            self.generation += 1
            self.pending.clear()
            self.read_at.clear()
            self.changed = True

    def take_changed(self) -> bool:
        with self.lock:
            changed, self.changed = self.changed, False
        return changed

    def rows(self, name: str) -> list[dict]:
        found = self.replies.get(name, {}).get(SOURCES[name][1])
        return [row for row in found if isinstance(row, dict)] if isinstance(found, list) else []

    def note(self, name: str) -> str:
        """Why there is nothing to show yet, or no newer answer."""
        if name in self.errors:
            return f"could not be read: {self.errors[name]}"
        return "" if name in self.replies else "reading…"


class Row:
    """One line. `run` acts on Enter, `hint` is the command it stands for,
    `guest` the guest the s/r/u keys act on, `mark` a colour."""

    def __init__(self, label: str, detail: str = "", run=None, hint: str = "", operation: str = "",
                 guest: str = "", mark: str = "", heading: bool = False):
        self.label, self.detail, self.run, self.hint = label, detail, run, hint
        self.operation, self.guest, self.mark, self.heading = operation, guest, mark, heading

    def key(self):
        return self.operation, self.label


class Task:
    """An operation that runs beside the screen."""

    def __init__(self, title: str, work, control=None):
        self.title, self.control = title, control
        self.phase, self.result, self.error = "", None, ""
        self.started = time.monotonic()
        self.thread = threading.Thread(target=self._run, args=(work,), daemon=True)
        self.thread.start()

    def _run(self, work):
        try:
            self.result = work(self)
        except (OSError, RuntimeError, ValueError) as exc:
            self.error = str(exc) or type(exc).__name__
        except (AttributeError, KeyError, TypeError) as exc:  # a reply of another shape
            self.error = f"unexpected reply ({type(exc).__name__})"

    def seconds(self) -> int:
        return int(time.monotonic() - self.started)


class TernuxTUI:
    def __init__(self, screen):
        self.screen = screen
        self.data = Data()
        self.rows: list[Row] = []
        self.tab = 0
        self.cursors: dict[int, object] = {}
        self.cursor = 0
        self.moved = False  # until then the cursor stays on the first line
        self.search = ""
        self.open_groups: set[str] = set()
        self.running: list[Task] = []
        self.last_reply: tuple[str, list[str]] | None = None
        self.message = ""
        self.last_key = time.monotonic()

    # -- what is on the screen --------------------------------------------

    @property
    def capabilities(self) -> dict | None:
        found = {row["id"]: row for row in self.data.rows("capabilities") if isinstance(row.get("id"), str)}
        return found or None

    def refresh(self, max_age: float = 0):
        self.data.request("capabilities", 3600)
        for name in TABS[self.tab][1]:
            self.data.request(name, max_age)

    def compose(self):
        name, sources, groups = TABS[self.tab]
        keep = self.selected().key() if self.selected() and self.moved else self.cursors.get(self.tab)
        rows: list[Row] = []
        for source in sources:
            rows += getattr(self, f"show_{source}")()
            if source in self.data.errors and source in self.data.replies:
                rows += self.notes(f"Not up to date: {self.data.errors[source]}", "bad")
        rows += self.show_all() if name == "All" else self.show_groups(groups)
        self.rows = rows
        chosen = [index for index, row in enumerate(rows) if row.run]
        self.cursor = next((index for index in chosen if rows[index].key() == keep),
                           min(chosen, key=lambda index: abs(index - self.cursor) if self.moved else index, default=0))

    def heading(self, text: str, source: str = "") -> list[Row]:
        note = self.data.note(source) if source and source not in self.data.replies else ""
        rows = [Row(text, heading=True)]
        if note:
            rows += self.notes(note, "bad" if source in self.data.errors else "dim")
        return rows

    def show_guests(self) -> list[Row]:
        rows = self.heading("GUESTS", "guests")
        guests = [row for row in self.data.rows("guests") if row.get("name")]
        guests.sort(key=lambda row: (row.get("display") is None, row.get("display") or 0, row["name"]))
        for guest in guests:
            name, display, running = guest["name"], guest.get("display"), guest.get("running") is True
            if guest.get("desktop_profile") is False:
                state = "shell only"
            else:
                state = "running" if running else "stopped"
                state += f" · display :{display}" if display is not None else ""
            rows.append(Row(f"  {name}", state, lambda n=name, r=running, d=guest: self.guest_menu(n, r, d),
                            f"tx {'stop' if running else 'start'} {name}", "guest", name, "good" if running else ""))
        if not guests and "guests" in self.data.replies:
            rows += self.notes("No guest yet. Choose “Install a desktop guest” below.", "dim")
        return rows

    def show_apps(self) -> list[Row]:
        rows, group = self.heading("TERMUX PROGRAMS", "apps"), None
        apps = self.data.rows("apps")
        order = list(dict.fromkeys(app.get("group") for app in apps))
        apps.sort(key=lambda app: order.index(app.get("group")))
        if apps:
            rows.append(Row(f"  {sum(bool(app.get('installed')) for app in apps)} of {len(apps)} installed", mark="dim"))
        for app in apps:
            if app.get("group") != group:
                group = app.get("group")
                rows.append(Row(f" {group}", heading=True))
            name, there = str(app.get("id")), bool(app.get("installed"))
            verb = "remove" if there else "install"
            rows.append(Row(f"  {'✓' if there else '·'} {app.get('label', name)}", "installed" if there else "",
                            lambda n=name, v=verb: self.operate(f"manager.app.{v}", {"app" if v == "remove" else "apps": n}),
                            f"tx app {verb} {name}", f"manager.app.{verb}", mark="good" if there else ""))
        return rows

    def show_backup(self) -> list[Row]:
        rows = self.heading("SAVED BACKUPS", "backup")
        backups = self.data.rows("backup")
        for backup in reversed(backups[-20:]):
            name, manifest = str(backup.get("id")), backup.get("manifest_hash", "")
            rows.append(Row(f"  {name}", "", lambda n=name, h=manifest: self.menu(
                f"Backup {n}", [("Restore it", "manager.backup.restore", {"manifest": h}),
                                ("Delete it", "manager.backup.remove", {"backup": n})]),
                "tx backup restore --apply HASH · tx backup remove ID", "backup"))
        if not backups and "backup" in self.data.replies:
            rows += self.notes("No backup yet. Choose “Create a backup” below.", "dim")
        return rows

    def show_jobs(self) -> list[Row]:
        rows = self.heading("SCHEDULED JOBS", "jobs")
        jobs = self.data.rows("jobs")
        for job in jobs:
            name, enabled = str(job.get("id")), bool(job.get("enabled"))
            running = bool(job.get("running"))
            verb = "disable" if enabled else "enable"
            choices = [("Run it now", "manager.schedule.run", {"id": name}),
                       (f"{verb.capitalize()} it", f"manager.schedule.{verb}", {"id": name}),
                       ("Earlier runs", "manager.schedule.history", {"id": name}),
                       ("Change it", "manager.schedule.update", {"id": name}),
                       ("Remove it", "manager.schedule.remove", {"id": name})]
            if running:
                choices[0] = ("Stop the current run", "manager.schedule.cancel", {"id": name})
            rows.append(Row(f"  {job.get('name', name)}",
                            f"{'running now' if running else 'on' if enabled else 'off'} · {job.get('schedule', '')} {job.get('timezone', '')}",
                            lambda n=name, c=choices: self.menu(f"Job {n}", c), f"tx schedule run --id {name}", f"job {name}",
                            mark="good" if enabled else ""))
        if not jobs and "jobs" in self.data.replies:
            rows += self.notes("No job yet. “Enable the daily backup” below is a good first one.", "dim")
        return rows

    def show_ssh(self) -> list[Row]:
        rows, reply = self.heading("SSH", "ssh"), self.data.replies.get("ssh")
        if reply:
            running = bool(reply.get("sshd_running"))
            state = "running" if running else "stopped" if reply.get("sshd_installed") else "not installed (pkg install openssh)"
            rows.append(Row("  SSH server", state, mark="good" if running else ""))
            rows.append(Row("  Allowed keys", str(reply.get("authorized_keys_entry_count", 0))))
        return rows

    def show_service(self) -> list[Row]:
        reply = self.data.replies.get("service")
        rows = self.heading("LOCAL SERVICE", "service")
        if reply:
            rows.append(Row("  Mode", str(reply.get("management_mode", "")).replace("-", " ") or "unknown"))
            rows += self.notes("Optional: only other programs on this device need it.", "dim")
        return rows

    def show_boot(self) -> list[Row]:
        rows, reply = self.heading("START AFTER A REBOOT", "boot"), self.data.replies.get("boot")
        if reply:
            on = reply.get("enabled") == "yes"
            verb = "disable" if on else "enable"
            rows.append(Row("  Local service at boot", "on" if on else "off", lambda: self.operate(f"manager.boot.{verb}"),
                            f"tx boot {verb}", f"manager.boot.{verb}", mark="good" if on else ""))
        return rows

    def operation_row(self, action, indent="  ") -> Row:
        mark = "bad" if action.risk == manager_actions.DANGER else ""
        return Row(f"{indent}{action.label}", "", lambda: self.operate(action.id),
                   manager_actions.command_text(action), action.id, mark=mark)

    def show_groups(self, groups) -> list[Row]:
        rows = []
        actions = self.actions()
        for group in groups:
            found = [action for action in actions if action.group == group]
            if found:
                rows += [*([Row("")] if rows or TABS[self.tab][1] else []), Row(group.upper() + (" · ACTIONS" if TABS[self.tab][1] else ""), heading=True), *(self.operation_row(action) for action in found)]
        return rows

    def actions(self) -> list:
        """While the list is being read the table itself is shown; the CLI
        still decides."""
        if self.capabilities is None:
            return list(manager_actions.ACTIONS)
        return manager_actions.available(self.capabilities, CLIENT_ID)

    def show_all(self) -> list[Row]:
        words = self.search.lower().split()
        rows = [Row("ALL OPERATIONS" + (f" matching “{self.search}”" if words else ""), heading=True)]
        groups: dict[str, list] = {}
        for action in self.actions():
            text = f"{action.group} {action.label} {manager_actions.command_text(action)}".lower()
            if all(word in text for word in words):
                groups.setdefault(action.group, []).append(action)
        for group, actions in groups.items():
            opened = bool(words) or group in self.open_groups
            rows.append(Row(f"  {'▾' if opened else '▸'} {group}", str(len(actions)),
                            None if words else lambda g=group: self.open_groups.__ixor__({g}), "Enter opens the group",
                            f"group {group}"))
            if opened:
                rows += [self.operation_row(action, "      ") for action in actions]
        if not groups:
            rows += self.notes("Nothing found. Escape shows everything again.", "dim")
        return rows

    # -- actions ----------------------------------------------------------

    def guest_menu(self, name: str, running: bool, guest: dict):
        target = {"guest": name}
        choices = [("Uninstall it", "manager.guest.uninstall", target)]
        if running:
            choices = [("Stop it", "manager.guest.stop", target), ("Restart it", "manager.guest.restart", target), *choices]
        elif guest.get("desktop_profile") is not False:
            choices.insert(0, ("Start it", "manager.guest.start", target))
        self.menu(f"Guest {name}", choices)

    def menu(self, title: str, choices: list[tuple]):
        options = [{"label": label, "value": index} for index, (label, action, _) in enumerate(choices)
                   if operation_allowed(self.capabilities, action)]
        if not options:
            self.message = "Nothing here is open to the terminal client."
            return
        item = self.pick(title, options)
        if item:
            _, action, preset = choices[item["value"]]
            self.operate(action, preset)

    def operate(self, action_id: str, preset: dict | None = None):
        """Asks for what is missing, confirms a change that deserves it, runs
        the operation and shows its reply. PRESET holds what the selected line
        already says; it is still checked against a fresh list."""
        self.message, self.moved = "", True
        action = manager_actions.BY_ID[action_id]
        values: dict[str, str] = {}
        prefill: dict[str, str] = {}
        chosen: list[dict] = []
        preset = preset or {}
        for param in action.params:
            if param.source == "plan":
                continue
            if param.source == "text":
                value = self.prompt(f"{param.label}{' (optional)' if param.optional else ''}",
                                    param.hint, prefill.get(param.name, ""))
                if value is None:
                    return self.say("Cancelled.")
                values[param.name] = value
                continue
            if param.source == "secret":
                value = self.prompt(param.label, param.hint, secret=True)
                # Twice: a mistake in the startup password would lock every shell.
                again = value and self.prompt(f"Repeat: {param.label}", "", secret=True)
                if value is None or again is None:
                    return self.say("Cancelled.")
                if value != again:
                    return self.say("The two entries are not the same.")
                values[param.name] = value
                continue
            task = Task("Reading the choices", lambda _, source=param.source: manager_actions.choices(source, CLIENT_ID))
            if not self.follow(task):
                return self.say("Cancelled.")
            if task.error:
                return self.say(f"Failed: {task.error}")
            options = manager_actions.fitting(task.result, chosen)
            if param.name in preset:
                options = [item for item in options if item["value"] == preset[param.name]]
                if not options:
                    self.data.outdated()
                    return self.say("That has changed in the meantime. The list is being read again.")
                items = options
            elif not options:
                if param.optional:
                    continue
                return self.say(f"Nothing to choose for “{param.label}” right now.")
            elif param.many:
                items = self.pick(f"{action.label}: {param.label.lower()}", options, many=True)
                if items == [] and not param.optional:
                    return self.say("Nothing was marked. Space marks a line.")
            else:
                item = self.pick(f"{action.label}: {param.label.lower()}", options)
                items = item and [item]
            if items is None:
                return self.say("Cancelled.")
            values[param.name] = ",".join(item["value"] for item in items)
            if not param.many:
                chosen += items
                prefill.update(items[0].get("fill", {}))
                if items[0].get("plan"):
                    values["plan"] = items[0]["plan"]
        try:
            command = shlex.join(manager_actions.build_argv(action, values))
        except ValueError as exc:
            return self.say(f"Failed: {exc}")
        # Starting a guest from its own line needs no second question.
        if action.risk == manager_actions.DANGER or action.warning or (action.risk != manager_actions.READ and not preset):
            title = f"{action.label}{': ' + ', '.join(preset.values()) if preset and 'manifest' not in preset else ''}"
            if not self.confirm(title, [*([action.warning, ""] if action.warning else []), f"tx {command}"]):
                return self.say("Cancelled.")
        control = manager_actions.Control(CLIENT_ID)

        def work(task):
            return manager_actions.run(action.id, values, CLIENT_ID, control=control,
                                       progress=lambda phase: setattr(task, "phase", phase))

        task = Task(action.label, work, control if action.stoppable else None)
        if self.follow(task, leave="leave it running"):
            title, lines = self.finish(task, action.risk != manager_actions.READ)
            self.pager(title, lines)
        else:
            self.running.append(task)
            self.say(f"{action.label} keeps running. o shows its reply when it is done.")

    def finish(self, task: Task, changes: bool = True) -> tuple[str, list[str]]:
        result = task.result or {"ok": False, "cancelled": False, "lines": [task.error or "No reply."]}
        state = "stopped" if result["cancelled"] else "done" if result["ok"] else "FAILED"
        self.last_reply = (f"{task.title}: {state}", result["lines"])
        self.say(f"{task.title}: {state}.")
        if changes:
            self.data.outdated()
        return self.last_reply

    def say(self, text: str):
        self.message = text

    def follow(self, task: Task, leave: str = "cancel") -> bool:
        """Shows the progress of TASK; False when the user stopped waiting."""
        task.thread.join(0.15)  # a quick answer needs no progress line
        self.screen.timeout(200)
        while task.thread.is_alive():
            if task.control and task.control.requested:
                keys = "stopping…"
            else:
                keys = f"{'[c] stop it  ' if task.control else ''}[q] {leave}"
            self.message = f"{'|/-' [int(time.monotonic() * 4) % 3]} {task.title} {task.phase} {task.seconds()}s   {keys}"
            self.draw()
            key = self.screen.getch()
            if key in (ord("q"), ord("Q"), 27):
                return False
            if key in (ord("c"), ord("C")) and task.control and not task.control.requested:
                task.control.cancel()
        self.message = ""
        return True

    # -- full-screen questions --------------------------------------------

    def put(self, y: int, x: int, text: str, attribute: int = 0):
        height, width = self.screen.getmaxyx()
        if 0 <= y < height and 0 <= x < width - 1:
            try:
                self.screen.addnstr(y, x, text, width - 1 - x, attribute)
            except curses.error:
                pass  # the window became smaller while it was drawn

    def color(self, mark: str) -> int:
        if mark == "dim":
            return curses.A_DIM
        pair = {"good": 1, "bad": 2, "brand": 1}.get(mark)
        return curses.color_pair(pair) if pair and curses.has_colors() else 0

    def bar(self, y: int, text: str):
        self.put(y, 0, text.ljust(self.screen.getmaxyx()[1]), curses.A_REVERSE)

    def page(self, title: str, lines: list[str], first: int, footer: str, marked: int = -1) -> int:
        """Draws a full-screen list and returns how many lines fit."""
        self.screen.erase()
        height = self.screen.getmaxyx()[0]
        self.put(0, 0, title, curses.A_BOLD | self.color("brand"))
        visible = max(1, height - 3)
        for offset, line in enumerate(lines[first:first + visible]):
            self.put(offset + 2 if height > 4 else offset + 1, 0, line,
                     curses.A_REVERSE if first + offset == marked else 0)
        self.bar(height - 1, footer)
        self.screen.refresh()
        return visible

    def wait_key(self):
        self.screen.timeout(-1)
        try:
            key = self.screen.get_wch()
        except curses.error:
            key = ""
        self.last_key = time.monotonic()
        return key

    def wrapped(self, lines: list[str]) -> list[str]:
        width = max(10, self.screen.getmaxyx()[1] - 1)
        return [part for line in lines
                for part in textwrap.wrap(line, width, drop_whitespace=False, subsequent_indent=self.indent(line, width)) or [""]]

    @staticmethod
    def indent(line: str, width: int) -> str:
        return " " * min(len(line) - len(line.lstrip()), width // 2)

    def notes(self, text: str, mark: str) -> list[Row]:
        return [Row(line, mark=mark) for line in self.wrapped([f"  {text}"])]

    @staticmethod
    def step(key, visible: int) -> int:
        return {"j": 1, curses.KEY_DOWN: 1, "k": -1, curses.KEY_UP: -1, curses.KEY_NPAGE: visible,
                curses.KEY_PPAGE: -visible, "g": -10 ** 6, "G": 10 ** 6}.get(key, 0)

    def pager(self, title: str, lines: list[str]):
        first = 0
        while True:
            text = self.wrapped(lines or ["Done."])
            visible = self.page(title, text, first, "[↑/↓] scroll  [space] page  [q] close")
            key = self.wait_key()
            if key in ("q", "Q", "\x1b", "\n", "\r", curses.KEY_ENTER):
                return
            first = max(0, min(len(text) - visible, first + (visible if key == " " else self.step(key, visible))))

    def pick(self, title: str, options: list[dict], many: bool = False):
        """The chosen option, or with MANY the marked ones; None = cancelled."""
        index, marked = 0, set()
        footer = "[space] mark  [enter] continue  [q] cancel" if many else "[↑/↓] move  [enter] choose  [q] cancel"
        while True:
            visible = max(1, self.screen.getmaxyx()[0] - 3)
            first = max(0, min(index - visible // 2, len(options) - visible))
            labels = [f"  [{'x' if place in marked else ' '}] {item['label']}" if many else f"  {item['label']}"
                      for place, item in enumerate(options)]
            self.page(f"{title}{f' ({len(marked)} marked)' if many else ''}", labels, first, footer, index)
            key = self.wait_key()
            if key in ("q", "Q", "\x1b"):
                return None
            if key in ("\n", "\r", curses.KEY_ENTER):
                return [options[place] for place in sorted(marked)] if many else options[index]
            if key == " " and many:
                marked ^= {index}
                index += 1
            index = max(0, min(len(options) - 1, index + self.step(key, visible)))

    def confirm(self, title: str, lines: list[str]) -> bool:
        curses.flushinp()  # a key typed earlier is not an answer
        while True:
            self.page(title, self.wrapped(lines), 0, "Go ahead?  [y] yes  [any other key] no")
            key = self.wait_key()
            if key not in ("", curses.KEY_RESIZE):
                return key in ("y", "Y")

    def prompt(self, label: str, hint: str, text: str = "", secret: bool = False) -> str | None:
        """One line of input; None when cancelled with Escape. A secret is
        shown as stars and kept exactly as typed."""
        while True:
            typed = "*" * len(text) if secret else text
            shown = f"> {typed}_"
            room = max(4, self.screen.getmaxyx()[1] - 2)
            # The end of a long value matters more than its start.
            shown = shown if len(shown) <= room else "…" + shown[-(room - 1):]
            note = [f"{'' if secret else 'For example: '}{hint}"] if hint else []
            self.page(label, [shown, "", *self.wrapped(note)], 0, "[enter] continue  [ctrl+u] clear  [esc] cancel")
            key = self.wait_key()
            if key == "\x1b":
                return None
            if key in ("\n", "\r", curses.KEY_ENTER):
                return text if secret else text.strip()
            if key in ("\x7f", "\b", curses.KEY_BACKSPACE):
                text = text[:-1]
            elif key == "\x15":
                text = ""
            elif isinstance(key, str) and key.isprintable():
                text += key

    # -- the main screen --------------------------------------------------

    def selected(self) -> Row | None:
        return self.rows[self.cursor] if 0 <= self.cursor < len(self.rows) and self.rows[self.cursor].run else None

    def move(self, step: int):
        chosen = [index for index, row in enumerate(self.rows) if row.run]
        if self.cursor in chosen:
            self.moved = True
            self.cursor = chosen[max(0, min(len(chosen) - 1, chosen.index(self.cursor) + step))]

    def switch(self, tab: int):
        if self.selected() and self.moved:
            self.cursors[self.tab] = self.selected().key()
        self.moved = False
        self.tab, self.rows, self.cursor, self.message = tab % len(TABS), [], 0, ""
        self.refresh(REFRESH_SECONDS)

    def draw_header(self, height: int, width: int) -> int:
        brand = self.color("brand") | curses.A_BOLD
        top = 0
        # The wordmark only gets its space where it does not crowd the list.
        if width >= len(WORDMARK[0]) + 2 and height >= len(WORDMARK) + 20:
            for index, row in enumerate(WORDMARK):
                self.put(index, max(0, (width - len(row)) // 2), row, brand)
            self.put(len(WORDMARK), max(0, (width - len(TAGLINE)) // 2), TAGLINE, curses.A_BOLD)
            top = len(WORDMARK) + 1
        names = [f" {index + 1} {tab[0]} " for index, tab in enumerate(TABS)]
        if sum(map(len, names)) >= width:  # a phone held upright
            names = [name if index == self.tab else f" {index + 1} " for index, name in enumerate(names)]
        x = 0
        for index, name in enumerate(names):
            self.put(top, x, name, curses.A_REVERSE | curses.A_BOLD if index == self.tab else 0)
            x += len(name)
        if self.running:
            text = f" {len(self.running)} running: {self.running[-1].title} {self.running[-1].seconds()}s"
            self.put(top + 1, 0, text, brand)
        return top + 2

    def draw(self):
        self.screen.erase()
        height, width = self.screen.getmaxyx()
        top = self.draw_header(height, width)
        visible = max(1, height - top - 2)
        first = max(0, min(self.cursor - visible // 2, len(self.rows) - visible))
        labels = [len(row.label) for row in self.rows if row.detail]
        column = min(max(labels, default=0) + 2, max(16, width // 2))
        for offset, row in enumerate(self.rows[first:first + visible]):
            y, index = top + offset, first + offset
            if row.heading:
                self.put(y, 0, row.label, curses.A_BOLD)
                continue
            allowed = not row.operation.startswith("manager.") or operation_allowed(self.capabilities, row.operation)
            detail = row.detail if allowed else "not open to the terminal client"
            text = f"{row.label[:column - 1]:<{column}}{detail}" if detail else row.label
            if index == self.cursor and row.run:
                self.put(y, 0, text.ljust(width), curses.A_REVERSE)
            else:
                self.put(y, 0, text, self.color(row.mark if allowed else "dim"))
        selected = self.selected()
        self.put(height - 2, 0, f" {selected.hint}" if selected else "", self.color("brand"))
        busy = any(name in self.data.pending for name in TABS[self.tab][1])
        keys = f"{'reading…  ' if busy else ''}[enter] act  [/] find  [?] help  [q] quit"
        self.bar(height - 1, self.message or keys)
        self.screen.refresh()

    def activate(self, action):
        action()
        self.last_key = time.monotonic()
        self.data.changed = True

    def handle(self, key: int) -> bool:
        """Acts on one key; False ends the program."""
        row = self.selected()
        letter = chr(key) if 0 < key < 256 else ""
        if letter in ("q", "Q"):
            if not self.running:
                return False
            return not self.confirm("Quit", [f"Still running: {', '.join(task.title for task in self.running)}.",
                                             "It goes on without this screen, but you will not see its reply."])
        self.message = ""
        if key in (curses.KEY_DOWN, ord("j")):
            self.move(1)
        elif key in (curses.KEY_UP, ord("k")):
            self.move(-1)
        elif key in (curses.KEY_NPAGE, curses.KEY_PPAGE):
            self.move(10 if key == curses.KEY_NPAGE else -10)
        elif letter in ("g", "G"):
            self.move(-10 ** 6 if letter == "g" else 10 ** 6)
        elif key in (curses.KEY_RIGHT, ord("l"), 9):
            self.switch(self.tab + 1)
        elif key in (curses.KEY_LEFT, ord("h"), curses.KEY_BTAB):
            self.switch(self.tab - 1)
        elif letter.isdigit() and 1 <= int(letter) <= len(TABS):
            self.switch(int(letter) - 1)
        elif letter == "/":
            wanted = self.prompt("Find an operation", "backup", self.search)
            if wanted is not None:
                self.search = wanted
                self.switch(len(TABS) - 1)
        elif key == 27:
            self.search, self.moved = "", False
        elif letter == "R":
            self.data.outdated()
            self.refresh()
        elif letter == "?":
            self.pager("Keys", list(HELP))
        elif letter == "o":
            if self.last_reply:
                self.pager(*self.last_reply)
            else:
                self.say("Nothing has run yet.")
        elif key in (curses.KEY_ENTER, 10, 13) and row:
            if row.operation.startswith("manager.") and not operation_allowed(self.capabilities, row.operation):
                self.say("This is not open to the terminal client.")
            else:
                self.activate(row.run)
        elif letter in ("s", "r", "u") and letter and row and row.guest:
            running = row.mark == "good"
            verb = {"s": "stop" if running else "start", "r": "restart", "u": "uninstall"}[letter]
            if operation_allowed(self.capabilities, f"manager.guest.{verb}"):
                self.activate(lambda: self.operate(f"manager.guest.{verb}", {"guest": row.guest}))
        return True

    def loop(self):
        try:
            curses.curs_set(0)
        except curses.error:
            pass  # some terminals refuse to hide the cursor; harmless
        if curses.has_colors():
            curses.use_default_colors()
            # The Ternux Green accent of the installer's own wordmark.
            curses.init_pair(1, curses.COLOR_GREEN, -1)
            curses.init_pair(2, curses.COLOR_RED, -1)
        self.refresh()
        redraw = True
        while True:
            for task in [task for task in self.running if not task.thread.is_alive()]:
                self.running.remove(task)
                self.finish(task)
                self.message += " o shows the reply."
            if time.monotonic() - self.last_key < IDLE_SECONDS:
                self.refresh(REFRESH_SECONDS)
            if self.data.take_changed() or redraw or self.running:
                self.compose()
                self.draw()
            # Returns at once when a key is there, so typing is never delayed.
            self.screen.timeout(150)
            key = self.screen.getch()
            redraw = key != -1
            if redraw:
                self.last_key = time.monotonic()
                if not self.handle(key):
                    return


def main() -> int:
    if not (sys.stdin.isatty() and sys.stdout.isatty()):
        print("tx tui needs a terminal. For scripts use tx COMMAND --json.", file=sys.stderr)
        return 1
    try:
        locale.setlocale(locale.LC_ALL, "")
    except locale.Error:
        pass
    os.environ.setdefault("ESCDELAY", "25")
    try:
        curses.wrapper(lambda screen: TernuxTUI(screen).loop())
    except KeyboardInterrupt:
        pass
    except curses.error as exc:
        print(f"This terminal cannot show the terminal UI ({exc}). Try: TERM=xterm-256color tx tui", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
