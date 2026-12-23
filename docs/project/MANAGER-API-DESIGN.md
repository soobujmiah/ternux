---
title: "Unified Ternux Management API design"
description: "Owner-approved typed operation contract for CLI, browser, GTK and Native Android management surfaces."
lang: "en"
---

## Unified Ternux Management API design

**Status: OWNER-APPROVED FOR v3.1.0 — implementation in progress; the catalog (PR #435) and dispatcher (PR #436) slices are partial.**
**Requirement:** MANAGER-013.

## 1. Current implementation boundary

The manager is one registry with several clients:

- lib/manager.sh owns the operation registry, the dispatcher, client
  authorization and the JSON replies.
- lib/manager_actions.py describes those operations for people (group, label,
  fields, choices, risk) and builds their CLI arguments. lib/ternux-gui.py,
  lib/ternux-tui.py and lib/control_center.py all use it.
- lib/control_center.py adds the loopback HTTP checks, and keeps its own plan
  and durable job for guest start, stop and restart.
- lib/managerd.py exposes a separate, deliberately narrow read-only Unix
  socket protocol for status, guests, displays and capabilities. It checks
  SO_PEERCRED and does not serve the GUI or browser.

What the target below still asks for: a plan and expiry for every mutation
(today: guest lifecycle, migration, backup restore and script approval), durable
jobs beyond guest operations, and the Native Android adapter. Running operations
can be cancelled: background jobs and scheduled runs durably, others while the
client that started them is open.
The existing socket must not be widened or repurposed as the GUI transport
without a separate reviewed decision.

## 2. Owner decision and goal

The owner approved MANAGER-013 for v3.1.0 and subsequently included the
broader Native Android Workstation initiative (PR #400) in the same release.
The goal is one versioned, typed operation contract and shared core policy
for all management surfaces, while preserving the distinct transport and
trust boundaries of each client.

The contract is the shared source of truth for:

- Operation identity and schema version.
- Argument validation and capability availability.
- Read-only versus mutating access.
- Preconditions, impact preview and immutable plan identity.
- Authorization and confirmation requirements.
- Idempotency and durable job lifecycle.
- Stable error codes and safe messages.
- Audit events and recovery behavior.

## 3. Contract model

Each operation descriptor contains:

- Stable operation ID (for example manager.guests or manager.backup.create).
- Contract and payload schema versions.
- Typed argument schema with strict unknown-field rejection.
- Access class: read-only or mutating.
- Required capabilities and provider availability.
- Side-effect declaration, target resources and preconditions.
- Whether a plan, confirmation, idempotency key and durable job are required.
- Cancellation and recovery support.
- Stable error codes and user-safe descriptions.

Capability listings are generated from the same registered descriptors used
by dispatch. A client must not maintain its own independent allowlist. An
unavailable provider is reported as unavailable with a reason; it must not
be advertised as executable.

## 4. Request and response envelope

The new core contract uses a versioned JSON envelope. The first implementation
must preserve the existing managerd read-only v1 socket envelope and current
CLI JSON schemas through adapters; incompatible changes require a new major
version rather than silently changing existing clients.

A normalized request contains:

- schema_version
- request_id (UUIDv4)
- operation (registered operation ID)
- arguments (strict operation-specific object)
- optional plan_id, confirmation and idempotency_key for mutations

A normalized response contains the same request_id, status, and exactly one
of result or a stable error object. Long-running operations return a durable
job ID and bounded job state rather than blocking a UI or transport.

Duplicate JSON keys, unknown envelope fields, unknown operations, invalid
types, oversized payloads, stale plans and unauthorized mutations fail
closed. No operation accepts arbitrary shell text, arbitrary argv, caller
controlled environment maps or unrestricted filesystem paths.

## 5. Mutation protocol

Every mutation uses one shared sequence:

1. Validate operation, arguments, capability and caller authorization.
2. Resolve opaque resource IDs to canonical Ternux-owned targets.
3. Check expected state and preconditions.
4. Produce an immutable impact plan and deterministic plan ID.
5. Require confirmation bound to that exact plan and a short expiry.
6. Require an idempotency key scoped to the authorized client and operation.
7. Journal the operation before side effects.
8. Execute through the registered provider, with bounded progress and
   cancellation where supported.
9. Record terminal state, safe result, audit event and recovery metadata.

Replaying the same idempotency key and canonical request returns the existing
job/result. Reusing the key with a different request returns
IDEMPOTENCY_CONFLICT. Stale state invalidates the plan. Recovery never
silently replays destructive work.

## 6. Client and transport adapters

| Surface | Required relationship to the shared contract |
|---|---|
| CLI | Human-readable commands are wrappers around the same typed operation registry and dispatcher. CLI remains usable when every GUI/service is stopped. |
| Browser Control Center | Loopback HTTP adapter validates session, exact Origin, CSRF, request bounds and typed plans, then calls the same core contract. It does not construct shell strings or maintain a second operation catalog. |
| Native GTK Manager | Calls the same operation contract and renders shared capabilities, plans, jobs and errors. It owns presentation only, not a second mutation implementation. |
| Native Android Workstation | Uses the same contract through a reviewed local adapter; the app is not a new independent manager engine. |
| managerd.py | Remains an optional, explicitly started, read-only Unix-socket transport in the first v3.1.0 slice. It delegates to the shared dispatcher for its allowed read-only subset. Its peer-credential and private-socket protections remain intact. |

A future LAN/remote adapter is separately governed by
[REMOTE-ADMIN-DESIGN.md](REMOTE-ADMIN-DESIGN.md). The shared API itself does
not authorize network exposure.

## 7. Implementation sequence

1. Inventory every existing CLI operation, argument shape, output schema,
   side effect, confirmation rule and test. Preserve the current behavior.
2. Extract a single typed operation registry and dispatcher from the current
   manager implementation. Keep the existing manager CLI commands as
   compatibility wrappers.
3. Make capability output derive from the registry; remove duplicated
   capability lists only after parity tests pass.
4. Adapt Control Center snapshots, guest lifecycle plans and durable jobs to
   the same contract without changing its loopback-only boundary.
5. Adapt GTK Manager to the same contract; complete guest install/uninstall
   wizard and diagnostics UI as part of GUI-002.
6. Keep managerd's read-only transport narrow while routing its four
   operations through the same core.
7. Add the Native Android adapter after the core contract and security model
   are stable.

Each slice must be independently reviewable and retain existing CLI access.

## 8. Required tests

- Every registered operation has one descriptor, one handler and one schema;
  no handler is reachable unless registered.
- CLI help, capability output, browser routes, GTK actions and Native Android
  actions agree on IDs, arguments and access classes.
- Valid/invalid schema, duplicate keys, unknown fields, oversized input and
  unsupported versions fail deterministically.
- Mutating operations reject missing/stale confirmation, wrong plan,
  idempotency conflict and unauthorized caller.
- Plan IDs change when relevant state changes and remain stable for unchanged
  canonical inputs.
- Interrupted operations recover to an honest state; destructive work is not
  automatically replayed.
- managerd retains the existing four-operation read-only contract and peer
  credential checks.
- Browser Origin/CSRF/session protections and GTK/CLI parity remain intact.
- No arbitrary command, environment, filesystem path or credential can be
  smuggled through a typed argument.
- All existing manager, Control Center and GTK regression tests pass.

The registry and dispatcher are implemented, and the CLI, GTK, terminal and
browser clients use them. MANAGER-013 stays IN_PROGRESS for the gaps listed in
section 1; the Native Android adapter is deferred.
