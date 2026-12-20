---
title: "Ternux service architecture (current)"
description: "The three management surfaces -- managerd.py, the browser Control Center, and the native GTK Manager -- their lifecycles, trust boundaries, and how they relate (not one combined backend)."
lang: "en"
alt_url: "/bn/docs/project/SERVICE-ARCHITECTURE.html"
---

## Ternux service architecture (current)

An earlier SKB knowledge-base audit (KR-2026-12-10-001) found these three
surfaces described loosely enough to be mistaken for two independent
product engines, or for `managerd.py` being the thing the GUI/browser
surfaces are *built on*. This document exists to state the actual current
relationship precisely, from source.

## The three surfaces are not layered on top of each other

```
tx CLI (bin/ternux)  ←── always works, calls the manager core directly
  │
  ├── tx gui         native GTK3 window, calls the CLI via subprocess
  ├── tx control      loopback browser app, calls the CLI via subprocess
  └── tx manager start   supervises managerd.py (a separate optional daemon)
```

**None of the three requires another to be running.** In particular,
`tx gui` and `tx control` do **not** talk to `managerd.py`'s socket at
all — both call the CLI core directly, exactly as a human typing commands
would. `managerd.py`'s own socket protocol is intentionally narrower
(read-only: status, guests, displays, capabilities) than what the GUI and
browser surfaces expose, because it's designed for scripts/automation to
poll, not as the GUI/browser surfaces' transport.

## `managerd.py` — the optional status daemon

- Started only by explicit `tx manager start` (never implicitly).
- Supervised by a generated bash wrapper using the same
  `setsid`+identity-file pattern `lib/desktop.sh` uses for guest desktops —
  not a bespoke mechanism. Crash-restart is rate-limited (bounded restarts
  per rolling window) so a persistently-crashing daemon doesn't loop
  forever.
- `tx manager boot enable` wires it into Termux:Boot (if that separate app
  is installed; a safe no-op otherwise) by writing a boot script that calls
  `tx manager start` after reboot.
- Protocol: one newline-terminated JSON request per connection, bounded
  request/response size, Linux peer-credential check on the Unix socket,
  exactly four read-only operations. Socket directory `0700`, socket and
  startup lock `0600`.
- `tx manager stop`/`restart` kill both the supervisor and the daemon and
  remove the socket — this was found, during this feature's own
  development, to have a real race (`stop` polling only the supervisor's
  liveness instead of the socket file, returning before the daemon's
  ~0.5s graceful-shutdown handler had actually finished) and fixed; the
  regression test for it lives in `tests/manager_supervisor.py`.

## `tx control` — the loopback browser Control Center

- `lib/control_center.py`, a dependency-light `http.server`-based app.
  Binds **`127.0.0.1` only**, a random port, for as long as the user keeps
  the dashboard open (not a persistent background service).
- Session key: a one-hour in-memory bearer token, sent to the page only in
  the URL fragment (never in a request path, header, or referrer — a
  fragment is never sent to the server by the browser), and the client
  immediately strips it from the visible URL and keeps it only in that
  tab's session storage.
- Every lifecycle-mutating (`POST`) route additionally requires: the
  bearer token, an exact-match local `Origin` header, a custom
  `X-Ternux-CSRF` header, typed (not free-text) inputs, a state-bound
  action plan, and a one-use confirmation token — the same discipline the
  CLI's own mutating `manager.*` operations follow (see
  [SECURITY-MODEL.md](SECURITY-MODEL.md)), not a separate weaker one.
- Durable job tracking: `do_DELETE` on `/api/v1/jobs/{id}` cancels a
  queued or running job; a job interrupted by the service itself exiting
  mid-action is marked `INTERRUPTED` for reconciliation rather than left
  ambiguous; terminal jobs are pruned after 30 days, active jobs are
  retained indefinitely.
- A private, nonblocking host lock allows only one dashboard instance, so a
  second `tx control` invocation's startup recovery can't mark a *different*
  live instance's jobs as interrupted.
- The CLI adapter here is intentionally narrow: fixed `start|stop GUEST`
  arguments only — no shell text, no install/uninstall, no generic OCI
  guest names, no arbitrary paths or environment overrides accepted from
  the browser request.

## `tx gui` — the native GTK3 Manager

- Runs in-process on the native Termux workspace (`:0`); see
  [NATIVE-ANDROID-ARCHITECTURE.md](NATIVE-ANDROID-ARCHITECTURE.md) for the
  display/windowing side of this.
- No network listener at all, and so no CSRF/bearer-token concern the way
  the browser Control Center has — the trust boundary is simply "whoever
  can already run commands in this Termux session," identical to any other
  desktop app on the same host. This is a deliberately *different* (not
  weaker) trust model from `tx control`'s, because the attack surface is
  different: there's no network listener to protect against in the first
  place.
- Has its own single-instance pidfile guard layered on top (the underlying
  GTK app has none); see Component Architecture.

## Current boundary and future consolidation

The three surfaces still independently wrap the same CLI core instead
of sharing one typed operation/capability contract and consistent
plan/job/audit semantics. The owner has approved MANAGER-013 for v3.1.0;
the design is recorded in [MANAGER-API-DESIGN.md](MANAGER-API-DESIGN.md),
the catalog-driven client-surface slice (PR #435) and the CLI registry/dispatcher slice (PR #436) are implemented. Shared mutation plans, confirmation and job semantics are **not implemented** yet.

The target is one shared contract used by CLI, browser Control Center, GTK
Manager and Native Android Workstation. The optional managerd.py Unix-socket
service remains a narrow read-only transport in the first implementation
slice, not the transport for either GUI. Any consolidation must preserve each
surface's distinct trust boundary and pass independent regression tests.
