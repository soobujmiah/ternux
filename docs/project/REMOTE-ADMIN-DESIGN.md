---
title: "LAN and remote administration design"
description: "Opt-in, authenticated and auditable remote management for Ternux v3.1.0."
lang: "en"
---

## LAN and remote administration design

**Status: DESIGN BASELINE — implementation not started.**  
**Requirement:** REMOTE-001, v3.1.0.

## 1. Current boundary

The current browser Control Center binds to 127.0.0.1 only. Managed SSH
startup also forces ListenAddress=127.0.0.1. The optional managerd service
uses a private Unix-domain socket and is read-only. None of these facts
authorizes a LAN listener or a public endpoint.

## 2. Default and exposure policy

- Keep every managed network service loopback-only by default.
- LAN access requires an explicit enable action and an exact interface/bind
  address preview. Never silently widen a listener to 0.0.0.0 or ::.
- Public inbound access is not a default product mode. The recommended
  remote path is a user-managed VPN/private overlay or an explicitly
  configured authenticated tunnel. Router port-forwarding is not created
  automatically.
- Enabling a listener must show the protocol, interface, port, firewall
  implications, reachable network scope and disable/revoke command.
- Service startup at boot is a separate explicit decision from enabling
  network access.

## 3. Transport identity and pairing

The preferred API transport is HTTPS. Each installation has a managed
server identity. First-time pairing must verify the server certificate
fingerprint through an out-of-band local confirmation; do not silently trust
an arbitrary certificate on first contact. The client pins the paired
identity and rejects unexpected certificate changes.

If a future reverse proxy terminates TLS, the proxy becomes part of the trust
boundary and must authenticate the upstream hop; a plain HTTP listener must
not be exposed to the LAN. Do not rely on a browser warning as a security
control.

## 4. Authentication and authorization

- Pairing creates a high-entropy client credential; store only a protected
  verifier where feasible, and never print, log, or place credentials in a
  URL.
- Support explicit client naming, last-used metadata, expiry, rotation and
  immediate revocation.
- Sessions are short-lived and scoped. Read-only operations are the default;
  mutations require a separate authorization scope.
- Browser clients retain exact Origin validation and CSRF protection.
  Non-browser clients use authenticated API requests with replay-resistant
  request IDs/idempotency keys.
- Rate-limit authentication and mutation attempts. Use bounded request sizes
  and fail closed on malformed credentials, schemas or authorization state.
- A lost phone or leaked client token must be revocable from the local host
  without requiring the remote client.

## 5. Typed operations only

All remote operations use the MANAGER-013 typed contract. Remote clients
cannot submit shell text, arbitrary argv, caller-controlled environment
maps, unrestricted filesystem paths, or direct crontab text.

Every mutation follows the same sequence:

1. Validate typed input and authorization.
2. Build an immutable plan with exact targets and preconditions.
3. Return a plan ID and human-readable impact preview.
4. Require a confirmation bound to that exact plan and a fresh idempotency
   key.
5. Journal the operation before side effects.
6. Expose a durable job ID, bounded status and audit result.
7. Reconcile interrupted jobs without silently replaying destructive work.

The remote API must not be a backdoor around CLI confirmation, GUI policy,
scheduler permissions or backup/restore ownership rules.

## 6. Network controls and observability

- Enumerate available interfaces and addresses without assuming Wi-Fi,
  Ethernet, IPv4 or IPv6 is present.
- Bind only to the explicitly selected interface/address; verify the actual
  listener after startup and report mismatch as failure.
- Provide exposure diagnostics, listener status, client inventory and a
  one-action disable/revoke path.
- Record security-relevant events (pair, authenticate, reject, authorize,
  mutate, revoke, listener enable/disable) without recording passwords,
  tokens, private keys or sensitive request bodies.
- Apply request, response, log and job-output size limits.
- Do not claim internet reachability from a successful LAN bind. NAT,
  carrier-grade NAT, Android background limits and firewall policy remain
  separate constraints.

## 7. Android and lifecycle constraints

Network administration is a managed service, not a side effect of opening
the GUI. The service must have an explicit lifecycle, bounded foreground
execution where Android requires it, a clear status source and a safe stop
path. Termux:Boot integration is opt-in and does not imply public exposure.
Force Stop, Doze, OEM process killing and network changes must produce honest
degraded/offline states, not stale claims of availability.

## 8. Required tests and release evidence

- Default loopback bind and negative tests for accidental wildcard binds.
- Explicit LAN enable/disable with IPv4/IPv6 interface selection and actual
  socket inspection on the reference device.
- TLS certificate pairing, pin verification, changed-certificate rejection
  and rotation/revocation.
- Authentication expiry, invalid token, replay, brute-force/rate-limit and
  unauthorized-operation tests.
- Browser Origin/CSRF, request-size, duplicate-key and malformed-schema tests.
- Typed plan confirmation, idempotency conflict, interruption recovery and
  audit redaction tests.
- Listener restart, boot opt-in, network switch, Doze/Force Stop and safe
  disable tests.
- No public internet reachability claim without a separate end-to-end test.

REMOTE-001 remains NOT_STARTED until the full security test matrix and
reference-device network/lifecycle evidence pass. Loopback-only behavior
must remain available and unchanged throughout rollout.
