# Ternux security and reliability audit — follow-up pass (2026-12-02)

**Baseline commit:** `f562beb69fc43ffff85b1f5c22f6e699395f7688` (main, synced with origin/main)
**Method:** Read-only source inspection of the current working tree. Prior audit
(`docs/audit/SECURITY-RELIABILITY-AUDIT.md`, baseline `f04b7261ef9ba2dba2c38fd987f760e80583f2d2`)
was read for context only; every claim below was re-derived independently against current `main`,
with one test script executed locally in an isolated temp directory. No source file was modified,
no commit/push was made, and no destructive command was run against the live system.

## Executive summary

The most severe confirmed issue is still **SEC-02 (uninstall.sh direct-pipe fallback fetches
`lib/core.sh`/`desktop.sh`/`uninstall.sh` from the mutable `main` branch with no digest/signature
pinning)** — `uninstall.sh:44`. A network-path compromise (DNS hijack, GitHub account/branch
compromise, or MITM on a network without TLS inspection) that can alter `main` gets sourced and
executed with the invoking user's privileges by anyone running the published
`curl ... uninstall.sh | bash` command. The installer's equivalent bootstrap path was already
pinned to a commit in a prior pass (SEC-07); the uninstaller fallback was not.

Beyond that, two other mutable-source findings (Firefox ESR "latest" URL, unpinned Powerlevel10k
clone) and the unbounded update-backup retention are all still present unchanged. The startup
password is still a single salted SHA-256 round with no KDF. A new finding, independent of the
prior audit's scope: `tests/update_transaction.sh` currently **fails** on main due to a version
literal that drifted out of sync with the test's own dynamic baseline-version computation — this
means the "update transaction test passes locally" claim in the prior audit's REL-02 is **no
longer accurate** as written, and needs correction regardless of any real update-engine behavior.

No new critical remote-code-execution or privilege-escalation issue was found beyond what the
prior audit already flagged; this pass is a re-verification, not a new attack-surface sweep.

## Findings

### 1. Mutable `main` recovery in the direct-pipe uninstaller — CONFIRMED, severity: high

`uninstall.sh:38-78`. When the `ternux` CLI is not installed and no local `lib/` checkout exists,
`_tnx_load_remote_uninstaller` fetches `lib/core.sh`, `lib/desktop.sh`, and `lib/uninstall.sh` from:

```
uninstall.sh:44:  local base="https://raw.githubusercontent.com/soobujmiah/ternux/main"
```

All three files are downloaded to a private `mktemp -d` directory and syntax-checked with
`bash -n` before sourcing (`uninstall.sh:48-65`), but syntax-checking only rejects malformed
shell — it does not detect malicious-but-valid shell. There is no commit pin, no expected SHA-256
digest, and no signature check anywhere in this path. This is the same gap the prior audit (SEC-02)
recorded as OPEN; it remains unchanged at the cited lines.

Remediation (not implemented, per Phase-0 scope): pin to an immutable commit (as was already done
for the installer bootstrap, SEC-07) and verify a bundled/pinned SHA-256 digest before sourcing;
fail closed with no destructive action if verification fails.

### 2. Salted single-round SHA-256 startup password — CONFIRMED, severity: medium

- Hash/store: `lib/password.sh:27` — `digest="$(printf '%s:%s' "$salt" "$TNX_NEW_PASSWORD" | sha256sum | awk '{print $1}')"`, 16-byte random salt from `/dev/urandom` (`lib/password.sh:26`).
- File: `$HOME/.config/ternux/startup-password`, written via `umask 077; mktemp` + `chmod 0600` then `mv -f` (`lib/password.sh:30-31`); parent dir `mkdir -p -m 0700` (`lib/password.sh:24`).
- Verify: `lib/auth.sh:18` — `actual="$(printf '%s:%s' "$salt" "$entered" | sha256sum | awk '{print $1}')"`, compared with plain string equality `[ "$actual" = "$expected" ]` (`lib/auth.sh:20`) — not a constant-time comparison, though on a single local gate this is a minor addition to the main issue.

Confirmed: salted, but exactly one SHA-256 round — no PBKDF2/bcrypt/scrypt/argon2, so GPU/ASIC
offline brute-force against a leaked file is cheap. File/dir permissions (0600/0700) are correctly
restrictive. This is unchanged from the prior audit's SEC-03.

Remediation: migrate to a versioned record using a slow KDF (e.g. PBKDF2 with a high iteration
count available via `openssl`/coreutils, or scrypt/argon2 if a binary can be relied on), with a
successful-login rehash path for legacy records.

### 3. Mutable Firefox ESR download URL — CONFIRMED, severity: medium

`lib/ternux-install-firefox-esr.sh:16`:

```
url="https://download.mozilla.org/?product=firefox-esr-latest&os=$os&lang=en-US"
```

This is Mozilla's "latest" product alias, not a pinned version. No expected SHA-256/signature is
checked anywhere in the file against the downloaded archive content (only a `firefox/firefox`
member-presence check later in the extraction, per the prior audit's SEC-08 description — re-grep
confirms no digest comparison exists in this script). Extraction does use `tar -xJf "$archive" -C
"$stage" --no-same-owner` (`lib/ternux-install-firefox-esr.sh:35`), which is good hygiene, but the
archive's authenticity relies solely on HTTPS transport trust to Mozilla, not on an independent
digest/signature pinned in the repo. Unchanged from prior SEC-08.

Remediation: resolve and pin an ESR release version, verify its published checksum/signature
before extraction, and treat the "latest" alias as a fallback only with a warning.

### 4. Unpinned Powerlevel10k clone — CONFIRMED, severity: medium

`lib/phases.sh:2268-2269`:

```bash
tnx_spin_run "Fetch powerlevel10k" git clone --depth=1 --quiet \
  https://github.com/romkatv/powerlevel10k "$dir" || {
```

No `--branch`/tag/commit is specified, so this tracks the default branch's current HEAD at clone
time, with no digest/signature verification; the theme file is later sourced into `~/.zshrc`
(`lib/phases.sh:2284`), i.e. it becomes executable shell code in the host user's future sessions.
Notably, the codebase already has a correct pattern for this elsewhere in the same file —
`lib/phases.sh:2964` pins an `llama.cpp` clone to `--branch b11582` and verifies
`git -C "$src" rev-parse HEAD` against an expected `$pin` before trusting it — but that pattern is
not applied to the p10k clone. Unchanged from prior SEC-09.

Remediation: apply the same pin-and-verify pattern already used for the llama.cpp clone at
`lib/phases.sh:2964` to the p10k clone.

### 5. Unbounded update-backup retention — CONFIRMED, severity: low/medium (disk exhaustion over time)

`lib/update.sh` creates a new timestamped backup directory per update under
`$prefix/lib/ternux-update-backups/<commit>-<epoch>-<pid>` (`lib/update.sh:232,344-346,366`) and
copies the full previous `lib` tree plus the CLI binary into it (`lib/update.sh:380,394`). Grepping
the entire file for any pruning/rotation/quota logic (`prune`, `-mtime`, `du -s`, a max-count
constant, or any `rm -rf` targeting `backup_root` itself) finds none — the only `rm -rf` calls in
the file target `$candidate_lib` staging paths (`lib/update.sh:419,429,439,450`), never old backups.
Every successful update therefore leaves its predecessor's full `lib/` tree on disk permanently;
across many updates this grows without bound and is never reclaimed automatically. Unchanged from
the prior audit's framing (not separately numbered there, but implied by REL-01/REL-02 context).

Remediation: cap retained backups by count (e.g. keep last N) or total size, with explicit
user-visible pruning, and document the retention policy.

### 6. `tests/update_transaction.sh` — CHANGED (test currently fails on main; root-caused)

Ran the script directly (`bash tests/update_transaction.sh`) in this harness. Confirmed first that
it is self-contained and non-destructive: it does all work under its own `mktemp -d` (`tests/update_transaction.sh:5`, trapped for cleanup), uses `env PREFIX=... HOME=...` overrides for every
invocation, and fakes `proot-distro`/`dpkg-query`/`curl` in a local `$FAKEBIN` — it never touches
the real system state.

- First run (under this harness's default `LD_PRELOAD`, which does not include Termux's
  `termux-exec` shebang-rewrite shim) failed immediately in the stale-lock-journal case because the
  test fixture's own `#!/usr/bin/env bash` shebang could not resolve (`/usr/bin/env` does not exist
  without `termux-exec`'s path rewriting). This is an artifact of the sandbox's own `LD_PRELOAD`
  override, not a product or test defect — re-running with
  `LD_PRELOAD=/data/data/com.termux/files/usr/lib/libtermux-exec-ld-preload.so:$LD_PRELOAD` restores
  normal Termux shebang behavior.
- With that restored, the script progresses much further but still fails, at the crash-recovery
  case, with: `dead-owner recovery did not restore the CLI: ... ternux v2.0.0`. Root cause located:
  `tests/update_transaction.sh:241` hardcodes the crash-recovery fixture's backed-up version as
  `TERNUX_VERSION="2.0.0"`, while the assertion at `tests/update_transaction.sh:248` checks the
  recovered CLI against `$BASELINE_VERSION`, which is computed dynamically at
  `tests/update_transaction.sh:9-29` as the highest release tag below the current
  `TERNUX_VERSION`. Current `main` has `TERNUX_VERSION="3.0.0"` (`lib/core.sh:11`) and a `v2.0.1`
  tag exists, so `BASELINE_VERSION` resolves to `2.0.1` — mismatching the hardcoded `2.0.0` fixture
  literal. This is a test-fixture drift bug (introduced when `v2.0.1` was tagged/`TERNUX_VERSION`
  bumped without updating the hardcoded literal), not evidence of a broken update/rollback engine.

Status: test **FAILS** on current main for a fixture-drift reason unrelated to the engine logic it
exercises; the rollback/success/stale-lock paths that did execute (release install, backup
retention of old marker, rollback-path restore, stale-lock reacquisition) all passed before hitting
this one hardcoded-literal mismatch. The prior audit's REL-02 claim that this test "passes locally"
is therefore **stale** and should be corrected or re-verified after the literal is fixed.

Remediation: change `tests/update_transaction.sh:241` to use `$BASELINE_VERSION` instead of the
literal `"2.0.0"`.

### 7. Symlink handling / archive extraction — NOT_INDEPENDENTLY_VERIFIED beyond extension.sh / firefox-esr (both look sound)

Checked every `tar -x`/`unzip` call site in `lib/*.sh` and `install.sh`. The two attacker-reachable
paths (downloaded/attacker-influenced archives) are:
- `lib/extension.sh:255-325`: verifies a SHA-256 sidecar against a pinned `expected_archive_sha256`
  (`lib/extension.sh:268`), lists archive contents with `tar -tzf` and rejects any member matching
  `/*|..|../*|*/../*|*/..` or outside the expected top-level directory (`lib/extension.sh:280-286`),
  runs a dedicated `_tnx_extension_archive_links_safe` check before extracting
  (`lib/extension.sh:289`), and finally extracts with `tar --no-same-owner -xzf ...`
  (`lib/extension.sh:295`). This matches the prior audit's SEC-04 description and still looks sound
  on inspection — it was not re-run against a crafted malicious archive in this pass.
- `lib/ternux-install-firefox-esr.sh:35`: `tar -xJf "$archive" -C "$stage" --no-same-owner` — no
  path-member or symlink-target sanitization pass comparable to extension.sh's is present here; it
  relies only on `--no-same-owner` plus the earlier `firefox/firefox` member-presence check. This is
  a materially weaker extraction path than extension.sh's for an archive sourced from a mutable
  "latest" URL (see finding 3) — worth noting as a secondary risk compounding finding 3.
- Other `tar -x` sites (`lib/phases.sh` mesa/font/asset archives) extract repo-bundled or
  build-produced archives, not attacker-influenced downloads at install/update time; these were
  spot-checked but not exhaustively traced.

### 8. Ownership checks on files written under `$HOME` / guest filesystems — PARTIALLY_FIXED / informational

No explicit UID/owner (`stat -c %U`) verification was found anywhere in `lib/*.sh` before writing
or deleting files under `$HOME`. However, the codebase substitutes a broad, consistently-applied
symlink-type check (over 100 `[ -L ... ]` guards across `lib/uninstall.sh`, `lib/update.sh`,
`lib/password.sh`) before any write/delete of a sensitive path, which mitigates the most likely
local attack (symlink substitution to redirect a write/delete) even without an explicit ownership
check. File creation for secrets uses restrictive `umask`/`mktemp`/`chmod` (e.g.
`lib/password.sh:24,30-31`). This is a reasonable compensating control, not equivalent to an
ownership check, and was not exhaustively traced into every guest-filesystem write path.

### 9. Guest data preservation during update — CONFIRMED (update path does not touch guest home/user data)

`lib/update.sh`'s guest-companion step only replaces a single binary inside the Debian guest at a
fixed system path, via `tnx_guest_login --user "$guest_user" -- ... /usr/local/bin/ternux --version`
style calls (`lib/update.sh:498-516`); it does not walk or modify the guest's home directory or any
user data path. Full removal of guest data only happens under `uninstall`, not `update`, via
`proot-distro remove "$name"` (`lib/uninstall.sh:411`), which is the expected/intended destructive
path for an explicit uninstall, not a side effect of updating. `lib/uninstall.sh:435` carries an
explicit comment: "Keep user data outside the removed PRoot container and shared host state."
Confirmed as designed; not a finding requiring remediation at this scope.

## Previous findings not re-examined in this pass

SEC-01 (Actions pinning), SEC-05 (manager/dashboard boundaries), SEC-06 (PRoot not a security
boundary — informational), SEC-07 (installer bootstrap pin), DEP-01, REL-01/REL-03/REL-04, and the
DOC-0x items were outside the nine items this pass was scoped to re-verify and were not
independently re-checked here; treat their prior status as unconfirmed by this pass.

## Status label summary

| # | Finding | Status | Severity |
|---|---|---|---|
| 1 | Mutable `main` uninstaller fallback | CONFIRMED | High |
| 2 | Salted single-round SHA-256 startup password | CONFIRMED | Medium |
| 3 | Mutable Firefox ESR "latest" URL, no digest check | CONFIRMED | Medium |
| 4 | Unpinned Powerlevel10k clone | CONFIRMED | Medium |
| 5 | Unbounded update-backup retention | CONFIRMED | Low/Medium |
| 6 | `tests/update_transaction.sh` | CHANGED — currently FAILS (fixture drift, root-caused) | Low (test hygiene, not product) |
| 7 | Archive extraction / symlink handling | PARTIALLY_FIXED (extension.sh solid; firefox-esr weaker) | Medium (tied to #3) |
| 8 | Ownership checks under `$HOME`/guest fs | PARTIALLY_FIXED (symlink guards substitute, no UID check) | Low |
| 9 | Guest data preservation during update | CONFIRMED (by design, correct) | Info |
