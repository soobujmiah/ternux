#!/usr/bin/env python3
"""lib/manager_actions.py is what the GTK window, the terminal UI and the
browser build their operation lists from. Checks it against the real registry:
nothing missing, nothing extra, and every row's command line is parsed by
`tx manager` into that same operation."""
import json
import os
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "lib"))
import manager_actions as actions  # noqa: E402

SAMPLE = {
    "guest": "debian", "plan": "sha256:" + "a" * 64, "distro": "debian", "query": "alpine", "image": "alpine:3.20",
    "name": "sample", "theme": "Green", "wallpaper": "01-infinite-computing", "backend": "auto",
    "extension": "llama-vulkan", "mode": "deny-all", "path": "/sdcard/Documents", "manifest": "sha256:" + "b" * 64,
    "backup": "20260101T000000Z-1", "id": "nightly", "operation": "manager.doctor", "schedule": "0 3 * * *",
    "timezone": "UTC", "profile": "sample", "key": "ssh-ed25519 AAAA x", "job": "00000000-0000-4000-8000-000000000000",
    "workloads": "git,python", "startup_password": "", "sudo_password": "Secret-1", "enabled": "yes", "script": "job.sh",
    "no_password": "yes",
    "apps": "gimp,vlc-qt", "app": "gimp",
}
# Only the dispatcher is replaced, so the real command parser runs.
HARNESS = r'''
. "$1/lib/manager.sh"
[ "$2" = catalog ] && { TERNUX_JSON=1 tnx_manager_capabilities; exit; }
tnx_manager_dispatch() { printf '%s %s\n' "$2" "$1"; }
shift; tnx_manager_command_line "$@"
'''
errors = []


def expect(condition, message):
    if not condition:
        errors.append(message)


def main() -> int:
    with tempfile.TemporaryDirectory(prefix="tx-actions-") as temp:
        environment = {**os.environ, "HOME": temp, "PREFIX": temp, "TMPDIR": temp, "TERNUX_STATE_DIR": temp + "/state"}

        def shell(*args, client="cli"):
            return subprocess.run(["bash", "-c", HARNESS, "_", str(ROOT), *args], input="\n\n", capture_output=True, text=True,
                                  env={**environment, "TERNUX_MANAGER_CLIENT": client}, check=False)

        catalog = json.loads(shell("catalog").stdout)["operations"]
        registry = {item["id"]: item for item in catalog}
        expect(set(registry) == set(actions.BY_ID), f"table and registry differ: {set(registry) ^ set(actions.BY_ID)}")
        expect(len(actions.ACTIONS) == len(actions.BY_ID), "an operation has two rows")
        for action in actions.ACTIONS:
            if action.id not in registry:
                continue
            expect((action.risk == actions.READ) == (registry[action.id]["access"] == "read-only"),
                   f"{action.id}: risk {action.risk!r} against access {registry[action.id]['access']!r}")
            values = {param.name: SAMPLE[param.name] for param in action.params}
            required = {param.name: SAMPLE[param.name] for param in action.params if not param.optional}
            for given in (values, required):
                argv = actions.build_argv(action, given) + (["--idempotency-key", "k" * 20] if action.keyed else [])
                got = shell(*argv, client="tui")
                expect(got.stdout.strip() == f"tui {action.id}", f"{action.id}: {argv} reached {got.stdout.strip()!r} {got.stderr.strip()[-200:]}")

        service = {"manager.start", "manager.stop", "manager.restart"}
        for client in ("gtk", "tui"):
            expect(len(actions.available(catalog, client)) == len(catalog), f"{client} is missing operations")
        web = {action.id for action in actions.available(catalog, "control_center")}
        expect(web == set(registry) - service, f"browser operations differ: {web ^ (set(registry) - service)}")
        expect(actions.available(None, "gtk") == [], "an unreadable catalog must offer nothing")

    grant = actions.BY_ID["manager.storage.grant"]
    for bad in ({}, {"path": ""}, {"path": "--background"}, {"path": "/sdcard/a\nb"}, {"path": 1}, {"path": "/sdcard/a", "x": "y"}):
        try:
            actions.build_argv(grant, bad)
            errors.append(f"build_argv accepted {bad!r}")
        except actions.ActionError:
            pass

    install = actions.BY_ID["manager.guest.install"]
    argv = actions.build_argv(install, {"distro": "debian", "startup_password": "Secret-0", "sudo_password": "Secret-1"})
    expect(argv == ["guest", "install", "debian", "--passwords-stdin"], f"a password reached the command line: {argv}")
    argv = actions.build_argv(install, {"distro": "debian", "no_password": "yes"})
    expect(argv == ["guest", "install", "debian", "--passwords-stdin", "--no-password"],
           f"the no-password choice did not reach the command line: {argv}")
    argv = actions.build_argv(install, {"distro": "debian", "no_password": ""})
    expect("--no-password" not in argv, f"an unchosen no-password flag was sent: {argv}")
    try:
        actions.build_argv(install, {"distro": "debian", "sudo_password": "one\ntwo"})
        errors.append("build_argv accepted a password with a line break")
    except actions.ActionError:
        pass
    create = {"id": "a", "name": "A", "operation": "manager.doctor", "schedule": "0 3 * * *"}
    expect("--enabled" not in actions.build_argv(actions.BY_ID["manager.schedule.create"], {**create, "enabled": ""}),
           "an unset flag was sent")
    software = [{"value": "git", "families": ["apt"]}, {"value": "blender", "families": ["apt", "apk"]}]
    for family, names in ((None, 2), ("apt", 2), ("apk", 1)):
        expect(len(actions.fitting(software, [{"family": family}])) == names, f"software offered for {family}")

    check_run()
    check_cancel()
    lines = actions.render({"schema_version": "1", "status": "ok", "on": True, "rows": [{"a": 1, "b": "x\ny"}], "none": []})
    expect(lines == ["status: ok", "on: yes", "rows:", "  - a: 1", "    b:", "      x", "      y", "none: none"], f"render: {lines}")

    for error in errors:
        print(f"FAIL {error}")
    if not errors:
        print(f"Shared operation table: PASS ({len(actions.ACTIONS)} operations)")
    return bool(errors)


def check_run():
    """run() names the client, sends a key, and follows a background job."""
    with tempfile.TemporaryDirectory(prefix="tx-actions-") as temp:
        cli, log = Path(temp, "ternux"), Path(temp, "log")
        cli.write_text(f'''#!/usr/bin/env python3
import json, os, sys
open({str(log)!r}, "a").write(os.environ["TERNUX_MANAGER_CLIENT"] + " " + " ".join(sys.argv[1:]) + "\\n")
if "install" in sys.argv: open({str(log)!r} + ".in", "w").write(sys.stdin.read())
if "install" in sys.argv: print(json.dumps({{"status": "accepted", "job_id": "j1"}}))
elif "job" in sys.argv: print(json.dumps({{"result": {{"found": True, "job": {{"state": "FAILED", "phase": "install-failed"}}}}}}))
elif "doctor" in sys.argv: print("noise"); print(json.dumps({{"status": "fail", "summary": {{}}}})); sys.exit(1)
else: print(json.dumps({{"status": "error", "code": "CLIENT_NOT_ALLOWED", "message": "no"}})); sys.exit(2)
''')
        cli.chmod(0o755)
        phases = []
        job = actions.run("manager.guest.install", {"distro": "debian", "sudo_password": " Secret 1 "}, "gtk", "k" * 20, phases.append, cli)
        expect(not job["ok"] and phases == ["install-failed"], f"a failed background job reported {job}")
        expect(actions.run("manager.doctor", {}, "tui", cli=cli)["ok"], "a diagnostic with findings was reported as a failed read")
        expect(not actions.run("manager.info", {}, "tui", cli=cli)["ok"], "a refused read was reported as done")
        calls = log.read_text().splitlines()
        expect(calls[0] == f"gtk guest install debian --passwords-stdin --idempotency-key {'k' * 20} --background --json", f"install call: {calls[0]}")
        expect(calls[1] == "gtk job status j1 --json", f"job call: {calls[1]}")
        expect(Path(f"{log}.in").read_text() == "\n Secret 1 \n", "the two password lines were not sent as typed")


def check_cancel():
    """Control ends a running command, a background job through the manager,
    and an operation that had not started yet."""
    with tempfile.TemporaryDirectory(prefix="tx-actions-") as temp:
        cli, mark = Path(temp, "ternux"), Path(temp, "mark")
        cli.write_text(f'''#!/usr/bin/env python3
import json, os, sys, time
mark = {str(mark)!r}
if "cancel" in sys.argv: open(mark, "w").close(); print(json.dumps({{"status": "ok"}}))
elif "install" in sys.argv: print(json.dumps({{"status": "accepted", "job_id": "j1"}}))
elif "job" in sys.argv: print(json.dumps({{"result": {{"job": {{"state": "CANCELLED" if os.path.exists(mark) else "RUNNING", "phase": "x"}}}}}}))
else: time.sleep(60)
''')
        cli.chmod(0o755)
        for action, values in (("manager.repair", {}), ("manager.guest.install", {"distro": "debian"})):
            for delay in (0, 1):
                mark.unlink(missing_ok=True)
                control = actions.Control("tui", cli)
                timer = threading.Timer(delay, control.cancel)
                started = time.monotonic()
                timer.start()
                if not delay:
                    timer.join()
                result = actions.run(action, values, "tui", "k" * 20, None, cli, control)
                expect(result["cancelled"] and not result["ok"] and time.monotonic() - started < 15,
                       f"{action} cancelled after {delay}s reported {result}")


if __name__ == "__main__":
    sys.exit(main())
