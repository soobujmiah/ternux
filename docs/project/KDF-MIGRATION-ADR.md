---
title: "Startup-password KDF migration decision"
description: "Design constraints and proposed Argon2id migration for Ternux v3.1.0."
lang: "en"
---

## Startup-password KDF migration

**Status: DESIGN BASELINE — implementation not started.**
**Requirement:** SECURITY-006, v3.1.0.

## 1. Current state

The current startup verifier stores a 32-character hexadecimal salt and a
64-character SHA-256 digest in `~/.config/ternux/startup-password`.
`lib/password.sh` creates the record; `lib/auth.sh` verifies it; generated
Bash, Zsh and Alpine shell hooks repeat the verification inside PRoot guests.
The record is selectively bind-mounted into managed guest sessions.

This is a salted one-round digest, not a password KDF. It is not an OS
security boundary and must not be described as one.

## 2. KDF selection

**Selected implementation target: Argon2id v=19 using the upstream `argon2`
command-line utility.**

Reasons:

- Argon2id is a memory-hard password-hashing function designed for password
  storage. The upstream CLI reads the password from standard input, supports
  Argon2id, and can emit the standard encoded PHC string with `-e` and explicit
  version 13. The CLI does not provide a PHC verify subcommand; verification
  recomputes the fixed Argon2id result from the stored salt and compares the
  complete encoded result. A fixed-length comparison loop is required, but a
  shell implementation is not a formal constant-time primitive. This startup
  gate is convenience authentication, not a security boundary. If a stronger
  timing guarantee is required, use a separately reviewed libargon2 verify API
  helper rather than claiming the CLI itself provides constant-time verification.
- Termux Packages publishes an `argon2` package built from the upstream
  reference implementation. The same upstream CLI is packaged by common Linux
  distributions; each supported guest profile must still verify package
  availability and exact CLI behavior during implementation.
- Passwords remain on stdin rather than in command-line arguments or logs.
- The encoded PHC record carries algorithm/version, cost parameters, salt and
  derived hash, avoiding a custom cryptographic serialization format. Generate
  the 16-byte random salt as 32 lowercase hexadecimal ASCII characters; the
  PHC base64 salt field then decodes to that fixed 32-character salt argument.
  This avoids placing binary salt bytes in argv.

References:
- [Argon2 reference implementation and CLI](https://github.com/P-H-C/phc-winner-argon2)
- [Termux argon2 package recipe](https://github.com/termux/termux-packages/tree/master/packages/argon2)

### Initial cost candidate — not yet device-qualified

| Parameter | Candidate | Reason |
|---|---:|---|
| Variant | Argon2id | Balanced side-channel and GPU/ASIC resistance |
| Version | 19 (0x13) | Current PHC Argon2 version |
| Memory | 32 MiB (`-m 15`) | Memory cost suitable for a mobile interactive gate |
| Iterations | 3 (`-t 3`) | Initial time-cost candidate |
| Parallelism | 1 (`-p 1`) | Predictable CPU and memory use on mobile |
| Output | 32 bytes (`-l 32`) | Standard output length |
| Salt | 16 random bytes, represented as 32 lowercase hex characters | 128 bits of random salt entropy |

These are initial parameters, not a performance or support claim. Before
finalizing them, benchmark on the reference Android device under idle and
memory-pressure conditions. Record median and tail latency, peak memory,
thermal behavior, and repeated-login stability. Do not silently lower
parameters on slow devices; any parameter change requires a versioned policy
and new evidence.

## 3. Record format

Keep the existing path for compatibility. New records use one line:

`v2 $argon2id$v=19$m=32768,t=3,p=1$<salt-b64>$<hash-b64>`

The PHC string is produced by the Argon2 CLI; do not hand-assemble its
cryptographic fields. The verifier must strictly require the supported
algorithm, version, memory, time and parallelism values before invoking
Argon2. Never accept cost parameters from an untrusted record without fixed
upper bounds. Reject malformed, oversized, truncated, symlinked or
multi-record files closed.

Legacy records remain recognized only in the exact existing
`<32-hex-salt> <64-hex-digest>` form.

## 4. Verification and migration

1. Read the record without printing it. Validate file type, owner/permissions,
   line count, format and parameter bounds.
2. For v2, extract and validate the encoded salt, base64-decode it to the
   fixed 32-character hexadecimal salt, then run the fixed Argon2id
   parameters with the entered password on stdin and explicit version 13.
   Compare every character of the complete encoded result with the stored PHC
   value; do not use a first-difference shell utility as the password check.
3. For a legacy record, verify the existing SHA-256 construction exactly as
   before. A failed password never changes any record.
4. After a successful legacy verification, create a v2 record using a fresh
   random salt. Do not overwrite the only valid legacy record from inside a
   guest shell until an atomic promotion path has been proven.
5. The preferred guest migration design is a separate pending-record handoff:
   guest hook writes a bounded v2 candidate to a dedicated pending file; the
   host promotes it atomically only if the legacy source record still matches
   the source fingerprint recorded with the candidate. A concurrent password
   change invalidates the pending migration. The host-side `tx password
   startup` path may promote directly using a same-directory temporary file
   and atomic rename.
6. If migration fails after successful legacy verification, allow the
   authenticated session but retain the legacy record and emit a generic,
   secret-free diagnostic. A later successful authentication retries.
7. Never store plaintext, put a password in argv/environment, log entered
   secrets, or delete the only valid verifier during an interrupted update.

The guest migration handoff is a design constraint and must be implemented
and tested before calling SECURITY-006 complete. Do not claim automatic
migration based only on host CLI migration.

## 5. Runtime and packaging requirements

- Add the `argon2` executable to the Termux host dependency set and every
  supported managed guest profile that installs the startup hook.
- Validate the CLI version, stdin handling, PHC output and error behavior on
  Termux, Debian, Ubuntu, Kali and Alpine first; then verify the remaining
  currently named distro recipes without turning that into a new-SoC support
  qualification exercise.
- If Argon2 is missing or fails, fail closed for authentication; do not fall
  back to one-round SHA-256 for new records. Legacy verification remains
  available only to complete migration.
- Keep Bash, Zsh and Alpine POSIX-shell hooks behaviorally equivalent.
- Ensure non-interactive commands do not prompt and do not accidentally
  trigger startup verification.
- Bound password length and input size; avoid command-line argument leakage.
- Preserve the existing startup-password Ctrl+C review requirement: restore
  terminal echo/state on every exit path and verify cancellation behavior.

## 6. Required tests

- Known Argon2id v=19 test vector and deterministic PHC output.
- Correct password, incorrect password, empty input, long input and invalid
  UTF-8/byte handling policy.
- Strict parsing: unsupported version/algorithm/cost, huge cost values,
  malformed base64, extra fields, truncation, symlink and permissions.
- Legacy success upgrades; legacy failure never writes; v2 success does not
  rewrite; v2 failure never writes.
- Pending migration promotion, stale source fingerprint, concurrent password
  change, concurrent guest logins, interrupted pending write and atomic
  promotion recovery.
- Host CLI, Bash, Zsh and Alpine shell-hook parity.
- Secret-leak tests for stdout, stderr, argv, environment, state and logs.
- Package presence and CLI contract across each named distro family.
- Reference-device latency, memory, thermal and repeated-login evidence.

## 7. Release gate

SECURITY-006 remains `NOT_STARTED` until the implementation, migration
handoff, all automated tests, package matrix and reference-device benchmark
pass. The SHA-256 legacy verifier must remain readable for upgrade; do not
remove it before the v3.1.0 migration window and rollback path are proven.

This KDF protects only the Ternux startup prompt. It does not isolate PRoot,
encrypt guest data, protect an unlocked Termux app from processes under the
same Android app UID, or replace Android device authentication.
