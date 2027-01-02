"""One table of Ternux manager operations for every interactive client.

The GTK window, the terminal UI and the browser Control Center all build their
operation lists, forms and command lines from here and run the same
`tx ... --json`. Which operations exist, who may call them and whether
a value is valid is still decided by the manager (lib/manager.sh); this module
only knows how to ask for them. tests/manager_actions.py checks that every
registered operation has a row and that each row reaches its own operation.
"""
from __future__ import annotations

import json
import os
import re
import signal
import subprocess
import threading
import time
import uuid
from dataclasses import dataclass
from pathlib import Path

QUICK, MEDIUM, LONG = 90, 330, 7200
MAX_REPLY = 2 * 1024 * 1024
READ, CHANGE, DANGER = "read", "change", "danger"


@dataclass(frozen=True)
class Param:
    name: str
    label: str
    source: str = "text"  # "text", "secret", "flag" or another key of choices()
    optional: bool = False
    hint: str = ""
    many: bool = False    # several choices, joined with commas


@dataclass(frozen=True)
class Action:
    id: str
    group: str
    label: str
    # Command words after `tx`. "{x}" is a parameter; a nested tuple is
    # dropped as a whole when its parameter was left empty. A "secret" never
    # becomes a word: each one is a line on the command's standard input.
    argv: tuple
    params: tuple = ()
    risk: str = READ
    timeout: int = QUICK
    keyed: bool = False       # the handler honours --idempotency-key
    background: bool = False  # returns a durable job to follow
    stoppable: bool = True    # its process group is all there is to end
    warning: str = ""


GUEST = Param("guest", "Guest", "guests")
STOPPED = Param("guest", "Guest", "guests:stopped")
RUNNING = Param("guest", "Guest", "guests:running")
# Filled in from the chosen guest or migration, never typed: it ties the
# confirmation to the state the user was looking at.
PLAN = Param("plan", "Plan", "plan")
JOB = Param("id", "Job", "jobs")


def _guest(verb: str, label: str, param: Param, risk=CHANGE, warning="") -> Action:
    return Action(f"manager.guest.{verb}", "Guests", label, ("guest", verb, "{guest}", "{plan}"),
                  (param, PLAN), risk, MEDIUM, True, False, False, warning)


ACTIONS: tuple[Action, ...] = (
    Action("manager.info", "Overview", "Device and software information", ("info",)),
    Action("manager.state", "Overview", "Installation state", ("state",)),
    Action("manager.status", "Overview", "Manager and desktop status", ("service", "status")),
    Action("manager.capabilities", "Overview", "Registered operations", ("capabilities",)),
    Action("manager.doctor", "Overview", "Full diagnostics", ("doctor",), timeout=MEDIUM),
    Action("manager.verify", "Overview", "Verify the selected guest", ("verify",), timeout=MEDIUM),
    Action("manager.benchmark", "Overview", "Benchmark", ("benchmark",), timeout=MEDIUM),
    Action("manager.adb", "Overview", "ADB server diagnostic", ("adb",)),
    Action("manager.repair", "Overview", "Run repairs", ("repair",), (), CHANGE, LONG, True,
           warning="May install packages and rewrite launcher files."),

    Action("manager.guests", "Guests", "Installed guests", ("guests",)),
    _guest("start", "Start a guest", STOPPED),
    _guest("stop", "Stop a guest", RUNNING, warning="Open applications in the guest are closed."),
    _guest("restart", "Restart a guest", RUNNING, warning="Open applications in the guest are closed."),
    _guest("uninstall", "Delete a guest", GUEST, DANGER,
           "The guest and every file inside it are deleted permanently."),
    Action("manager.guest.install", "Guests", "Install a desktop guest",
           ("guest", "install", "{distro}", ("--workloads", "{workloads}"), "--passwords-stdin",
            ("--no-password", "{no_password}")),
           (Param("distro", "Distribution", "distros"),
            Param("workloads", "Extra software", "workloads", optional=True, many=True),
            Param("startup_password", "Shell startup password, for every shell on this device", "secret", optional=True,
                  hint="empty keeps the current one"),
            Param("sudo_password", "Sudo password for the new guest", "secret", optional=True,
                  hint="needed for a new guest, unless passwords are off"),
            Param("no_password", "Install without passwords", "flag", optional=True,
                  hint="no startup password and passwordless guest sudo")), CHANGE, LONG, True, True,
           warning="Downloads several hundred megabytes and can take a long time."),
    Action("manager.workload.list", "Guests", "Extra software choices", ("workload", "list")),
    Action("manager.job.status", "Guests", "Look up a background job", ("job", "status", "{job}"),
           (Param("job", "Job ID", hint="00000000-0000-0000-0000-000000000000"),)),
    Action("manager.job.cancel", "Guests", "Cancel a background job", ("job", "cancel", "{job}"),
           (Param("job", "Job ID", hint="00000000-0000-0000-0000-000000000000"),), CHANGE,
           warning="Ends the running step at once. A cancelled install continues from there when you install that guest again."),
    Action("manager.distro.list", "Guests", "Desktop profile catalog", ("distro", "list")),
    Action("manager.distro.search", "Guests", "Search guest images", ("distro", "search", "{query}"),
           (Param("query", "Search text", hint="alpine"),)),
    Action("manager.distro.image_install", "Guests", "Add a shell-only image",
           ("distro", "image-install", "{image}", ("{name}",)),
           (Param("image", "Image reference", hint="alpine:3.20"), Param("name", "Guest name", optional=True)),
           CHANGE, LONG, True, warning="Downloads and unpacks a third-party image. It gets no desktop."),

    Action("manager.displays", "Displays", "Display assignments", ("displays",)),
    Action("manager.migrate.apply", "Displays", "Apply the display migration", ("migrate", "--apply", "{plan}"),
           (Param("plan", "Migration plan", "migration"),), CHANGE, MEDIUM, True),
    Action("manager.migrate.recover", "Displays", "Recover an interrupted migration", ("migrate", "--recover"),
           (), CHANGE),

    Action("manager.app.list", "Termux apps", "Programs for the Termux desktop", ("app", "list")),
    Action("manager.app.install", "Termux apps", "Install programs", ("app", "install", "{apps}"),
           (Param("apps", "Programs", "apps:absent", many=True),), CHANGE, LONG, True,
           warning="Downloads packages from Termux's own repositories."),
    Action("manager.app.remove", "Termux apps", "Remove a program", ("app", "remove", "{app}"),
           (Param("app", "Program", "apps:installed"),), DANGER, MEDIUM, True, warning="Packages that need it are removed too."),

    Action("manager.theme.show", "Appearance", "Active theme", ("theme", "show")),
    Action("manager.theme.list", "Appearance", "Themes", ("theme", "list")),
    Action("manager.theme.set", "Appearance", "Set the theme", ("theme", "set", "{theme}"),
           (Param("theme", "Theme", "themes"),), CHANGE),
    Action("manager.wallpaper.current", "Appearance", "Current wallpaper", ("wallpaper", "current")),
    Action("manager.wallpaper.list", "Appearance", "Wallpapers", ("wallpaper", "list")),
    Action("manager.wallpaper.set", "Appearance", "Set the wallpaper", ("wallpaper", "set", "{wallpaper}"),
           (Param("wallpaper", "Wallpaper", "wallpapers"),), CHANGE),
    Action("manager.wallpaper.refresh", "Appearance", "Reapply the wallpaper", ("wallpaper", "refresh"), (), CHANGE),

    Action("manager.backend.show", "Graphics", "GPU backend", ("backend", "show")),
    Action("manager.gpu.show", "Graphics", "GPU details", ("gpu", "show")),
    Action("manager.backend.set", "Graphics", "Choose the GPU backend", ("backend", "set", "{backend}"),
           (Param("backend", "Backend", "backends"),), CHANGE),
    Action("manager.backend.detect", "Graphics", "Detect the GPU backend", ("backend", "detect"), (), CHANGE),
    Action("manager.backend.update", "Graphics", "Update the Turnip driver", ("backend", "update"), (),
           CHANGE, LONG, True, warning="Downloads the driver into managed guests."),

    Action("manager.extension.list", "Extensions", "Extensions", ("extension", "list")),
    Action("manager.extension.install", "Extensions", "Install an extension", ("extension", "install", "{extension}"),
           (Param("extension", "Extension", "extensions:absent"),), CHANGE, LONG, True,
           warning="Downloads files and may install guest packages."),
    Action("manager.extension.repair", "Extensions", "Repair an extension", ("extension", "repair", "{extension}"),
           (Param("extension", "Extension", "extensions:installed"),), CHANGE, LONG, True),
    Action("manager.extension.remove", "Extensions", "Remove an extension", ("extension", "remove", "{extension}"),
           (Param("extension", "Extension", "extensions:installed"),), DANGER, MEDIUM, True),

    Action("manager.storage.status", "Storage", "Storage policy", ("storage", "status")),
    Action("manager.storage.list", "Storage", "Granted directories", ("storage", "list")),
    Action("manager.storage.policy", "Storage", "Change the storage policy", ("storage", "policy", "{mode}"),
           (Param("mode", "Policy", "storage_policies"),), CHANGE, QUICK, True,
           warning="allow-all lets every managed guest read and write all of /sdcard."),
    Action("manager.storage.grant", "Storage", "Grant a directory", ("storage", "grant", "{path}"),
           (Param("path", "Directory", hint="/sdcard/Documents"),), CHANGE, QUICK, True),
    Action("manager.storage.revoke", "Storage", "Revoke a directory", ("storage", "revoke", "{path}"),
           (Param("path", "Directory", "grants"),), CHANGE, QUICK, True),
    Action("manager.blender.status", "Blender", "Blender, EEVEE path and MCP status", ("blender", "status")),
    Action("manager.blender.eevee_path", "Blender", "Install EEVEE GPU path", ("blender", "eevee-path"), (), CHANGE, LONG, True,
           warning="Installs Blender and Xvfb in the guest when missing; renders then use the Adreno GPU through Zink/Turnip."),
    Action("manager.blender.mcp_install", "Blender", "Install Blender GPU MCP", ("blender", "mcp-install"), (), CHANGE, QUICK, True,
           warning="Installs a local stdio MCP server in the guest that runs the Blender Python scripts an agent gives it."),

    Action("manager.backup", "Backups", "Backups", ("backup",)),
    Action("manager.backup.create", "Backups", "Create a backup", ("backup", "create"), (), CHANGE),
    Action("manager.backup.restore", "Backups", "Restore a backup", ("backup", "restore", "--apply", "{manifest}"),
           (Param("manifest", "Backup", "backup_manifests"),), DANGER, MEDIUM, True,
           warning="Replaces the current Ternux configuration. Refused while a guest it covers is running."),
    Action("manager.backup.recover", "Backups", "Recover an interrupted restore", ("backup", "recover"), (), CHANGE),
    Action("manager.backup.remove", "Backups", "Delete a backup", ("backup", "remove", "{backup}"),
           (Param("backup", "Backup", "backups"),), DANGER),

    Action("manager.schedule.list", "Schedule", "Scheduled jobs", ("schedule", "list")),
    Action("manager.schedule.create", "Schedule", "Create a job",
           ("schedule", "create", "--id", "{id}", "--name", "{name}", "--operation", "{operation}",
            "--schedule", "{schedule}", ("--timezone", "{timezone}"), ("--enabled", "{enabled}")),
           (Param("id", "Job ID", hint="nightly-backup"), Param("name", "Name", hint="Nightly backup"),
            Param("operation", "Operation", "schedulable"), Param("schedule", "Cron schedule", hint="0 3 * * *"),
            Param("timezone", "Timezone", optional=True, hint="this device"),
            Param("enabled", "Enable it now", "flag", optional=True)), CHANGE),
    Action("manager.schedule.preview", "Schedule", "When would a schedule run?",
           ("schedule", "preview", "--schedule", "{schedule}"),
           (Param("schedule", "Cron schedule", hint="0 3 * * *"),)),
    Action("manager.schedule.update", "Schedule", "Change a job",
           ("schedule", "update", "--id", "{id}", "--name", "{name}", "--schedule", "{schedule}",
            ("--timezone", "{timezone}")),
           (JOB, Param("name", "Name"), Param("schedule", "Cron schedule", hint="0 3 * * *"),
            Param("timezone", "Timezone", optional=True, hint="unchanged")), CHANGE),
    Action("manager.schedule.enable", "Schedule", "Enable a job", ("schedule", "enable", "--id", "{id}"),
           (Param("id", "Job", "jobs:disabled"),), CHANGE),
    Action("manager.schedule.disable", "Schedule", "Disable a job", ("schedule", "disable", "--id", "{id}"),
           (Param("id", "Job", "jobs:enabled"),), CHANGE),
    Action("manager.schedule.run", "Schedule", "Run a job now", ("schedule", "run", "--id", "{id}"),
           (JOB,), CHANGE, MEDIUM, True),
    Action("manager.schedule.cancel", "Schedule", "Stop a running job", ("schedule", "cancel", "--id", "{id}"),
           (Param("id", "Job", "jobs:running"),), CHANGE),
    Action("manager.schedule.history", "Schedule", "Run history", ("schedule", "history", "--id", "{id}"), (JOB,)),
    Action("manager.schedule.remove", "Schedule", "Remove a job", ("schedule", "remove", "--id", "{id}"),
           (JOB,), DANGER, warning="The job, its cron line and its run history are deleted."),
    Action("manager.schedule.scripts", "Schedule", "Job scripts", ("schedule", "scripts")),
    Action("manager.schedule.scripts.approve", "Schedule", "Approve a script",
           ("schedule", "scripts", "approve", "{script}", "{plan}"), (Param("script", "Script", "scripts:new"), PLAN), DANGER,
           warning="Read the script first. Once approved it can run on a schedule with everything your Termux user may do."),
    Action("manager.schedule.scripts.revoke", "Schedule", "Withdraw a script's approval",
           ("schedule", "scripts", "revoke", "{script}"), (Param("script", "Script", "scripts:approved"),), CHANGE),
    Action("manager.cron", "Schedule", "Cron diagnostic", ("cron",)),
    Action("manager.cron.enable", "Schedule", "Enable the daily backup", ("cron", "enable", "--job", "backup-create"),
           (), CHANGE),
    Action("manager.cron.disable", "Schedule", "Disable the daily backup",
           ("cron", "disable", "--job", "backup-create"), (), CHANGE),

    Action("manager.profile.show", "Device profiles", "Current device", ("profile", "show")),
    Action("manager.profile.list", "Device profiles", "Saved profiles", ("profile", "list")),
    Action("manager.profile.load", "Device profiles", "Read a profile", ("profile", "load", "{profile}"),
           (Param("profile", "Profile", "profiles"),)),
    Action("manager.profile.compare", "Device profiles", "Compare with this device",
           ("profile", "compare", "{profile}"), (Param("profile", "Profile", "profiles"),)),
    Action("manager.profile.save", "Device profiles", "Save this device", ("profile", "save", "{name}"),
           (Param("name", "Profile name", hint="default"),), CHANGE, QUICK, True,
           warning="A profile with the same name is replaced."),

    Action("manager.ssh", "SSH", "SSH diagnostic", ("ssh",)),
    Action("manager.ssh.start", "SSH", "Start SSH on this device only", ("ssh", "start"), (), CHANGE),
    Action("manager.ssh.stop", "SSH", "Stop SSH", ("ssh", "stop"), (), CHANGE),
    Action("manager.ssh.enroll", "SSH", "Allow a public key", ("ssh", "enroll", "--key", "{key}"),
           (Param("key", "Public key", hint="ssh-ed25519 AAAA... name"),), DANGER,
           warning="Whoever holds the matching private key can log in to Termux."),

    Action("manager.logs.list", "Logs", "Log files", ("logs", "list")),
    Action("manager.logs.show", "Logs", "Read the main log", ("logs", "show")),
    Action("manager.logs.clear", "Logs", "Empty the main log", ("logs", "clear"), (), DANGER, QUICK, True),

    Action("manager.update.check", "Updates", "Check for an update", ("update", "check")),
    Action("manager.update.run", "Updates", "Install the update", ("update", "run"), (), CHANGE, LONG, True, stoppable=False,
           warning="Restart this manager afterwards to use the new version."),

    Action("manager.boot.status", "Manager service", "Start-at-boot state", ("boot", "status")),
    Action("manager.boot.enable", "Manager service", "Start at boot", ("boot", "enable"), (), CHANGE),
    Action("manager.boot.disable", "Manager service", "Do not start at boot", ("boot", "disable"), (), CHANGE),
    Action("manager.start", "Manager service", "Start the service", ("service", "start"), (), CHANGE),
    Action("manager.stop", "Manager service", "Stop the service", ("service", "stop"), (), CHANGE),
    Action("manager.restart", "Manager service", "Restart the service", ("service", "restart"), (), CHANGE),
)
BY_ID = {action.id: action for action in ACTIONS}

# A stop must work while the thing it stops is still running, so a client that
# allows one change at a time lets these two through.
STOPS = {"manager.job.cancel", "manager.schedule.cancel"}

FIXED = {
    "backends": ("auto", "zink", "virgl"),
    "storage_policies": ("deny-all", "scoped-only", "allow-all"),
}
SCHEDULABLE = ("manager.backup.create", "manager.doctor", "manager.update.check")


class ActionError(ValueError):
    """The request itself is wrong; nothing was run."""


def cli_path() -> Path:
    prefix = Path(os.environ.get("PREFIX", "/data/data/com.termux/files/usr"))
    for candidate in (Path(__file__).resolve().parent.parent / "bin/ternux", prefix / "bin/ternux"):
        if candidate.is_file():
            return candidate
    raise RuntimeError("ternux CLI not found")


class Control:
    """Lets another thread stop the operation that run() is working on."""

    def __init__(self, client: str, cli: Path | None = None):
        self.client, self.cli = client, cli
        self.lock = threading.Lock()
        self.requested = False
        self.process: subprocess.Popen | None = None
        self.job = ""

    def attach(self, process=None, job=""):
        with self.lock:
            self.process, self.job = process, job or self.job
            requested = self.requested
        if requested:
            self.cancel()

    def cancel(self):
        """Asks the operation to end and returns at once; run() returns when
        it has. A background job is ended through the manager."""
        with self.lock:
            self.requested = True
            process, job = self.process, self.job
        if job:
            threading.Thread(target=self._cancel_job, args=(job,), daemon=True).start()
        elif process is not None:
            _end(process, signal.SIGTERM)
            timer = threading.Timer(15, _end, (process, signal.SIGKILL))
            timer.daemon = True
            timer.start()

    def _cancel_job(self, job):
        try:
            call(self.client, ("job", "cancel", job), QUICK, self.cli)
        except (OSError, RuntimeError):
            pass


def _end(process, number):
    # Never signal a group whose leader was already collected: its number may
    # belong to somebody else by now.
    if process.poll() is None:
        try:
            os.killpg(process.pid, number)
        except ProcessLookupError:
            pass


def call(client: str, args, timeout: int = QUICK, cli: Path | None = None, text: str = "",
         control: Control | None = None) -> tuple[int, dict]:
    """Runs `tx ARGS --json` as CLIENT and returns (exit code, reply).
    Always a session of its own: without a controlling terminal no prompt
    underneath can stop and wait for an answer nobody can give. TEXT is its
    standard input."""
    environment = {key: value for key, value in os.environ.items() if key != "LD_LIBRARY_PATH"}
    environment.update(TERNUX_JSON="1", TERNUX_MANAGER_CLIENT=client)
    process = subprocess.Popen(
        [str(cli or cli_path()), *args, "--json"], stdin=subprocess.PIPE if text else subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=environment, start_new_session=True,
    )
    if control:
        control.attach(process)
    try:
        raw, _ = process.communicate(text.encode() or None, timeout=timeout)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGTERM)
            process.communicate(timeout=10)
        except (ProcessLookupError, subprocess.TimeoutExpired):
            process.kill()
            process.communicate()
        raise RuntimeError(f"No answer after {timeout} seconds; the operation was stopped.") from None
    finally:
        if control:
            control.attach()
    if len(raw) > MAX_REPLY:
        raise RuntimeError("The manager reply exceeded its size limit.")
    try:
        # A repair or driver step may print before the reply; the reply is the
        # last line.
        lines = raw.decode("utf-8").strip().splitlines()
        reply = json.loads(raw) if len(lines) < 2 else json.loads(lines[-1])
    except (UnicodeDecodeError, ValueError, IndexError) as exc:
        raise RuntimeError("The manager returned no readable reply.") from exc
    if not isinstance(reply, dict):
        raise RuntimeError("The manager returned an unexpected reply.")
    return process.returncode, reply


def available(capabilities, client: str) -> list[Action]:
    """The rows this client may run, given the `operations` list (or an
    id -> descriptor mapping) of `tx capabilities`."""
    items = capabilities.values() if isinstance(capabilities, dict) else capabilities or ()
    allowed = {item.get("id") for item in items
               if isinstance(item, dict) and isinstance(item.get("clients"), list) and client in item["clients"]}
    return [action for action in ACTIONS if action.id in allowed]


def describe(action: Action, capabilities=()) -> dict:
    items = capabilities.values() if isinstance(capabilities, dict) else capabilities or ()
    text = next((item.get("description", "") for item in items if item.get("id") == action.id), "")
    return {
        "id": action.id, "group": action.group, "label": action.label, "risk": action.risk,
        "description": text, "warning": action.warning, "command": command_text(action), "stoppable": action.stoppable,
        "params": [{"name": p.name, "label": p.label, "source": p.source, "optional": p.optional, "hint": p.hint,
                    "many": p.many}
                   for p in action.params],
    }


def command_text(action: Action) -> str:
    # A plan ID is the client's own check, not something a person types.
    words = [word if isinstance(word, str) else "[" + " ".join(word) + "]" for word in action.argv
             if word != "{plan}" or PLAN not in action.params]
    return "tx " + re.sub(r"\{(\w+)\}", lambda match: match[1].upper(), " ".join(words))


def _rows(client, args, key, cli):
    code, reply = call(client, args, cli=cli)
    if reply.get("code") or (code != 0 and reply.get(key) is None):
        raise RuntimeError(reply.get("message") or "The manager could not list the choices.")
    value = reply.get(key)
    return [row for row in value if isinstance(row, dict)] if isinstance(value, list) else []


def _choice(value, label, **extra):
    return {"value": str(value), "label": str(label), **extra}


def fitting(options: list[dict], chosen) -> list[dict]:
    """OPTIONS without those that do not fit an earlier choice (an item of
    `chosen`): extra software depends on the distribution."""
    families = {item.get("family") for item in chosen if item.get("family")}
    return [item for item in options if not families or "families" not in item or families <= set(item["families"])]


def choices(source: str, client: str, cli: Path | None = None) -> list[dict]:
    """What a parameter may be set to right now, read through the manager."""
    kind, _, state = source.partition(":")
    if kind in FIXED:
        return [_choice(value, value) for value in FIXED[kind]]
    if kind == "guests":
        rows = [row for row in _rows(client, ("guests",), "guests", cli) if row.get("name") and row.get("plan_id")]
        if state:
            rows = [row for row in rows if row.get("desktop_profile") and bool(row.get("running")) == (state == "running")]
        return [_choice(row["name"], f"{row['name']} ({'running' if row.get('running') else 'stopped'})",
                        plan=row["plan_id"]) for row in rows]
    if kind == "flag":
        return [_choice("", "no"), _choice("yes", "yes")]
    if kind == "schedulable":
        scripts = [row["name"] for row in _rows(client, ("schedule", "scripts"), "scripts", cli) if row.get("state") == "approved"]
        return [_choice(value, value) for value in (*SCHEDULABLE, *(f"script:{name}" for name in scripts))]
    if kind == "scripts":
        wanted = ("approved", "changed") if state == "approved" else ("unapproved", "changed")
        return [_choice(row["name"], f"{row['name']} ({row['state']})", plan=row["digest"])
                for row in _rows(client, ("schedule", "scripts"), "scripts", cli) if row.get("state") in wanted]
    if kind == "workloads":
        # `families`: only for a distribution whose own `family` is one of them.
        return [_choice(row["id"], f"{row['group']}: {row['label']}", families=row["families"])
                for row in _rows(client, ("workload", "list"), "workloads", cli)]
    if kind == "apps":
        return [_choice(row["id"], f"{row['group']}: {row['label']}")
                for row in _rows(client, ("app", "list"), "apps", cli) if bool(row.get("installed")) == (state == "installed")]
    if kind == "distros":
        return [_choice(row["name"], f"{row['name']}{' (device-tested)' if row.get('device_verified') else ''}",
                        family=row.get("family", ""))
                for row in _rows(client, ("distro", "list"), "profiles", cli) if not row.get("desktop_ready")]
    if kind == "migration":
        _, reply = call(client, ("displays",), cli=cli)
        preview = reply.get("migration_preview") or {}
        return [_choice(preview["plan_id"], "Move guests to their planned displays")] if preview.get("ready_to_execute") else []
    if kind in ("themes", "profiles"):
        _, reply = call(client, ("theme" if kind == "themes" else "profile", "list"), cli=cli)
        return [_choice(name, name) for name in str(reply.get(kind) or "").replace(",", " ").split()]
    if kind == "wallpapers":
        return [_choice(row["id"], f"{row.get('concept', row['id'])}{' (current)' if row.get('active') else ''}")
                for row in _rows(client, ("wallpaper", "list"), "wallpapers", cli)]
    if kind == "extensions":
        rows = _rows(client, ("extension", "list"), "extensions", cli)
        return [_choice(row["id"], row.get("display_name") or row["id"]) for row in rows
                if bool(row.get("installed")) == (state == "installed")
                and (state == "installed" or row.get("availability") != "blocked")]
    if kind == "grants":
        return [_choice(row["guest_path"], row["guest_path"])
                for row in _rows(client, ("storage", "list"), "grants", cli) if row.get("guest_path")]
    if kind in ("backups", "backup_manifests"):
        key = "id" if kind == "backups" else "manifest_hash"
        return [_choice(row[key], row.get("id", row[key]))
                for row in _rows(client, ("backup",), "backups", cli) if row.get(key)]
    if kind == "jobs":
        return [_choice(row["id"], f"{row.get('name', row['id'])} · {row.get('schedule', '')}",
                        fill={"name": row.get("name", ""), "schedule": row.get("schedule", "")})
                for row in _rows(client, ("schedule", "list"), "jobs", cli)
                if not state or (bool(row.get("running")) if state == "running"
                                 else bool(row.get("enabled")) == (state == "enabled"))]
    raise ActionError(f"Unknown choice list '{source}'.")


def build_argv(action: Action, values: dict) -> list[str]:
    names = {param.name for param in action.params}
    if not isinstance(values, dict) or set(values) - names:
        raise ActionError("Unexpected parameter.")
    clean = {}
    for param in action.params:
        value = values.get(param.name, "")
        if not isinstance(value, str):
            raise ActionError(f"{param.label} must be text.")
        if param.source == "secret":
            if len(value.encode()) > 1024 or any(ord(char) < 32 or ord(char) == 127 for char in value):
                raise ActionError(f"{param.label} is not valid.")
            continue
        value = value.strip()
        if not value and not param.optional:
            raise ActionError(f"{param.label} is required.")
        # The CLI reads options anywhere on its line, so a value must never be
        # able to look like one.
        if len(value) > 4096 or value.startswith("-") or any(ord(char) < 32 or ord(char) == 127 for char in value):
            raise ActionError(f"{param.label} is not valid.")
        clean[param.name] = value

    flags = {param.name for param in action.params if param.source == "flag"}

    def fill(word):
        return clean[word[1:-1]] if word.startswith("{") else word

    argv = []
    for item in action.argv:
        if isinstance(item, str):
            argv.append(fill(item))
        else:
            words = [fill(word) for word in item]
            if all(words):
                argv.extend(words[:1] if item[-1][1:-1] in flags else words)
    return argv


def run(action_id: str, values: dict, client: str, key: str = "", progress=None, cli: Path | None = None,
        control: Control | None = None) -> dict:
    """Runs one operation to its end and returns {ok, cancelled, reply, lines}.
    A background operation is followed until its job finishes; `progress` is
    called with each new phase. `control` can end it early."""
    action = BY_ID.get(action_id)
    if action is None:
        raise ActionError("Unknown operation.")
    argv = build_argv(action, values)
    if action.keyed:
        argv += ["--idempotency-key", key or uuid.uuid4().hex]
    if action.background:
        argv.append("--background")
    text = "".join(values.get(param.name, "") + "\n" for param in action.params if param.source == "secret")
    try:
        # Starting a background job takes a moment and must not be cut short:
        # the job would go on without anybody knowing its ID.
        code, reply = call(client, argv, QUICK if action.background else action.timeout, cli, text,
                           None if action.background else control)
        if action.background and code == 0 and reply.get("job_id"):
            if control:
                control.attach(job=reply["job_id"])
            code, reply = _follow(client, reply["job_id"], action.timeout, progress, cli)
    except RuntimeError:
        if not (control and control.requested):
            raise
        code, reply = 1, {}
    if code != 0 and (reply.get("state") == "CANCELLED" or control and control.requested):
        return {"ok": False, "cancelled": True, "reply": reply,
                "lines": ["Stopped. Check the current state before you try again.", *render(reply)]}
    # A diagnostic that found problems still did its work; only an error reply
    # means the read failed.
    ok = code == 0 or (action.risk == READ and not reply.get("code") and reply.get("status") != "error")
    return {"ok": ok, "cancelled": False, "reply": reply, "lines": render(reply)}


def _follow(client, job_id, timeout, progress, cli):
    deadline, phase = time.monotonic() + timeout, None
    while True:
        try:
            _, reply = call(client, ("job", "status", job_id), 30, cli)
            job = (reply.get("result") or {}).get("job") or {}
        except RuntimeError:
            job = {}
        if job.get("phase") and job["phase"] != phase:
            phase = job["phase"]
            if progress:
                progress(phase)
        if job.get("state") in ("SUCCEEDED", "FAILED", "CANCELLED", "INTERRUPTED"):
            return (0 if job["state"] == "SUCCEEDED" else 1), {"command": "manager.job.status", **job}
        if time.monotonic() > deadline:
            return 1, {"status": "error", "message": f"Job {job_id} is still running; look it up later.", "id": job_id}
        time.sleep(2)


HIDDEN = frozenset(("schema_version", "command", "timestamp", "safety"))


def render(value, depth: int = 0) -> list[str]:
    """A reply as indented text lines, the same in every client."""
    pad, lines = "  " * depth, []
    if isinstance(value, dict):
        for key, item in value.items():
            if depth == 0 and key in HIDDEN or item in ("", None, {}):
                continue
            name = str(key).replace("_", " ")
            if item == []:
                lines.append(f"{pad}{name}: none")
                continue
            if isinstance(item, (dict, list)):
                lines.append(f"{pad}{name}:")
                lines += render(item, depth + 1)
            elif isinstance(item, str) and "\n" in item:
                lines.append(f"{pad}{name}:")
                lines += [f"{pad}  {line}" for line in item.splitlines()]
            else:
                lines.append(f"{pad}{name}: {_word(item)}")
    elif isinstance(value, list):
        for item in value:
            if isinstance(item, (dict, list)):
                nested = render(item, depth + 1)
                if nested:
                    lines.append(f"{pad}- {nested[0].strip()}")
                    lines += nested[1:]
            else:
                lines.append(f"{pad}- {_word(item)}")
    return lines


def _word(value):
    return {True: "yes", False: "no"}.get(value, value) if isinstance(value, bool) else value
