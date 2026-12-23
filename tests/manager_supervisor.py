#!/usr/bin/env python3
"""Device-safe integration checks for `tx service start|stop|restart` and `tx boot`
(MANAGER-003 service supervision, MANAGER-004 Termux:Boot autostart)."""
import os
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "bin/ternux"


class ManagerSupervisorTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix="txm-sup-")
        self.prefix = Path(self.tmp.name)
        (self.prefix / "bin").mkdir()
        wrapper = self.prefix / "bin/ternux"
        wrapper.write_text(
            "#!/bin/sh\n"
            f"export TERNUX_LIB_DIR={str(ROOT / 'lib')!r}\n"
            f"exec bash {str(CLI)!r} \"$@\"\n"
        )
        wrapper.chmod(0o755)
        self.env = os.environ.copy()
        self.env["PREFIX"] = str(self.prefix)
        self.env["TMPDIR"] = str(self.prefix / "tmp")
        (self.prefix / "tmp").mkdir()
        self.env["HOME"] = str(self.prefix / "home")
        self.env["TERNUX_STATE_DIR"] = str(self.prefix / "state")
        Path(self.env["HOME"]).mkdir()
        self.env["TERNUX_LIB_DIR"] = str(ROOT / "lib")
        self.env["PATH"] = str(self.prefix / "bin") + os.pathsep + self.env.get("PATH", "")
        self.control_dir = self.prefix / "var/lib/ternux/control"
        self.pid_file = self.control_dir / "managerd-supervisor.pid"
        self.identity_file = self.control_dir / "managerd-supervisor.pid.identity"

    def tearDown(self):
        subprocess.run(["bash", str(CLI), "manager", "stop"], env=self.env,
                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
        self.tmp.cleanup()

    def run_cli(self, *args, timeout=15):
        return subprocess.run(["bash", str(CLI), *args], env=self.env, timeout=timeout,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

    def wait_for(self, predicate, timeout=5):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if predicate():
                return True
            time.sleep(0.05)
        return False

    def supervisor_pid(self):
        text = self.pid_file.read_text().strip() if self.pid_file.exists() else ""
        return int(text) if text.isdigit() else None

    def daemon_pid(self, supervisor_pid):
        listing = subprocess.run(["ps", "-o", "pid,ppid,args"], capture_output=True, text=True).stdout
        for line in listing.splitlines()[1:]:
            parts = line.split(None, 2)
            if len(parts) == 3 and parts[1] == str(supervisor_pid) and "managerd.py" in parts[2]:
                return int(parts[0])
        return None

    def is_alive(self, pid):
        try:
            os.kill(pid, 0)
            return True
        except (OSError, TypeError):
            return False

    def test_start_is_idempotent_and_really_listens(self):
        first = self.run_cli("manager", "start")
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertTrue(self.wait_for(lambda: self.pid_file.exists() and self.identity_file.exists()))
        supervisor_pid = self.supervisor_pid()
        self.assertTrue(self.is_alive(supervisor_pid))
        self.assertTrue(self.wait_for(lambda: (self.control_dir / "manager.sock").exists()))
        daemon_pid = self.daemon_pid(supervisor_pid)
        self.assertIsNotNone(daemon_pid, "managerd.py did not appear as a child of the supervisor")
        self.assertTrue(self.is_alive(daemon_pid))

        second = self.run_cli("manager", "start", "--json")
        self.assertEqual(second.returncode, 0, second.stderr)
        self.assertIn('"already_running":"yes"', second.stdout.replace(" ", ""))
        self.assertEqual(self.supervisor_pid(), supervisor_pid, "a second start must not replace the running instance")

    def test_crash_triggers_automatic_restart(self):
        self.run_cli("manager", "start")
        self.assertTrue(self.wait_for(lambda: self.pid_file.exists()))
        supervisor_pid = self.supervisor_pid()
        first_daemon_pid = self.daemon_pid(supervisor_pid)
        self.assertIsNotNone(first_daemon_pid)

        os.kill(first_daemon_pid, signal.SIGKILL)
        self.assertTrue(self.wait_for(lambda: not self.is_alive(first_daemon_pid)))
        self.assertTrue(
            self.wait_for(lambda: self.is_alive(self.daemon_pid(supervisor_pid) or -1)
                          and self.daemon_pid(supervisor_pid) != first_daemon_pid, timeout=10),
            "managerd.py was not automatically respawned after a crash",
        )
        self.assertTrue(self.is_alive(supervisor_pid), "the supervisor itself must survive a daemon crash")

    def test_stop_terminates_supervisor_and_daemon_and_cleans_state(self):
        self.run_cli("manager", "start")
        self.assertTrue(self.wait_for(lambda: self.pid_file.exists()))
        supervisor_pid = self.supervisor_pid()
        daemon_pid = self.daemon_pid(supervisor_pid)
        self.assertIsNotNone(daemon_pid)

        stopped = self.run_cli("manager", "stop")
        self.assertEqual(stopped.returncode, 0, stopped.stderr)
        self.assertTrue(self.wait_for(lambda: not self.is_alive(supervisor_pid)))
        self.assertFalse(self.is_alive(daemon_pid))
        self.assertFalse(self.pid_file.exists())
        self.assertFalse(self.identity_file.exists())
        self.assertFalse((self.control_dir / "manager.sock").exists())

        again = self.run_cli("manager", "stop", "--json")
        self.assertEqual(again.returncode, 0, again.stderr)
        self.assertIn('"stopped":"no"', again.stdout.replace(" ", ""))

    def test_boot_enable_disable_status_roundtrip(self):
        script = Path(self.env["HOME"]) / ".termux/boot/10-ternux-manager.sh"
        disabled = self.run_cli("manager", "boot", "status", "--json")
        self.assertIn('"enabled":"no"', disabled.stdout.replace(" ", ""))
        self.assertFalse(script.exists())

        enabled = self.run_cli("manager", "boot", "enable", "--json")
        self.assertEqual(enabled.returncode, 0, enabled.stderr)
        self.assertTrue(script.is_file())
        self.assertEqual(script.stat().st_mode & 0o777, 0o700)
        content = script.read_text()
        self.assertIn("service start", content)
        self.assertIn("[ -x ", content, "the boot script must check the CLI exists before exec'ing it")

        status = self.run_cli("manager", "boot", "status", "--json")
        self.assertIn('"enabled":"yes"', status.stdout.replace(" ", ""))

        disabled_again = self.run_cli("manager", "boot", "disable", "--json")
        self.assertEqual(disabled_again.returncode, 0, disabled_again.stderr)
        self.assertFalse(script.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
