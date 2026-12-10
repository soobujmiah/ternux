---
title: "Ternuxx consolidation: domain-level feature matrix"
description: "First-pass migration classification by domain. File-level granularity is tracked separately once started."
lang: "en"
---

## Domain-level feature matrix (first pass, 2026-12-09)

Classification per the owner's taxonomy. This is domain granularity, not yet the full file-level
`FILE-MIGRATION-MATRIX.csv` (126 ternuxx `lib/` files) called for in the original brief — that is tracked
as its own `NOT_STARTED` item in `MIGRATION-STATUS.md` and should be built when Phase 1 starts, informed by
the classifications below.

| Domain | Ternux today | Ternuxx offers | Classification | Notes |
|---|---|---|---|---|
| Shared management core | ADR-0004 pattern decision made; typed core not yet built | 147-op catalog, typed dispatch, journal, auth | PARTIAL | Reference for ternux's own Phase 2 build, per ADR-0004's own framing — not a code import |
| Service / boot / Android | Manager daemon + Termux:Boot script (MANAGER-003/004, COMPLETED) | Granular preview-first boot/runit/wakelock stack | IMPROVE (candidate) | More developed in ternuxx but coupled to its own core; needs design pass if adopted |
| SSH | Absent (tracker: "no SSH feature exists anywhere in the CLI today") | Full preview-first SSH stack | MIGRATE (candidate) | Greenfield for ternux; design import, not code port — depends on ternux's own core existing first |
| Display / graphics | ADR-0005, mature, real-device-evidenced | Corroborating research only (already archived) | ALREADY_PRESENT | Ternux implementation stays authoritative |
| PRoot / distro | Debian/Ubuntu/Kali/Alpine, mature, most load-bearing part of ternux | Debian Trixie + Ubuntu Noble only, narrower, twice-reversed history | ALREADY_PRESENT / DUPLICATE | Not a migration source; see AUDIT-REPORT.md "Corrections" |
| ADB / Shizuku | Absent | One read-only diagnostics module + evidence probes | MIGRATE (candidate) | Small, low-risk, no mutation path in the source either |
| Backup / recovery / continuity | Update-rollback only (SECURITY-005), not general-purpose | Dedicated preview-first stack wired to shared journal | MIGRATE (candidate) | Same core-dependency caveat as SSH |
| Terminal / automation | Absent | Terminal broker (opt-in, named operations) + cron stack | MIGRATE (candidate) | Same core-dependency caveat |
| AI / GPU / NPU — research | N/A | Thermal/feasibility findings | HISTORICAL | Already migrated into `docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md` |
| AI / GPU / NPU — code | Ternux's own separate AI/GPU work (not audited in this pass) | `cpu_inference.py`/`npu_inference.py`/`ai_backend_selection.py`, explicitly unqualified (fails own thermal gates, `distribution_cleared=false`) | RESEARCH_ONLY | Not migratable as a capability; re-evaluate only if P12 ever reaches qualified status |
| Native GUI client (`apps/management-center.c`) | `lib/ternux-gui.py` (GUI-001 COMPLETED, GUI-002 IN_PROGRESS) | ~198KB single-file GTK3+VTE client, deep per-feature dialog logic across nearly every domain above | PARTIAL — needs dedicated review | Not a thin wrapper; direct side-by-side comparison required before any call, tracked separately |
| Licensing | GPL-3.0-or-later from next release (resolved 2026-12-07); v3.0.0 and earlier Apache-2.0 | GPL-3.0-or-later (owner-authored scope only) | ALREADY_PRESENT (resolved) | One carry-forward historical item: ternuxx's first-commit PolyForm/addendum claim — see AUDIT-REPORT.md |
| Commercial/business docs (`PREMIUM-DISTRIBUTION.md` etc.) | N/A | Ternuxx-product-specific framing | OBSOLETE (tentative) | Not formally dispositioned yet; low migration relevance expected |

## Reading this table

- **MIGRATE (candidate)** here means "identified as a genuine capability gap in ternux," not "approved and
  scheduled." Everything in this column explicitly depends on ternux's own shared-management-core
  decision (ADR-0004) actually being implemented first — see `MIGRATION-STATUS.md` Phase 2.
- Nothing in this table has had a file-level license/provenance check yet beyond the domain-level summary
  in `AUDIT-REPORT.md`. Don't treat a MIGRATE classification here as a green light to copy ternuxx source
  directly.
