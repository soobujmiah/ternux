#!/usr/bin/env python3
"""PTY regression tests for the shared POSIX guest startup verifier."""
from __future__ import annotations

import hashlib
import os
import pathlib
import pty
import select
import shutil
import subprocess
import tempfile
import termios
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCE = ROOT / "lib/ternux-assets/bin/ternux-authenticate"


def run_helper(helper: pathlib.Path, password: str) -> tuple[int, bytes, bool]:
    pid, fd = pty.fork()
    if pid == 0:
        os.execv("/bin/sh", ["/bin/sh", str(helper)])

    output = bytearray()
    sent = False
    deadline = time.monotonic() + 12
    status = None
    while time.monotonic() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            try:
                chunk = os.read(fd, 4096)
            except OSError:
                chunk = b""
            if not chunk:
                break
            output.extend(chunk)
            if not sent and b"Ternux startup password: " in output:
                os.write(fd, password.encode() + b"\n")
                sent = True
        waited, wait_status = os.waitpid(pid, os.WNOHANG)
        if waited:
            status = wait_status
            break
    if status is None:
        os.kill(pid, 9)
        _, status = os.waitpid(pid, 0)
        raise AssertionError("guest verifier timed out: " + output.decode(errors="replace"))
    try:
        echo_enabled = bool(termios.tcgetattr(fd)[3] & termios.ECHO)
    except OSError:
        echo_enabled = False
    os.close(fd)
    return os.waitstatus_to_exitcode(status), bytes(output), echo_enabled


def main() -> None:
    if not shutil.which("argon2"):
        raise SystemExit("argon2 CLI is required; CI installs the Ubuntu package")
    with tempfile.TemporaryDirectory(prefix="ternux-guest-auth-") as directory:
        tmp = pathlib.Path(directory)
        auth_file = tmp / "startup-password"
        helper = tmp / "ternux-authenticate"
        helper.write_text(SOURCE.read_text().replace(
            "/run/ternux/startup-password", str(auth_file)
        ))
        helper.chmod(0o700)

        salt = "0123456789abcdef0123456789abcdef"
        legacy_password = "legacy-passphrase"
        digest = hashlib.sha256(f"{salt}:{legacy_password}".encode()).hexdigest()
        auth_file.write_text(f"{salt} {digest}\n")
        auth_file.chmod(0o600)
        code, output, echo = run_helper(helper, legacy_password)
        assert code == 0, output.decode(errors="replace")
        assert echo, "terminal echo was not restored after legacy success"
        code, output, echo = run_helper(helper, "wrong-password")
        assert code != 0, output.decode(errors="replace")
        assert echo, "terminal echo was not restored after legacy failure"
        assert b"wrong-password" not in output, "password was echoed to the terminal"

        encoded = subprocess.run(
            ["argon2", salt, "-id", "-t", "3", "-m", "15", "-p", "1", "-l", "32", "-e", "-v", "13"],
            input=b"argon2-passphrase", stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
        ).stdout.decode().strip()
        auth_file.write_text(f"v2 {encoded}\n")
        auth_file.chmod(0o600)
        code, output, echo = run_helper(helper, "argon2-passphrase")
        assert code == 0, output.decode(errors="replace")
        assert echo, "terminal echo was not restored after Argon2 success"
        code, output, echo = run_helper(helper, "wrong-password")
        assert code != 0, output.decode(errors="replace")
        assert echo, "terminal echo was not restored after Argon2 failure"
        assert b"wrong-password" not in output, "password was echoed to the terminal"

    print("guest startup verifier PTY tests passed")


if __name__ == "__main__":
    main()
