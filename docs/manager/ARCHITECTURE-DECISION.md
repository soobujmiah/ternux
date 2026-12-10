# Management architecture decision

**Decision:** Adopt the existing Ternux manager boundary as the incremental foundation; evolve it into one versioned local API and one authoritative operation registry. Do not perform a wholesale Python rewrite or duplicate business logic in interfaces.

[বাংলা সংস্করণ](../../bn/docs/manager/ARCHITECTURE-DECISION.md) · Baseline: [engineering inventory](ENGINEERING-BASELINE.md) · Progress: [phase tracker](PHASE-TRACKER.md)

## Context

At baseline commit `b4f2fd0`, `lib/manager.sh` contains established guest/display/status management behavior and user-facing CLI compatibility. `lib/managerd.py` provides a bounded, local Unix-socket transport and delegates a small allowlisted set of read-only operations back to the CLI. `lib/control_center.py` and `lib/ternux-gui.py` are separate presentation adapters with existing functionality and security/test investments. There is no evidence yet that all interfaces consume a complete common API.

A Python Unix-domain-socket service is suitable for the local Termux control plane, but turning it into a second operation implementation would worsen duplication. Keep the existing Shell contract until each operation can be safely moved or wrapped with a tested compatibility path.

## Decision and contract direction

1. **One operation model:** every operation has a stable namespaced identifier, typed arguments, capability requirements, mutation/destructiveness classification, authorization policy, bounded execution, structured result/error and audit event. The registry is authoritative; a UI must not reimplement semantics.
2. **One transport:** versioned JSON over a permission-restricted Unix domain socket remains the primary local IPC candidate. Continue to reject unknown fields/operations, duplicate JSON keys, oversized or unbounded requests, unsupported schema versions and untrusted peer UIDs. Health/version/capability discovery must be available without running arbitrary shell commands.
3. **One executor:** `managerd.py` dispatches registered operations, rather than being a menu of subprocess passthroughs. During migration, existing CLI functions may be invoked through narrow adapters. New operations are implemented once, then exposed through `tx`, TUI, GTK and web clients.
4. **Compatibility:** preserve `ternux`, `tx`, `tx gui`, `tx control`, and existing manager commands. Standalone command behavior must remain available if the background service is absent, with explicit capability/availability reporting rather than silently divergent behavior.
5. **Jobs:** long operations return a job identifier and state (`queued`, `running`, `succeeded`, `failed`, `cancelled`), with bounded logs, cancellation where safe, process ownership and restart/recovery semantics. Do not imply that cancellation rolls back unless the operation implements rollback.
6. **Authorization and confirmation:** caller identity and socket permissions are necessary but not sufficient. Mutating and destructive actions require operation-specific authorization, validated parameters, preview/confirmation where risk requires it, and safe audit logging that excludes secrets.
7. **Interfaces:** CLI remains scriptable; TUI is a future client; GTK and Web are adapters over the same API. Browser security controls (loopback binding, same-origin, CSRF, bearer session, one-use action confirmation) remain mandatory at the web boundary.
8. **Lifecycle:** service startup/shutdown, single-instance lock, stale socket recovery, graceful termination and Termux:Boot integration are explicit capabilities. The API service should not be made always-on unless user configuration requests it and Android lifecycle constraints are documented.

## Consequences

- The API boundary can be tested independently of Android services using fixtures; device-specific capability results remain `EXPERIMENTAL` until owner-operated verification.
- `manager.sh` is retained as a compatibility and operation implementation boundary during migration. It may be reduced only after operation parity and regression tests demonstrate that no supported scripts depend on it.
- `control_center.py` and GTK are not allowed to become independent management engines. Welcome Center remains onboarding and health-guidance presentation.
- Shell-native operations need structured argument construction and must not use interpolated commands. Python subprocess calls must use argument arrays, strict executable paths and bounded execution.
- The architectural objective is not considered achieved until all supported interfaces use the common contract for their management actions and capability-unavailable states are explicit.

## Alternatives rejected

- **Single giant Manager source file:** increases coupling, review risk and interface-specific branching.
- **Immediate rewrite of all Shell operations in Python:** creates migration risk without evidence of benefit and threatens backward compatibility.
- **Each UI calls shell independently:** duplicates action dispatch, error interpretation, authorization and job semantics.
- **Keep daemon read-only indefinitely:** leaves the central service unable to own jobs or mutation and cannot satisfy the unified-system objective.

## Acceptance criteria

- Contract schema/version and compatibility behavior are documented and tested.
- An authoritative operation/capability registry is consumed by every interface.
- Shared tests prove equivalent operation identifiers, capability states and errors across CLI, TUI, GTK and Web clients.
- No interface duplicates operation business logic.
- Security tests cover socket ownership/permissions, peer identity, malformed requests, authorization, concurrent operations, cancellation and non-disclosure.
- Android lifecycle and companion integrations have separately recorded physical-device evidence.

## Revisit conditions

Re-evaluate transport only if Android/Termux behavior disproves Unix-socket reliability, API versioning becomes incompatible with the CLI, or measured maintenance cost justifies another transport. Revisit Shell ownership operation-by-operation, not by blanket rewrite.
