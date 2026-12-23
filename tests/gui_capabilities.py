#!/usr/bin/env python3
"""Check lib/ternux-gui.py's operation_allowed() gates GTK actions on the
manager capability catalog correctly, without importing the module itself
(it does `gi.require_version(...)`/`from gi.repository import ...` at
module level, and CI has no guarantee of GTK3 Python bindings -- same
constraint tests/gui_cli.sh and tests/palette_consistency.py already work
around by parsing rather than importing).
"""
import ast
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
errors = []


def load_function(name):
    source = (REPO_ROOT / "lib/ternux-gui.py").read_text()
    tree = ast.parse(source)
    function = next(
        (node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == name),
        None,
    )
    if function is None:
        errors.append(f"lib/ternux-gui.py: no {name}() function found")
        return None
    namespace: dict = {}
    exec(compile(ast.Module(body=[function], type_ignores=[]), f"<{name}>", "exec"), namespace)
    return namespace[name]


def check(label, actual, expected):
    if actual is not expected:
        errors.append(f"{label}: operation_allowed() returned {actual!r}, expected {expected!r}")


def main() -> int:
    operation_allowed = load_function("operation_allowed")
    install_job = load_function("install_job")
    if operation_allowed is None or install_job is None:
        for error in errors:
            print(f"FAIL {error}")
        return 1

    check("catalog fetch failed (capabilities=None) fails open", operation_allowed(None, "manager.guest.start"), True)

    fetched = {"manager.guest.stop": {"id": "manager.guest.stop", "clients": ["cli", "gtk"]}}
    check(
        "successfully-fetched catalog missing the operation fails closed",
        operation_allowed(fetched, "manager.guest.start"),
        False,
    )

    cli_only = {"manager.restart": {"id": "manager.restart", "clients": ["cli"]}}
    check(
        "operation present without gtk in clients fails closed",
        operation_allowed(cli_only, "manager.restart"),
        False,
    )

    gtk_allowed = {"manager.start": {"id": "manager.start", "clients": ["cli", "gtk"]}}
    check(
        "operation present with gtk in clients is allowed",
        operation_allowed(gtk_allowed, "manager.start"),
        True,
    )

    # The reply `tx manager job status` really prints: the record is nested
    # under `result`. Reading it at the top level left the wizard waiting forever.
    record = {"state": "SUCCEEDED", "phase": "complete"}
    if install_job({"command": "manager.job.status", "status": "ok", "result": {"found": True, "job": record}}) != record:
        errors.append("install_job() does not find the job inside `result`")
    for unknown in ({"result": {"found": False}}, {"found": True, "job": record}, {"result": None}, {}):
        if install_job(unknown) is not None:
            errors.append(f"install_job() invented a job from {unknown!r}")

    if errors:
        for error in errors:
            print(f"FAIL {error}")
        print(f"GTK capability gating: FAIL ({len(errors)} mismatches)")
        return 1
    print("GTK capability gating: PASS — operation_allowed() fails open on fetch error and closed on an unlisted or disallowed operation; install_job() reads the nested job record")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
