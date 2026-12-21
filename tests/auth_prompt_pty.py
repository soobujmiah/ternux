#!/usr/bin/env python3
"""Verify Ctrl+C restores terminal echo for host startup-password prompts."""
from __future__ import annotations

import hashlib
import os
import pathlib
import pty
import select
import tempfile
import termios
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]


def interrupt_prompt(command: list[str], prompt: bytes, env: dict[str, str]) -> None:
    pid, fd = pty.fork()
    if pid == 0:
        os.execvpe(command[0], command, env)

    output = bytearray()
    sent = False
    status = None
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                chunk = b""
            if not chunk:
                # EOF/EIO means the child closed the terminal; collect its
                # exit status instead of reporting a spurious timeout.
                _, status = os.waitpid(pid, 0)
                break
            output.extend(chunk)
            if not sent and prompt in output:
                time.sleep(0.05)
                os.write(fd, b"\x03")
                sent = True
        waited, wait_status = os.waitpid(pid, os.WNOHANG)
        if waited:
            status = wait_status
            break
    if status is None:
        os.kill(pid, 9)
        _, status = os.waitpid(pid, 0)
        raise AssertionError("prompt did not exit after Ctrl+C: " + output.decode(errors="replace"))
    try:
        echo_enabled = bool(termios.tcgetattr(fd)[3] & termios.ECHO)
    except OSError:
        echo_enabled = False
    os.close(fd)
    assert sent, "prompt was never displayed: " + output.decode(errors="replace")
    assert echo_enabled, "terminal echo remained disabled after Ctrl+C"
    assert os.waitstatus_to_exitcode(status) != 0, "cancelled password prompt unexpectedly succeeded"



def submit_over_limit(command: list[str], prompt: bytes, env: dict[str, str]) -> None:
    pid, fd = pty.fork()
    if pid == 0:
        os.execvpe(command[0], command, env)

    output = bytearray()
    sent = False
    status = None
    deadline = time.monotonic() + 8
    while time.monotonic() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                chunk = b""
            if not chunk:
                # EOF/EIO means the child closed the terminal; collect its
                # exit status instead of reporting a spurious timeout.
                _, status = os.waitpid(pid, 0)
                break
            output.extend(chunk)
            if not sent and prompt in output:
                time.sleep(0.05)
                os.write(fd, b"x" * 1025 + b"\n")
                sent = True
        waited, wait_status = os.waitpid(pid, os.WNOHANG)
        if waited:
            status = wait_status
            break
    if status is None:
        os.kill(pid, 9)
        _, status = os.waitpid(pid, 0)
        raise AssertionError("over-limit prompt did not exit: " + output.decode(errors="replace"))
    try:
        echo_enabled = bool(termios.tcgetattr(fd)[3] & termios.ECHO)
    except OSError:
        echo_enabled = False
    os.close(fd)
    assert sent, "over-limit prompt was never displayed: " + output.decode(errors="replace")
    assert echo_enabled, "terminal echo remained disabled after over-limit input"
    assert b"1024" in output, "over-limit input rejection message missing"
    assert b"x" * 32 not in output, "over-limit password input was echoed"
    assert os.waitstatus_to_exitcode(status) != 0, "over-limit password unexpectedly accepted"


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="ternux-auth-ctrlc-") as directory:
        home = pathlib.Path(directory) / "home"
        config = home / ".config" / "ternux"
        config.mkdir(parents=True, mode=0o700)
        salt = "0123456789abcdef0123456789abcdef"
        digest = hashlib.sha256(f"{salt}:old-password".encode()).hexdigest()
        verifier = config / "startup-password"
        verifier.write_text(f"{salt} {digest}\n")
        verifier.chmod(0o600)

        env = os.environ.copy()
        env["HOME"] = str(home)
        env["TERM"] = "xterm"
        env["PATH"] = os.environ.get("PATH", "")

        password_command = [
            "bash", "-c",
            'source "$1/lib/auth.sh"; source "$1/lib/password.sh"; tnx_fail(){ printf "%s\\n" "$*" >&2; }; _tnx_password_read_new "New startup password"',
            "bash", str(ROOT),
        ]
        interrupt_prompt(password_command, b"New startup password: ", env)

        auth_command = [
            "bash", "-c",
            'source "$1/lib/auth.sh"; tnx_fail(){ printf "%s\\n" "$*" >&2; }; tnx_info(){ :; }; tnx_ok(){ :; }; tnx_cmd_auth startup',
            "bash", str(ROOT),
        ]
        interrupt_prompt(auth_command, b"Ternux startup password: ", env)
        submit_over_limit(password_command, b"New startup password: ", env)
        submit_over_limit(auth_command, b"Ternux startup password: ", env)

    print("host startup-password cancellation, byte-limit, and terminal restoration tests passed")


if __name__ == "__main__":
    main()
