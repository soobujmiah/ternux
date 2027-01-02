---
title: "Repository full audit — 2027-01-02"
description: "Full-repository audit with a dedicated root-cause analysis of why managed guests do not see /sdcard while native Termux does, plus the fixes applied."
lang: "en"
---

# Repository full audit — 2027-01-02

Scope: the whole checkout at commit `dd92e47` (2035 files outside `.git/`),
with deep dives into the installer, the guest-login/storage paths, the
manager operation registry, tests, CI, and documentation consistency.
Every live guest path and every storage decision point was traced end to
end. This audit also answers the reported symptom: **native Termux shows
storage, the managed guest does not.**

## 1. Repository inventory

| Area | Files | Notes |
|---|---:|---|
| `.repo/events/` | 898 | Generated build-event YAML (3.6 MB) committed to git |
| `lib/` | 438 | Core CLI; mostly vendored Mesa license texts under `lib/licenses/` |
| `packaging/` | 147 | Termux APT packaging |
| `docs/` + `bn/` | 136 + 82 | English docs and full Bangla mirror |
| `tests/` | 98 | Shell + Python suites (CI runs most of them) |
| `experiments/` | 65 | GPU/NPU experiment evidence |
| `src/` | 48 | Astro website |
| `tools/` | 32 | Repo-knowledge generator, benchmark/tooling |
| Rest | ~130 | `bin/`, `install.sh`, `uninstall.sh`, assets, guides, handoffs |

Largest hand-maintained files: `lib/phases.sh` (5,298 lines),
`lib/manager.sh` (2,588), `lib/core.sh` (1,571), `lib/ui.sh` (1,552),
and `tests/focused.sh` (5,000+ lines of regression checks). The monolith
sizes are a review-burden finding (F8), mitigated by unusually broad
automated coverage.

## 2. Verification evidence (this sandbox)

| Check | Result |
|---|---|
| `bash -n` on the exact CI file list (`install.sh`, `uninstall.sh`, `bin/*`, `lib/*.sh`, `packaging/termux/*.sh`) | PASS |
| `tests/storage_policy.sh` | PASS (incl. new allow-all permission scenarios) |
| `tests/distro_no_shared_storage.sh` | PASS |
| `tests/focused.sh` | 272/276 pass; 4 failures are sandbox-only missing tools — `argon2` (3 KDF checks) and `lua5.4` (1 devilspie2 check). CI installs both (`ci.yml` apt step). The storage adversarial checks (268–276) pass. |
| `tests/manager_actions.py` | PASS (89 operations) |
| `tests/release_gates.py --self-test` | Valid: 20 gates; readiness `NOT_READY`, 1 pre-existing incomplete blocker (`P1-04`) |
| `tests/docs_check.py` | Fails only on missing `dist/` (75 errors, all "No such file" under `dist/`) — it must run after `npm run build`, as CI does. 2,796 assertions otherwise structured to pass. |
| Secret-pattern scan (keys, tokens, private keys) over `install.sh`, `bin/`, `lib/`, `packaging/`, `tools/` | Clean — only variable names and the `secrets` module itself matched |
| TODO/FIXME scan in code | Clean (matches were `mktemp` `XXXXXX` templates) |
| Installer pins | `install.sh` `_TNX_BOOTSTRAP_COMMIT`/`_SHA256` == `lib/core.sh` `TERNUX_SOURCE_*` (`fb7fe82b…` / `20de717d…`). The network-dependent bootstrap-sync tests are CI-only and were not executed here. |
| ShellCheck | Not available in this sandbox; CI runs `--severity=error` baseline. Not locally verified. |

## 3. Root cause: why the guest has no `/sdcard` but native Termux does

The two environments get storage through **completely different
mechanisms**, and only one of them is automatic:

**Native Termux (host).** After `termux-setup-storage`, Android grants the
Termux app access to shared storage and Termux creates
`~/storage/shared -> /storage/emulated/0`. `/sdcard` is Android's own
symlink to the same place. Native processes run under the Termux app UID
with no PRoot in between, so `~/storage`, `/sdcard`, and
`/storage/emulated/0` all show the phone's real files. Nothing in Ternux
is involved — which is why native Termux "just works."

**Managed guest (PRoot).** Ternux launches guests with
`proot-distro login --isolated` (`lib/core.sh`, `lib/phases.sh`). Isolated
mode adds **no** automatic binds: no Termux HOME and no `/sdcard`. Inside
the guest, `/sdcard` exists only as an empty directory in the guest
rootfs. Whether the real Android storage is bound there is decided solely
by Ternux's persisted policy in `$TERNUX_STATE_DIR`:

- `storage-policy` — one of `none` / `scoped` / `full` (mode `0600`,
  exact byte length enforced; symlinks or tampering fail closed).
- `storage-allowlist` — TAB-separated `host<TAB>guest` scoped grants.

A fresh install has **neither file**: the installer deliberately never
runs `termux-setup-storage` (`lib/phases.sh`: "Android shared storage
permission is requested only when the user runs `ternux storage grant
DIRECTORY`"). No policy file + no allowlist resolves to mode `none`, so
`tnx_storage_guest_args()` adds zero binds and the guest sees an empty
`/sdcard`. This is intentional hardening, not a mount failure — it is
stored in `docs/release-gates.json`, `docs/project/SECURITY-MODEL.md`,
`docs/CLI.md`, `docs/FAQ.md`, and the Bangla mirrors, all of which say
managed guests receive no shared storage by default even when Termux
itself has permission.

**On-device fix (no code change needed):**

```bash
tx storage status          # shows the current mode (expect: deny-all)
ternux-setup-storage       # Android permission prompt (once)
tx storage allow-all       # full /sdcard for guests (explicit opt-in)
tx stop && tx start        # mounts apply at guest start only
```

or scoped to one directory (`tx storage grant /sdcard/Documents`, which
auto-runs `termux-setup-storage` if needed and switches deny-all →
scoped-only). The storage root itself can never be granted via `grant` —
full-root access is `allow-all` only. An already-running desktop keeps
its old mounts until it exits.

Three secondary traps make the symptom look worse than it is:

1. **Fail-closed validation.** A policy file that is a symlink, not
   mode `0600`, or has unexpected content — or a scoped grant whose
   directory was renamed/deleted/symlinked — refuses the *whole* login
   (`tests/focused.sh` checks 268–273). By design, but the refusal
   message must be read, not treated as a mount bug.
2. **Stale guest desktop entry points (fixed, F2).** The Thunar
   "SD Card" bookmark and `SD-Card.desktop` launcher are written during
   install from the mode at that time. Enabling storage later fixed the
   bind but not the sidebar entry, so the file manager still "didn't
   show" storage.
3. **Conflicting design docs (fixed as documentation, F4).** ADR-0002
   and the Next-architecture acceptance criteria still describe
   mount-by-default; the current release defaults to deny-all. An
   implementation note was added to ADR-0002. Reconciling the owner
   decision (keep deny-by-default vs. revert for Next) remains open.

## 4. Findings

| # | Severity | Finding | Status |
|---|---|---|---|
| F1 | Medium (fixed) | `tx storage allow-all` wrote the `full` policy without checking Android permission existed; the failure only surfaced at the next guest start. `grant` already prompted via `termux-setup-storage`; `allow-all` did not. | Fixed in `lib/storage.sh`: `allow-all` now runs the same permission prompt when `/sdcard` is unavailable and fails closed without writing the policy. Covered by new cases in `tests/storage_policy.sh`. |
| F2 | Medium (fixed) | Guest SD-Card bookmark/launcher were install-time only; later policy changes never refreshed them (`tx repair` does not rerun the debian phase). | Fixed: `_tnx_storage_refresh_guest_entrypoints()` in `lib/storage.sh` refreshes them (best-effort, stderr-only) after allow-all/deny-all/scoped-only/grant/revoke. |
| F3 | Low (fixed) | `SECURITY-MODEL.md` claimed binds are constructed "in one place"; there are three mirrored implementations (`lib/core.sh`, `guest_login_isolated()`, generated `_ternux_guest_login()`). Parity is test-enforced but must be maintained by hand. | Doc corrected. Long-term: generate all three from one source. |
| F4 | Low (fixed) | ADR-0002/acceptance criteria (mount-by-default) contradict the shipped deny-by-default release behavior. | Implementation note added to ADR-0002; owner decision still open. |
| F5 | Info | Fail-closed policy/allowlist validation can refuse an entire guest login for a stale grant or loose policy-file permissions. Deliberate and tested; `tx doctor` reports `storage_exposure_unsafe`. | No change recommended. |
| F6 | Info | `.repo/events/` commits 898 generated YAML files (3.6 MB). | Consider generating instead of committing, or accept as the state-bridge design. |
| F7 | Info | `bn/` mirrors all 82 English docs; bilingual parity is enforced by `docs_check.py` (2,796 assertions) but doubles every doc change. | Accepted project policy; keep. |
| F8 | Info | Monoliths (`phases.sh` 5,298 lines, `focused.sh` 5,000+) raise review cost; CI coverage is correspondingly deep (276 focused checks, 89-op manager contract, adversarial backup-restore suite). | No change recommended short-term. |
| F9 | Info (verified OK) | Installer bootstrap pins match between `install.sh` and `lib/core.sh`; secret scan clean; TODO scan clean; `tx storage policy MODE` correctly routes through the manager typed-operation path (`bin/ternux` `_tnx_command_is_typed`). | No action. |

## 5. Fixes applied by this audit

- `lib/storage.sh` — `allow-all` now ensures the Android permission
  (prompting via `termux-setup-storage`, fail-closed) before writing the
  `full` policy; policy/grant/revoke changes refresh the guest SD Card
  bookmark/launcher best-effort; result messages now say to restart the
  guest desktop to apply the change.
- `tests/storage_policy.sh` — new cases: allow-all fails closed and
  writes nothing when storage stays unavailable after the prompt;
  allow-all runs the prompt and succeeds when storage appears through it.
- `docs/project/SECURITY-MODEL.md` — corrected the "one place" claim to
  the three mirrored implementations.
- `docs/next/architecture/ADR/0002-guest-data-ownership.md` —
  implementation note reconciling ADR text with shipped deny-by-default.
- This report.

## 6. Recommendations (not applied)

1. Decide the Next-architecture storage default explicitly and update
   ADR-0002 / acceptance criteria to match (currently contradictory).
2. Generate the three storage-resolver copies from one template to
   remove parity-by-hand (F3).
3. Stop committing `.repo/events/` churn, or document why the generated
   history must be in git (F6).
4. Add a CI-equivalent local shortcut (`make audit` running bash -n +
   focused + storage suites) — the sandbox gaps found here (argon2,
   lua5.4, shellcheck) are all CI-installed, so local runs silently lose
   coverage without telling the user which checks were skipped.
