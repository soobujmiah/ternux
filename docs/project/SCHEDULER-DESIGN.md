---
title: "General-purpose scheduler design"
description: "Typed, auditable and resource-bounded scheduling for Ternux v3.1.0."
lang: "en"
---

## General-purpose scheduler design

**Status: IMPLEMENTED**, except another timezone than the device's; section 1
has the details. The run path has no reference-device evidence yet.
**Requirement:** SCHED-001, v3.1.0.

## 1. Current baseline

lib/manager/cron.sh stores one tab-separated record per named job and writes one
Ternux-owned crontab marker for each enabled job, preserving unrelated lines.

| Part of this design | State |
|---|---|
| Create, update, enable, disable, remove, list | Implemented |
| Schedulable operations | `manager.backup.create`, `manager.doctor`, `manager.update.check`, `script:NAME.sh` |
| Run now and run history (newest 50 per job) | Implemented |
| Skip a run while the previous one is going | Implemented, recorded as SKIPPED |
| Interrupted-run reconciliation | Implemented, recorded as INTERRUPTED |
| Missed runs | Skipped, as cron does |
| Timezone other than the device's | Stored and reported as not applied |
| Cancel a queued or running run | Implemented; ends only the process group the run created, recorded as CANCELLED |
| Global limit | Implemented; two at a time, a third waits up to 30 minutes |
| Preview of the next times | Implemented, following cronie's handling of clock changes |
| Script jobs | Implemented; `~/.config/ternux/job-scripts`, approved by SHA-256 digest, never as root, clean environment, six hours |
| CANCEL_REQUESTED as a stored state | Not used; the request is a marker beside the run and the run ends as CANCELLED |

The real cronie enable/disable path was exercised on the reference device
(see RISK-008). That evidence validates the existing single-job integration;
it does not qualify the general scheduler.

## 2. Security decision

**A general scheduler must not become a remotely callable arbitrary-shell
runner.** The scheduler accepts typed job definitions, not free-form command
strings. Every job is associated with an execution provider, an explicit
permission profile and an immutable reviewed definition.

Initial provider families:

1. **Built-in Ternux operations:** a versioned allowlist of operations that
   the manager core already implements and explicitly declares schedulable.
   Example: backup creation. A command does not become schedulable merely
   because a CLI command exists.
2. **User-selected script jobs (optional later slice):** only scripts placed
   under a dedicated Ternux-owned jobs directory, selected through an
   explicit UI/CLI flow, with symlink/path traversal rejection, a stored
   content digest, an explicit non-root execution profile and user approval.
   A changed digest disables the job until it is reviewed and re-enabled.
   No implicit environment inheritance beyond a documented minimal
   environment; no root escalation; no arbitrary working directory.

Remote clients may create only the same typed job definitions that local
clients are authorized to create. They may not submit shell text, arbitrary
argv, environment maps, or filesystem paths.

## 3. Job definition and persistence

A job record contains:

- Stable opaque job ID and user-facing name.
- Schema version and provider/operation ID.
- Validated schedule expression and IANA timezone identifier.
- Enabled/disabled state and explicit permission profile.
- Resource limits, concurrency policy and missed-run policy.
- Provider arguments validated against the operation schema.
- For script jobs only: canonical path beneath the jobs root, file digest,
  owner and explicit approval metadata.
- Created/updated timestamps and last/next planned run metadata.

Persist records atomically under a private Ternux-owned state directory.
Reject symlinked roots, duplicate IDs, unknown fields, invalid timezones,
unsupported schema versions and oversized records. Keep run history separate
from definitions so retention never deletes an active definition.

## 4. Scheduling semantics

- Use a documented five-field cron grammar for the first implementation;
  reject extensions the selected cron daemon cannot execute consistently.
- Store an explicit IANA timezone. Default new jobs to the device's current
  local timezone and show that timezone at creation and in the job list.
- Define daylight-saving behavior and test both skipped and repeated local
  times. Do not silently reinterpret an existing job when the device timezone
  changes; require an explicit review or retain the stored timezone.
- Default missed-run behavior is **skip**. A later optional run-once policy
  may queue one catch-up execution, never an unbounded replay of every missed
  interval.
- Per-job overlap policy defaults to skip-if-running. A global execution
  limit protects the phone from concurrent heavy jobs.
- A disabled job must not be reinstalled in the crontab during unrelated
  updates.

## 5. Execution, cancellation and recovery

- Each invocation creates a durable run ID and records QUEUED, RUNNING,
  SUCCEEDED, FAILED, CANCEL_REQUESTED, CANCELLED, SKIPPED or INTERRUPTED
  with timestamps and bounded exit details.
- A private per-job lock prevents overlapping runs. A global lock/semaphore
  bounds concurrent work.
- Execute only through the provider adapter. Resolve executable paths and
  working directories from trusted configuration; never evaluate a shell
  string assembled from schedule input.
- Long-running providers must support cancellation. The supervisor records
  process identity and terminates only the process group it created; it must
  not use broad name-based process killing.
- After Termux process death or device reboot, reconcile stale RUNNING
  records to INTERRUPTED; do not automatically rerun destructive jobs.
- Keep bounded stdout/stderr logs and explicit retention. Secrets are
  redacted before persistence; credentials are never copied into job records.

## 6. Cron integration and user crontab ownership

The current cronie integration can remain the initial trigger provider, but
all Ternux-owned entries must be generated from validated job records.
Use a dedicated marker format with job IDs and a versioned managed block.
On update/disable/remove, preserve unrelated crontab lines byte-for-byte.
Never delete or rewrite a user's unrelated jobs.

Enabling the scheduler must explain whether cronie is installed and whether
the daemon is running. Installation and daemon start are explicit operations;
do not silently install packages or start a service as a side effect of
creating a draft job. The existing loopback-only manager boundary remains
unchanged.

## 7. Management API and GUI contract

Expose typed operations such as list, preview, create, update, enable,
disable, run-now, cancel, inspect-history and remove. Every mutation requires
a validated immutable plan, idempotency key, confirmation bound to the exact
plan and durable job record. Capability discovery is derived from providers
actually installed and enabled.

CLI, browser Control Center, GTK Manager and Native Android Workstation use
the same MANAGER-013 contract. A GUI must not implement its own cron parser,
execution policy or filesystem mutation path.

## 8. Required tests and release evidence

- Cron grammar parser and timezone validation, including DST skipped/repeated
  times.
- Multi-job create/update/enable/disable/remove and exact preservation of
  unrelated crontab content.
- Malformed registry, symlink substitution, path traversal and oversized
  record rejection.
- Duplicate/idempotent requests and stale plan confirmation rejection.
- Overlap prevention, global concurrency limit and missed-run policy.
- Cancellation, process identity checks, interrupted-run reconciliation and
  reboot recovery.
- Script digest changes disable execution; scripts cannot escape the owned
  jobs root or run as root by default.
- Secret redaction, bounded logs and retention behavior.
- Real cronie execution on the reference device, including a scheduled marker
  job and disable/removal; do not claim success from a PATH stub alone.
- GUI/API/CLI contract parity and remote authorization negative tests.

SCHED-001 remains IN_PROGRESS until the current run path (cancellation, the
two-job limit and script jobs) has run under real cronie on the reference
device. `tests/manager_jobs.sh` and `tests/manager_api.sh` cover it with a
replaced crontab. The `backup-create` job stays supported.
