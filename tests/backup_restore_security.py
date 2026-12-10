#!/usr/bin/env python3
"""Adversarial tests for the safe manager backup restore helper."""
from __future__ import annotations

import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("backup_restore", ROOT / "lib/manager/backup_restore.py")
assert SPEC and SPEC.loader
backup = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(backup)


class BackupRestoreSecurityTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.state = Path(self.temp.name) / "home" / ".local" / "share" / "ternux"
        self.state.mkdir(parents=True)
        self.backup_id = "20261209T120000Z-1234"
        self.archive = self.state / "config-backups" / self.backup_id
        self.archive.mkdir(parents=True)

    def tearDown(self) -> None:
        self.temp.cleanup()

    def make_backup(self, rows: list[tuple[str, str, bytes | None]]) -> str:
        lines: list[str] = []
        for rel, kind, data in rows:
            if kind == "file":
                assert data is not None
                target = self.archive / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
                lines.append(f"{rel}\tfile\t{hashlib.sha256(data).hexdigest()}\n")
            else:
                lines.append(f"{rel}\tmarker\t-\n")
        manifest = "".join(lines).encode("ascii")
        digest = hashlib.sha256(manifest).hexdigest()
        (self.archive / "manifest").write_bytes(manifest)
        (self.archive / "manifest.sha256").write_text(digest, encoding="ascii")
        return f"sha256:{digest}"

    def test_empty_backup_is_a_safe_noop(self) -> None:
        manifest = b""
        digest = hashlib.sha256(manifest).hexdigest()
        (self.archive / "manifest").write_bytes(manifest)
        (self.archive / "manifest.sha256").write_text(digest, encoding="ascii")
        result = backup.restore(self.state, f"sha256:{digest}")
        self.assertEqual(result["status"], "ok")
        self.assertEqual(result["skipped_items"], [])

    def test_manifest_traversal_is_refused(self) -> None:
        outside = self.state.parent / "outside"
        outside.write_text("unchanged", encoding="utf-8")
        manifest = b"../../outside\tfile\t" + b"0" * 64 + b"\n"
        digest = hashlib.sha256(manifest).hexdigest()
        (self.archive / "manifest").write_bytes(manifest)
        (self.archive / "manifest.sha256").write_text(digest, encoding="ascii")
        with self.assertRaisesRegex(backup.RestoreError, "unapproved"):
            backup.restore(self.state, f"sha256:{digest}")
        self.assertEqual(outside.read_text(encoding="utf-8"), "unchanged")

    def test_manifest_digest_is_recomputed(self) -> None:
        expected = self.make_backup([("state", "file", b"trusted")])
        (self.archive / "manifest").write_text("state\tfile\t" + "0" * 64 + "\n", encoding="ascii")
        with self.assertRaisesRegex(backup.RestoreError, "digest does not match"):
            backup.restore(self.state, expected)

    def test_payload_digest_mismatch_is_refused(self) -> None:
        expected = self.make_backup([("state", "file", b"original")])
        (self.archive / "state").write_bytes(b"tampered")
        with self.assertRaisesRegex(backup.RestoreError, "failed its SHA-256 check"):
            backup.restore(self.state, expected)
        self.assertFalse((self.state / "state").exists())

    def test_payload_symlink_is_refused(self) -> None:
        expected = self.make_backup([("state", "file", b"original")])
        (self.archive / "state").unlink()
        outside = Path(self.temp.name) / "secret"
        outside.write_text("secret", encoding="utf-8")
        os.symlink(outside, self.archive / "state")
        with self.assertRaises(backup.RestoreError):
            backup.restore(self.state, expected)
        self.assertFalse((self.state / "state").exists())

    def test_partial_failure_restores_existing_files_and_removes_new_ones(self) -> None:
        expected = self.make_backup([("state", "file", b"new-state"), ("phases", "file", b"new-phases")])
        (self.state / "state").write_bytes(b"old-state")
        real_atomic_write = backup.atomic_write
        calls = 0

        def fail_second_apply(root_fd: int, rel: str, data_fd: int, mode: int) -> None:
            nonlocal calls
            calls += 1
            # 1 snapshots the old state; 2 applies state; 3 fails applying phases.
            if calls == 3:
                raise OSError("injected apply failure")
            real_atomic_write(root_fd, rel, data_fd, mode)

        with mock.patch.object(backup, "atomic_write", side_effect=fail_second_apply):
            with self.assertRaisesRegex(backup.RestoreError, "original files were rolled back"):
                backup.restore(self.state, expected)
        self.assertEqual((self.state / "state").read_bytes(), b"old-state")
        self.assertFalse((self.state / "phases").exists())
        self.assertFalse(list((self.state / "config-backups").glob(".restoring-*")))

    def test_rollback_failure_is_not_hidden_and_journal_is_retained(self) -> None:
        expected = self.make_backup([("state", "file", b"new-state"), ("phases", "file", b"new-phases")])
        (self.state / "state").write_bytes(b"old-state")
        real_atomic_write = backup.atomic_write
        calls = 0

        def fail_apply_and_rollback(root_fd: int, rel: str, data_fd: int, mode: int) -> None:
            nonlocal calls
            calls += 1
            if calls in {3, 4}:
                raise OSError("injected failure")
            real_atomic_write(root_fd, rel, data_fd, mode)

        with mock.patch.object(backup, "atomic_write", side_effect=fail_apply_and_rollback):
            with self.assertRaisesRegex(backup.RestoreError, "rollback incomplete.*journal retained"):
                backup.restore(self.state, expected)
        self.assertEqual(len(list((self.state / "config-backups").glob(".restoring-*"))), 1)

    def test_pending_journal_recovers_before_a_new_restore(self) -> None:
        self.make_backup([("state", "file", b"backup-value")])
        (self.state / "state").write_bytes(b"partial-value")
        journal = self.state / "config-backups" / ".restoring-interrupted"
        (journal / "before").mkdir(parents=True)
        (journal / "before" / "state").write_bytes(b"original-value")
        (journal / "entries").write_text("state\nphases\n", encoding="ascii")
        (journal / "absent").write_text("phases\n", encoding="ascii")
        (journal / "status").write_text("applying\n", encoding="ascii")
        expected = (self.archive / "manifest.sha256").read_text(encoding="ascii")
        result = backup.restore(self.state, f"sha256:{expected}")
        self.assertEqual(result["status"], "ok")
        self.assertEqual((self.state / "state").read_bytes(), b"backup-value")
        self.assertFalse((self.state / "phases").exists())
        self.assertFalse(journal.exists())

    def test_recovery_only_repairs_a_pending_journal_without_a_backup_hash(self) -> None:
        (self.state / "state").write_bytes(b"partial-value")
        journal = self.state / "config-backups" / ".restoring-interrupted"
        (journal / "before").mkdir(parents=True)
        (journal / "before" / "state").write_bytes(b"original-value")
        (journal / "entries").write_text("state\n", encoding="ascii")
        (journal / "absent").write_text("", encoding="ascii")
        (journal / "status").write_text("applying\n", encoding="ascii")
        result = subprocess.run(
            [sys.executable, str(ROOT / "lib/manager/backup_restore.py"), str(self.state), "--recover-only"],
            text=True, capture_output=True, check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["command"], "manager.backup.recover")
        self.assertEqual((self.state / "state").read_bytes(), b"original-value")
        self.assertFalse(journal.exists())

    def test_recovery_refuses_to_rewrite_an_active_guest_profile(self) -> None:
        (self.state / "workspaces.tsv").write_text(
            "ternux-workspace-registry-v1\ndebian\tdebian\t1\t1\tREADY\t2026-12-10T00:00:00Z\n",
            encoding="utf-8",
        )
        journal = self.state / "config-backups" / ".restoring-active"
        (journal / "before" / "distros" / "debian").mkdir(parents=True)
        (journal / "before" / "distros" / "debian" / "profile").write_text("old\n", encoding="ascii")
        (self.state / "distros" / "debian").mkdir(parents=True)
        (self.state / "distros" / "debian" / "profile").write_text("partial\n", encoding="ascii")
        (journal / "entries").write_text("distros/debian/profile\n", encoding="ascii")
        (journal / "absent").write_text("", encoding="ascii")
        (journal / "status").write_text("applying\n", encoding="ascii")
        with self.assertRaisesRegex(backup.RestoreError, "active manager lifecycle"):
            backup.recover_only(self.state)
        self.assertEqual((self.state / "distros" / "debian" / "profile").read_text(encoding="ascii"), "partial\n")
        self.assertTrue(journal.exists())

    def test_symlinked_destination_parent_is_refused(self) -> None:
        expected = self.make_backup([("profiles/work", "file", b"profile")])
        outside = Path(self.temp.name) / "outside"
        outside.mkdir()
        os.symlink(outside, self.state / "profiles")
        with self.assertRaises(backup.RestoreError):
            backup.restore(self.state, expected)
        self.assertFalse((outside / "work").exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
