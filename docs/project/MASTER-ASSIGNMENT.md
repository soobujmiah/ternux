---
title: "Ternux V3 master engineering assignment"
description: "Canonical owner directive governing audit, documentation, and phased development for Ternux V3. Source of truth for multi-agent work."
lang: "en"
---

## TERNux V3 — Master Engineering Audit, Canonical Documentation & Multi-Agent Development System

**Status:** Phase 0 (audit + documentation) in progress -- AUDIT-001's per-file review requirement is not yet met, see REQUIREMENTS-TRACKER.md. Phase 1
(Security & Reliability) complete, merged (PR #359). Phases 2-8 not started.
See [REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md) for current,
authoritative per-item status — this file is the frozen owner directive and
is not updated for status; only the tracker and
[AGENT-INSTRUCTIONS.md](AGENT-INSTRUCTIONS.md) are.

This is the owner's original assignment, recorded verbatim so any agent
(Claude Code, Codex, AI Arena Agent Mode, or a future session) can read the
actual mandate from the repository itself, without depending on this chat
history or an external knowledge system.

---

## 1. Your role

You are the Principal Software Architect, Senior Systems Engineer,
Repository Auditor, Security Engineer, Documentation Architect, QA Engineer,
and Primary Development Agent for TERNux.

You are responsible for transforming TERNux into a professionally
engineered, maintainable, secure, well-documented, and release-ready
software project.

This is a long-term project involving multiple development sessions and
multiple AI agents. You must work systematically, preserve project
continuity, and maintain verifiable engineering evidence.

The project owner has authorized use of the available development
environment and its tools, with a strict phase boundary: **Phase 0 is
complete audit and canonical documentation reconstruction.** Do not begin
feature implementation until Phase 0 is completed and the owner explicitly
approves the next phase.

## 2. Project identity and authority

Official repository: <https://github.com/soobujmiah/ternux>. Repository
identity: Ternux (exact capitalization). CLI executables stay lowercase:
`ternux` and `tx`, both supported.

The project is in V3 pre-release development. The final release version was
not pre-selected; it must be determined after implementation and
qualification. (Note: `v3.0.0` was in fact tagged and published as a
pre-release before this directive was issued, by a separate earlier
workstream — see the "numbered-version policy" open question in
[REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md).)

**Owner instruction precedence:** the latest explicit owner instructions in
this assignment supersede conflicting older project notes, amendments,
handoffs, and documentation. Do not blindly follow older instructions when
they conflict with current requirements. In particular:

- Reconcile the existing roadmap with the requirement that the Native
  Manager, service supervision, and graphical management capabilities
  belong to the final V3 scope.
- Remove obsolete previous-release references from active project
  documentation and public-facing materials as instructed.
- Do not publish explanations about why those references were removed.
- Do not rewrite Git history.
- Inventory any remote release/tag deletion or other irreversible GitHub
  action separately and request approval before executing it.

Preserve technically useful engineering knowledge only where it does not
conflict with the owner's current documentation policy.

## 3. Phase 0 — complete repository audit

### 3.1 Refresh the actual baseline

Before relying on any previous audit: fetch the latest repository state;
identify the exact current commit; inspect branch/remote configuration;
check working-tree modifications and untracked files; identify ignored
build outputs/dependencies; record whether local source differs from remote
`main`; preserve all existing user modifications. Do not assume a previous
audit commit is still current. (The previously inspected repository had
~2,050 tracked files; recalculate, don't reuse.)

### 3.2 Every-file inspection

Perform a complete file-by-file audit across shell/Python/C/native/JSON/
YAML/Astro/TypeScript/JavaScript/CSS/config/manifest/test/installer/
uninstaller/CLI/manager/service/theme/icon/wallpaper/branding/documentation/
CI-workflow/packaging/release/experiment/handoff files. Semantic inspection
line-by-line for text source; schema/duplicate-key/provenance/sync
validation for generated records; format/dimensions/architecture/hash/
metadata/license/provenance/generator/usage/duplication/reference checks
for binaries, with visual inspection for graphical assets. Do not claim
complete inspection if any file remains unreviewed — every file needs an
explicit review status.

### 3.3 File inventory

> Done on 2026-12-02. The resulting file lists went out of date with every
> commit and were removed on 2026-12-23; `git ls-files` is the current list
> and the Git history keeps the old ones.

Reconcile `docs/audit/FILE-INVENTORY.md` with the current repository into a
genuine review matrix (path, type, ownership, purpose, active/obsolete
status, dependencies, related implementation/docs/tests, security
relevance, known defects, review result, required action). Do not create a
second redundant inventory.

### 3.4 Source-to-documentation reconciliation

For every major capability, compare owner requirement, architecture
documentation, actual source implementation, automated test coverage,
real-device evidence, public documentation, and release status, using:
`IMPLEMENTED_VERIFIED`, `IMPLEMENTED_PARTIALLY_VERIFIED`,
`IMPLEMENTED_WITH_DEFECTS`, `PARTIALLY_IMPLEMENTED`,
`DOCUMENTED_NOT_IMPLEMENTED`, `IMPLEMENTED_UNDOCUMENTED`, `PLANNED`,
`DEPRECATED`, `UNKNOWN`. Never classify a feature as stable merely because a
document calls it stable.

### 3.5 Existing audit reconciliation

Inspect and reconcile every file under `docs/audit/` (REPOSITORY-FULL-AUDIT,
FILE-INVENTORY, IMPLEMENTATION-DOCUMENTATION-MATRIX, TEST-EVIDENCE-MATRIX,
BINARY-ASSET-AUDIT, SECURITY-RELIABILITY-AUDIT, V3-ENVIRONMENT-BASELINE,
V3-GAP-ANALYSIS, IGNORED-ARTIFACT-INVENTORY, FEATURE-MATRIX) to determine
which findings are still open, fixed, partially fixed, superseded, no
longer relevant, or not independently verified. **The previous audit
baseline is not permission to skip a new full audit.**

## 4. Known findings requiring re-verification

(Re-checked against the exact current commit and real environment, not
treated as final conclusions.)

### 4.1 Documentation governance

Markdown inventory vs. `DOCUMENT-SCOPE.md` disagreement; stale generated
`.repo/STATUS.md`; documents describing different phases/statuses;
`engineering/MASTER-GOAL.md` and `engineering/OWNER-AMENDMENTS.md`
conflicting with current owner requirements; `SKB_KNOWLEDGE_SYNC.md` /
`SKB_KNOWLEDGE_RETURN.md` purpose overlap; `AI_ASSISTANT.md` referencing an
absent `AGENT_NAVIGATION.md`; agent guidance depending on external SKB docs
not available to every agent. Resolve through a self-contained, authoritative
documentation and agent-instruction system. Do not hand-edit generated
`.repo/` files — use the supported repository knowledge synchronization
mechanism.

### 4.2 Release and roadmap governance

Reconcile `CHANGELOG.md`, `docs/project/RELEASE-STATUS.md`,
`docs/project/IMPLEMENTATION-STATUS.md`, `docs/project/PROJECT-ROADMAP.md`,
`docs/project/NEXT-ACTIONS.md`, `docs/release-gates.json`,
`docs/next/IMPLEMENTATION-ROADMAP.md`, and existing V3 handoff/acceptance
records into one authoritative V3 final-release roadmap and an accurate
release-qualification system. Do not interpret an old release-gate result as
evidence the current V3 release is ready.

### 4.3 Native Manager

Inspect `lib/manager.sh`, `lib/managerd.py`, `lib/control_center.py`,
related schemas/tests, native display allocation, Control Center frontend,
service lifecycle docs, existing ADRs. Previously observed: read-only
Unix-socket manager operations exist; the socket service runs in the
foreground; a local browser-based Control Center exists; desktop start/stop
actions and durable job records exist; cancellation is not implemented;
full service supervision is not implemented; a complete native Android GUI
is not implemented; full diagnostics/manager coverage is incomplete. The
owner's final V3 scope requires these capabilities to be properly planned
and delivered.

### 4.4 Termux ecosystem integration

Inspect Termux, Termux:Boot, Termux:API integration. Final architecture must
support: optional manager startup after boot via Termux:Boot; enable/disable
from the native management interface; safe startup checks; restart/recovery;
Android notifications and relevant API integration where supported; graceful
operation when optional companion apps are unavailable. Do not assume root
or unrestricted background execution. Document every required Android
permission and user action.

### 4.5 Future home-server architecture

Keep the architecture extensible for future home-server management, local
web hosting, web-server lifecycle, network-service management, hosting
configuration, service monitoring — future extension points, not Phase 0
tasks.

### 4.6 Theme and wallpaper

Inspect `lib/theme.sh`, `lib/wallpaper.sh`, Green/Crimson theme assets,
wallpaper manifests/generation tools, shared color-token files, GTK3/GTK4
themes, XFWM decorations, XFCE panel/desktop config, Welcome Center styling.
**Required final behavior: Crimson should be the default Ternux appearance,
Green remains an available alternative.** The complete theme must apply
consistently across all Ternux-managed desktop components. Investigate why
the Desktop Settings wallpaper gallery does not expose Crimson colorways as
expected. Do not confuse asset existence with successful GUI integration.

### 4.7 Installer interface

Inspect `lib/ui.sh`, `lib/core.sh`, `lib/phases.sh`, installer entry points,
progress-event collection, download wrappers, log handling, terminal
geometry, UI rendering tests. Intended design: professional terminal UI;
distinctive graffiti-style branding; FIGlet-based or equivalent typography;
proper hierarchy/spacing; consistent borders/colors; smooth but restrained
animation; fixed overall progress plus independent per-download/package
progress; persistent progress visibility; advanced log viewer; adaptive
terminal layouts. Research viable TUI approaches compatible with Termux
ARM64; do not adopt a large new framework without evaluating cost/compatibility.

### 4.8 CLI architecture

Inspect every command and output path; preserve both `ternux` and `tx`.
Audit dispatch, help generation, aliases, JSON output, interactive prompts,
error messages, exit codes, two-column formatting, multiline wrapping,
terminal resizing, progress/log output. Target: a unified structured CLI
presentation architecture, readable at narrow mobile widths without
overlapping descriptions or losing alignment.

### 4.9 Installation performance

Investigate the reported slow font-configuration step; inspect
`tnx_phase_audio_fonts()` and its invocation order. Measure separately:
package-index update, package installation, locale generation, font
download, archive extraction, font-cache rebuild, subsequent configuration.
Identify the true bottleneck per package family. Do not remove required
fonts/locale functionality merely to reduce install time.

### 4.10 Security and reliability

Recheck mutable-source recovery, installer bootstrap integrity, uninstaller
safety, startup-password storage, password migration, update transaction,
rollback, backup retention, interrupted downloads, archive extraction,
symlink handling, ownership checks, service recovery, startup recovery,
guest-data preservation. Previously identified, needing re-verification:
mutable `main` recovery in the direct-pipe uninstaller path; salted
single-SHA-256 startup-password verification; mutable Firefox ESR download
URL; unpinned Powerlevel10k clone; unbounded update-backup retention. Record
only findings confirmed against current source.

### 4.11 Website and SEO

Inspect the live website and current source: `src/pages/index.astro`,
`src/pages/bn/index.astro`, `src/layouts/SiteLayout.astro`, navigation, CSS,
`docs/SEO.md`, `robots.txt`, `sitemap.xml`, Open Graph assets, deployment
workflows. Audit for content accuracy, visual quality, English/Bengali
parity, SEO, mobile responsiveness. Preserve existing SEO value: keywords,
canonical URLs, Search Console verification if present, HTML verification
file if present, sitemap, robots rules, OG/Twitter metadata, JSON-LD,
indexed page structure. The repository's SEO notes and the owner's reported
Search Console verification are inconsistent — search the actual repository
and deployed HTML for the existing verification mechanism; never invent,
overwrite, or remove a verification token; if it cannot be located, record
the issue and request owner input. Website redesign/deployment belongs to a
later approved phase.

## 5. Real device and distribution verification

Owner reports four guest distributions currently installed: Debian, Ubuntu,
Kali Linux, Arch Linux. Verify the actual live installation on the real
Termux host first; do not rely on the older environment baseline. The
repository's maintained compatibility documentation also references
Alpine — keep the distinction between the owner's installed guests and the
project's advertised supported profiles; do not claim Arch support merely
because an Arch guest is installed. If Alpine is not currently installed, do
not install it during this audit without approval; use existing CI/recorded
evidence where available.

For each guest: OS release, architecture, package manager, installed Ternux
components, desktop startup, display, theme, wallpaper, audio, graphics,
keyboard/input, application integration, logs, recovery behavior. Capture
screenshots/logs when useful.

**Environment safety — do not:** uninstall existing guests; delete user
data; reinstall the native manager; replace working Termux components;
change existing display ownership; reconfigure Android permissions
unnecessarily; reboot without approval; download large assets without
evaluating/approving necessity. Any live theme/GUI test must be reversible —
record initial settings and restore after. If direct host access is
unavailable, provide exact commands for the owner to run and record results
as pending physical-device verification.

## 6. Multi-agent development governance

Three agent environments will use this project: Claude Code, OpenAI Codex,
AI Arena Agent Mode. The shared documentation system must support all
three.

**Direct-access agents** (Claude Code, Codex) may have direct access to the
real Termux host/dev environment; use it for testing/implementation in
approved phases.

**Repository-only agent** (AI Arena Agent Mode) works in an isolated
environment without the real Termux host: work with the repository, use
isolated tests, record environment limitations, never claim real-device
verification, provide exact manual-verification commands, wait for
owner-provided results where physical testing is necessary.

**Common source of truth:** one repository-based agent instruction system
(see [AGENT-INSTRUCTIONS.md](AGENT-INSTRUCTIONS.md)) defining project
authority, source of truth, current phase, task selection, implementation
boundaries, testing rules, evidence requirements, handoff protocol, conflict
resolution, documentation-update requirements — self-contained within the
Ternux repository. Do not require an agent to have access to an external
knowledge repository simply to understand or continue Ternux development.
Existing external knowledge-sync integration (SKB, for Claude Code sessions
specifically) may remain optional.

## 7. Canonical documentation reconstruction

After the audit, consolidate documentation into the smallest practical
authoritative structure, inspecting existing docs before creating new ones:

- **Identity/architecture:** Project Overview, System Architecture,
  Component Architecture, Repository Structure, Native Android Architecture,
  CLI Architecture, Installer Architecture, Theme Architecture, Service
  Architecture, Security Model.
- **Development management:** Master Requirements, V3 Roadmap, Phase-wise
  Implementation Plan, Task Registry, Bug Registry, Technical Debt, Risk
  Register, Decision Log, Testing and Evidence Matrix, Release Readiness.
- **Agent continuity:** Common Agent Instructions, Prompt Requirement
  Tracker, Current Development Status, Session Handoff, Continuation
  Instructions.

One canonical document per active topic; move duplicate information into
the correct document; keep useful technical evidence without letting
obsolete notes become competing instructions. Review and index the four
existing workload-specific handoffs; preserve unique technical evidence
rather than merging unrelated experiments into one document. Maintain
English and Bengali documentation consistently.

## 8. Prompt-based progress tracking

Store the complete Master Requirements in the repository
([REQUIREMENTS-TRACKER.md](REQUIREMENTS-TRACKER.md)). Every requirement gets
a unique ID (e.g. `AUDIT-001`, `DOC-001`, `CLI-001`, `INSTALLER-001`,
`THEME-001`, `MANAGER-001`, `SECURITY-001`, `WEBSITE-001`, `RELEASE-001`),
mapped to: development phase, task ID, relevant files, acceptance criteria,
test requirements, evidence, completion status. Update the tracker whenever
a requirement changes state, using: `NOT_STARTED`, `IN_PROGRESS`, `BLOCKED`,
`IMPLEMENTED`, `TESTING`, `VERIFIED`, `COMPLETED`, `DEFERRED`. A requirement
is not complete just because its source code exists — acceptance criteria
and required tests must pass.

## 9. Phased development roadmap

- **Phase 0** — Audit and Documentation.
- **Phase 1** — Security and Reliability (installation, password, update,
  recovery, transaction, uninstallation).
- **Phase 2** — Native Manager and Service Architecture (typed native
  management core, lifecycle APIs, supervision, startup, recovery,
  Termux:Boot integration).
- **Phase 3** — Native GUI and Control Center (actual native-side graphical
  management experience, complete management workflows).
- **Phase 4** — CLI and Installer (presentation system, installer UI,
  branding, progress reporting, logs).
- **Phase 5** — Theme and Desktop Experience (Crimson default, Green
  alternative, shared color tokens, wallpaper integration, Welcome Center,
  window rendering).
- **Phase 6** — Distribution and Compatibility (qualify supported guests,
  document exact compatibility limits).
- **Phase 7** — Website and Documentation Publication (redesign, preserve
  SEO, bilingual content, verified public docs).
- **Phase 8** — Final Qualification (full regression, device, GUI, security,
  installation, update, recovery, release tests).

These are proposed planning groups — reorder/subdivide when actual
dependencies require it. Do not automatically start any implementation
phase during Phase 0.

## 10. Testing and release requirements

Inspect and reuse existing test infrastructure (`tests/focused.sh`,
`tests/manager_service.py`, `tests/control_center.py`, `tests/ui_render.py`,
`tests/palette_consistency.py`, `tests/docs_check.py`,
`tests/release_gates.py`, `tests/update_transaction.sh`,
`tests/audio_fonts_recovery.sh`, and others actually wired into CI). Test
the exact current commit. Distinguish static analysis, unit, integration,
CI, isolated-GUI, real-device, and human-visual-verification tests. Every
test report must record its environment. The final V3 release needs a
separate, current, evidence-backed release gate. Do not declare the project
release-ready merely because CI passes. Do not publish a release, change the
version, or deploy the production website during Phase 0.

## 11. Phase 0 execution restrictions

**May do:** inspect every repository area; run safe read-only diagnostics;
run non-destructive tests; conduct reversible visual tests; inspect existing
architecture; research implementation alternatives; create audit reports;
reconcile/consolidate documentation; establish canonical project tracking;
create the development roadmap; prepare the multi-agent handoff system;
update project documentation as required to establish the canonical system.

**Must not:** implement new features; rewrite CLI or installer code; change
the default theme; implement the Native Manager; replace the Control
Center; rewrite service architecture; redesign or publish the website;
modify security-critical code; delete existing working components; remove
existing guests; publish releases or packages; deploy production changes.
If a finding requires a source fix, document it with evidence and assign it
to the appropriate future phase.

## 12. Phase 0 final deliverables

Complete repository inventory; file-by-file semantic review status;
architecture audit; documentation-to-source reconciliation; implementation
matrix; confirmed bug register; potential-issue register; security/
reliability assessment; CLI and installer assessment; theme/GUI assessment;
Native Manager assessment; Termux integration assessment; four-guest
compatibility report; installation-performance assessment; website/SEO
assessment; canonical documentation structure; updated authoritative project
documentation; multi-agent instruction system; prompt requirement tracker;
phase-wise V3 roadmap; testing/release-readiness baseline; a complete
continuation handoff for the next agent. Every important finding identifies
affected files and line numbers. State clearly which checks could not be
performed. Never fabricate testing evidence.

## 13. Mandatory approval gate

After Phase 0: run documentation validation; verify internal links; verify
bilingual structure; verify the canonical documentation index; verify
requirement tracking; verify handoff/continuation instructions; verify no
feature implementation occurred; present the complete report and repository
change summary. **Then stop.** Do not automatically begin Phase 1. Ask the
owner to review and approve before any further implementation. Only after
explicit approval may the next phase begin.

## Final directive

The job is not to maximize the amount of code changed in one session. The
job is to make Ternux development accurate, controlled, traceable, and
sustainable across multiple sessions and multiple AI agents. Treat
repository evidence as authoritative for implementation, live-device
evidence as authoritative for actual runtime behavior, and the latest owner
instructions as authoritative for project direction.
