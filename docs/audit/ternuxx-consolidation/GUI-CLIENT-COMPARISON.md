---
title: "Ternuxx consolidation: native GUI client comparison"
description: "CONSOL-008 -- apps/management-center.c (ternuxx) vs. lib/ternux-gui.py (ternux GUI-001/GUI-002)."
lang: "en"
---

## Native GUI client comparison (CONSOL-008)

## Structure

- **Ternux (`lib/ternux-gui.py`):** ~400 lines of Python/GTK3, dispatched via `tnx_cmd_gui` (ADR-0005
  display `:0`). Currently three feature areas: per-guest start/stop/restart (`GuestRow`), manager-service
  start/stop/boot-autostart (`ManagerServiceSection`), and GPU backend show/set/update
  (`BackendSection`). All three call the existing `tx` CLI as narrow subprocess adapters
  (`run_cli_json`/`run_cli_action`) — no duplicated business logic, consistent with ternux's own
  ADR-0004 principle.
- **Ternuxx (`apps/management-center/management-center.c`):** 2,409 lines of C, GTK3 + libVTE (not GTK4 —
  confirmed from `#include <gtk/gtk.h>` + `#include <vte/vte.h>`). One flat `Center` struct holds ~75
  named `GtkWidget *` buttons/entries directly — SSH (restart/keys/enroll/revoke/rollback/generate/
  autostart/deploy/deploy-rollback/wakelock), boot (cron/helpers), graphics (select/API), history/logs/
  audit-logs/desktop-log, cron (start/stop/manage/inspect/next/execution/history), recovery (target/
  resolve/rollback preview+apply), continuity (status/prepare/verify), reboot-test (prepare/verify),
  backup/restore (inspect/preview/create/apply), operation (inspect/rollback preview+apply), timezone,
  software, AI (model install/remove/run/auto-run, GPU status/run, NPU status/install/remove/run),
  terminal service, a monitor panel, and an extensive PRoot section (setup/desktop/app/shortcut/session/
  replay — add/remove/sync/rollback/reconcile/retire/restore/review/apply/cancel). 119 `static` functions
  found by name-pattern search; at least `show_cron_form`, `show_cron_history`, `show_cron_jobs`,
  `show_cron_log`, `show_desktop_log`, `show_history`, `show_management_log`,
  `show_npu_install_confirmation`, `show_replay_review`, `show_resource`, `show_ssh_keys` are dedicated
  dialog-builder functions — real per-feature UI logic written directly in C, not a thin shell over the
  shared `management_*.py` service.

## What this means

Ternuxx's native client's *feature breadth* is roughly an order of magnitude larger than ternux's current
GUI-001/GUI-002 scope — but that breadth exists because ternuxx's underlying `lib/` already has SSH, cron,
backup/recovery, continuity, and AI/NPU subsystems to expose (see `FEATURE-MATRIX.md`). Ternux's GUI is
smaller because ternux's CLI surface in those domains is smaller, not because the GUI itself is less
capable — `lib/ternux-gui.py`'s own pattern (thin subprocess adapter over the CLI, click→thread→
`GLib.idle_add`) would scale to more sections exactly the way `BackendSection`/`ManagerServiceSection` were
just added, with no architectural change needed.

**This file is not a thin wrapper**, per the task brief's own principle that frontends must not
re-implement management logic. The 119 `static` C functions and the dialog-builder names above show
business/confirmation logic living directly in the client, not behind ternuxx's own
`management_service.py`. If ternuxx's shared-service architecture is ever adopted on ternux's side
(`MIGRATION-STATUS.md` CONSOL-200), `management-center.c`'s per-feature C code is **not** a model to copy
for that reason — it demonstrates the feature *breadth* worth having, not the *pattern* for building it
cleanly, which ADR-0004 already gets from the `management_*.py` modules instead.

## Recommendation (not a decision — this is the owner's product call)

- **Don't port `management-center.c` to ternux.** Its value here is as a feature-breadth reference (what
  a "complete" management GUI could eventually cover), not as code — same conclusion ADR-0004 already
  reached for the service layer it sits on.
- **Do keep growing `lib/ternux-gui.py` the way GUI-002 already did**: one section per CLI domain ternux
  actually has, each a thin adapter, added only once the underlying CLI command exists. SSH/backup/
  terminal GUI sections become relevant only after `MIGRATION-STATUS.md` Phase 3 lands the corresponding
  CLI features — building GUI ahead of CLI would invert ternux's own established order (GUI-002's own
  tracker entry: Phase D deferred because "no GTK dialog/password-entry/checklist pattern exists ... yet
  to build on").
- Not reviewed in this pass: the actual *content* of the 119 functions beyond their names (confirmation
  wording, error handling, VTE terminal embedding approach) — flag for a deeper read only if the owner
  decides any specific ternuxx-covered domain (e.g. cron or AI run) is worth a closer look before ternux
  builds its own equivalent from scratch.
