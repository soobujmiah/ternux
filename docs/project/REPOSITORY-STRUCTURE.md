---
title: "Ternux repository structure"
description: "Top-level directory map of the ternux repository: what lives where, and why."
lang: "en"
---

## Ternux repository structure

This is an orientation map for a new contributor or agent, not a build
manifest. It describes what each top-level directory is *for*; it does not
enumerate every file. Cross-reference [SYSTEM-ARCHITECTURE.md](SYSTEM-ARCHITECTURE.md)
and [COMPONENT-ARCHITECTURE.md](COMPONENT-ARCHITECTURE.md) for how the pieces
under `bin/` and `lib/` actually interact at runtime.

## Shipped product (what `install.sh`/the APT package installs)

| Path | Contents |
|---|---|
| `bin/ternux` | The CLI entry point. Lazy-loads `lib/*.sh` modules by command name. Also invoked as `tx` (symlinked/aliased). |
| `bin/tx` | Same binary as `bin/ternux`; the short alias users actually type. |
| `bin/ternux-guest` | The companion script installed *inside* each PRoot guest (`/usr/local/bin/ternux`), not run on the host. |
| `bin/ternux-shell-shortcut` | One script, multiple names (`db`, `dbr`, `ub`, `kali`, `alp`, etc. — symlinked per-shortcut); dispatches on `$0`'s basename. |
| `lib/core.sh` | Shared utilities, I/O helpers, version info, JSON/CLI framework. Sourced first by everything else. |
| `lib/phases.sh` | The install phase sequence (`phase_preflight` through `phase_verify`) and resume logic. |
| `lib/desktop.sh` | Desktop lifecycle: start/stop/restart/status, process-identity tracking (`tnx_process_is_live`, `tnx_signal_process_group`), X11 socket handling. |
| `lib/manager.sh` + `lib/manager/{adb,backup,ssh,cron}.sh` + `lib/manager/backup_restore.py` | The native Manager: typed `manager.*` operations, display migration, service supervision. See [SERVICE-ARCHITECTURE.md](SERVICE-ARCHITECTURE.md). |
| `lib/managerd.py` | Optional read-only Unix-socket status daemon, supervised by `tx manager start/stop`. |
| `lib/control_center.py` + `lib/control-center/` | `tx control`'s loopback browser dashboard: Python HTTP backend + static `index.html`/`app.js`/`app.css`. |
| `lib/ternux-gui.py` | `tx gui`'s native GTK3 Manager window (display `:0`). |
| `lib/ternux-welcome.sh` + `lib/ternux-welcome-gui.py` | The native XFCE panel's "Welcome Center" entry point (shell wrapper + GTK window). |
| `lib/distro.sh`, `lib/backend.sh`, `lib/theme.sh`, `lib/wallpaper.sh`, `lib/permissions.sh`, `lib/doctor.sh`, `lib/repair.sh`, `lib/benchmark.sh`, `lib/info.sh`, `lib/logs.sh`, `lib/profile.sh`, `lib/state.sh`, `lib/storage.sh`, `lib/auth.sh`, `lib/password.sh`, `lib/update.sh`, `lib/uninstall.sh`, `lib/extension.sh`, `lib/workload-registry.sh`, `lib/help.sh`, `lib/ui.sh`, `lib/detect.sh` | One module per `tx <command>` family (`tx distro`, `tx backend`/`tx gpu`, `tx theme`, `tx wallpaper`, `tx mic`/`tx cam`, `tx doctor`, `tx repair`, `tx benchmark`, `tx info`, `tx logs`, …), lazy-loaded by `bin/ternux`'s `_tnx_use`. |
| `lib/ternux-assets/` | Themes (Green/Crimson XFWM/GTK), icons, wallpapers, and small compiled helpers (e.g. the ARM64 PRoot `faccessat` shim) installed alongside the libraries. |
| `lib/ternux-camera.py`, `lib/ternux-recorder.py`, `lib/ternux-flashlight.py`, `lib/ternux-panel-shortcuts.sh`, `lib/ternux-window-fit.lua`, `lib/ternux-install-firefox-esr.sh` | Single-purpose helper scripts invoked by specific features (Android camera/mic capture, XFCE panel shortcuts, window-geometry correction, a pinned Firefox ESR installer). |
| `lib/licenses/` | Vendored upstream license/attribution bundles (e.g. the pinned Mesa build) shipped for compliance, not application logic. |
| `install.sh`, `uninstall.sh` | Standalone entry points. Each either delegates to an already-installed `ternux` CLI, runs the local repo checkout directly, or (the `curl \| bash` path) downloads one pinned, SHA-256-verified source archive. See [INSTALLER-ARCHITECTURE.md](INSTALLER-ARCHITECTURE.md). |

## Packaging and distribution

| Path | Contents |
|---|---|
| `packaging/termux/` | The Termux APT package build: `build.sh` (package the CLI/lib tree), `build-repository.sh`/`bootstrap-repository.sh` (APT repo + signing), `manifest.json` (the authoritative installed-file list — every `lib/*.sh`/`.py` file must be registered here or it isn't shipped). |
| `packaging/workloads.json` + `.schema.json` | The optional-workload catalog (`tx install --with-llm`, etc.) and its schema. |
| `packaging/stable-diffusion/components.json` | License/component manifest for the Stable Diffusion optional workload extension. |

## Documentation (bilingual: `docs/` ↔ `bn/docs/`)

| Path | Contents |
|---|---|
| `docs/*.md` | User-facing published docs (installation, CLI reference, troubleshooting, architecture overview, release status). Bilingual; see [DOCUMENT-SCOPE.md](../DOCUMENT-SCOPE.md) for the English/Bengali mirror inventory. |
| `docs/project/*.md` | Internal governance/engineering docs: this file, the requirements tracker, agent instructions, the master assignment, device verification log, known limitations. English-only by current convention; whether that's a deliberate policy or just an unaddressed gap is DOC-005, still open. |
| `docs/audit/*.md` | Dated audit snapshots (file-review status, security/reliability audits, feature matrices, the ternuxx-consolidation sub-tree). Historical evidence — never silently rewritten to match current `main`; superseded by a *new dated* audit, not an edit. |
| `docs/next/architecture/*.md` | **Forward-looking proposals only** — ADRs and a "Next Version" design tree. Explicitly not documentation of the actual shipped v3 architecture (that's what `DOC-006`, i.e. this document and its siblings, is for). |
| `docs/release/*.md` | Historical release reports and reconciliation records, kept for provenance. |
| `bn/` | Mirrors `docs/`'s structure one level down (`bn/docs/...`, `bn/CHANGELOG.md`, etc.) for every page `docs/DOCUMENT-SCOPE.md` marks as bilingual. |

## Tests

| Path | Contents |
|---|---|
| `tests/*.sh`, `tests/*.py` | ~77 test files, most wired into `tests/focused.sh` (the aggregate suite) or directly into `.github/workflows/ci.yml`. Dependency-free by convention — no test framework beyond Python's `unittest`/plain bash `TAP`-style `ok`/`not_ok` helpers. |
| `tests/fixtures/` | Static fixture data used by specific tests. |

## Website (Astro static site, published to GitHub Pages)

| Path | Contents |
|---|---|
| `src/pages/`, `src/pages/bn/`, `src/pages/docs/` | Astro routes. `[...slug].astro` under `docs/` renders every `docs/*.md`/`bn/docs/*.md` file through a shared layout. |
| `src/components/`, `src/layouts/` | Shared Astro components (benchmarks panels, workstation diagram) and the page shell (`SiteLayout.astro`). |
| `src/lib/content.ts` | The markdown-to-page pipeline: discovers pages, computes URLs, front-matter parsing. |
| `src/data/navigation.ts` | The docs sidebar's navigation tree (also checked against actual tracked Markdown by `tests/document_scope.py`-adjacent checks). |
| `src/styles/` | Global CSS. |
| `scripts/finalize-site.mjs` | Post-build step: fixes up `docs.html`→`docs/index.html`-style directory URLs and generates `sitemap.xml` with `en`/`bn`/`x-default` alternates for every route pair it finds. |
| `astro.config.mjs`, `_config.yml` | Astro build config and the canonical host/baseurl record `tests/docs_check.py` checks against. |
| `dist/` | Build output. Gitignored; never committed. |

## Project-adjacent research and provenance

| Path | Contents |
|---|---|
| `engineering/` | The owner's own master-goal/amendment notes and website-design brief — upstream of `docs/project/MASTER-ASSIGNMENT.md`, not duplicated into it. |
| `experiments/` | Exploratory, not-yet-productionized work (e.g. HTP/QNN candidate backends, a cartoon-pipeline and short-film experiment). Not shipped; not covered by the main test suite. |
| `guides/`, `handoffs/` | Dated device-evidence write-ups and qualification handoff notes for specific optional workloads (llama.cpp Vulkan/HTP, Stable Diffusion). Feed `docs/BENCHMARKS.md`/`docs/WORKLOADS.md`, not published directly. |
| `tools/` | Build-time/maintenance scripts: icon generators, the canonical theme-palette source (`ternux_palette.py`, see [THEME-ARCHITECTURE.md](THEME-ARCHITECTURE.md)), license-bundle builders, a Blender GPU MCP helper. Not installed; not part of the shipped product. |
| `assets/`, `brand/`, `public/` | Fonts, images, and brand SVGs used by the website and/or bundled into the installed theme assets. |
| `share/` | Shell completion (`ternux-completion.bash`), `terfetch` (the installer's post-install system-info banner), and misc templates. |
| `schemas/` | JSON Schemas for internal event/registry formats (`.repo/`'s own state tracking), independent of the `docs/next/architecture/schemas/` API-contract schemas. |
| `.repo/` | Generated, deterministic repository-state tracking (`STATUS.md`, `project.yaml`, `events/`), refreshed only by its own CI workflow (`Repo Knowledge Sync`) — never hand-edited. |

## What's deliberately not here

- No `ternuxx` runtime dependency anywhere in `lib/` — `soobujmiah/ternuxx` was a separate project, retired 2026-12-09 after folding its relevant findings into `docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.md`. Mentions of it elsewhere are provenance comments, not imports.
- No Docker, no CI-only build tooling checked into the shipped product — `packaging/termux/` targets a real Termux device's own `dpkg`/`apt`, not a container.
