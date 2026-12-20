#!/usr/bin/env python3
"""Fail-closed, allowlisted restore for Ternux configuration backups.

The CLI keeps operation dispatch in manager.sh; this helper uses dirfd and
O_NOFOLLOW operations so manifest paths cannot escape or traverse symlinks.
"""
from __future__ import annotations

import argparse
import datetime
import fcntl
import hashlib
import json
import os
import re
import secrets
import stat
import sys
from pathlib import Path

NAME = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$")
SHA = re.compile(r"^[0-9a-f]{64}$")
O_NOFOLLOW = getattr(os, "O_NOFOLLOW", 0)
O_CLOEXEC = getattr(os, "O_CLOEXEC", 0)


class RestoreError(Exception):
    pass


def allowed(path: str, kind: str) -> bool:
    if path in {"state", "phases", "storage-allowlist", "storage-policy"}:
        return kind == "file"
    parts = path.split("/")
    if len(parts) == 2 and parts[0] == "profiles" and NAME.fullmatch(parts[1]):
        return kind == "file"
    if len(parts) == 3 and parts[0] == "distros" and NAME.fullmatch(parts[1]) and parts[2] == "profile":
        return kind == "file"
    if len(parts) == 2 and parts[0] == "managed-guests" and NAME.fullmatch(parts[1]):
        return kind == "marker"
    return False


def open_child_dir(parent_fd: int, name: str, *, create: bool = False) -> int:
    if name in {"", ".", ".."} or "/" in name:
        raise RestoreError("Unsafe path component")
    if create:
        try:
            os.mkdir(name, 0o700, dir_fd=parent_fd)
            os.fsync(parent_fd)
        except FileExistsError:
            pass
    try:
        fd = os.open(name, os.O_RDONLY | os.O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC, dir_fd=parent_fd)
    except OSError as exc:
        raise RestoreError("A required directory is missing or is a symlink") from exc
    return fd


def open_anchor_fd(state: Path) -> tuple[int, list[str]]:
    """Open a dir fd for the deepest ancestor of `state` that the process can
    actually open, and return the remaining parts still to walk with
    open_dir_chain. Sandboxed environments (e.g. Android/Termux) can deny
    os.open on root ancestors like '/' or '/data' while still permitting a
    direct open further down the same path; the caller already lstat-checked
    every one of those ancestors for symlinks, so advancing past the ones
    that refuse to open is not a new TOCTOU exposure."""
    parts = list(state.parts[1:])
    anchor = Path(state.anchor)
    depth = 0
    while True:
        try:
            fd = os.open(anchor, os.O_RDONLY | os.O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            return fd, parts[depth:]
        except PermissionError:
            if depth >= len(parts):
                raise
            anchor = anchor / parts[depth]
            depth += 1


def open_dir_chain(root_fd: int, parts: list[str], *, create: bool = False) -> int:
    fd = os.dup(root_fd)
    try:
        for part in parts:
            nxt = open_child_dir(fd, part, create=create)
            os.close(fd)
            fd = nxt
        return fd
    except Exception:
        os.close(fd)
        raise


def open_file(root_fd: int, rel: str) -> tuple[int, int, str]:
    parts = rel.split("/")
    parent = open_dir_chain(root_fd, parts[:-1])
    try:
        fd = os.open(parts[-1], os.O_RDONLY | O_NOFOLLOW | O_CLOEXEC, dir_fd=parent)
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            os.close(fd)
            raise RestoreError("Backup entries must be regular files")
        return parent, fd, parts[-1]
    except OSError as exc:
        os.close(parent)
        raise RestoreError("Backup file is missing or is a symlink") from exc
    except Exception:
        os.close(parent)
        raise


def read_regular_at(parent_fd: int, name: str, limit: int) -> bytes:
    fd = os.open(name, os.O_RDONLY | O_NOFOLLOW | O_CLOEXEC, dir_fd=parent_fd)
    try:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise RestoreError("Backup metadata must be a regular file")
        chunks = bytearray()
        while True:
            block = os.read(fd, min(65536, limit + 1 - len(chunks)))
            if not block:
                break
            chunks.extend(block)
            if len(chunks) > limit:
                raise RestoreError("Backup metadata exceeds the size limit")
        return bytes(chunks)
    finally:
        os.close(fd)


def parse_manifest(raw: bytes) -> list[tuple[str, str, str]]:
    try:
        text = raw.decode("ascii")
    except UnicodeDecodeError as exc:
        raise RestoreError("Backup manifest is not ASCII") from exc
    if text == "":
        return []
    if not text.endswith("\n"):
        raise RestoreError("Backup manifest framing is invalid")
    rows: list[tuple[str, str, str]] = []
    seen: set[str] = set()
    for line in text.splitlines():
        fields = line.split("\t")
        if len(fields) != 3:
            raise RestoreError("Backup manifest row is malformed")
        path, kind, digest = fields
        if not allowed(path, kind) or path in seen:
            raise RestoreError("Backup manifest contains an unapproved or duplicate path")
        if (kind == "file" and not SHA.fullmatch(digest)) or (kind == "marker" and digest != "-"):
            raise RestoreError("Backup manifest digest is invalid")
        seen.add(path)
        rows.append((path, kind, digest))
    return rows


def write_all(fd: int, data: bytes) -> None:
    view = memoryview(data)
    while view:
        view = view[os.write(fd, view):]


def hash_fd(fd: int) -> str:
    if os.fstat(fd).st_size > 16 * 1024 * 1024:
        raise RestoreError("Backup file exceeds the 16 MiB restore limit")
    digest = hashlib.sha256()
    os.lseek(fd, 0, os.SEEK_SET)
    while True:
        block = os.read(fd, 1024 * 1024)
        if not block:
            break
        digest.update(block)
    os.lseek(fd, 0, os.SEEK_SET)
    return digest.hexdigest()


def atomic_write(root_fd: int, rel: str, data_fd: int, mode: int) -> None:
    parts = rel.split("/")
    parent = open_dir_chain(root_fd, parts[:-1], create=True)
    leaf = parts[-1]
    temp = f".ternux-restore-{os.getpid()}-{secrets.token_hex(8)}.tmp"
    fd = -1
    try:
        try:
            existing = os.open(leaf, os.O_RDONLY | O_NOFOLLOW | O_CLOEXEC, dir_fd=parent)
        except FileNotFoundError:
            existing = -1
        if existing >= 0:
            try:
                if not stat.S_ISREG(os.fstat(existing).st_mode):
                    raise RestoreError("Restore destination is not a regular file")
            finally:
                os.close(existing)
        fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL | O_NOFOLLOW | O_CLOEXEC, mode & 0o666, dir_fd=parent)
        os.lseek(data_fd, 0, os.SEEK_SET)
        while True:
            block = os.read(data_fd, 1024 * 1024)
            if not block:
                break
            view = memoryview(block)
            while view:
                view = view[os.write(fd, view):]
        os.fchmod(fd, mode & 0o666)
        os.fsync(fd)
        os.close(fd)
        fd = -1
        os.replace(temp, leaf, src_dir_fd=parent, dst_dir_fd=parent)
        os.fsync(parent)
    except Exception:
        if fd >= 0:
            os.close(fd)
        try:
            os.unlink(temp, dir_fd=parent)
        except OSError:
            pass
        raise
    finally:
        os.close(parent)


def safe_unlink(root_fd: int, rel: str) -> None:
    parts = rel.split("/")
    try:
        parent = open_dir_chain(root_fd, parts[:-1])
    except RestoreError:
        return
    try:
        try:
            meta = os.stat(parts[-1], dir_fd=parent, follow_symlinks=False)
        except FileNotFoundError:
            return
        if not stat.S_ISREG(meta.st_mode):
            raise RestoreError("Refusing to remove a non-regular restore target")
        os.unlink(parts[-1], dir_fd=parent)
        os.fsync(parent)
    finally:
        os.close(parent)



def ensure_recovery_targets_stopped(state_fd: int, entries: list[str]) -> None:
    guests = {rel.split("/")[1] for rel in entries if rel.startswith("distros/")}
    if not guests:
        return
    try:
        registry = read_regular_at(state_fd, "workspaces.tsv", 1024 * 1024).decode("utf-8")
    except FileNotFoundError:
        return
    lines = registry.splitlines()
    if not lines or lines[0] != "ternux-workspace-registry-v1":
        raise RestoreError("Workspace registry is malformed; journal recovery was refused")
    lifecycle: dict[str, str] = {}
    for line in lines[1:]:
        fields = line.split("\t")
        if (len(fields) != 6 or not NAME.fullmatch(fields[0]) or fields[0] != fields[1]
                or fields[4] not in {"STOPPED", "STARTING", "READY", "STOPPING", "FAILED", "RECOVERING"}):
            raise RestoreError("Workspace registry is malformed; journal recovery was refused")
        lifecycle[fields[0]] = fields[4]
    active = sorted(name for name in guests if lifecycle.get(name, "STOPPED") != "STOPPED")
    if active:
        raise RestoreError("Journal recovery blocked for guests with active manager lifecycle: " + ", ".join(active))


def recover_one_journal(backup_root_fd: int, state_fd: int, journal_name: str) -> None:
    journal_fd = open_child_dir(backup_root_fd, journal_name)
    try:
        try:
            status = read_regular_at(journal_fd, "status", 64).decode("ascii").strip()
        except FileNotFoundError:
            # No mutation starts until the applying marker is durable.
            remove_tree_at(backup_root_fd, journal_name)
            return
        if status != "applying":
            raise RestoreError(f"Unknown recovery journal state: {journal_name}")
        entries = read_regular_at(journal_fd, "entries", 1024 * 1024).decode("ascii").splitlines()
        absent = set(read_regular_at(journal_fd, "absent", 1024 * 1024).decode("ascii").splitlines())
        if len(entries) != len(set(entries)) or any(not allowed(path, "file") for path in entries):
            raise RestoreError(f"Invalid recovery journal retained: {journal_name}")
        if not absent.issubset(set(entries)):
            raise RestoreError(f"Invalid recovery journal retained: {journal_name}")
        ensure_recovery_targets_stopped(state_fd, entries)
        failures: list[str] = []
        for rel in entries:
            try:
                if rel in absent:
                    safe_unlink(state_fd, rel)
                else:
                    before_parent, before_fd, _ = open_file(journal_fd, f"before/{rel}")
                    try:
                        atomic_write(state_fd, rel, before_fd, stat.S_IMODE(os.fstat(before_fd).st_mode))
                    finally:
                        os.close(before_fd)
                        os.close(before_parent)
            except Exception as exc:
                failures.append(f"{rel}: {exc}")
        if failures:
            raise RestoreError(f"Recovery incomplete; journal retained: {journal_name}")
    finally:
        os.close(journal_fd)
    remove_tree_at(backup_root_fd, journal_name)


def recover_pending_journals(backup_root_fd: int, state_fd: int) -> None:
    for name in sorted(os.listdir(backup_root_fd)):
        if name.startswith(".restoring-"):
            recover_one_journal(backup_root_fd, state_fd, name)


def recover_only(state: Path) -> dict[str, object]:
    if O_NOFOLLOW == 0 or os.open not in os.supports_dir_fd:
        raise RestoreError("This platform lacks no-follow dirfd support required for safe recovery")
    state = Path(os.path.abspath(state))
    current = Path(state.anchor)
    for part in state.parts[1:]:
        current /= part
        try:
            if stat.S_ISLNK(os.lstat(current).st_mode):
                raise RestoreError("State directory contains a symlink")
        except FileNotFoundError as exc:
            raise RestoreError("State directory does not exist") from exc
    root_fd, remaining = open_anchor_fd(state)
    try:
        state_fd = open_dir_chain(root_fd, remaining)
    finally:
        os.close(root_fd)
    try:
        try:
            backup_meta = os.stat("config-backups", dir_fd=state_fd, follow_symlinks=False)
        except FileNotFoundError:
            return {"command": "manager.backup.recover", "status": "ok", "recovered": False}
        if not stat.S_ISDIR(backup_meta.st_mode):
            raise RestoreError("Backup directory is not a real directory")
        backup_root_fd = open_dir_chain(state_fd, ["config-backups"])
        try:
            lock_fd = os.open(".", os.O_RDONLY | os.O_DIRECTORY | O_CLOEXEC, dir_fd=state_fd)
            try:
                try:
                    fcntl.flock(lock_fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError as exc:
                    raise RestoreError("Another manager operation is in progress") from exc
                pending = any(name.startswith(".restoring-") for name in os.listdir(backup_root_fd))
                recover_pending_journals(backup_root_fd, state_fd)
            finally:
                os.close(lock_fd)
        finally:
            os.close(backup_root_fd)
    finally:
        os.close(state_fd)
    return {"command": "manager.backup.recover", "status": "ok", "recovered": pending}


def restore(state: Path, expected: str) -> dict[str, object]:
    if O_NOFOLLOW == 0 or os.open not in os.supports_dir_fd:
        raise RestoreError("This platform lacks no-follow dirfd support required for safe restore")
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", expected):
        raise RestoreError("Expected a sha256 manifest identifier")
    state = Path(os.path.abspath(state))
    # Reject symlinks in every path component, not merely the final state dir.
    current = Path(state.anchor)
    for part in state.parts[1:]:
        current /= part
        try:
            meta = os.lstat(current)
        except FileNotFoundError as exc:
            raise RestoreError("State directory does not exist") from exc
        if stat.S_ISLNK(meta.st_mode):
            raise RestoreError("State directory contains a symlink")
    root_fd, remaining = open_anchor_fd(state)
    try:
        state_fd = open_dir_chain(root_fd, remaining)
    finally:
        os.close(root_fd)
    try:
        backup_root_fd = open_dir_chain(state_fd, ["config-backups"])
        try:
            backup_names = sorted(os.listdir(backup_root_fd))
            selected = None
            for backup_id in backup_names:
                if not re.fullmatch(r"[0-9]{8}T[0-9]{6}Z-[0-9]+", backup_id):
                    continue
                try:
                    backup_fd = open_child_dir(backup_root_fd, backup_id)
                except RestoreError:
                    continue
                try:
                    stored = read_regular_at(backup_fd, "manifest.sha256", 128).decode("ascii").strip()
                    if stored == expected.removeprefix("sha256:"):
                        selected = (backup_id, backup_fd)
                        backup_fd = -1
                        break
                except (OSError, UnicodeDecodeError, RestoreError):
                    pass
                finally:
                    if backup_fd >= 0:
                        os.close(backup_fd)
            if selected is None:
                raise RestoreError("No backup matches that manifest hash")
            backup_id, backup_fd = selected
            try:
                manifest = read_regular_at(backup_fd, "manifest", 1024 * 1024)
                manifest_hash = hashlib.sha256(manifest).hexdigest()
                if manifest_hash != expected.removeprefix("sha256:"):
                    raise RestoreError("Manifest digest does not match its contents")
                rows = parse_manifest(manifest)
                payloads: dict[str, tuple[int, int]] = {}
                try:
                    for rel, kind, digest in rows:
                        if kind == "marker":
                            continue
                        parent, fd, _leaf = open_file(backup_fd, rel)
                        if hash_fd(fd) != digest:
                            os.close(fd)
                            os.close(parent)
                            raise RestoreError("A backup file failed its SHA-256 check")
                        payloads[rel] = (fd, stat.S_IMODE(os.fstat(fd).st_mode))
                        os.close(parent)
                    state_lock = os.open(".", os.O_RDONLY | os.O_DIRECTORY | O_CLOEXEC, dir_fd=state_fd)
                    try:
                        fcntl.flock(state_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except BlockingIOError as exc:
                        os.close(state_lock)
                        raise RestoreError("Another manager operation is in progress") from exc
                    try:
                        skipped: list[str] = []
                        applicable: list[str] = []
                        for rel, kind, _digest in rows:
                            if kind == "marker":
                                continue
                            if rel.startswith("distros/"):
                                guest = rel.split("/")[1]
                                try:
                                    guest_fd = open_child_dir(state_fd, "distros")
                                    try:
                                        guest_state_fd = open_child_dir(guest_fd, guest)
                                    finally:
                                        os.close(guest_fd)
                                    os.close(guest_state_fd)
                                except RestoreError:
                                    skipped.append(rel)
                                    continue
                            applicable.append(rel)
                        try:
                            registry = read_regular_at(state_fd, "workspaces.tsv", 1024 * 1024).decode("utf-8")
                        except FileNotFoundError:
                            registry = ""
                        lifecycle: dict[str, str] = {}
                        if registry:
                            lines = registry.splitlines()
                            if not lines or lines[0] != "ternux-workspace-registry-v1":
                                raise RestoreError("Workspace registry is malformed; restore was refused")
                            for line in lines[1:]:
                                fields = line.split("\t")
                                if (len(fields) != 6 or not NAME.fullmatch(fields[0]) or fields[0] != fields[1]
                                        or fields[4] not in {"STOPPED", "STARTING", "READY", "STOPPING", "FAILED", "RECOVERING"}):
                                    raise RestoreError("Workspace registry is malformed; restore was refused")
                                lifecycle[fields[0]] = fields[4]
                        active = [rel.split("/")[1] for rel in applicable
                                  if rel.startswith("distros/") and lifecycle.get(rel.split("/")[1], "STOPPED") != "STOPPED"]
                        if active:
                            raise RestoreError("Restore blocked for guests with active manager lifecycle: " + ", ".join(sorted(set(active))))
                        recover_pending_journals(backup_root_fd, state_fd)
                        journal_name = f".restoring-{os.getpid()}-{secrets.token_hex(8)}"
                        os.mkdir(journal_name, 0o700, dir_fd=backup_root_fd)
                        journal_fd = open_child_dir(backup_root_fd, journal_name)
                        absent: set[str] = set()
                        try:
                            for rel in applicable:
                                parts = rel.split("/")
                                try:
                                    parent = open_dir_chain(state_fd, parts[:-1])
                                except RestoreError:
                                    absent.add(rel)
                                    continue
                                try:
                                    try:
                                        old_fd = os.open(parts[-1], os.O_RDONLY | O_NOFOLLOW | O_CLOEXEC, dir_fd=parent)
                                    except FileNotFoundError:
                                        absent.add(rel)
                                    else:
                                        try:
                                            if not stat.S_ISREG(os.fstat(old_fd).st_mode):
                                                raise RestoreError("Restore destination is not a regular file")
                                            atomic_write(journal_fd, f"before/{rel}", old_fd, stat.S_IMODE(os.fstat(old_fd).st_mode))
                                        finally:
                                            os.close(old_fd)
                                finally:
                                    os.close(parent)
                            absent_bytes = ("\n".join(sorted(absent)) + "\n").encode("ascii")
                            for metadata_name, metadata_bytes in (
                                ("absent", absent_bytes),
                                ("entries", ("\n".join(applicable) + "\n").encode("ascii")),
                            ):
                                metadata_fd = os.open(metadata_name, os.O_WRONLY | os.O_CREAT | os.O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600, dir_fd=journal_fd)
                                write_all(metadata_fd, metadata_bytes)
                                os.fsync(metadata_fd)
                                os.close(metadata_fd)
                            status_fd = os.open("status", os.O_WRONLY | os.O_CREAT | os.O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600, dir_fd=journal_fd)
                            write_all(status_fd, b"applying\n")
                            os.fsync(status_fd)
                            os.close(status_fd)
                            os.fsync(journal_fd)
                            try:
                                for rel in applicable:
                                    fd, mode = payloads[rel]
                                    atomic_write(state_fd, rel, fd, mode)
                            except Exception as apply_error:
                                try:
                                    recover_one_journal(backup_root_fd, state_fd, journal_name)
                                except Exception as rollback_error:
                                    raise RestoreError(f"Restore failed; rollback incomplete. Recovery journal retained: {journal_name}") from rollback_error
                                raise RestoreError("Restore failed; original files were rolled back") from apply_error
                            os.fsync(state_fd)
                            os.close(journal_fd)
                            journal_fd = -1
                            # Keep the transaction journal until all successful writes are durable.
                            try:
                                remove_tree_at(backup_root_fd, journal_name)
                            except OSError:
                                raise RestoreError("Restore succeeded but its recovery journal could not be cleaned")
                            return {"command": "manager.backup.restore", "status": "ok", "backup_id": backup_id, "skipped_items": skipped}
                        finally:
                            if journal_fd >= 0:
                                os.close(journal_fd)
                    finally:
                        os.close(state_lock)
                finally:
                    for fd, _mode in payloads.values():
                        os.close(fd)
            finally:
                os.close(backup_fd)
        finally:
            os.close(backup_root_fd)
    finally:
        os.close(state_fd)


def remove_tree_at(parent_fd: int, name: str) -> None:
    fd = open_child_dir(parent_fd, name)
    try:
        for child in os.listdir(fd):
            meta = os.stat(child, dir_fd=fd, follow_symlinks=False)
            if stat.S_ISDIR(meta.st_mode):
                remove_tree_at(fd, child)
            else:
                if not (stat.S_ISREG(meta.st_mode) or stat.S_ISLNK(meta.st_mode)):
                    raise OSError("unexpected journal entry")
                os.unlink(child, dir_fd=fd)
    finally:
        os.close(fd)
    os.rmdir(name, dir_fd=parent_fd)
    os.fsync(parent_fd)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("state_dir")
    parser.add_argument("expected", nargs="?")
    parser.add_argument("--recover-only", action="store_true")
    args = parser.parse_args()
    if args.recover_only == (args.expected is not None):
        parser.error("provide either expected hash or --recover-only")
    try:
        result = recover_only(Path(args.state_dir)) if args.recover_only else restore(Path(args.state_dir), args.expected)
    except (OSError, RestoreError, ValueError) as exc:
        print(str(exc), file=sys.stderr)
        return 1
    result["schema_version"] = "1.0.0"
    result["timestamp"] = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")
    print(json.dumps(result, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
