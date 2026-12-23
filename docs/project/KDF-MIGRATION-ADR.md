---
title: "Startup-password KDF migration decision"
description: "Design, implementation and evidence of the Argon2id startup-password migration."
lang: "en"
---

## Startup-password KDF migration

**Status: IMPLEMENTATION SHIPPED (PR #437, merged) — reference-device
benchmark now covers idle baseline, repeated-login stability, and sustained
thermal duty cycle; one named gap (an explicit memory-pressure run distinct
from incidental load) remains open; see §2 and §7.** Real `tx auth migrate`/
`tx password startup` runs on a real device after #437 merged found two
further bugs that made the shipped migration path fail end-to-end on every
device (a quote-nesting bug truncating the guest readiness-verification
script, and the `password` command never loading the library that defines
the functions it calls); both are fixed in PR #472.
**Requirement:** SECURITY-006, v3.1.0.

## 1. Current state

The previous baseline stored a 32-character hexadecimal salt and a
64-character SHA-256 digest in `~/.config/ternux/startup-password`.
PR #437 changed the record writer/verifier to Argon2id v2 while retaining
legacy verification, and replaced duplicated inline guest checks with one
shared POSIX verifier helper. The host record remains selectively
bind-mounted into managed guest sessions.

The legacy record is a salted one-round digest, not a password KDF. Neither
record makes the startup prompt an OS security boundary.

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
| Password input | 1–1024 bytes | Same byte limit on host and guest; no Unicode normalization is performed |

These are initial parameters, not a performance or support claim. Before
finalizing them, benchmark on the reference Android device under idle and
memory-pressure conditions. Record median and tail latency, peak memory,
thermal behavior, and repeated-login stability. Do not silently lower
parameters on slow devices; any parameter change requires a versioned policy
and new evidence.

**Reference-device evidence, 2026-12-02 (incidental load) and 2026-12-23
(idle baseline, repeated-login stability, sustained thermal). Still not a
full qualification pass; see the remaining gap below.** All runs on the
same Xiaomi 25053RT47C (aarch64, Qualcomm SM8735, Adreno 825 GPU, 8 CPU
cores).

2026-12-02, against the upstream `argon2` CLI directly with the exact
parameters above (`-id -t 3 -m 15 -p 1 -l 32 -e -v 13`), 50 runs, under
heavy session-induced background load (load average ~14–15, ~575–608 MB
free, heavy swap):

| Metric | Result |
|---|---:|
| Median latency | 93 ms |
| p95 latency | 116 ms |
| Worst observed latency | 117 ms |
| Peak RSS | ~36.3 MB |
| Battery temperature (before → after) | 35.6°C → 35.6°C (no measurable change) |

2026-12-23, three further passes closing the idle-baseline, repeated-login
stability, and sustained-thermal gaps the first run left open:

1. **Idle-baseline latency**, against the same `argon2` CLI invocation, 50
   runs, with the device otherwise idle (~3.2–3.4 GB available, no swap
   pressure, measurably lighter load than the 2026-12-02 run): median
   108 ms, p95 129 ms, worst 138 ms. (Slightly higher than the incidental-load
   run above — normal mobile SoC run-to-run scheduling/thermal-governor
   variance, not a methodology artifact; confirmed by re-running a handful of
   invocations with the measuring shell's own `LD_PRELOAD` cleared, which
   changed nothing.)
2. **Repeated-login stability**, through the real production
   `_tnx_argon2_hash`/`_tnx_argon2_verify` functions in `lib/auth.sh` (not
   the raw CLI) against one fixed real v2 record, in a tight loop rather than
   separate manual invocations: 50/50 correct-password verifications
   succeeded; a further 10/10 wrong-password attempts against the same
   record were correctly rejected. Median latency through this real
   verify path (base64 decode, regex validation, constant-time compare,
   plus the KDF itself) was 147 ms, p95 162 ms, worst 166 ms.
3. **Sustained higher-duty-cycle thermal check**, matching `tx doctor`'s own
   battery-thermal-zone sampling method (`lib/doctor.sh`): 717 consecutive
   `argon2` invocations back-to-back over 120 seconds. Battery temperature
   rose from 34.2°C to 35.6°C (+1.4°C) and stayed well under
   `lib/doctor.sh`'s own 43°C throttle-warning threshold throughout.

**Remaining gap:** an explicit, deliberately-induced memory-pressure run
distinct from the 2026-12-02 run's incidental background load has still not
been captured — doing so safely needs deliberately consuming RAM on a real,
in-daily-use device, which was not done without the owner's explicit
go-ahead. This is the one evidence item in §7 not yet closed.

Median latency in the 90–150 ms range across every pass so far is well
within an interactive login gate regardless of load, and peak memory
(~36 MB) is small relative to typical device RAM, so nothing in any of this
evidence indicates the initial parameters need to change.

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
4. **Only the host-side Ternux process may promote a legacy record.** The
   migration entry points are `tx auth migrate` and a successful host-side
   `tx auth startup`. Both must verify the legacy password, confirm Argon2 is
   available on the host and every installed managed guest, and confirm the
   updated Bash/Zsh/Alpine hook is installed in every such guest before
   replacing the verifier.
5. `tx password startup` on an existing installation must prepare all
   installed managed guests before writing a new v2 record. New installations
   install the host and guest Argon2 dependencies and the v1/v2-capable hook
   before creating the first v2 record.
6. Re-check the legacy source fingerprint under a host-side lock immediately
   before promotion. Write the new record to a same-directory temporary file,
   set mode 0600, fsync where supported, and atomically rename it over the old
   record. A concurrent password change or any failed guest preparation
   aborts promotion and leaves the original legacy record intact.
7. Guest hooks are verification-only. They may read the bound verifier but
   must never write, rename, delete or otherwise mutate the host verifier.
   No guest-side pending-record handoff is required or permitted.
8. If Argon2 or hook preparation fails, retain the legacy record. A successful
   legacy authentication may still open the current session, but must report
   that migration was not completed and give the explicit `tx auth migrate`
   follow-up. Do not silently downgrade a v2 record to SHA-256.
9. Never store plaintext, put a password in argv/environment, log entered
   secrets, or delete the only valid verifier during an interrupted update.

## 5. Runtime and packaging requirements

The upstream [Argon2 reference CLI](https://github.com/P-H-C/phc-winner-argon2) reads passwords from stdin and supports Argon2id, time/memory/parallelism/output parameters, encoded PHC output and explicit version 13. The following sources establish package recipes or metadata for the base families; they do not prove every derivative profile's configured mirror is reachable or installable at runtime.

| Runtime/package family | Named Ternux profiles | Package | Evidence |
|---|---|---|---|
| Termux host | Native Termux | `argon2` | [Termux package recipe](https://github.com/termux/termux-packages/tree/master/packages/argon2) |
| APT | Debian, Ubuntu, Kali, Deepin, Pardus | `argon2` | [Debian ARM64 package](https://packages.debian.org/bookworm/arm64/argon2); each derivative repository is checked during preflight |
| APK | Alpine, Chimera, Adélie | `argon2` | [Alpine ARM64 package](https://pkgs.alpinelinux.org/package/v3.22/main/aarch64/argon2), [Chimera package template](https://github.com/chimera-linux/cports/tree/master/main/argon2); Adélie repository availability remains a runtime preflight gate |
| pacman | Arch Linux ARM, Artix, Manjaro | `argon2` | [Arch Linux ARM aarch64 package](https://archlinuxarm.org/packages/aarch64/argon2); Artix and Manjaro repositories are checked during preflight |
| DNF | Fedora, Rocky Linux | `argon2` | [Fedora package](https://packages.fedoraproject.org/pkgs/argon2/argon2/); Rocky/EPEL availability is checked during preflight |
| Zypper | openSUSE | `argon2` | [openSUSE ARM64 repository package index](https://download.opensuse.org/pub/opensuse/distribution/openSUSE-current/repo/oss/aarch64/) |
| XBPS | Void | `argon2` | [Void upstream package template](https://github.com/void-linux/void-packages/blob/master/srcpkgs/argon2/template); the configured ARM64 repository transaction is checked during preflight |

The installer and migration preflight must run the actual package-manager
transaction and verify `command -v argon2` in each installed guest. It then
runs a fixed, non-secret stdin probe using Argon2id v=19, m=32768 KiB, t=1,
p=1, 32-byte output and encoded PHC output. The probe validates the exact
version/parameter prefix and 43-character Base64 salt/hash fields. If a
profile's repository does not provide the package or the CLI contract differs,
migration must stop before the v2 record is promoted. Do not infer package
availability for an individual profile solely from its package-manager family.

- Validate the CLI version, stdin handling, PHC output and error behavior on
  Termux, Debian, Ubuntu, Kali and Alpine first; then verify the remaining
  currently named distro recipes without turning that into a new-SoC support
  qualification exercise.
- If Argon2 is missing or fails, fail closed for v2 authentication; do not
  fall back to one-round SHA-256 for new records. Legacy verification remains
  available only to complete migration.
- Keep Bash, Zsh and Alpine POSIX-shell hooks behaviorally equivalent.
- Ensure non-interactive commands do not prompt and do not accidentally
  trigger startup verification.
- Bound password input to 1024 bytes on both host and guest; count bytes under the C locale.
- Treat the terminal input as an opaque byte sequence: UTF-8 input is hashed as entered, with no Unicode normalization; do not pass passwords through argv or logs.
- Preserve the existing startup-password Ctrl+C review requirement: restore
  terminal echo/state on every exit path and verify cancellation behavior.

## 6. Required tests

- Fixed Argon2id v=19 test vector and deterministic PHC output, independently cross-checked against an Argon2 reference implementation.
- Correct password, incorrect password, empty input, long input and invalid
  UTF-8/byte handling policy.
- Strict parsing: unsupported version/algorithm/cost, huge cost values,
  malformed base64, extra fields, truncation, symlink and permissions.
- Legacy success upgrades; legacy failure never writes; v2 success does not
  rewrite; v2 failure never writes.
- Pending migration promotion, stale source fingerprint, concurrent password
  change, concurrent guest logins, interrupted pending write and atomic
  promotion recovery.
- Host CLI, Bash, Zsh and Alpine shell-hook parity; guest hooks never mutate the bound verifier.
- Secret-leak tests for stdout, stderr, argv, environment, state and logs.
- Package presence and CLI contract across each named distro family.
- Reference-device latency, memory, thermal and repeated-login evidence.

## 7. Release gate

The implementation, migration handoff, and automated test suite have
shipped (PR #437, with the two real-device dispatch/quote-nesting bugs found
afterward fixed in PR #472 — see §1). The package matrix is covered by the
runtime/packaging table in §5. SECURITY-006 is not yet fully device-qualified
for release gate purposes: the reference-device benchmark in §2 closed the
clean-idle-baseline and repeated-login-stability gaps on 2026-12-23 (plus a
sustained-thermal pass beyond what was originally asked), but still lacks
an explicit memory-pressure run distinct from incidental load. Do not close
SECURITY-006 as fully qualified until that remaining gap is closed; do not
silently lower the §2 parameters based on the evidence collected so far. The
SHA-256 legacy verifier must remain readable for upgrade; do not remove it
before the v3.1.0 migration window and rollback path are proven.

This KDF protects only the Ternux startup prompt. It does not isolate PRoot,
encrypt guest data, protect an unlocked Termux app from processes under the
same Android app UID, or replace Android device authentication.
