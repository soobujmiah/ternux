#!/usr/bin/env python3
"""Behaviour of `tx tui` on a screen that only exists in memory: it answers at
once while the commands behind it are slow, reads only the open tab, checks a
choice again before it acts, and survives errors and tiny windows. That it
draws in a real terminal is covered by tests/tui_cli.sh."""
import curses
import importlib.util
import json
import os
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "lib"))
import manager_actions

spec = importlib.util.spec_from_file_location("tui", ROOT / "lib/ternux-tui.py")
tui = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tui)

CLI = """#!/usr/bin/env python3
import json, os, sys, time
home, args = os.environ["FAKE"], sys.argv[1:-1]
with open(home + "/calls", "a") as calls:
    calls.write(os.environ["TERNUX_MANAGER_CLIENT"] + " " + " ".join(args) + "\\n")
replies = json.load(open(home + "/replies"))
name = " ".join(args)
key = next((key for key in sorted(replies, key=len, reverse=True) if name.startswith(key)), "")
reply = replies.get(key, {"status": "ok", "message": "fine"})
time.sleep(reply.pop("sleep", 0))
print(json.dumps(reply))
sys.exit(1 if reply.get("code") else 0)
"""


class Screen:
    """KEYS are typed one by one; a callable is a check or a change between two
    keys, and "wait:TEXT" waits until TEXT is shown."""

    def __init__(self, keys, size=(30, 80)):
        self.keys, self.size, self.lines, self.shown = list(keys), size, {}, ""
        self.delay = 0

    def getmaxyx(self):
        return self.size

    def erase(self):
        self.lines = {}

    def addnstr(self, y, x, text, count, _attribute=0):
        assert 0 <= y < self.size[0] and 0 <= x < self.size[1] and count > 0, "drew outside the window"
        assert len(text[:count]) + x < self.size[1], "a line is wider than the window"
        old = self.lines.get(y, "").ljust(x)
        self.lines[y] = old[:x] + text[:count] + old[x + len(text[:count]):]

    def refresh(self):
        self.shown = "\n".join(self.lines.get(y, "").rstrip() for y in range(self.size[0]))

    def timeout(self, delay):
        self.delay = delay

    def next(self):
        deadline = time.monotonic() + 15
        while self.keys:
            key = self.keys[0]
            if callable(key):
                self.keys.pop(0)
                key(self)
            elif isinstance(key, str) and key.startswith("wait:"):
                if key[5:] in self.shown:
                    self.keys.pop(0)
                elif self.delay >= 0:
                    time.sleep(0.02)
                    self.waited = getattr(self, "waited", time.monotonic())
                    assert time.monotonic() - self.waited < 15, f"never shown: {key[5:]}\n{self.shown}"
                    return None
                else:
                    raise AssertionError(f"not on this page: {key[5:]}\n{self.shown}")
            else:
                self.waited = time.monotonic()
                return self.keys.pop(0)
            assert time.monotonic() < deadline
        raise AssertionError(f"the program did not end\n{self.shown}")

    def getch(self):
        key = self.next()
        return -1 if key is None else ord(key) if isinstance(key, str) else key

    def get_wch(self):
        return self.next()


def expect(condition, message):
    if not condition:
        raise AssertionError(message)


def shows(text):
    return lambda screen: expect(text in screen.shown, f"missing: {text}\n{screen.shown}")


def hides(text):
    return lambda screen: expect(text not in screen.shown, f"still shown: {text}\n{screen.shown}")


for name in ("curs_set", "use_default_colors", "init_pair", "flushinp"):
    setattr(curses, name, lambda *_: None)
curses.has_colors = lambda: False
LASTED = []
PLAN = "sha256:" + "a" * 64
GUESTS = [{"name": "debian", "display": 1, "running": True, "desktop_profile": True, "plan_id": PLAN},
          {"name": "kali", "display": 3, "running": False, "desktop_profile": True, "plan_id": PLAN}]
ALL = [{"id": action.id, "clients": ["cli", "gtk", "tui", "control_center"], "description": ""} for action in manager_actions.ACTIONS]


def play(keys, size=(30, 80), **replies):
    """Runs the program against the fake command line; returns its calls."""
    (home / "calls").write_text("")
    base = {"capabilities": {"operations": ALL}, "guests": {"guests": GUESTS}, "app list": {"apps": [
        {"id": "gimp", "group": "Graphics", "label": "GIMP", "installed": False},
        {"id": "firefox", "group": "Web", "label": "Firefox", "installed": True}]},
        "backup": {"backups": [{"id": "b1", "manifest_hash": PLAN}]},
        "schedule list": {"jobs": [{"id": "daily", "name": "Daily", "schedule": "0 3 * * *", "timezone": "UTC", "enabled": True}]},
        "ssh": {"sshd_installed": True, "sshd_running": False}, "boot status": {"enabled": "no"},
        "service status": {"management_mode": "direct-cli"}}
    write({**base, **{key.replace("_", " "): value for key, value in replies.items()}})
    program = tui.TernuxTUI(Screen(keys, size))
    started = time.monotonic()
    program.loop()
    LASTED.append(time.monotonic() - started)
    while program.data.pending:  # reads that nobody waited for
        time.sleep(0.02)
    return (home / "calls").read_text().splitlines()


def write(replies):
    (home / "replies").write_text(json.dumps(replies))


def change(key, value):
    def apply(_):
        write({**json.loads((home / "replies").read_text()), key: value})
    return apply


with tempfile.TemporaryDirectory() as directory:
    home = Path(directory)
    os.environ["FAKE"] = directory
    cli = home / "ternux"
    cli.write_text(CLI)
    cli.chmod(0o755)
    manager_actions.cli_path = lambda: cli

    # The screen is there and answers while every read is still running.
    play(["wait:reading", "j", "2", shows("TERMUX PROGRAMS"), "8", shows("▸ Overview"), "q"],
         guests={"guests": GUESTS, "sleep": 3}, capabilities={"operations": ALL, "sleep": 3}, app_list={"apps": [], "sleep": 3})
    expect(LASTED[-1] < 2.5, "the screen waited for the commands behind it")

    # Only the open tab is read, each source once, all as this client.
    calls = play(["wait:kali", "3", "wait:b1", "1", "wait:kali", "3", "wait:b1", "q"])
    expect(sorted(calls) == ["tui backup", "tui capabilities", "tui guests"], f"reads: {calls}")

    # Start from the line itself: no question, with a freshly read plan.
    calls = play(["wait:kali", "j", shows("tx start kali"), "s", "wait:Start a guest: done", "q", "wait:Start a guest: done.", "q"])
    expect(any(call.startswith(f"tui guest start kali {PLAN} --idempotency-key ") for call in calls), f"start: {calls}")
    expect(calls.count("tui guests") >= 3, "the list was not read again after a change")
    # Stopping closes programs, so it asks; anything but y is no.
    calls = play(["wait:debian", "\n", shows("Restart it"), "\n", "wait:Go ahead?", "n", "wait:Cancelled", "q"])
    expect(not any("guest stop" in call for call in calls), "a refused question still acted")
    # The guest was started elsewhere after it was drawn.
    calls = play(["wait:kali", "j", change("guests", {"guests": [{**GUESTS[1], "running": True}]}), "s", "wait:changed in the meantime", "q"])
    expect(not any("guest start" in call for call in calls), "an outdated line acted")

    # Programs, and a refusal that is shown as one.
    calls = play(["2", "wait:GIMP", shows("1 of 2 installed"), "\n", "wait:tx app install gimp", "y", "wait:Install programs: FAILED",
                  shows("no space"), "q", "q"], app_install={"code": "X", "message": "no space", "status": "error"})
    expect(any(call.startswith("tui app install gimp --idempotency-key") for call in calls), f"apps: {calls}")
    # Several at once from the operation itself; none marked is not an install.
    calls = play(["2", "wait:GIMP", "/", *"install programs", "\n", shows("Termux apps"), "\n", "wait:[ ] Graphics: GIMP",
                  "\n", "wait:Nothing was marked", "q"])
    expect(not any("app install" in call for call in calls), "an empty selection installed something")

    # A slow operation can be left alone, then reports back; or be stopped.
    play(["wait:kali", "j", "s", "wait:leave it running", "q", "wait:1 running: Start a guest", "2", "wait:GIMP",
          "wait:Start a guest: done. o shows", "o", shows("Start a guest: done"), "q", "q"],
         guest_start={"status": "ok", "sleep": 1.5})
    play(["7", "/", *"run repairs", "\n", "\n", "y", "wait:[c] stop it", "c", "wait:Run repairs: stopped", "q", "q"],
         repair={"status": "ok", "sleep": 30})
    # Leaving the program with something running asks first.
    play(["wait:kali", "j", "s", "wait:leave it running", "q", "wait:1 running", "q", shows("Still running"), "n", "q", "y"],
         guest_start={"status": "ok", "sleep": 1})

    # An error is shown, the last good list stays, and R reads again.
    play(["wait:kali", change("guests", {"code": "X", "message": "proot is busy"}), "R", "wait:Not up to date: proot is busy",
          shows("kali"), change("guests", {"guests": GUESTS}), "R", lambda screen: None, "wait:[enter] act", "q"])
    play(["wait:could not be read: not there", "q"], guests={"code": "X", "message": "not there"})
    play(["wait:unexpected reply", "q"], guests={"guests": "text"})
    # An operation this client may not run is neither listed nor started.
    closed = [{**row, "clients": ["cli"]} if row["id"].startswith("manager.guest.") else row for row in ALL]
    calls = play(["wait:kali", "wait:DISPLAYS", hides("Start a guest"), "j", "s", "\n", "wait:Nothing here is open", "q"],
                 capabilities={"operations": closed})
    expect(not any("guest start" in call for call in calls), "a closed operation was started")

    # Secrets are typed twice, never shown, and never on a command line.
    keys = ["wait:kali", "/", *"install a desktop", "\n", "\n", "wait:void", "\n", "wait:Extras", "\n", "wait:Shell startup password", *"pw1", hides("pw1"),
            shows("***"), "\n", *"pw2", "\n", "wait:not the same", "q"]
    calls = play(keys, distro_list={"profiles": [{"name": "void", "family": "void", "desktop_ready": False}]},
                 workload_list={"workloads": [{"id": "extras", "name": "Extras", "label": "Extras", "group": "More", "families": ["void"], "size": ""}]})
    expect("pw1" not in " ".join(calls), "a password reached a command line")

    # Every tab draws in every window, also far too small a one, and a narrow
    # one keeps the tab numbers and the state of a guest.
    for size in ((60, 200), (24, 46), (12, 30), (5, 12), (3, 6), (1, 2)):
        play(["1", *"jj2jj3jj4jj5jj6jj7jj8jj", "?", "q", "1", curses.KEY_RESIZE, "q"], size)
    play(["wait:kali", shows("1 Desktops  2  3 "), shows("running · display :1"), "q"], (24, 46))
    # Every operation has its place, and each group a tab of its own.
    grouped = {group for tab in tui.TABS for group in tab[2]}
    expect(grouped == {action.group for action in manager_actions.ACTIONS}, f"groups without a tab: {grouped}")
print("the terminal UI answers at once, reads only what it shows, checks before it acts and survives errors and small windows")
