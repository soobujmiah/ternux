#!/usr/bin/env python3
"""Loopback-only Ternux Control Center web client and guest action adapter."""
from __future__ import annotations

import argparse
import fcntl
import hashlib
import ipaddress
import json
import os
import re
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import threading
import time
import urllib.parse
import uuid
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.dont_write_bytecode = True  # leaves no __pycache__ in the installed lib/ternux
import manager_actions

MAX_SNAPSHOT = 512 * 1024
MAX_HTTP_CLIENTS = 8
MAX_REQUEST_BODY = 8192
MAX_JOBS = 512
JOB_RETENTION_SECONDS = 30 * 24 * 60 * 60
SESSION_TTL_SECONDS = 3600
PLAN_TTL_SECONDS = 120
GUEST_NAME = re.compile(r"^[a-z][a-z0-9._-]{0,63}$")
ACTIVE_STATES = frozenset(("QUEUED", "RUNNING"))
CANCELLED_ERROR = {"code": "ACTION_CANCELLED", "message": "The action was cancelled. Check the current state before retrying."}
IDEMPOTENCY_KEY = re.compile(r"^[A-Za-z0-9._:-]{16,128}$")
REQUIRED_SNAPSHOT_COMMANDS = frozenset(("status", "guests", "displays", "capabilities"))
SNAPSHOT_CLIENT_ID = "control_center_snapshot"
ACTION_CLIENT_ID = "control_center"
MAX_ACTION_RUNS = 64
MAX_ACTIVE_RUNS = 4
# These three have their own plan, confirmation, cancellation and durable job
# (guest-plans / guest-actions); a second way in would skip all of that.
GUEST_LIFECYCLE = frozenset(("manager.guest.start", "manager.guest.stop", "manager.guest.restart"))


def cli_path() -> Path:
    prefix = Path(os.environ.get("PREFIX", "/data/data/com.termux/files/usr"))
    candidate = prefix / "bin/ternux"
    if candidate.is_file():
        return candidate
    raise RuntimeError("Ternux CLI is missing from PREFIX/bin.")


def _read_manager_command(cli: Path, command: str) -> dict:
    try:
        completed = subprocess.run(
            [str(cli), *(("service", "status") if command == "status" else (command,)), "--json"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            timeout=12,
            check=False,
            env={**{key: value for key, value in os.environ.items() if key != "LD_LIBRARY_PATH"}, "TERNUX_JSON": "1", "TERNUX_MANAGER_CLIENT": SNAPSHOT_CLIENT_ID},
        )
    except subprocess.TimeoutExpired as exc:
        raise RuntimeError("A manager read operation timed out.") from exc
    # A manager may return a structured error object with a nonzero exit code;
    # preserve that status for the Control Center instead of converting it to 503.
    if len(completed.stdout) > MAX_SNAPSHOT:
        raise RuntimeError("The manager snapshot exceeded its size limit.")
    try:
        value = json.loads(completed.stdout.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise RuntimeError("The manager returned invalid JSON.") from exc
    if not isinstance(value, dict) or value.get("command") != f"manager.{command}":
        raise RuntimeError("The manager returned an unexpected response.")
    return value


def read_snapshot() -> dict:
    cli = cli_path()
    capabilities = _read_manager_command(cli, "capabilities")
    descriptors = capabilities.get("operations")
    if not isinstance(descriptors, list):
        raise RuntimeError("The manager capability catalog is invalid.")
    commands = []
    selected_descriptors = []
    seen = set()
    for descriptor in descriptors:
        if not isinstance(descriptor, dict):
            raise RuntimeError("The manager capability catalog is invalid.")
        operation_id = descriptor.get("id")
        clients = descriptor.get("clients")
        access = descriptor.get("access")
        argument_count = descriptor.get("argument_count")
        if not isinstance(operation_id, str) or not operation_id.startswith("manager."):
            raise RuntimeError("The manager capability catalog is invalid.")
        if not isinstance(clients, list) or any(not isinstance(item, str) for item in clients):
            raise RuntimeError("The manager capability catalog is invalid.")
        if SNAPSHOT_CLIENT_ID not in clients:
            continue
        command = operation_id.removeprefix("manager.")
        if not re.fullmatch(r"[a-z][a-z0-9_]*", command):
            raise RuntimeError("The manager capability catalog contains an invalid operation.")
        if access != "read-only" or argument_count != 0:
            raise RuntimeError("The Control Center snapshot catalog contains a mutating operation.")
        if command in seen:
            raise RuntimeError("The manager capability catalog contains duplicate operations.")
        seen.add(command)
        commands.append(command)
        selected_descriptors.append(descriptor)
    if not REQUIRED_SNAPSHOT_COMMANDS.issubset(seen):
        raise RuntimeError("The manager capability catalog is missing required snapshot operations.")
    capabilities = {**capabilities, "operations": selected_descriptors, "count": len(selected_descriptors)}
    snapshot = {"capabilities": capabilities}
    for command in sorted(commands):
        if command == "capabilities":
            continue
        snapshot[command] = _read_manager_command(cli, command)
    payload = {"schema_version": "1.0.0", "read_only": True, "snapshot": snapshot}
    if len(json.dumps(payload, ensure_ascii=False).encode("utf-8")) > MAX_SNAPSHOT:
        raise RuntimeError("The combined manager snapshot exceeded its size limit.")
    return payload


def _strict_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON field")
        result[key] = value
    return result


def _decode_request(handler) -> dict:
    content_type = handler.headers.get_content_type()
    if content_type != "application/json":
        raise ValueError("Content-Type must be application/json")
    if handler.headers.get("Transfer-Encoding") is not None:
        raise ValueError("Transfer-Encoding is not supported")
    raw_length = handler.headers.get("Content-Length", "")
    if not raw_length.isdecimal():
        raise ValueError("Content-Length is required")
    length = int(raw_length)
    if length < 1 or length > MAX_REQUEST_BODY:
        raise ValueError("Request body exceeds the limit")
    body = handler.rfile.read(length)
    if len(body) != length:
        raise ValueError("Request body is incomplete")
    value = json.loads(body.decode("utf-8"), object_pairs_hook=_strict_object)
    if not isinstance(value, dict):
        raise ValueError("Request body must be a JSON object")
    return value


def _control_jobs_dir(create: bool = False) -> Path:
    prefix = Path(os.environ.get("PREFIX", "/data/data/com.termux/files/usr"))
    base = prefix / "var/lib/ternux/control"
    jobs = base / "jobs"
    if create:
        for directory in (prefix / "var", prefix / "var/lib", prefix / "var/lib/ternux", base, jobs):
            try:
                directory.mkdir(mode=0o700)
            except FileExistsError:
                pass
            info = directory.lstat()
            if not stat.S_ISDIR(info.st_mode):
                raise RuntimeError("The manager job directory is not a safe directory.")
            if directory in {base, jobs} and info.st_mode & 0o077:
                os.chmod(directory, 0o700)
    else:
        if not jobs.exists():
            return jobs
        if jobs.is_symlink() or not jobs.is_dir():
            raise RuntimeError("The manager job directory is not a safe directory.")
    return jobs


def _control_server_lock() -> int:
    jobs = _control_jobs_dir(create=True)
    path = jobs.parent / "server.lock"
    fd = os.open(path, os.O_CREAT | os.O_RDWR | getattr(os, "O_NOFOLLOW", 0), 0o600)
    try:
        os.fchmod(fd, 0o600)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return fd
    except BlockingIOError:
        os.close(fd)
        raise RuntimeError("The Ternux Control Center is already running.") from None
    except BaseException:
        os.close(fd)
        raise


def _job_lock(jobs: Path):
    jobs.mkdir(parents=True, mode=0o700, exist_ok=True)
    lock_path = jobs / ".lock"
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR | getattr(os, "O_NOFOLLOW", 0), 0o600)
    os.fchmod(fd, 0o600)
    fcntl.flock(fd, fcntl.LOCK_EX)
    return fd


def _read_job(path: Path) -> dict:
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    fd = os.open(path, flags)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_size > MAX_REQUEST_BODY * 4:
            raise RuntimeError("A manager job record is invalid.")
        with os.fdopen(fd, "r", encoding="utf-8", closefd=False) as stream:
            value = json.load(stream, object_pairs_hook=_strict_object)
    finally:
        os.close(fd)
    if not isinstance(value, dict) or value.get("id") != path.stem:
        raise RuntimeError("A manager job record is invalid.")
    return value


def _write_job(jobs: Path, value: dict):
    jobs.mkdir(parents=True, mode=0o700, exist_ok=True)
    name = value["id"] + ".json"
    final = jobs / name
    temporary = jobs / ("." + name + "." + secrets.token_hex(8) + ".tmp")
    data = json.dumps(value, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    if len(data) > MAX_REQUEST_BODY * 4:
        raise RuntimeError("The manager job record exceeded its size limit.")
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_NOFOLLOW", 0)
    fd = os.open(temporary, flags, 0o600)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, final)
        dir_fd = os.open(jobs, os.O_RDONLY | getattr(os, "O_DIRECTORY", 0))
        try:
            os.fsync(dir_fd)
        finally:
            os.close(dir_fd)
    finally:
        try:
            temporary.unlink()
        except FileNotFoundError:
            pass


def _public_job(value: dict) -> dict:
    public = {key: value[key] for key in ("id", "kind", "guest", "state", "phase", "created_at", "updated_at", "error") if key in value}
    # Computed from current state rather than trusted from storage, so it
    # can never drift out of sync with a state transition that forgot to
    # update a stored flag.
    public["cancelable"] = value.get("state") in ACTIVE_STATES
    return public


def _process_stat(pid: int) -> list[str] | None:
    """The fields of /proc/PID/stat after the command name, or None once the
    process is gone or only waiting to be reaped."""
    try:
        fields = Path(f"/proc/{pid}/stat").read_text(encoding="utf-8", errors="replace").rsplit(")", 1)[1].split()
    except (OSError, IndexError):
        return None
    return fields if len(fields) > 19 and fields[0] not in {"Z", "X"} else None


def _runner(pid: int) -> dict | None:
    # The start time tells this process from a later one with the same PID.
    fields = _process_stat(pid)
    return None if fields is None else {"pid": pid, "start": fields[19], "leader": fields[2] == str(pid)}


def _runner_alive(value: dict) -> bool:
    runner = value.get("runner")
    if not isinstance(runner, dict) or not isinstance(runner.get("pid"), int) or runner["pid"] <= 1:
        return False
    current = _runner(runner["pid"])
    return current is not None and current["start"] == runner.get("start")


def _group_alive(pgid: int) -> bool:
    for entry in os.scandir("/proc"):
        if entry.name.isdigit():
            fields = _process_stat(int(entry.name))
            if fields is not None and fields[2] == str(pgid):
                return True
    return False


def _signal_group(pgid: int, number: int) -> bool:
    try:
        os.killpg(pgid, number)
        return True
    except (ProcessLookupError, PermissionError):
        return False


def _terminate_group(pgid: int, grace: float = 10.0):
    """Ends a process group this program did not start itself, so there is no
    child to wait for."""
    if not _signal_group(pgid, signal.SIGTERM):
        return
    deadline = time.monotonic() + grace
    while _group_alive(pgid):
        if time.monotonic() >= deadline:
            _signal_group(pgid, signal.SIGKILL)
            return
        time.sleep(0.1)


def _mark_interrupted(value: dict):
    value.update(state="INTERRUPTED", phase="reconcile-required", updated_at=int(time.time()),
                 error={"code": "SERVICE_INTERRUPTED", "message": "The process running this job ended before it recorded a result. Check the current state before retrying."})


def _cli_job_status(job_id: str) -> dict:
    # A missing, pruned or unreadable job is a normal outcome for a second
    # caller (the CLI) that did not create the job and cannot know its
    # lifetime -- report it as simply not found rather than as an error,
    # and never surface internal read-failure detail to that caller.
    try:
        uuid.UUID(job_id)
    except (ValueError, AttributeError, TypeError):
        return {"found": False}
    try:
        jobs = _control_jobs_dir()
        path = jobs / f"{job_id}.json"
        value = _read_job(path)
        if value.get("state") == "RUNNING" and value.get("runner") and not _runner_alive(value):
            # Android can kill the runner without a word. Read again under the
            # lock: it may have recorded its result just before it exited.
            fd = _job_lock(jobs)
            try:
                value = _read_job(path)
                if value.get("state") == "RUNNING" and not _runner_alive(value):
                    _mark_interrupted(value)
                    _write_job(jobs, value)
            finally:
                os.close(fd)
    except (ValueError, OSError, RuntimeError):
        return {"found": False}
    return {"found": True, "job": _public_job(value)}


def _cli_job_create(kind: str, guest: str) -> dict:
    # Mirrors the exact shape _run_guest_action's own QUEUED job creation
    # uses (minus request_digest/client_digest, which only make sense for
    # Control Center's own idempotency-key dedup -- a CLI-originated job has
    # no idempotency key in that sense).
    # guest.install is CLI/GTK-only (not control_center), so it's never
    # created or executed through _run_guest_action below -- that function
    # stays guest.start/.stop/.restart-only, matching Control Center's own
    # client allowlist for the underlying manager.guest.* operations.
    if kind not in {"guest.start", "guest.stop", "guest.restart", "guest.install"} or not GUEST_NAME.fullmatch(guest):
        raise ValueError("Unsupported job kind or guest name.")
    jobs = _control_jobs_dir(create=True)
    fd = _job_lock(jobs)
    try:
        records = [entry for entry in os.scandir(jobs) if entry.name.endswith(".json") and entry.is_file(follow_symlinks=False)]
        if len(records) >= MAX_JOBS:
            raise RuntimeError("The manager job store is full.")
        job_id = str(uuid.uuid4())
        now = int(time.time())
        job = {
            "id": job_id,
            "kind": kind,
            "guest": guest,
            "state": "QUEUED",
            "phase": "queued",
            "created_at": now,
            "updated_at": now,
            "cancel_requested": False,
        }
        _write_job(jobs, job)
        return {"id": job_id}
    finally:
        os.close(fd)


def _cli_job_set_state(job_id: str, state: str, phase: str, error: dict | None = None, runner_pid: int | None = None) -> dict:
    if state not in {"QUEUED", "RUNNING", "SUCCEEDED", "FAILED", "CANCELLED", "INTERRUPTED"}:
        raise ValueError("Unsupported job state.")
    try:
        uuid.UUID(job_id)
    except (ValueError, AttributeError, TypeError):
        return {"found": False}
    jobs = _control_jobs_dir(create=True)
    fd = _job_lock(jobs)
    try:
        path = jobs / f"{job_id}.json"
        try:
            value = _read_job(path)
        except (ValueError, OSError, RuntimeError):
            return {"found": False}
        if value.get("state") == "CANCELLED":
            return {"found": True, "cancelled": True}
        if value.get("cancel_requested") and state == "FAILED":
            state, phase, error = "CANCELLED", "cancelled", dict(CANCELLED_ERROR)
        value["state"] = state
        value["phase"] = phase
        value["updated_at"] = int(time.time())
        if runner_pid is not None:
            value["runner"] = _runner(runner_pid)
        if error is not None:
            value["error"] = error
        _write_job(jobs, value)
        return {"found": True}
    finally:
        os.close(fd)


def _stop_started_guest(operation: str, guest: str):
    """`tx start` (and the start half of `tx restart`) detaches its actual
    desktop launcher with `setsid` (lib/desktop.sh), which moves it into a new
    session outside the wrapper's process group, so signalling only the
    wrapper leaves a launcher running to completion while the job is already
    recorded as cancelled. `tx stop` already has the identity-verified logic to
    find and stop that launcher; reuse it instead of deriving it here."""
    if operation not in ("start", "restart"):
        return
    try:
        cli = cli_path()
        plan_id = _current_guest_cli_plan_id(cli, guest)
        if plan_id is None:
            return
        env = os.environ.copy()
        env.pop("LD_LIBRARY_PATH", None)
        env["TERNUX_JSON"] = "1"
        subprocess.run(
            [str(cli), "guest", "stop", guest, plan_id], stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=env,
            timeout=30,
        )
    except (OSError, RuntimeError, subprocess.SubprocessError):
        pass


def _request_cancel(jobs: Path, job_id: str) -> tuple[bool, dict]:
    """Records the request. Returns whether the job could still be cancelled
    and its record; the caller ends the process of a RUNNING one."""
    fd = _job_lock(jobs)
    try:
        job = _read_job(jobs / (job_id + ".json"))
        if job.get("state") not in ACTIVE_STATES:
            return False, job
        now = int(time.time())
        if job["state"] == "QUEUED":
            # Nothing is running yet, and whoever runs it next has to claim
            # the job under this same lock.
            job.update(state="CANCELLED", phase="cancelled", updated_at=now, cancel_requested=True,
                       error={"code": "ACTION_CANCELLED", "message": "The action was cancelled before it started."})
        else:
            job.update(cancel_requested=True, updated_at=now)
        _write_job(jobs, job)
        return True, job
    finally:
        os.close(fd)


def _cancel_runner(jobs: Path, job: dict) -> dict:
    """Ends a job whose process belongs to another program, such as a
    `tx guest ... --background` run, and records the result."""
    if _runner_alive(job) and job["runner"].get("leader"):
        _terminate_group(job["runner"]["pid"])
        _stop_started_guest(str(job.get("kind", "")).removeprefix("guest."), str(job.get("guest", "")))
    fd = _job_lock(jobs)
    try:
        current = _read_job(jobs / (job["id"] + ".json"))
        if current.get("state") in ACTIVE_STATES and not _runner_alive(current):
            current.update(state="CANCELLED", phase="cancelled", updated_at=int(time.time()), error=dict(CANCELLED_ERROR))
            _write_job(jobs, current)
        return current
    finally:
        os.close(fd)


def _cli_job_cancel(job_id: str) -> dict:
    try:
        job_id = str(uuid.UUID(job_id))
        jobs = _control_jobs_dir()
        accepted, job = _request_cancel(jobs, job_id) if jobs.is_dir() else (False, None)
    except (ValueError, OSError, RuntimeError, AttributeError, TypeError):
        return {"found": False}
    if job is None:
        return {"found": False}
    if accepted and job["state"] == "RUNNING":
        job = _cancel_runner(jobs, job)
    return {"found": True, "cancelled": job.get("state") == "CANCELLED", "job": _public_job(job)}


def _snapshot_guest(snapshot: dict, guest: str) -> tuple[dict, dict]:
    data = snapshot.get("snapshot", {})
    guests = data.get("guests", {}).get("guests")
    displays = data.get("displays", {}).get("guests")
    if not isinstance(guests, list) or not isinstance(displays, list):
        raise RuntimeError("Manager guest state is unavailable.")
    item = next((row for row in guests if isinstance(row, dict) and row.get("name") == guest), None)
    display = next((row for row in displays if isinstance(row, dict) and row.get("name") == guest), None)
    if item is None or item.get("desktop_profile") is not True or display is None:
        raise ValueError("Only an installed Ternux desktop guest can use this action.")
    if not isinstance(display.get("running"), bool):
        raise RuntimeError("Manager guest lifecycle state is unavailable.")
    return item, display


def _guest_operation_allowed(operation: str) -> bool:
    """Whether manager.guest.{operation} is registered with "control_center"
    as an allowed client, derived from the same catalog the CLI dispatcher
    itself enforces -- not a second, independently-maintained allowlist.
    Unlike the native GTK Manager's deliberate fail-open choice for this
    same kind of check (a single-user desktop app, where the only
    consequence is a button staying enabled), this fails closed on any
    fetch error: Control Center is an HTTP mutation endpoint, even if
    loopback-only, and this project's mutation protocol fails closed when
    a check can't be positively confirmed."""
    try:
        capabilities = _read_manager_command(cli_path(), "capabilities")
    except (OSError, RuntimeError):
        return False
    operations = capabilities.get("operations")
    if not isinstance(operations, list):
        return False
    descriptor = next(
        (item for item in operations if isinstance(item, dict) and item.get("id") == f"manager.guest.{operation}"),
        None,
    )
    if descriptor is None:
        return False
    clients = descriptor.get("clients")
    return isinstance(clients, list) and "control_center" in clients


def _plan_snapshot(operation: str, guest: str) -> dict:
    snapshot = read_snapshot()
    if any(snapshot.get("snapshot", {}).get(name, {}).get("status") not in {"ok", "available"} for name in ("guests", "displays")):
        raise RuntimeError("Manager guest state is unavailable.")
    item, display = _snapshot_guest(snapshot, guest)
    before = bool(display["running"])
    plan = {
        "schema_version": "1.0.0",
        "operation": operation,
        "guest": guest,
        "observed": {
            "running": before,
            "current_display": display.get("current_display"),
            "registry_lifecycle": display.get("registry_lifecycle"),
            "target_display": display.get("target_display"),
            "target_conflict": display.get("target_conflict"),
            "target_socket_present": display.get("target_socket_present"),
            "target_lock_present": display.get("target_lock_present"),
            "target_server_running": display.get("target_server_running"),
            "migration_required": display.get("migration_required"),
            "desktop_profile": item["desktop_profile"],
        },
    }
    if display.get("migration_required") is True:
        raise ActionBlocked("A display migration is required before Control Center lifecycle actions. Use the Ternux CLI to stop the guest, migrate the saved display, then start it again.")
    canonical = json.dumps(plan, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    plan["plan_id"] = "sha256:" + hashlib.sha256(canonical).hexdigest()
    # Restart has no "nothing to do" state -- it always has a real effect
    # regardless of the guest's current running state, unlike start/stop's
    # idempotent no-op cases. desired_running is the separate question of
    # what state the guest should be in *after* a successful run (used for
    # post-execution verification in _guest_reached_desired_state, which
    # must still work for restart even though it's never "already satisfied").
    desired_running = operation != "stop"
    plan["desired_running"] = desired_running
    plan["already_satisfied"] = operation != "restart" and before == desired_running
    # The underlying `tx guest start|stop` CLI operation now requires
    # its own plan_id (manager.guest.* in lib/manager.sh), independent of
    # this Control Center plan. Carry the one already present in the guest
    # snapshot through so the eventual CLI call can use it; it is not part
    # of this plan's own hashed canonical content.
    cli_plan_id = item.get("plan_id")
    if not isinstance(cli_plan_id, str) or not re.fullmatch(r"sha256:[a-f0-9]{64}", cli_plan_id):
        raise RuntimeError("Manager guest lifecycle plan identity is unavailable.")
    plan["cli_plan_id"] = cli_plan_id
    return plan


def _prune_expired_jobs(jobs: Path):
    if not jobs.exists():
        return
    cutoff = int(time.time()) - JOB_RETENTION_SECONDS
    with os.scandir(jobs) as entries:
        paths = [Path(entry.path) for entry in entries if entry.name.endswith(".json") and entry.is_file(follow_symlinks=False)]
    for path in paths:
        value = _read_job(path)
        if value.get("state") in {"SUCCEEDED", "FAILED", "INTERRUPTED", "CANCELLED"} and isinstance(value.get("updated_at"), int) and value["updated_at"] < cutoff:
            path.unlink()


def _recover_interrupted_jobs(jobs: Path):
    if not jobs.exists():
        return
    if jobs.is_symlink() or not jobs.is_dir():
        raise RuntimeError("The manager job directory is not a safe directory.")
    with os.scandir(jobs) as entries:
        records = [Path(entry.path) for entry in entries if entry.name.endswith(".json") and entry.is_file(follow_symlinks=False)]
    if len(records) > MAX_JOBS:
        raise RuntimeError("The manager job store is full.")
    fd = _job_lock(jobs)
    try:
        for path in records:
            value = _read_job(path)
            if value.get("state") not in ACTIVE_STATES:
                continue
            # A record with a request digest was run by a previous Control
            # Center, which is gone: this one holds the server lock. Any other
            # one belongs to a background command that may well still be
            # working, or may not have claimed its new record yet.
            if "request_digest" not in value and (
                    _runner_alive(value) or
                    (value["state"] == "QUEUED" and time.time() - value.get("created_at", 0) < 120)):
                continue
            _mark_interrupted(value)
            _write_job(jobs, value)
    finally:
        os.close(fd)


def _guest_reached_desired_state(operation: str, guest: str, timeout: int) -> bool:
    deadline = time.monotonic() + timeout
    while True:
        try:
            plan = _plan_snapshot(operation, guest)
            if plan["observed"]["running"] == plan["desired_running"]:
                return True
        except (RuntimeError, ValueError):
            pass
        if time.monotonic() >= deadline:
            return False
        time.sleep(1)


def _terminate_process_group(process):
    """Sends SIGTERM to the process group, escalating to SIGKILL if it does
    not exit promptly. Shared by the timeout path and job cancellation."""
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        return
    try:
        process.wait(timeout=3)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            pass


def _current_guest_cli_plan_id(cli: Path, guest: str) -> str | None:
    """Fetches a guest's current manager.guest.* plan_id fresh. Used only for
    best-effort cleanup below, where the plan captured at the original
    request time may already be stale (the guest's state is exactly what's
    being cleaned up), so this must not reuse that captured value."""
    try:
        snapshot = _read_manager_command(cli, "guests")
    except RuntimeError:
        return None
    for row in snapshot.get("guests") or []:
        if isinstance(row, dict) and row.get("name") == guest:
            plan_id = row.get("plan_id")
            return plan_id if isinstance(plan_id, str) else None
    return None


def _terminate_guest_action(process, operation: str, guest: str):
    _terminate_process_group(process)
    _stop_started_guest(operation, guest)


def _run_guest_action(server, job_id: str):
    jobs = server.jobs_dir
    fd = _job_lock(jobs)
    try:
        path = jobs / (job_id + ".json")
        job = _read_job(path)
        if job.get("state") != "QUEUED":
            return
        now = int(time.time())
        phase = {"guest.start": "starting", "guest.stop": "stopping", "guest.restart": "restarting"}[job["kind"]]
        job.update(state="RUNNING", phase=phase, updated_at=now)
        _write_job(jobs, job)
    finally:
        os.close(fd)

    operation = job["kind"].removeprefix("guest.")
    timeout = 120 if operation == "stop" else 300
    process = None
    try:
        cli = cli_path()
        env = os.environ.copy()
        env.pop("LD_LIBRARY_PATH", None)
        env["TERNUX_JSON"] = "1"
        env["TERNUX_MANAGER_CLIENT"] = ACTION_CLIENT_ID
        process = subprocess.Popen(
            [str(cli), "guest", operation, job["guest"], job["cli_plan_id"],
             "--idempotency-key", job["idempotency_key"]], stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=env,
            start_new_session=True,
        )
        with server.state_lock:
            server.job_processes[job_id] = process
        # Closes the narrow race between the RUNNING transition above and this
        # process actually starting: a DELETE that arrived in that gap only
        # had the job record to set cancel_requested on, not yet a process to
        # signal. This unlocked read is a best-effort catch-up, not a safety
        # requirement -- a missed signal here still surfaces as a normal
        # timeout/reconcile path, same as any other interrupted action.
        try:
            if _read_job(path).get("cancel_requested"):
                _terminate_guest_action(process, operation, job["guest"])
        except (OSError, RuntimeError):
            pass
        return_code = process.wait(timeout=timeout)
        if return_code == 0:
            fd = _job_lock(jobs)
            try:
                job = _read_job(jobs / (job_id + ".json"))
                job.update(state="RUNNING", phase="verifying", updated_at=int(time.time()))
                _write_job(jobs, job)
            finally:
                os.close(fd)
            verified = _guest_reached_desired_state(operation, job["guest"], 20)
            state = "SUCCEEDED" if verified else "INTERRUPTED"
            error = None if verified else {"code": "STATE_NOT_CONFIRMED", "message": "The command returned successfully, but Ternux could not confirm the requested guest state. Check status before retrying."}
        else:
            state = "FAILED"
            error = {"code": "LIFECYCLE_COMMAND_FAILED", "message": "Ternux could not complete the requested guest lifecycle action."}
    except subprocess.TimeoutExpired:
        if process is not None:
            _terminate_guest_action(process, operation, job["guest"])
        state = "INTERRUPTED"
        error = {"code": "LIFECYCLE_TIMEOUT", "message": "The action timed out. Check guest status before retrying."}
    except OSError:
        state = "FAILED"
        error = {"code": "TERNUX_CLI_UNAVAILABLE", "message": "The Ternux CLI could not start the requested action."}
    except (ValueError, RuntimeError, subprocess.SubprocessError):
        state = "INTERRUPTED"
        error = {"code": "ACTION_STATE_UNCERTAIN", "message": "The action result could not be confirmed. Check guest status before retrying."}
    finally:
        with server.state_lock:
            server.job_processes.pop(job_id, None)
    fd = _job_lock(jobs)
    try:
        job = _read_job(jobs / (job_id + ".json"))
        # A cancellation request always wins the final state, regardless of
        # how the subprocess actually exited (SIGTERM'd commands can still
        # return 0, or the timeout path may have already claimed INTERRUPTED).
        if job.get("cancel_requested") and state != "SUCCEEDED":
            state = "CANCELLED"
            error = {"code": "ACTION_CANCELLED", "message": "The action was cancelled. Check guest status before retrying."}
        job.update(state=state, phase="complete" if state == "SUCCEEDED" else "reconcile-required",
                   updated_at=int(time.time()), error=error)
        _write_job(jobs, job)
    finally:
        os.close(fd)


class ActionBlocked(RuntimeError):
    pass


def _run_guest_action_tracked(server, job_id: str):
    try:
        _run_guest_action(server, job_id)
    finally:
        with server.state_lock:
            server.job_threads.discard(threading.current_thread())


def _run_action(server, run: dict, values: dict, key: str):
    """Runs one operation from the shared table. The child has a session of its
    own, so closing the tab or this server does not cut a change in half."""
    def progress(phase):
        with server.state_lock:
            run["phase"] = phase

    try:
        result = manager_actions.run(run["action"], values, ACTION_CLIENT_ID, key, progress, cli_path(), run["control"])
        state = "CANCELLED" if result["cancelled"] else "SUCCEEDED" if result["ok"] else "FAILED"
        update = {"state": state, "lines": result["lines"]}
    except (OSError, RuntimeError, ValueError) as exc:
        update = {"state": "FAILED", "lines": [str(exc)]}
    with server.state_lock:
        run.update(update)


class LocalServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = False

    request_queue_size = 16

    def __init__(self, server_address, handler, token: str, asset_dir: Path):
        self.token = token
        self.token_expires = time.monotonic() + SESSION_TTL_SECONDS
        self.asset_dir = asset_dir.resolve(strict=True)
        self.client_slots = threading.BoundedSemaphore(MAX_HTTP_CLIENTS)
        self.plans = {}
        self.job_threads = set()
        self.job_processes = {}
        # Results of the operation list. Kept in memory only: replies can carry
        # log text, and the operations keep their own durable records.
        self.action_runs = {}
        self.state_lock = threading.RLock()
        self.control_lock_fd = _control_server_lock()
        try:
            self.jobs_dir = _control_jobs_dir(create=False)
            _prune_expired_jobs(self.jobs_dir)
            _recover_interrupted_jobs(self.jobs_dir)
            super().__init__(server_address, handler)
            self.local_host = f"127.0.0.1:{self.server_port}"
            self.local_origin = f"http://{self.local_host}"
        except BaseException:
            fcntl.flock(self.control_lock_fd, fcntl.LOCK_UN)
            os.close(self.control_lock_fd)
            raise

    def server_close(self):
        try:
            super().server_close()
        finally:
            fd = getattr(self, "control_lock_fd", None)
            if fd is not None:
                self.control_lock_fd = None
                fcntl.flock(fd, fcntl.LOCK_UN)
                os.close(fd)

    def get_request(self):
        request, address = super().get_request()
        request.settimeout(5.0)
        return request, address

    def process_request(self, request, client_address):
        if not self.client_slots.acquire(blocking=False):
            self.shutdown_request(request)
            return
        try:
            super().process_request(request, client_address)
        except BaseException:
            self.client_slots.release()
            raise

    def process_request_thread(self, request, client_address):
        try:
            super().process_request_thread(request, client_address)
        finally:
            self.client_slots.release()


class Handler(BaseHTTPRequestHandler):
    server: LocalServer
    protocol_version = "HTTP/1.1"
    server_version = "TernuxControl/1"
    sys_version = ""

    def log_message(self, _format, *_args):
        # Do not write bearer credentials or request paths into shell history/logs.
        return

    def _write(self, status: int, body: bytes, content_type: str):
        self.close_connection = True
        try:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store, max-age=0")
            self.send_header("Pragma", "no-cache")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Permissions-Policy", "camera=(), microphone=(), geolocation=()")
            self.send_header("Content-Security-Policy", "default-src 'self'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self' data:; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
            self.send_header("Connection", "close")
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            # Browsers routinely navigate away while a polling response is in
            # flight. A peer disconnect must not produce a request-thread trace.
            return

    def _is_loopback_request(self) -> bool:
        try:
            address = ipaddress.ip_address(self.client_address[0])
        except ValueError:
            return False
        host = self.headers.get("Host", "").lower()
        if not address.is_loopback or host not in {self.server.local_host, f"localhost:{self.server.server_port}"}:
            return False
        origin = self.headers.get("Origin")
        if origin is not None and origin != self.server.local_origin and origin != f"http://localhost:{self.server.server_port}":
            return False
        return True

    def _authorized(self) -> bool:
        supplied = self.headers.get("Authorization", "")
        return time.monotonic() < self.server.token_expires and secrets.compare_digest(supplied, f"Bearer {self.server.token}")

    def _mutation_authorized(self) -> bool:
        origin = self.headers.get("Origin")
        csrf = self.headers.get("X-Ternux-CSRF", "")
        return (
            self._authorized()
            and origin in {self.server.local_origin, f"http://localhost:{self.server.server_port}"}
            and secrets.compare_digest(csrf, self.server.token)
        )

    def _json(self, status: int, value: dict):
        body = json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode("utf-8") + b"\n"
        self._write(status, body, "application/json; charset=utf-8")

    def do_HEAD(self):
        if not self._is_loopback_request():
            self._write(403, b"Forbidden\n", "text/plain; charset=utf-8")
            return
        self._write(405, b"Method not allowed\n", "text/plain; charset=utf-8")

    def do_GET(self):
        if not self._is_loopback_request():
            self._write(403, b"Forbidden\n", "text/plain; charset=utf-8")
            return
        path = urllib.parse.urlsplit(self.path).path
        if path == "/":
            self._asset("index.html", "text/html; charset=utf-8")
            return
        if path in {"/app.css", "/app.js", "/operations.js"}:
            name = path[1:]
            content_type = "text/css; charset=utf-8" if name.endswith(".css") else "text/javascript; charset=utf-8"
            self._asset(name, content_type)
            return
        if path == "/api/v1/snapshot":
            if not self._authorized():
                self._write(401, b'{"error":"AUTH_REQUIRED"}\n', "application/json; charset=utf-8")
                return
            try:
                payload = json.dumps(read_snapshot(), ensure_ascii=False, separators=(",", ":")).encode("utf-8") + b"\n"
            except RuntimeError as exc:
                payload = json.dumps({"error": "SNAPSHOT_UNAVAILABLE", "message": str(exc)}, separators=(",", ":")).encode() + b"\n"
                self._write(503, payload, "application/json; charset=utf-8")
                return
            self._write(200, payload, "application/json; charset=utf-8")
            return
        if path in {"/api/v1/actions", "/api/v1/action-choices"} or path.startswith("/api/v1/action-runs/"):
            if not self._authorized():
                self._json(401, {"error": "AUTH_REQUIRED"})
            elif path == "/api/v1/actions":
                self._list_actions()
            elif path == "/api/v1/action-choices":
                self._list_choices()
            else:
                self._show_run(path.removeprefix("/api/v1/action-runs/"))
            return
        match = re.fullmatch(r"/api/v1/jobs/([0-9a-f-]{36})", path)
        if match:
            if not self._authorized():
                self._json(401, {"error": "AUTH_REQUIRED"})
                return
            try:
                job_id = str(uuid.UUID(match.group(1)))
                path = _control_jobs_dir(create=False) / (job_id + ".json")
                if path.parent.exists():
                    job = _read_job(path)
                else:
                    self._json(404, {"error": "JOB_NOT_FOUND"})
                    return
            except FileNotFoundError:
                self._json(404, {"error": "JOB_NOT_FOUND"})
                return
            except (ValueError, OSError, RuntimeError):
                self._json(503, {"error": "JOB_STORE_UNAVAILABLE"})
                return
            self._json(200, {"job": _public_job(job)})
            return
        self._write(404, b"Not found\n", "text/plain; charset=utf-8")

    def do_POST(self):
        if not self._is_loopback_request():
            self._write(403, b"Forbidden\n", "text/plain; charset=utf-8")
            return
        path = urllib.parse.urlsplit(self.path).path
        if path not in {"/api/v1/guest-plans", "/api/v1/guest-actions", "/api/v1/actions"}:
            self._write(405 if path.startswith("/api/") else 404, b"Method not allowed\n", "text/plain; charset=utf-8")
            return
        if not self._mutation_authorized():
            self._json(403, {"error": "MUTATION_AUTH_REQUIRED"})
            return
        try:
            request = _decode_request(self)
        except (UnicodeDecodeError, json.JSONDecodeError, ValueError):
            self._json(400, {"error": "INVALID_REQUEST"})
            return
        if path == "/api/v1/guest-plans":
            self._create_guest_plan(request)
            return
        if path == "/api/v1/guest-actions":
            self._submit_guest_action(request)
            return
        if path == "/api/v1/actions":
            self._submit_action(request)
            return
        self._write(404, b"Not found\n", "text/plain; charset=utf-8")

    def _create_guest_plan(self, request: dict):
        if set(request) != {"operation", "guest"}:
            self._json(400, {"error": "INVALID_PLAN_REQUEST"})
            return
        operation, guest = request.get("operation"), request.get("guest")
        if (operation not in {"start", "stop", "restart"} or not isinstance(guest, str)
                or not GUEST_NAME.fullmatch(guest) or not _guest_operation_allowed(operation)):
            self._json(400, {"error": "INVALID_PLAN_REQUEST"})
            return
        try:
            plan = _plan_snapshot(operation, guest)
        except ValueError as exc:
            self._json(404, {"error": "GUEST_NOT_ACTIONABLE", "message": str(exc)})
            return
        except ActionBlocked as exc:
            self._json(409, {"error": "GUEST_ACTION_BLOCKED", "message": str(exc)})
            return
        except RuntimeError:
            self._json(503, {"error": "GUEST_STATE_UNAVAILABLE"})
            return
        confirmation = secrets.token_urlsafe(32)
        expires = time.monotonic() + PLAN_TTL_SECONDS
        with self.server.state_lock:
            now = time.monotonic()
            for plan_id, pending in list(self.server.plans.items()):
                if pending["expires"] <= now or pending["used"]:
                    self.server.plans.pop(plan_id, None)
            if len(self.server.plans) >= 128:
                self._json(429, {"error": "TOO_MANY_PENDING_PLANS"})
                return
            self.server.plans[plan["plan_id"]] = {"plan": plan, "confirmation": confirmation, "expires": expires, "used": False}
        self._json(200, {"status": "confirmation-required", "plan": plan, "confirmation": confirmation, "expires_in": PLAN_TTL_SECONDS})

    def _list_actions(self):
        try:
            operations = _read_manager_command(cli_path(), "capabilities").get("operations")
        except (OSError, RuntimeError) as exc:
            self._json(503, {"error": "ACTIONS_UNAVAILABLE", "message": str(exc)})
            return
        rows = [manager_actions.describe(action, operations)
                for action in manager_actions.available(operations, ACTION_CLIENT_ID)
                if action.id not in GUEST_LIFECYCLE]
        with self.server.state_lock:
            running = [{"id": run["id"], "action": run["action"]}
                       for run in self.server.action_runs.values() if run["state"] == "RUNNING"]
        self._json(200, {"actions": rows, "running": running})

    def _list_choices(self):
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
        action = manager_actions.BY_ID.get((query.get("id") or [""])[0])
        if action is None or action.id in GUEST_LIFECYCLE:
            self._json(404, {"error": "UNKNOWN_ACTION"})
            return
        try:
            result = {param.name: manager_actions.choices(param.source, ACTION_CLIENT_ID, cli_path())
                      for param in action.params if param.source not in {"text", "secret", "plan"}}
        except (OSError, RuntimeError, ValueError) as exc:
            self._json(503, {"error": "CHOICES_UNAVAILABLE", "message": str(exc)})
            return
        self._json(200, {"choices": result})

    def _show_run(self, run_id: str):
        with self.server.state_lock:
            run = self.server.action_runs.get(run_id)
            public = None if run is None else {key: value for key, value in run.items() if key not in {"key", "digest", "control"}}
        if public is None:
            self._json(404, {"error": "RUN_NOT_FOUND"})
            return
        self._json(200, {"run": public})

    def _submit_action(self, request: dict):
        if set(request) != {"id", "params", "confirm", "idempotency_key"}:
            self._json(400, {"error": "INVALID_ACTION_REQUEST"})
            return
        action = manager_actions.BY_ID.get(request["id"]) if isinstance(request["id"], str) else None
        values, key = request["params"], request["idempotency_key"]
        if not isinstance(key, str) or not IDEMPOTENCY_KEY.fullmatch(key):
            self._json(400, {"error": "INVALID_ACTION_REQUEST"})
            return
        if action is None or action.id in GUEST_LIFECYCLE:
            self._json(404, {"error": "UNKNOWN_ACTION"})
            return
        try:
            manager_actions.build_argv(action, values)
        except manager_actions.ActionError as exc:
            self._json(400, {"error": "INVALID_PARAMETERS", "message": str(exc)})
            return
        changes = action.risk != manager_actions.READ
        if changes and request["confirm"] is not True:
            self._json(409, {"error": "CONFIRMATION_REQUIRED", "message": "This operation changes something and needs an explicit confirmation."})
            return
        # Keyed with the session token: the values can hold a password.
        digest = hashlib.sha256(json.dumps([self.server.token, action.id, values], sort_keys=True).encode()).hexdigest()
        exclusive = changes and action.id not in manager_actions.STOPS
        with self.server.state_lock:
            runs = self.server.action_runs
            for run in runs.values():
                if run["key"] == key:
                    same = run["digest"] == digest
                    self._json(200 if same else 409, {"run": {"id": run["id"]}} if same else {"error": "IDEMPOTENCY_CONFLICT"})
                    return
            active = [run for run in runs.values() if run["state"] == "RUNNING"]
            if exclusive and (any(run["exclusive"] for run in active) or self.server.job_threads):
                self._json(409, {"error": "ACTION_IN_PROGRESS", "message": "Another change is still running. Wait for it to finish."})
                return
            if len(active) >= MAX_ACTIVE_RUNS:
                self._json(429, {"error": "TOO_MANY_RUNS", "message": "Too many operations are running. Try again shortly."})
                return
            finished = [run["id"] for run in runs.values() if run["state"] != "RUNNING"]
            for run_id in finished[:max(0, len(runs) - MAX_ACTION_RUNS + 1)]:
                del runs[run_id]
            run = {"id": str(uuid.uuid4()), "action": action.id, "label": action.label, "state": "RUNNING", "phase": "",
                   "exclusive": exclusive, "stoppable": action.stoppable, "cancel_requested": False,
                   "control": manager_actions.Control(ACTION_CLIENT_ID, cli_path()), "lines": [], "key": key, "digest": digest}
            runs[run["id"]] = run
        threading.Thread(target=_run_action, args=(self.server, run, values, key), daemon=True).start()
        self._json(202, {"run": {"id": run["id"]}})

    def _submit_guest_action(self, request: dict):
        if set(request) != {"plan_id", "confirmation", "idempotency_key"}:
            self._json(400, {"error": "INVALID_ACTION_REQUEST"})
            return
        plan_id, confirmation, idempotency_key = request.get("plan_id"), request.get("confirmation"), request.get("idempotency_key")
        if (not isinstance(plan_id, str) or not re.fullmatch(r"sha256:[a-f0-9]{64}", plan_id)
                or not isinstance(confirmation, str) or len(confirmation) > 128
                or not isinstance(idempotency_key, str) or not IDEMPOTENCY_KEY.fullmatch(idempotency_key)):
            self._json(400, {"error": "INVALID_ACTION_REQUEST"})
            return
        request_digest = hashlib.sha256(plan_id.encode()).hexdigest()
        # The Control Center is private to this Termux app UID. Scope replay keys to
        # that client identity and operation, not to the short-lived browser token.
        client_digest = hashlib.sha256(f"{os.getuid()}\0{idempotency_key}".encode()).hexdigest()
        with self.server.state_lock:
            pending = self.server.plans.get(plan_id)
        try:
            jobs = _control_jobs_dir(create=True)
            idempotency_digest = hashlib.sha256(idempotency_key.encode()).hexdigest()
            lock_fd = _job_lock(jobs)
            try:
                _prune_expired_jobs(jobs)
                records = [Path(entry.path) for entry in os.scandir(jobs) if entry.name.endswith(".json") and entry.is_file(follow_symlinks=False)]
                if len(records) > MAX_JOBS:
                    self._json(507, {"error": "JOB_STORE_FULL"})
                    return
                for record_path in records:
                    existing = _read_job(record_path)
                    if existing.get("client_digest") != client_digest or existing.get("idempotency_digest") != idempotency_digest:
                        continue
                    if existing.get("request_digest") != request_digest:
                        self._json(409, {"error": "IDEMPOTENCY_CONFLICT"})
                        return
                    self._json(200, {"status": "existing", "job": _public_job(existing)})
                    return
                with self.server.state_lock:
                    if pending is None or pending["expires"] <= time.monotonic() or pending["used"] or not secrets.compare_digest(confirmation, pending["confirmation"]):
                        self._json(409, {"error": "CONFIRMATION_INVALID_OR_EXPIRED"})
                        return
                    if any(run["state"] == "RUNNING" and run["exclusive"] for run in self.server.action_runs.values()):
                        self._json(409, {"error": "ACTION_IN_PROGRESS", "message": "Another change is still running. Wait for it to finish."})
                        return
                    plan = pending["plan"]
                    pending["used"] = True
            finally:
                os.close(lock_fd)

            operation, guest = plan["operation"], plan["guest"]
            fresh = _plan_snapshot(operation, guest)
            if fresh["plan_id"] != plan_id:
                self._json(409, {"error": "PLAN_STALE", "message": "Guest state changed. Review a new plan."})
                return

            # Reacquire and repeat the idempotency lookup because state validation
            # deliberately runs outside the filesystem lock and may be slow.
            lock_fd = _job_lock(jobs)
            try:
                records = [Path(entry.path) for entry in os.scandir(jobs) if entry.name.endswith(".json") and entry.is_file(follow_symlinks=False)]
                if len(records) >= MAX_JOBS:
                    self._json(507, {"error": "JOB_STORE_FULL"})
                    return
                for record_path in records:
                    existing = _read_job(record_path)
                    if existing.get("client_digest") != client_digest or existing.get("idempotency_digest") != idempotency_digest:
                        continue
                    if existing.get("request_digest") != request_digest:
                        self._json(409, {"error": "IDEMPOTENCY_CONFLICT"})
                        return
                    self._json(200, {"status": "existing", "job": _public_job(existing)})
                    return
                job_id = str(uuid.uuid4())
                now = int(time.time())
                state = "SUCCEEDED" if plan["already_satisfied"] else "QUEUED"
                phase = "already-in-desired-state" if state == "SUCCEEDED" else "queued"
                job = {
                    "id": job_id,
                    "kind": f"guest.{operation}",
                    "guest": guest,
                    "state": state,
                    "phase": phase,
                    "created_at": now,
                    "updated_at": now,
                    "cancel_requested": False,
                    "request_digest": request_digest,
                    "client_digest": client_digest,
                    "idempotency_digest": idempotency_digest,
                    "idempotency_key": idempotency_key,
                    "plan_id": plan_id,
                    "cli_plan_id": plan["cli_plan_id"],
                    "error": None,
                }
                _write_job(jobs, job)
            finally:
                os.close(lock_fd)
        except ActionBlocked as exc:
            self._json(409, {"error": "GUEST_ACTION_BLOCKED", "message": str(exc)})
            return
        except (OSError, RuntimeError):
            self._json(503, {"error": "JOB_STORE_UNAVAILABLE"})
            return
        if not plan["already_satisfied"]:
            worker = threading.Thread(target=_run_guest_action_tracked, args=(self.server, job_id), daemon=True)
            with self.server.state_lock:
                self.server.job_threads.add(worker)
            worker.start()
        self._json(202, {"status": "accepted", "job": _public_job(job)})

    def do_PUT(self):
        if not self._is_loopback_request():
            self._write(403, b"Forbidden\n", "text/plain; charset=utf-8")
            return
        self._write(405, b"Method not allowed\n", "text/plain; charset=utf-8")

    def do_DELETE(self):
        if not self._is_loopback_request():
            self._write(403, b"Forbidden\n", "text/plain; charset=utf-8")
            return
        path = urllib.parse.urlsplit(self.path).path
        match = re.fullmatch(r"/api/v1/(jobs|action-runs)/([0-9a-f-]{36})", path)
        if not match:
            self._write(405 if path.startswith("/api/") else 404, b"Method not allowed\n", "text/plain; charset=utf-8")
            return
        if not self._mutation_authorized():
            self._json(403, {"error": "MUTATION_AUTH_REQUIRED"})
            return
        (self._cancel_job if match.group(1) == "jobs" else self._cancel_run)(match.group(2))

    def _cancel_run(self, run_id: str):
        with self.server.state_lock:
            run = self.server.action_runs.get(run_id)
            if run is None:
                self._json(404, {"error": "RUN_NOT_FOUND"})
                return
            if run["state"] != "RUNNING" or not run["stoppable"]:
                self._json(409, {"error": "RUN_NOT_CANCELABLE", "message": "This operation cannot be stopped any more."
                                 if run["state"] != "RUNNING" else "Stopping this operation half-way is not safe. Wait for it to finish."})
                return
            run["cancel_requested"] = True
        run["control"].cancel()
        self._json(202, {"run": {"id": run_id}})

    def _cancel_job(self, raw_job_id: str):
        try:
            job_id = str(uuid.UUID(raw_job_id))
            jobs = _control_jobs_dir(create=False)
            accepted, job = _request_cancel(jobs, job_id)
            if not accepted:
                self._json(409, {"error": "JOB_NOT_CANCELABLE", "job": _public_job(job)})
                return
            if job["state"] == "RUNNING":
                with self.server.state_lock:
                    process = self.server.job_processes.get(job_id)
                if process is not None:
                    _terminate_guest_action(process, job["kind"].removeprefix("guest."), job["guest"])
                else:
                    job = _cancel_runner(jobs, job)
            self._json(202, {"status": "cancel-requested", "job": _public_job(job)})
        except FileNotFoundError:
            self._json(404, {"error": "JOB_NOT_FOUND"})
        except (ValueError, OSError, RuntimeError):
            self._json(503, {"error": "JOB_STORE_UNAVAILABLE"})

    def _asset(self, name: str, content_type: str):
        candidate = self.server.asset_dir / name
        try:
            if candidate.parent.resolve(strict=True) != self.server.asset_dir or candidate.is_symlink():
                raise FileNotFoundError
            body = candidate.read_bytes()
        except (OSError, RuntimeError):
            self._write(404, b"Not found\n", "text/plain; charset=utf-8")
            return
        if len(body) > 256 * 1024:
            self._write(500, b"Asset too large\n", "text/plain; charset=utf-8")
            return
        self._write(200, body, content_type)


def serve(open_browser: bool = True) -> int:
    token = secrets.token_urlsafe(32)
    asset_dir = Path(__file__).resolve().parent / "control-center"
    server = LocalServer(("127.0.0.1", 0), Handler, token, asset_dir)
    url = f"{server.local_origin}/#{token}"
    print("Ternux Control Center", flush=True)
    print("Listening on loopback only. Session key expires after one hour; press Ctrl-C to close.", flush=True)
    print(f"Open: {url}", flush=True)
    if open_browser:
        opener = shutil.which("termux-open-url")
        if opener:
            try:
                subprocess.Popen([opener, url], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            except OSError:
                pass
        else:
            webbrowser.open(url, new=2, autoraise=False)
    try:
        server.serve_forever(poll_interval=0.25)
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        print("Control Center stopped.", flush=True)
    return 0


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Run the loopback-only Ternux Control Center.", allow_abbrev=False)
    sub = parser.add_subparsers(dest="command", required=True)

    serve_parser = sub.add_parser("serve", help="run the loopback dashboard (default caller: tx control)")
    serve_parser.add_argument("--no-open", action="store_true", help="print the local URL without opening a browser")

    status_parser = sub.add_parser("job-status", help="print the durable state of one job by ID")
    status_parser.add_argument("job_id")

    create_parser = sub.add_parser("job-create", help="create a new QUEUED job record and print its ID")
    create_parser.add_argument("--kind", required=True)
    create_parser.add_argument("--guest", required=True)

    set_state_parser = sub.add_parser("job-set-state", help="transition an existing job record")
    set_state_parser.add_argument("job_id")
    set_state_parser.add_argument("--state", required=True)
    set_state_parser.add_argument("--phase", required=True)
    set_state_parser.add_argument("--runner-pid", type=int)
    set_state_parser.add_argument("--error-code")
    set_state_parser.add_argument("--error-message")

    cancel_parser = sub.add_parser("job-cancel", help="cancel one queued or running job by ID")
    cancel_parser.add_argument("job_id")

    args = parser.parse_args(argv)
    if args.command == "job-status":
        print(json.dumps(_cli_job_status(args.job_id), separators=(",", ":"), ensure_ascii=False))
        return 0
    if args.command == "job-create":
        try:
            result = _cli_job_create(args.kind, args.guest)
        except (ValueError, OSError, RuntimeError) as exc:
            print(f"[control-center] {exc}", file=sys.stderr)
            return 1
        print(json.dumps(result, separators=(",", ":"), ensure_ascii=False))
        return 0
    if args.command == "job-set-state":
        error = {"code": args.error_code, "message": args.error_message} if args.error_code else None
        try:
            result = _cli_job_set_state(args.job_id, args.state, args.phase, error, args.runner_pid)
        except (ValueError, OSError, RuntimeError) as exc:
            print(f"[control-center] {exc}", file=sys.stderr)
            return 1
        print(json.dumps(result, separators=(",", ":"), ensure_ascii=False))
        return 3 if result.get("cancelled") else 0 if result.get("found") else 1
    if args.command == "job-cancel":
        try:
            result = _cli_job_cancel(args.job_id)
        except (ValueError, OSError, RuntimeError) as exc:
            print(f"[control-center] {exc}", file=sys.stderr)
            return 1
        print(json.dumps(result, separators=(",", ":"), ensure_ascii=False))
        return 0
    try:
        return serve(open_browser=not args.no_open)
    except (OSError, RuntimeError) as exc:
        print(f"[control-center] {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
