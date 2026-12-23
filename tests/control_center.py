#!/usr/bin/env python3
"""Security and integration tests for the local Ternux Control Center."""
from __future__ import annotations

import importlib.util
import json
import os
import signal
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.parse
import urllib.request
import time
from pathlib import Path
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "lib"))
SPEC = importlib.util.spec_from_file_location("ternux_control_center", ROOT / "lib/control_center.py")
assert SPEC and SPEC.loader
control = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(control)


class CapturedHTTPError:
    def __init__(self, error):
        self.code = error.code
        self.status = error.code
        self._body = error.read()
        error.close()

    def read(self):
        return self._body


class ControlCenterTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="tx-control-")
        self.addCleanup(self.temp.cleanup)
        self.prefix = Path(self.temp.name)
        bindir = self.prefix / "bin"
        bindir.mkdir()
        self.log = self.prefix / "commands.log"
        cli = bindir / "ternux"
        cli.write_text(
            "#!/usr/bin/env python3\n"
            "import json, os, sys, time\n"
            f"log = {str(self.log)!r}\n"
            f"state = {str(self.prefix / 'guest-state')!r}\n"
            "with open(log, 'a', encoding='utf-8') as stream: stream.write(' '.join(sys.argv[1:]) + '\\n')\n"
            "if len(sys.argv) > 4 and sys.argv[1] == 'manager' and sys.argv[2] == 'guest' and sys.argv[3] in {'start','stop','restart'}: open(state,'w',encoding='utf-8').write('start' if sys.argv[3] in ('start','restart') else 'stop'); print(json.dumps({'command':sys.argv[3],'status':'ok'})); sys.exit(0)\n"
            "command = ' '.join(sys.argv[2:-1])\n"
            "if command.startswith('storage grant /sdcard/Slow'): time.sleep(30)\n"
            "if command.startswith('storage grant'): print(json.dumps({'status':'ok','client':os.environ.get('TERNUX_MANAGER_CLIENT')})); sys.exit(0)\n"
            "if command == 'theme list': print(json.dumps({'status':'ok','themes':'Green'})); sys.exit(0)\n"
            "command = sys.argv[2]\n"
            "rows = {\n"
            "'status': {'schema_version':'1.0.0','command':'manager.status','status':'available','guest_manager_available':True,'installed_guest_count':1,'running_desktops':['debian'],'timestamp':'2026-11-14T00:00:00Z'},\n"
            "'guests': {'schema_version':'1.0.0','command':'manager.guests','status':'ok','count':1,'guests':[{'name':'debian','state':'installed','desktop_profile':True,'display':1,'qualification':'device-qualified','running':False,'plan_id':'sha256:'+'a'*64}]},\n"
            "'displays': {'schema_version':'1.3.0','command':'manager.displays','status':'ok','native_display':0,'count':1,'migration_preview':{'status':'preview-only','executor_implemented':True,'ready_to_execute':False,'plan_id':'sha256:'+'0'*64},'guests':[{'name':'debian','current_display':1,'target_display':1,'registry_lifecycle':'READY','running':not os.path.exists(state) or open(state,encoding='utf-8').read() == 'start','target_conflict':False,'migration_required':False,'target_socket_present':False,'target_lock_present':False,'target_server_running':False,'migration_action':'keep','migration_blockers':[]}]},\n"
            "'capabilities': {'schema_version':'1.0.0','command':'manager.capabilities','status':'ok','count':9,'operations':[\n"
            " {'id':'manager.capabilities','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n"
            " {'id':'manager.displays','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n"
            " {'id':'manager.guests','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n"
            " {'id':'manager.status','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n"
            " {'id':'manager.backup','access':'mutating','argument_count':'variable','clients':['cli','gtk']},\n"
            " {'id':'manager.guest.start','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n"
            " {'id':'manager.guest.stop','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n"
            " {'id':'manager.guest.restart','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n"
            " {'id':'manager.storage.grant','access':'mutating','argument_count':1,'description':'Grant.','clients':['cli','control_center']},\n"
            " {'id':'manager.theme.set','access':'mutating','argument_count':1,'clients':['cli','control_center']},\n"
            " {'id':'manager.adb','access':'read-only','argument_count':0,'clients':['cli']} ]},\n"
            "}\n"
            "print(json.dumps(rows[command]))\n"
        )
        cli.chmod(0o755)
        self.env = {**os.environ, "PREFIX": str(self.prefix)}
        self.patch = patch.dict(os.environ, self.env)
        self.patch.start()
        self.addCleanup(self.patch.stop)
        self.server = control.LocalServer(("127.0.0.1", 0), control.Handler, "test-session-key", ROOT / "lib/control-center")
        self.thread = threading.Thread(target=self.server.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True)
        self.thread.start()
        self.addCleanup(self.close_server)
        self.origin = f"http://127.0.0.1:{self.server.server_port}"

    def close_server(self):
        if getattr(self, "server", None):
            self.server.shutdown()
            self.server.server_close()
            self.thread.join(timeout=2)
            for worker in tuple(self.server.job_threads):
                worker.join(timeout=5)

    def request(self, path, *, token=None, csrf=None, host=None, origin=None, method="GET", payload=None):
        headers = {}
        body = None
        if token is not None:
            headers["Authorization"] = f"Bearer {token}"
        if csrf is not None:
            headers["X-Ternux-CSRF"] = csrf
        if host:
            headers["Host"] = host
        if origin:
            headers["Origin"] = origin
        if payload is not None:
            body = json.dumps(payload).encode()
            headers["Content-Type"] = "application/json"
        req = urllib.request.Request(self.origin + path, data=body, headers=headers, method=method)
        try:
            return urllib.request.urlopen(req, timeout=3)
        except urllib.error.HTTPError as exc:
            return CapturedHTTPError(exc)

    def test_page_uses_external_assets_and_security_headers(self):
        response = self.request("/")
        self.assertEqual(response.status, 200)
        page = response.read().decode()
        self.assertIn("Ternux Control Center", page)
        self.assertIn("LOCAL CONTROL", page)
        self.assertIn("tx manager migrate --apply", page)
        stylesheet = (ROOT / "lib" / "control-center" / "app.css").read_text()
        self.assertIn("@media(max-width:520px)", stylesheet)
        self.assertIn(".summary-grid{grid-template-columns:1fr;gap:8px}", stylesheet)
        self.assertIn('src="app.js"', page)
        app = (ROOT / "lib" / "control-center" / "app.js").read_text()
        self.assertIn("data-lifecycle", app)
        self.assertIn("X-Ternux-CSRF", app)
        self.assertIn("Stop this desktop in Termux, apply its display migration", app)
        self.assertIn("It will verify the target and only remove a socket it proves stale", app)
        self.assertIn("executor_implemented !== true", app)
        self.assertIn("tx manager migrate --apply", app)
        self.assertIn("preview.plan_id", app)
        self.assertIn("default-src 'self'", response.headers["Content-Security-Policy"])
        self.assertEqual(response.headers["Cache-Control"], "no-store, max-age=0")
        self.assertEqual(response.headers["Referrer-Policy"], "no-referrer")

    def test_snapshot_requires_temporary_bearer_and_returns_read_only_data(self):
        denied = self.request("/api/v1/snapshot")
        self.assertEqual(denied.code, 401)
        self.assertFalse(self.log.exists())
        response = self.request("/api/v1/snapshot", token="test-session-key")
        self.assertEqual(response.status, 200)
        payload = json.loads(response.read())
        self.assertEqual(payload["schema_version"], "1.0.0")
        self.assertTrue(payload["read_only"])
        self.assertEqual(payload["snapshot"]["guests"]["guests"][0]["name"], "debian")
        self.assertEqual(payload["snapshot"]["displays"]["migration_preview"]["status"], "preview-only")
        self.assertEqual(self.log.read_text().splitlines(), ["manager capabilities --json", "manager displays --json", "manager guests --json", "manager status --json"])

    def test_snapshot_filters_capabilities_to_declared_read_only_surface(self):
        payload = control.read_snapshot()
        ids = [item["id"] for item in payload["snapshot"]["capabilities"]["operations"]]
        self.assertEqual(ids, ["manager.capabilities", "manager.displays", "manager.guests", "manager.status"])

    def test_snapshot_rejects_mutating_operation_advertised_to_read_only_surface(self):
        original = control._read_manager_command
        def corrupt(cli, command):
            value = original(cli, command)
            if command == "capabilities":
                value = json.loads(json.dumps(value))
                for item in value["operations"]:
                    if item["id"] == "manager.backup":
                        item["clients"].append("control_center_snapshot")
            return value
        with patch.object(control, "_read_manager_command", side_effect=corrupt):
            with self.assertRaises(RuntimeError):
                control.read_snapshot()

    def test_manager_command_help_documents_dashboard_and_python_requirement(self):
        completed = subprocess.run(
            ["bash", str(ROOT / "bin/ternux"), "--help", "control"],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5,
            env={**os.environ, "TERNUX_LIB_DIR": str(ROOT / "lib")},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertIn("127.0.0.1", completed.stdout)
        self.assertIn("pkg install python", completed.stdout)

    def test_only_one_control_center_service_owns_durable_job_recovery(self):
        with self.assertRaises(RuntimeError):
            control.LocalServer(("127.0.0.1", 0), control.Handler, "another-session-token", ROOT / "lib" / "control-center")

    def test_client_disconnect_during_response_is_closed_without_traceback(self):
        handler = object.__new__(control.Handler)
        handler.command = "GET"
        handler.close_connection = False
        handler.send_response = Mock()
        handler.send_header = Mock()
        handler.end_headers = Mock()
        handler.wfile = Mock()
        handler.wfile.write.side_effect = BrokenPipeError("peer closed")

        handler._write(200, b"response", "text/plain")

        self.assertTrue(handler.close_connection)
        handler.end_headers.assert_called_once()
        handler.wfile.write.assert_called_once_with(b"response")

    def test_cli_starts_loopback_dashboard_and_stops_cleanly(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=2)
        self.server = None
        process = subprocess.Popen(
            ["bash", str(ROOT / "bin/ternux"), "control", "--no-open"],
            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, env={**os.environ, "PREFIX": str(self.prefix), "TERNUX_LIB_DIR": str(ROOT / "lib")},
        )
        try:
            heading = process.stdout.readline().strip()
            listening = process.stdout.readline().strip()
            open_line = process.stdout.readline().strip()
            self.assertEqual(heading, "Ternux Control Center")
            self.assertIn("loopback only", listening)
            self.assertTrue(open_line.startswith("Open: http://127.0.0.1:"), open_line)
            url = urllib.parse.urlsplit(open_line.removeprefix("Open: "))
            base = f"{url.scheme}://{url.netloc}"
            with urllib.request.urlopen(base + "/", timeout=3) as page:
                self.assertEqual(page.status, 200)
            request = urllib.request.Request(
                base + "/api/v1/snapshot",
                headers={"Authorization": f"Bearer {url.fragment}"},
            )
            with urllib.request.urlopen(request, timeout=5) as response:
                snapshot = json.loads(response.read())
            self.assertTrue(snapshot["read_only"])
            schema = json.loads((ROOT / "docs/next/architecture/schemas/control-center-snapshot-v1.schema.json").read_text())
            self.assertEqual(snapshot["schema_version"], schema["properties"]["schema_version"]["const"])
            self.assertEqual(set(snapshot["snapshot"]), set(schema["properties"]["snapshot"]["required"]))
            self.assertEqual(snapshot["snapshot"]["guests"]["guests"][0]["name"], "debian")
        finally:
            if process.poll() is None:
                process.send_signal(signal.SIGINT)
                process.wait(timeout=5)
            if process.stdout:
                process.stdout.close()
            if process.stderr:
                process.stderr.close()
        self.assertEqual(process.returncode, 0)

    def test_expired_session_key_is_rejected(self):
        self.server.token_expires = 0
        response = self.request("/api/v1/snapshot", token="test-session-key")
        self.assertEqual(response.code, 401)
        self.assertFalse(self.log.exists())

    def test_foreign_host_and_origin_are_rejected(self):
        response = self.request("/", host="attacker.example")
        self.assertEqual(response.code, 403)
        response = self.request("/api/v1/snapshot", token="test-session-key", origin="https://attacker.example")
        self.assertEqual(response.code, 403)
        self.assertFalse(self.log.exists())

    def test_unknown_routes_and_mutations_are_not_available(self):
        self.assertEqual(self.request("/api/v1/start", token="test-session-key").code, 404)
        self.assertEqual(self.request("/api/v1/snapshot", token="test-session-key", method="POST").code, 405)
        self.assertEqual(self.request("/api/v1/snapshot", token="test-session-key", method="HEAD").code, 405)
        self.assertFalse(self.log.exists())

    def post(self, path, payload, *, token="test-session-key", csrf="test-session-key", origin=None):
        return self.request(path, token=token, csrf=csrf, origin=origin or self.origin, method="POST", payload=payload)

    def make_plan(self, operation="stop", guest="debian"):
        response = self.post("/api/v1/guest-plans", {"operation": operation, "guest": guest})
        self.assertEqual(response.status, 200)
        return json.loads(response.read())

    def action(self, **changes):
        return {"id": "manager.storage.grant", "params": {"path": "/sdcard/Documents"}, "confirm": True,
                "idempotency_key": "action-key-0123456789", **changes}

    def finish_run(self, run_id):
        for _ in range(100):
            run = json.loads(self.request(f"/api/v1/action-runs/{run_id}", token="test-session-key").read())["run"]
            if run["state"] != "RUNNING":
                return run
            time.sleep(0.05)
        self.fail("the operation did not finish")

    def test_operation_list_is_the_shared_table_filtered_by_the_catalog(self):
        self.assertEqual(self.request("/api/v1/actions").code, 401)
        rows = json.loads(self.request("/api/v1/actions", token="test-session-key").read())["actions"]
        # start/stop/restart keep their own plan-and-confirm endpoints.
        self.assertEqual([row["id"] for row in rows], ["manager.theme.set", "manager.storage.grant"])
        self.assertEqual(rows[1]["description"], "Grant.")
        self.assertEqual(rows[1]["risk"], "change")
        choices = json.loads(self.request("/api/v1/action-choices?id=manager.theme.set", token="test-session-key").read())
        self.assertEqual(choices, {"choices": {"theme": [{"value": "Green", "label": "Green"}]}})
        self.assertEqual(self.request("/api/v1/action-choices?id=manager.guest.stop", token="test-session-key").code, 404)
        self.assertEqual(self.request("/operations.js").status, 200)

    def test_operation_runs_once_per_key_as_the_control_center_client(self):
        response = self.post("/api/v1/actions", self.action())
        self.assertEqual(response.status, 202)
        run_id = json.loads(response.read())["run"]["id"]
        run = self.finish_run(run_id)
        self.assertEqual(run["state"], "SUCCEEDED")
        self.assertIn("client: control_center", run["lines"])
        self.assertNotIn("key", run)
        again = self.post("/api/v1/actions", self.action())
        self.assertEqual((again.status, json.loads(again.read())["run"]["id"]), (200, run_id))
        self.assertEqual(self.post("/api/v1/actions", self.action(params={"path": "/sdcard/Other"})).code, 409)
        grants = [line for line in self.log.read_text().splitlines() if "grant" in line]
        self.assertEqual(grants, ["manager storage grant /sdcard/Documents --idempotency-key action-key-0123456789 --json"])

    def test_operation_requests_are_refused_before_anything_runs(self):
        body = self.action()
        self.assertEqual(self.request("/api/v1/actions", token="test-session-key", origin=self.origin, method="POST", payload=body).code, 403)
        for status, change in (
            (409, {"confirm": False}), (409, {"confirm": "true"}), (400, {"params": {}}), (400, {"params": []}),
            (400, {"params": {"path": "--background"}}), (400, {"idempotency_key": "short"}),
            (404, {"id": "manager.guest.stop"}), (404, {"id": "manager.nope"}), (404, {"id": []}),
        ):
            self.assertEqual(self.post("/api/v1/actions", self.action(**change)).code, status, change)
        self.assertEqual(self.post("/api/v1/actions", {**body, "extra": 1}).code, 400)
        self.assertFalse(self.log.exists())
        self.server.action_runs["x"] = {"id": "x", "action": "manager.repair", "state": "RUNNING", "exclusive": True, "stoppable": False, "key": "other", "digest": ""}
        busy = self.post("/api/v1/actions", body)
        self.assertEqual((busy.code, json.loads(busy.read())["error"]), (409, "ACTION_IN_PROGRESS"))
        plan = self.make_plan("stop")
        busy = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "guest-while-busy-0001"})
        self.assertEqual((busy.code, json.loads(busy.read())["error"]), (409, "ACTION_IN_PROGRESS"))
        # A page that was reloaded finds it again, but may not cut it in half.
        self.assertEqual(json.loads(self.request("/api/v1/actions", token="test-session-key").read())["running"], [{"id": "x", "action": "manager.repair"}])

    def test_running_operation_can_be_stopped(self):
        slow = self.action(params={"path": "/sdcard/Slow"})
        run_id = json.loads(self.post("/api/v1/actions", slow).read())["run"]["id"]
        path = f"/api/v1/action-runs/{run_id}"
        self.assertEqual(self.request(path, token="test-session-key", method="DELETE").code, 403)
        stop = {"token": "test-session-key", "csrf": "test-session-key", "origin": self.origin, "method": "DELETE"}
        self.server.action_runs[run_id]["stoppable"] = False
        self.assertEqual(self.request(path, **stop).code, 409)
        self.server.action_runs[run_id]["stoppable"] = True
        self.assertEqual(self.request(path, **stop).status, 202)
        self.assertEqual(self.finish_run(run_id)["state"], "CANCELLED")
        self.assertEqual(self.request(path, **stop).code, 409)
        self.assertEqual(self.request("/api/v1/action-runs/00000000-0000-4000-8000-000000000009", **stop).code, 404)

    def test_guest_lifecycle_requires_loopback_bearer_origin_and_csrf(self):
        payload = {"operation": "stop", "guest": "debian"}
        self.assertEqual(self.request("/api/v1/guest-plans", method="POST", payload=payload).code, 403)
        self.assertEqual(self.post("/api/v1/guest-plans", payload, csrf="wrong").code, 403)
        self.assertEqual(self.post("/api/v1/guest-plans", payload, origin="https://attacker.example").code, 403)
        self.assertFalse(self.log.exists())

    def test_start_plan_delegates_stale_display_conflict_check_to_manager_cli(self):
        original = control.read_snapshot
        def occupied_target_snapshot():
            data = original()
            data["snapshot"]["displays"]["guests"][0]["target_conflict"] = True
            return data
        with patch.object(control, "read_snapshot", side_effect=occupied_target_snapshot):
            plan = self.make_plan("start")
        self.assertTrue(plan["plan"]["observed"]["target_conflict"])
        self.assertEqual(plan["status"], "confirmation-required")

    def test_guest_actions_fail_closed_when_display_migration_is_required(self):
        original = control.read_snapshot
        def migration_required_snapshot():
            data = original()
            data["snapshot"]["displays"]["guests"][0]["migration_required"] = True
            return data
        with patch.object(control, "read_snapshot", side_effect=migration_required_snapshot):
            response = self.post("/api/v1/guest-plans", {"operation": "stop", "guest": "debian"})
        self.assertEqual(response.code, 409)
        self.assertEqual(json.loads(response.read())["error"], "GUEST_ACTION_BLOCKED")
        commands = self.log.read_text().splitlines() if self.log.exists() else []
        self.assertFalse(any(row.startswith(("manager guest start ", "manager guest stop ")) for row in commands))

    def test_guest_plan_is_typed_and_confirmation_is_bound_to_exact_plan(self):
        self.assertEqual(self.post("/api/v1/guest-plans", {"operation": "start;rm", "guest": "debian"}).code, 400)
        self.assertEqual(self.post("/api/v1/guest-plans", {"operation": "stop", "guest": "../debian"}).code, 400)
        plan = self.make_plan("stop")
        self.assertEqual(plan["status"], "confirmation-required")
        self.assertEqual(plan["plan"]["operation"], "stop")
        self.assertEqual(plan["plan"]["guest"], "debian")
        self.assertRegex(plan["plan"]["plan_id"], r"^sha256:[a-f0-9]{64}$")
        self.assertNotIn("test-session-key", json.dumps(plan))
        wrong = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": "wrong", "idempotency_key": "test-stop-key-0001"})
        self.assertEqual(wrong.code, 409)
        commands = self.log.read_text().splitlines() if self.log.exists() else []
        self.assertFalse(any(row.startswith(("manager guest start ", "manager guest stop ")) for row in commands))

    def test_guest_action_is_journaled_idempotent_and_executes_only_typed_cli_argv(self):
        plan = self.make_plan("stop")
        body = {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "test-stop-key-0001"}
        response = self.post("/api/v1/guest-actions", body)
        self.assertEqual(response.status, 202)
        job = json.loads(response.read())["job"]
        self.assertEqual(job["kind"], "guest.stop")
        self.assertIn(job["state"], {"QUEUED", "RUNNING", "SUCCEEDED"})
        replay = self.post("/api/v1/guest-actions", body)
        self.assertEqual(replay.status, 200)
        self.assertEqual(json.loads(replay.read())["job"]["id"], job["id"])
        deadline = time.monotonic() + 3
        final = job
        while time.monotonic() < deadline:
            response = self.request(f"/api/v1/jobs/{job['id']}", token="test-session-key")
            self.assertEqual(response.status, 200)
            final = json.loads(response.read())["job"]
            if final["state"] in {"SUCCEEDED", "FAILED", "INTERRUPTED"}:
                break
            time.sleep(0.02)
        self.assertEqual(final["state"], "SUCCEEDED")
        self.assertFalse(final["cancelable"])
        commands = self.log.read_text().splitlines()
        self.assertEqual(sum(1 for row in commands if row.startswith("manager guest stop debian ")), 1)
        self.assertNotIn(";", commands[-1])
        executed = next(row for row in commands if row.startswith("manager guest stop debian "))
        self.assertIn("--idempotency-key test-stop-key-0001", executed)
        job_file = next((self.prefix / "var/lib/ternux/control/jobs").glob("*.json"))
        self.assertEqual(job_file.stat().st_mode & 0o777, 0o600)
        self.assertNotIn("test-session-key", job_file.read_text())

    def test_guest_restart_is_never_already_satisfied_and_executes_through_the_catalog(self):
        # Restart has no "nothing to do" state, unlike start/stop's idempotent
        # no-op cases -- the fake guest starts already running (per the
        # default guest-state fixture), and a restart plan for it must still
        # require a real action instead of short-circuiting as satisfied.
        plan = self.make_plan("restart")
        self.assertFalse(plan["plan"]["already_satisfied"])
        body = {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "test-restart-key-0001"}
        response = self.post("/api/v1/guest-actions", body)
        self.assertEqual(response.status, 202)
        job = json.loads(response.read())["job"]
        self.assertEqual(job["kind"], "guest.restart")
        deadline = time.monotonic() + 3
        final = job
        while time.monotonic() < deadline:
            response = self.request(f"/api/v1/jobs/{job['id']}", token="test-session-key")
            final = json.loads(response.read())["job"]
            if final["state"] in {"SUCCEEDED", "FAILED", "INTERRUPTED"}:
                break
            time.sleep(0.02)
        self.assertEqual(final["state"], "SUCCEEDED")
        commands = self.log.read_text().splitlines()
        executed = next(row for row in commands if row.startswith("manager guest restart debian "))
        self.assertIn("--idempotency-key test-restart-key-0001", executed)

    def test_guest_plan_rejects_an_operation_the_catalog_does_not_allow_for_this_client(self):
        original = control._read_manager_command
        def capabilities_without_control_center(cli, command):
            value = original(cli, command)
            if command == "capabilities":
                value = dict(value)
                value["operations"] = [
                    op if op.get("id") != "manager.guest.restart" else {**op, "clients": ["cli", "gtk"]}
                    for op in value["operations"]
                ]
            return value
        with patch.object(control, "_read_manager_command", side_effect=capabilities_without_control_center):
            response = self.post("/api/v1/guest-plans", {"operation": "restart", "guest": "debian"})
        self.assertEqual(response.code, 400)
        self.assertEqual(json.loads(response.read())["error"], "INVALID_PLAN_REQUEST")
        commands = self.log.read_text().splitlines() if self.log.exists() else []
        self.assertFalse(any(row.startswith("manager guest restart ") for row in commands))

    def test_confirmation_is_reserved_before_concurrent_action_validation(self):
        plan = self.make_plan("stop")
        body = {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "first-reservation-key-01"}
        entered, release = threading.Event(), threading.Event()
        original = control._plan_snapshot
        def delayed_snapshot(operation, guest):
            entered.set()
            if not release.wait(3):
                raise RuntimeError("test snapshot gate timed out")
            return original(operation, guest)
        responses = []
        with patch.object(control, "_plan_snapshot", side_effect=delayed_snapshot):
            first = threading.Thread(target=lambda: responses.append(self.post("/api/v1/guest-actions", body)))
            first.start()
            self.assertTrue(entered.wait(2), "first action did not reach state revalidation")
            duplicate = self.post("/api/v1/guest-actions", {**body, "idempotency_key": "second-reservation-key-02"})
            self.assertEqual(duplicate.code, 409)
            release.set()
            first.join(timeout=5)
        self.assertFalse(first.is_alive())
        self.assertEqual(len(responses), 1)
        self.assertEqual(responses[0].status, 202)

    def test_same_idempotency_key_with_different_plan_is_rejected(self):
        first = self.make_plan("stop")
        first_body = {"plan_id": first["plan"]["plan_id"], "confirmation": first["confirmation"], "idempotency_key": "shared-key-for-test-0001"}
        response = self.post("/api/v1/guest-actions", first_body)
        self.assertEqual(response.status, 202)
        response.read()
        second = self.make_plan("start")
        second_body = {"plan_id": second["plan"]["plan_id"], "confirmation": second["confirmation"], "idempotency_key": "shared-key-for-test-0001"}
        conflict = self.post("/api/v1/guest-actions", second_body)
        self.assertEqual(conflict.code, 409)
        self.assertEqual(json.loads(conflict.read())["error"], "IDEMPOTENCY_CONFLICT")
        self.assertEqual(sum(1 for row in self.log.read_text().splitlines() if row.startswith("manager guest stop debian ")), 1)
        self.assertNotIn("manager guest start debian", self.log.read_text())

    def test_stale_confirmation_is_rejected_after_guest_state_changes(self):
        plan = self.make_plan("stop")
        old_reader = control.read_snapshot
        def changed_snapshot():
            data = old_reader()
            data["snapshot"]["displays"]["guests"][0]["running"] = False
            return data
        with patch.object(control, "read_snapshot", side_effect=changed_snapshot):
            response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "stale-plan-key-00001"})
        self.assertEqual(response.code, 409)
        self.assertEqual(json.loads(response.read())["error"], "PLAN_STALE")
        self.assertFalse(self.log.read_text().splitlines()[-1].startswith("manager guest stop "))

    def test_command_success_without_observed_guest_state_is_not_reported_as_success(self):
        plan = self.make_plan("stop")
        with patch.object(control, "_guest_reached_desired_state", return_value=False):
            response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "verify-state-key-000001"})
            self.assertEqual(response.status, 202)
            job_id = json.loads(response.read())["job"]["id"]
            deadline = time.monotonic() + 3
            while time.monotonic() < deadline:
                final = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
                if final["state"] in {"SUCCEEDED", "FAILED", "INTERRUPTED"}:
                    break
                time.sleep(0.02)
        self.assertEqual(final["state"], "INTERRUPTED")
        self.assertEqual(final["error"]["code"], "STATE_NOT_CONFIRMED")

    def test_running_guest_action_can_be_cancelled_mid_flight(self):
        cli = self.prefix / "bin" / "ternux"
        state = self.prefix / "guest-state"
        cli.write_text(
            "#!/usr/bin/env python3\n"
            "import json, os, sys, time\n"
            f"log = {str(self.log)!r}\n"
            f"state = {str(state)!r}\n"
            "with open(log, 'a', encoding='utf-8') as stream: stream.write(' '.join(sys.argv[1:]) + ' started\\n')\n"
            "if len(sys.argv) > 4 and sys.argv[1] == 'manager' and sys.argv[2] == 'guest' and sys.argv[3] in {'start','stop'}:\n"
            "    time.sleep(5)\n"
            "    open(state,'w',encoding='utf-8').write(sys.argv[3])\n"
            "    with open(log, 'a', encoding='utf-8') as stream: stream.write(' '.join(sys.argv[1:]) + ' finished\\n')\n"
            "    print(json.dumps({'command':sys.argv[3],'status':'ok'})); sys.exit(0)\n"
            "command = sys.argv[2]\n"
            "rows = {\n"
            "'status': {'schema_version':'1.0.0','command':'manager.status','status':'available','guest_manager_available':True,'installed_guest_count':1,'running_desktops':['debian'],'timestamp':'2026-11-14T00:00:00Z'},\n"
            "'guests': {'schema_version':'1.0.0','command':'manager.guests','status':'ok','count':1,'guests':[{'name':'debian','state':'installed','desktop_profile':True,'display':1,'qualification':'device-qualified','running':False,'plan_id':'sha256:'+'a'*64}]},\n"
            "'displays': {'schema_version':'1.3.0','command':'manager.displays','status':'ok','native_display':0,'count':1,'migration_preview':{'status':'preview-only','executor_implemented':True,'ready_to_execute':False,'plan_id':'sha256:'+'0'*64},'guests':[{'name':'debian','current_display':1,'target_display':1,'registry_lifecycle':'READY','running':not os.path.exists(state) or open(state,encoding='utf-8').read() == 'start','target_conflict':False,'migration_required':False,'target_socket_present':False,'target_lock_present':False,'target_server_running':False,'migration_action':'keep','migration_blockers':[]}]},\n"
            "'capabilities': {'schema_version':'1.0.0','command':'manager.capabilities','status':'ok','count':7,'operations':[\n {'id':'manager.capabilities','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.displays','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.guests','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.status','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.guest.start','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n {'id':'manager.guest.stop','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n {'id':'manager.guest.restart','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']} ]},\n"
            "}\n"
            "print(json.dumps(rows[command]))\n"
        )
        cli.chmod(0o755)
        plan = self.make_plan("stop")
        response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "cancel-test-key-0001"})
        self.assertEqual(response.status, 202)
        job_id = json.loads(response.read())["job"]["id"]
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            running = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if running["state"] == "RUNNING" and job_id in self.server.job_processes:
                break
            time.sleep(0.02)
        self.assertEqual(running["state"], "RUNNING")
        self.assertTrue(running["cancelable"])
        cancel = self.request(f"/api/v1/jobs/{job_id}", token="test-session-key", csrf="test-session-key", origin=self.origin, method="DELETE")
        self.assertEqual(cancel.status, 202)
        deadline = time.monotonic() + 3
        final = running
        while time.monotonic() < deadline:
            final = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if final["state"] != "RUNNING":
                break
            time.sleep(0.02)
        self.assertEqual(final["state"], "CANCELLED")
        self.assertFalse(final["cancelable"])
        self.assertEqual(final["error"]["code"], "ACTION_CANCELLED")
        # The subprocess was actually signalled, not just marked cancelled
        # in the job record -- it never reached its own "finished" line.
        self.assertNotIn("finished", self.log.read_text())

    def test_cancelling_a_running_restart_cleans_up_like_a_cancelled_start(self):
        # _cancel_job() derived the operation it passes to the cleanup
        # helper with the same binary "start"-or-"stop" check
        # _run_guest_action's dispatch used to have -- for any other kind
        # (including the new guest.restart), it always said "stop", so the
        # cleanup helper's restart-aware branch was never reached. A
        # cancelled restart's detached desktop launcher (started by the
        # same tx start call restart's own start-half makes) could then
        # keep running after the job was marked cancelled.
        cli = self.prefix / "bin" / "ternux"
        state = self.prefix / "guest-state"
        cli.write_text(
            "#!/usr/bin/env python3\n"
            "import json, os, sys, time\n"
            f"log = {str(self.log)!r}\n"
            f"state = {str(state)!r}\n"
            "with open(log, 'a', encoding='utf-8') as stream: stream.write(' '.join(sys.argv[1:]) + ' started\\n')\n"
            "if len(sys.argv) > 4 and sys.argv[1] == 'manager' and sys.argv[2] == 'guest' and sys.argv[3] in {'start','stop','restart'}:\n"
            "    time.sleep(2)\n"
            "    open(state,'w',encoding='utf-8').write('start' if sys.argv[3] in ('start','restart') else 'stop')\n"
            "    with open(log, 'a', encoding='utf-8') as stream: stream.write(' '.join(sys.argv[1:]) + ' finished\\n')\n"
            "    print(json.dumps({'command':sys.argv[3],'status':'ok'})); sys.exit(0)\n"
            "command = sys.argv[2]\n"
            "rows = {\n"
            "'status': {'schema_version':'1.0.0','command':'manager.status','status':'available','guest_manager_available':True,'installed_guest_count':1,'running_desktops':['debian'],'timestamp':'2026-11-14T00:00:00Z'},\n"
            "'guests': {'schema_version':'1.0.0','command':'manager.guests','status':'ok','count':1,'guests':[{'name':'debian','state':'installed','desktop_profile':True,'display':1,'qualification':'device-qualified','running':False,'plan_id':'sha256:'+'a'*64}]},\n"
            "'displays': {'schema_version':'1.3.0','command':'manager.displays','status':'ok','native_display':0,'count':1,'migration_preview':{'status':'preview-only','executor_implemented':True,'ready_to_execute':False,'plan_id':'sha256:'+'0'*64},'guests':[{'name':'debian','current_display':1,'target_display':1,'registry_lifecycle':'READY','running':not os.path.exists(state) or open(state,encoding='utf-8').read() == 'start','target_conflict':False,'migration_required':False,'target_socket_present':False,'target_lock_present':False,'target_server_running':False,'migration_action':'keep','migration_blockers':[]}]},\n"
            "'capabilities': {'schema_version':'1.0.0','command':'manager.capabilities','status':'ok','count':7,'operations':[\n {'id':'manager.capabilities','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.displays','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.guests','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.status','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},\n {'id':'manager.guest.start','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n {'id':'manager.guest.stop','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']},\n {'id':'manager.guest.restart','access':'mutating','argument_count':2,'clients':['cli','gtk','control_center']} ]},\n"
            "}\n"
            "print(json.dumps(rows[command]))\n"
        )
        cli.chmod(0o755)
        plan = self.make_plan("restart")
        response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "cancel-restart-key-0001"})
        self.assertEqual(response.status, 202)
        job_id = json.loads(response.read())["job"]["id"]
        deadline = time.monotonic() + 3
        running = None
        while time.monotonic() < deadline:
            running = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if running["state"] == "RUNNING" and job_id in self.server.job_processes:
                break
            time.sleep(0.02)
        self.assertEqual(running["state"], "RUNNING")
        cancel = self.request(f"/api/v1/jobs/{job_id}", token="test-session-key", csrf="test-session-key", origin=self.origin, method="DELETE")
        self.assertEqual(cancel.status, 202)
        deadline = time.monotonic() + 3
        final = running
        while time.monotonic() < deadline:
            final = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if final["state"] != "RUNNING":
                break
            time.sleep(0.02)
        self.assertEqual(final["state"], "CANCELLED")
        # The cleanup stop call is a separate subprocess invocation that
        # runs to completion (unlike the terminated main one); give it
        # enough time to appear in the log.
        deadline = time.monotonic() + 5
        cleanup_ran = False
        while time.monotonic() < deadline:
            if any(row.startswith("manager guest stop debian ") for row in self.log.read_text().splitlines()):
                cleanup_ran = True
                break
            time.sleep(0.05)
        self.assertTrue(cleanup_ran, "a cancelled restart must run the same cleanup stop a cancelled start does")

    def test_cancel_requires_mutation_auth_and_rejects_terminal_jobs(self):
        plan = self.make_plan("stop")
        response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "cancel-auth-key-0001"})
        job_id = json.loads(response.read())["job"]["id"]
        unauthorized = self.request(f"/api/v1/jobs/{job_id}", token="test-session-key", method="DELETE")
        self.assertEqual(unauthorized.status, 403)
        deadline = time.monotonic() + 3
        final = None
        while time.monotonic() < deadline:
            final = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if final["state"] in {"SUCCEEDED", "FAILED", "INTERRUPTED"}:
                break
            time.sleep(0.02)
        self.assertEqual(final["state"], "SUCCEEDED")
        already_terminal = self.request(f"/api/v1/jobs/{job_id}", token="test-session-key", csrf="test-session-key", origin=self.origin, method="DELETE")
        self.assertEqual(already_terminal.status, 409)
        self.assertEqual(json.loads(already_terminal.read())["error"], "JOB_NOT_CANCELABLE")

    def test_old_terminal_jobs_are_pruned_but_active_jobs_are_retained(self):
        jobs = control._control_jobs_dir(create=True)
        old_id = "00000000-0000-4000-8000-000000000002"
        active_id = "00000000-0000-4000-8000-000000000003"
        control._write_job(jobs, {"id": old_id, "kind": "guest.stop", "guest": "debian", "state": "SUCCEEDED", "phase": "complete", "created_at": 1, "updated_at": 1, "cancelable": False})
        control._write_job(jobs, {"id": active_id, "kind": "guest.start", "guest": "ubuntu", "state": "RUNNING", "phase": "starting", "created_at": 1, "updated_at": 1, "cancelable": False})
        control._prune_expired_jobs(jobs)
        self.assertFalse((jobs / f"{old_id}.json").exists())
        self.assertTrue((jobs / f"{active_id}.json").exists())

    def test_interrupted_durable_job_is_marked_for_reconciliation_on_restart(self):
        jobs = control._control_jobs_dir(create=True)
        job_id = "00000000-0000-4000-8000-000000000001"
        control._write_job(jobs, {"id": job_id, "kind": "guest.start", "guest": "debian", "state": "RUNNING", "phase": "starting", "created_at": 1, "updated_at": 1, "cancelable": False})
        control._recover_interrupted_jobs(jobs)
        job = control._read_job(jobs / f"{job_id}.json")
        self.assertEqual(job["state"], "INTERRUPTED")
        self.assertEqual(job["phase"], "reconcile-required")
        self.assertEqual(job["error"]["code"], "SERVICE_INTERRUPTED")

    def test_cli_job_status_agrees_with_control_centers_own_durable_job_record(self):
        # This is the actual proof that "durable shared jobs" is no longer a
        # Control-Center-process-private concept: a second surface (the real
        # CLI, via lib/manager.sh's new manager.job.status operation) reads
        # the exact same on-disk job record Control Center's own HTTP API
        # reports, through the same _public_job() projection.
        plan = self.make_plan("stop")
        response = self.post("/api/v1/guest-actions", {"plan_id": plan["plan"]["plan_id"], "confirmation": plan["confirmation"], "idempotency_key": "job-status-cli-key-0001"})
        self.assertEqual(response.status, 202)
        job_id = json.loads(response.read())["job"]["id"]
        deadline = time.monotonic() + 5
        http_job = None
        while time.monotonic() < deadline:
            http_job = json.loads(self.request(f"/api/v1/jobs/{job_id}", token="test-session-key").read())["job"]
            if http_job["state"] not in ("QUEUED", "RUNNING"):
                break
            time.sleep(0.02)
        self.assertNotIn(http_job["state"], ("QUEUED", "RUNNING"), "job did not reach a terminal state in time")
        completed = subprocess.run(
            ["bash", str(ROOT / "bin/ternux"), "manager", "job", "status", job_id],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5,
            env={**os.environ, "PREFIX": str(self.prefix), "TERNUX_LIB_DIR": str(ROOT / "lib"), "TERNUX_JSON": "1"},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        cli_result = json.loads(completed.stdout)["result"]
        self.assertTrue(cli_result["found"])
        self.assertEqual(cli_result["job"], http_job)

    def test_cli_job_status_reports_not_found_for_a_corrupted_job_record(self):
        # _read_job raises json.JSONDecodeError (a ValueError) for invalid
        # JSON; the CLI lookup must catch that the same way the HTTP lookup
        # already does (line ~739), not let it propagate as a traceback.
        jobs = control._control_jobs_dir(create=True)
        job_id = "00000000-0000-4000-8000-000000000002"
        (jobs / f"{job_id}.json").write_text("not valid json", encoding="utf-8")
        self.assertEqual(control._cli_job_status(job_id), {"found": False})
        completed = subprocess.run(
            ["bash", str(ROOT / "bin/ternux"), "manager", "job", "status", job_id],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5,
            env={**os.environ, "PREFIX": str(self.prefix), "TERNUX_LIB_DIR": str(ROOT / "lib"), "TERNUX_JSON": "1"},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertFalse(json.loads(completed.stdout)["result"]["found"])

    def test_cli_job_status_reports_not_found_for_an_unknown_job(self):
        completed = subprocess.run(
            ["bash", str(ROOT / "bin/ternux"), "manager", "job", "status", "11111111-1111-1111-1111-111111111111"],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5,
            env={**os.environ, "PREFIX": str(self.prefix), "TERNUX_LIB_DIR": str(ROOT / "lib"), "TERNUX_JSON": "1"},
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertFalse(json.loads(completed.stdout)["result"]["found"])

    def test_cli_job_status_rejects_a_malformed_job_id_before_touching_the_store(self):
        jobs_dir = self.prefix / "var/lib/ternux/control/jobs"
        before = set(jobs_dir.glob("*.json")) if jobs_dir.exists() else set()
        completed = subprocess.run(
            ["bash", str(ROOT / "bin/ternux"), "manager", "job", "status", "not-a-uuid"],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=5,
            env={**os.environ, "PREFIX": str(self.prefix), "TERNUX_LIB_DIR": str(ROOT / "lib"), "TERNUX_JSON": "1"},
        )
        self.assertNotEqual(completed.returncode, 0)
        self.assertEqual(json.loads(completed.stdout)["code"], "INVALID_ARGUMENTS")
        after = set(jobs_dir.glob("*.json")) if jobs_dir.exists() else set()
        self.assertEqual(before, after)

    def test_cli_job_create_and_set_state_roundtrip_through_cli_job_status(self):
        created = control._cli_job_create("guest.start", "debian")
        job_id = created["id"]
        status = control._cli_job_status(job_id)
        self.assertTrue(status["found"])
        self.assertEqual(status["job"]["state"], "QUEUED")
        self.assertEqual(status["job"]["phase"], "queued")
        self.assertEqual(status["job"]["kind"], "guest.start")
        self.assertEqual(status["job"]["guest"], "debian")

        self.assertEqual(control._cli_job_set_state(job_id, "RUNNING", "starting"), {"found": True})
        self.assertEqual(control._cli_job_status(job_id)["job"]["state"], "RUNNING")

        self.assertEqual(
            control._cli_job_set_state(job_id, "FAILED", "error", {"code": "X", "message": "boom"}),
            {"found": True},
        )
        failed = control._cli_job_status(job_id)["job"]
        self.assertEqual(failed["state"], "FAILED")
        self.assertEqual(failed["error"], {"code": "X", "message": "boom"})

    def test_cli_job_set_state_reports_not_found_for_an_unknown_job(self):
        self.assertEqual(
            control._cli_job_set_state("11111111-1111-1111-1111-111111111111", "RUNNING", "starting"),
            {"found": False},
        )

    def test_cli_job_create_rejects_an_unsupported_kind_or_guest_name(self):
        with self.assertRaises(ValueError):
            control._cli_job_create("guest.frobnicate", "debian")
        with self.assertRaises(ValueError):
            control._cli_job_create("guest.start", "Not-A-Valid-Name")

    def test_manager_errors_are_preserved_as_status_instead_of_becoming_empty_guest_list(self):
        cli = self.prefix / "bin/ternux"
        cli.write_text(
            "#!/usr/bin/env python3\nimport json,sys\n"
            "command=sys.argv[2]\n"
            "if command == 'capabilities':\n"
            " payload={'schema_version':'1.0.0','command':'manager.capabilities','status':'ok','count':4,'operations':[{'id':'manager.capabilities','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},{'id':'manager.displays','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},{'id':'manager.guests','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']},{'id':'manager.status','access':'read-only','argument_count':0,'clients':['cli','control_center_snapshot']}] }\n"
            "else:\n"
            " payload={'schema_version':'1.0.0','command':'manager.'+command,'status':'error','code':'GUEST_MANAGER_UNAVAILABLE','message':'proot-distro is not installed.'}\n"
            "print(json.dumps(payload))\n"
            "sys.exit(0 if command == 'capabilities' else 1)\n"
        )
        cli.chmod(0o755)
        response = self.request("/api/v1/snapshot", token="test-session-key")
        self.assertEqual(response.status, 200)
        payload = json.loads(response.read())
        guests = payload["snapshot"]["guests"]
        self.assertEqual(guests["status"], "error")
        self.assertEqual(guests["code"], "GUEST_MANAGER_UNAVAILABLE")


if __name__ == "__main__":
    unittest.main(verbosity=2)
