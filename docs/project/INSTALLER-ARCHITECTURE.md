---
title: "Ternux installer architecture (current)"
description: "install.sh's bootstrap modes, the pinned-archive verification mechanism, the phase sequence, and resume/state tracking."
lang: "en"
---

## Ternux installer architecture (current)

## Three ways `install.sh`/`uninstall.sh` can run

1. **Already installed**: both scripts first check a short list of
   candidate paths (`$TERNUX_HOST_PREFIX/bin/ternux`, `$PREFIX/bin/ternux`,
   `$HOME/.local/bin/ternux`, a path relative to the script itself) and
   `exec` the real installed CLI's `install`/`uninstall` subcommand if
   found — the standalone script becomes a thin re-exec, not a second
   implementation.
2. **Local checkout**: if `lib/core.sh` and the relevant sibling exist next
   to the script, source them directly and call the real `tnx_cmd_*`
   function. This is what `bash install.sh` inside a `git clone` does.
3. **Direct-pipe / standalone** (`curl ... | bash`): neither of the above
   applies, so the script downloads **one** pinned, SHA-256-verified source
   archive from `codeload.github.com/soobujmiah/ternux/tar.gz/<commit>`
   rather than fetching individual files from the mutable `main` branch.
   This is the security property that matters: the published curl/wget
   one-liner can never be pointed at arbitrary (or attacker-controlled)
   future history, because the commit is baked into the script text itself,
   not resolved at install time.

## The pin: `_TNX_BOOTSTRAP_COMMIT` / `_TNX_BOOTSTRAP_SHA256`

`install.sh`, `uninstall.sh`, and `lib/core.sh`'s `TERNUX_SOURCE_COMMIT`/
`TERNUX_SOURCE_SHA256` all carry the **same** commit+digest pair — this is
enforced by `tests/bootstrap_source_sync.sh` (the three must agree, and the
pinned archive's own `install.sh`/`bin/`/`lib/` must be byte-identical to
the current tree, modulo the pin fields themselves, which a commit can
never embed for itself — it necessarily points at the *previous* commit).
`tests/documented_install_pin.sh` separately verifies every published
curl/wget command (README, QUICK-START, INSTALLATION, TROUBLESHOOTING, the
Astro landing pages — English and Bengali) points at that same pin.

**This pin is not self-maintaining.** Any commit that changes `lib/`,
`bin/`, or `install.sh` itself must be followed by a dedicated "refresh the
pin" commit (download the archive at the new HEAD, compute its real
SHA-256, update all three files), then a second commit updating the
documented curl/wget links to point at *that* pin-refresh commit (not at
the original fix commit — the pin-refresh commit is what actually contains
the new pin values, so it's the one whose content matches current
`install.sh` byte-for-byte). Forgetting this step is a real, repeatable CI
failure mode, not theoretical — it happened during this project's own
development and was caught by `tests/bootstrap_source_sync.sh` failing
with "pinned archive is stale relative to installer/CLI source."

## Bootstrap download safety (`_tnx_load_remote`/`_tnx_load_remote_uninstaller`)

- Tries `curl` then `wget`, explicitly distinguishing "the tool isn't on
  PATH" from "the tool is on PATH but can't actually start" (a Termux
  package operation can leave `curl` present but unable to load its
  just-upgraded shared libraries; an already-working `wget` must remain
  usable as the fallback in that state).
- Verifies the downloaded archive's SHA-256 against the pin before doing
  anything else with it.
- Extracts the archive's own file listing first and checks every path for
  a leading `/` or a `..` traversal segment before extracting — a
  compromised-in-transit or crafted archive can't write outside the
  extraction directory even before the digest check would have caught it.
- Syntax-checks (`bash -n`) every bundled library module before sourcing
  any of them.
- Cleans up its temporary extraction directory via an `EXIT` trap, not
  just the success path.

## The phase sequence (`lib/phases.sh`)

`tnx_phase_preflight` → `tnx_phase_packages` → `tnx_phase_debian` (or the
selected distro's equivalent) → `tnx_phase_root_password` →
`tnx_phase_user_password` → `tnx_phase_startup_password` →
`tnx_phase_gpu` → `tnx_phase_audio_fonts` → `tnx_phase_launcher` →
`tnx_phase_aliases` → `tnx_phase_extras` → `tnx_phase_phantom` →
`tnx_phase_verify` (plus `tnx_phase_cli`, which installs the CLI itself and
can run independently of a guest install). Each phase marks itself done in
persistent state (`tnx_state_mark "phase_<name>"`); `tx install --resume`
checks which phases are already marked and skips them, but first
re-verifies that the guest a resume targets still actually exists (a
removed guest's stale phase record doesn't silently resume against nothing
— `docs/TROUBLESHOOTING.md`'s "Resume after removing a guest" entry is the
user-facing side of this).

## What this document does not cover

- The update mechanism (`lib/update.sh`, pinned-tag fetch, transactional
  install-then-verify-then-switch, automatic rollback on a failed
  verification) is a separate, already-tested subsystem
  (`tests/update_transaction.sh`) not detailed here.
- Guest-internal setup (what actually happens inside the PRoot container
  once `proot-distro` creates it) is covered by the per-distro recipe
  logic in `lib/phases.sh`'s distro-family branches, not summarized here.
