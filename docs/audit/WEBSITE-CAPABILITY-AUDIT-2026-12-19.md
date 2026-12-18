# Ternux website capability audit — 2026-12-19

**Source baseline:** `main` at `adef7ffbfc2d3354f936b599713895f398237846`  
**Purpose:** establish current, source-backed product facts for the complete website redesign.  
**Method:** inspect the current Git tree, public README, implementation modules, tests, architecture/service documents, device-verification records, workload documentation, and the benchmark record. This is a website/product-surface audit, not a new independent security audit or a fresh physical-device test.

## Repository snapshot

The recursive Git tree contains **2,192 tracked file blobs** (2,337 tree entries including directories). The generated `.repo/` state accounts for 874 files. The largest implementation/documentation areas are:

| Area | Tracked files |
|---|---:|
| `.repo/` generated repository state | 874 |
| `lib/` runtime, manager, installer and desktop modules | 620 |
| `docs/` English technical documentation | 141 |
| `bn/` Bengali documentation and site content | 80 |
| `tests/` automated test files | 81 |
| `experiments/` benchmark and research records | 65 |
| `src/` Astro website source | 59 |
| `tools/` project tooling | 32 |
| `.github/` workflows and repository automation | 19 |

The source is not a small installer wrapper. It contains a modular Bash CLI/runtime, a large installer and workload system, distribution recipes, desktop/graphics integration, management surfaces, optional extension infrastructure, Python helpers, a substantial automated test suite, and a bilingual Astro website.

## Product definition

Ternux is a **rootless ARM64 Linux workstation environment for Android**, built on native Termux and PRoot-managed Linux guests. Android remains the host OS and kernel. Ternux does not replace Android, unlock the bootloader, install kernel modules, or provide kernel-container isolation.

The user-facing product has four connected layers:

1. **Android host:** Android app sandbox, hardware, kernel, power policy and process limits.
2. **Termux host environment:** native ARM64 CLI, installer, services, display/audio bridges and process supervision.
3. **Linux guests:** PRoot user-space distributions, each with its own filesystem, package family, profile and desktop lifecycle.
4. **Desktop and workloads:** Xfce through Termux:X11, Mesa graphics routes, development/creative tools and optional local compute.

The project is local-first. Model weights and large user data are not bundled with the runtime; optional workload downloads and shared-storage access require the user's own device storage and permissions.

## Capability matrix — current source, not release history

| Capability | Current implementation | Evidence class / public wording |
|---|---|---|
| Rootless ARM64 Linux | Termux host plus PRoot guests; no root, bootloader change or kernel patch | **Core / implemented.** PRoot is not a security boundary and does not bypass Android restrictions. |
| Maintained desktop profiles | Debian, Ubuntu, Kali Linux and Alpine have Ternux desktop recipes and are the four owner-maintained profiles | **Maintained.** Debian is the documented default. Qualification is device- and test-scope-specific. |
| Additional distribution recipes | Eleven additional named recipes are present in the catalog; generic OCI images can be installed as shell-only guests | **Available with limits.** Do not call these eleven profiles maintained or device-qualified desktop profiles. |
| Guest lifecycle | Install, resume, list, start, stop, restart, shell/exec, verify and remove managed guests; guest displays have independent assignments | **Implemented.** Generic images without a Ternux desktop recipe are shell-only. |
| Xfce desktop | Guest Xfce sessions render through Termux:X11; PulseAudio routes audio; per-window fit logic and multiple guest displays are implemented | **Implemented, device-dependent.** Android background/power policy can interrupt sessions. |
| Bengali input and fonts | Debian/Ubuntu APT profiles include Noto fonts and Avro input; Alpine uses a separately pinned IBus m17n Avro engine | **Implemented in named recipes.** Exact behavior remains package-family dependent. |
| Graphics acceleration | Guest Mesa Zink/Freedreno/Turnip route where supported; VirGL compatibility route; software rendering remains a fallback. Native Termux GUI also probes optional host Mesa packages | **Device-dependent.** Renderer must be checked with `glxinfo -B`; opening a desktop does not prove GPU acceleration. |
| Blender / 3D | Blender EEVEE Next, headless render workflow, MPFB2 character workflow and local Blender GPU MCP tools exist | **Measured on the reference device.** Cycles GPU is not established; bounded renders are not a multi-hour thermal guarantee. |
| Local LLM inference | Checksum-verified llama.cpp CPU + Vulkan extension; user-supplied GGUF weights | **Optional / measured.** 2026-12-15: Qwen2.5 0.5B-named Q4_0, 10-minute Adreno 825 Vulkan run averaged 35.1 tok/s; 25/25 layers remained on Vulkan. One device/model/workload only. |
| Stable Diffusion | Checksum-verified CPU + Vulkan extension preview; user-supplied model weights | **Preview / bounded verified output.** One 512×512, 10-step Adreno Vulkan sample completed in 92.91 s and repeated its output hash. This is not general image-quality or multi-model qualification. |
| Hexagon HTP / QNN | Research helpers and local artifacts exist; the managed `llama-htp-experimental` install is disabled because the public release lacks its broker/launcher | **Experimental / unsupported.** The 2026-12-15 local 10-minute HTP run averaged 50.5 tok/s but showed probable thermal decline with uncontrolled concurrent workloads; operator and numerical-correctness gates remain open. Do not advertise supported NPU acceleration. |
| Installer | Pinned source bootstrap, interactive guest/workload selection, resumable phases, live package progress, logs and completion summary | **Implemented.** Stable Termux APT package channel is currently unavailable; the pinned source installer is the supported route. |
| CLI diagnostics and recovery | `info`, `status`, `doctor`, `verify`, `repair`, logs, graphics/backend controls, workload/extension management and JSON output | **Implemented.** Individual repair actions are bounded; diagnostics do not override Android policy. |
| Themes and wallpapers | Green and Crimson colorways, live theme switching, 15 wallpaper concepts in both colorways, per-guest selection | **Implemented.** GTK applications already open may need reopening to reload GTK styling. |
| Welcome Center and app integration | First-run GTK Welcome Center; Firefox ESR, file/document/media utilities, camera still capture and sound recording integrations | **Implemented with boundaries.** Camera is on-demand still capture via Termux:API, not a live V4L2 webcam stream. |
| Native GTK Manager | Local GTK3 UI on native Termux display; guest start/stop/restart, manager service controls, Termux:Boot toggle and GPU backend controls | **Implemented, scoped.** It is not a complete guest installation/uninstallation wizard or a full replacement for the CLI. |
| Browser Control Center | Loopback-only browser dashboard; state-bound plan/confirmation for guest start/stop; durable jobs, idempotency, cancellation and interrupted-job recovery | **Implemented, scoped.** It only exposes the defined guest lifecycle actions; it is not a remote/LAN web panel. |
| Manager socket service | Optional Unix-socket service with four read-only operations; supervised restart policy and optional Termux:Boot startup | **Implemented, read-only transport.** Do not confuse the socket's four operations with the broader CLI manager registry. |
| Manager operations | CLI registry includes status, guests, displays, capabilities, ADB/SSH/cron diagnostics, backup, display migration and service/boot controls; backup, SSH and cron have narrowly scoped mutating subcommands | **Implemented, bounded.** Backup covers allowlisted Ternux configuration, not guest root filesystems. SSH service is loopback-only; cron currently supports the single Ternux-owned `backup-create` job. |
| Android storage | Managed guests can access Android shared storage when Termux permission is granted; one-off guest execution supports `--no-shared-storage` | **Implemented with privacy implications.** Explain the default mount and opt-out rather than implying storage is isolated by default. |
| ADT integration | Android SDK/NDK tool workloads and a build-to-device workflow on the shared Termux + PRoot host | **Partial qualification.** The build-to-device path from inside the Xfce session is not formally tested. |

## Current device evidence

The current benchmark record is explicit that measurements are from one configured **Redmi Turbo 4 Pro / SM8735 / Adreno 825** device. The device-verification history records Android 16 and real-device checks, including four managed guest profiles, graphics and audio observations, desktop/window behavior, and real CLI manager spot checks. It does not establish universal Android/SoC compatibility.

Selected current measurements:

- **llama.cpp Vulkan, 2026-12-15:** Qwen2.5 0.5B-named Q4_0, 276 batches over 600 seconds, 35.1 tokens/s sustained average; all 25/25 layers stayed on Adreno 825 Vulkan. Post-cooldown throughput recovered to 102.8% of baseline. This is a measured workload, not a general performance guarantee.
- **Hexagon HTP, 2026-12-15:** locally assembled experimental path, 379 batches over 600 seconds, 50.5 tokens/s average. The managed extension is disabled; the run showed probable thermal throttling under uncontrolled concurrent device use, and broader operator/numerical correctness remains unqualified.
- **Blender EEVEE Next:** 600-frame render mean 1.49 s/frame; a 648-frame short averaged 1.126 s/frame; a 1,440-frame narrative render averaged 1.944 s/frame. MPFB2 2.0.18 / Blender 4.3.2 character build and render evidence includes 0.4 s base mesh, 3.9 s full character build, 3.8 s 540×960 frame, and about 7.5 minutes for a 120-frame, five-second shot.
- **Stable Diffusion Vulkan:** one 512×512, 10-step image in 92.91 seconds with tiled Vulkan VAE; a second clean-guest run matched the output hash. One model and device only.

Source records: `docs/BENCHMARKS.md`, `docs/audit/DEVICE-VERIFICATION.md`, `experiments/sustained-vulkan-inference/README.md`, `experiments/htp-qwen0.5b-baseline-2026-12-15/README.md`, and the Blender experiment records.

## Website findings that the redesign must resolve

1. **Version-led marketing is the wrong product story.** The homepage has a v3.0.0 release strip and the releases page is organized around numbered versions. Replace these surfaces with capability, workflow and evidence-led content. Historical changelog/release records may remain in the repository as archives, but should not define the product navigation or homepage.
2. **Stale manager claims.** The homepage/capability/about copy still describes the native Manager and Control Center as partial previews and the manager surface as four read-only commands. Current source includes a GTK Manager, supervised optional socket service, a loopback browser Control Center with cancellable guest actions, and a broader CLI manager registry. Each surface must be described separately and with its actual scope.
3. **Outdated benchmark presentation.** The homepage's interactive compute panel uses an older 1.5B benchmark snapshot. Use the 2026-12-15 sustained Vulkan record and clearly label HTP as experimental/unsupported; do not convert a research result into a supported product claim.
4. **Installation pin drift.** The homepage, installation page and canonical Markdown guide have carried different source commit pins. Website commands must be sourced from the current canonical installation instructions, not copied independently into multiple pages. Prefer a single link to the full installation guide over duplicated bootstrap commands on the homepage.
5. **Bilingual navigation defect.** The shared layout previously generated English primary-navigation paths even on Bengali pages. The redesign must keep the reader inside the Bengali route family and preserve reciprocal `hreflang` links.
6. **SEO semantics.** The old shared layout described every non-article route as a `SoftwareApplication`. Use `SoftwareApplication` only for the product/home route, `WebPage` for overview routes, `TechArticle` for documentation, and `BreadcrumbList` for real breadcrumb trails. Do not duplicate the brand name in page titles.
7. **Legacy CSS cascade.** The site imports several historical design layers. A new visual system must be applied consistently to the header, footer, home, overview pages, distribution details, documentation, error pages, mobile navigation and interactive evidence components—not just added as a small override to the old homepage.
8. **Bilingual parity.** English and Bengali pages must communicate the same capabilities, evidence status, limitations and calls to action. The Bengali roadmap card previously pointed to a different document than its English counterpart.
9. **Deployment is manual.** `.github/workflows/deploy.yml` is workflow-dispatch-only. Merging website source does not itself publish GitHub Pages; production deployment must be a separate, intentional action.

## Editorial rules for the new site

- Lead with **what Ternux does**, not a release number or roadmap milestone.
- Organize by real user outcomes: Linux environments, desktop experience, development, graphics/3D, local AI, device integration, system management and evidence.
- Separate maintained profiles from additional recipes; never imply every catalog entry is qualified.
- Separate implemented, measured, optional, partial and experimental capabilities.
- Attach device, workload and evidence boundaries to every performance number.
- Do not describe HTP/QNN as supported NPU acceleration.
- Do not describe the PRoot guest as a security boundary or claim universal compatibility.
- Explain that the APT package channel is unavailable and that the pinned source installer is the current route.
- Keep technical documentation, historical release records and detailed audit artifacts available without making version history the product's main narrative.

## Redesign implementation record

The findings above describe the baseline before the redesign branch. The implementation branch now addresses the public-site findings as follows:

| Baseline finding | Redesign treatment |
|---|---|
| Version-led homepage and release navigation | Replaced the release-history route with /evidence/; the product navigation now leads with capabilities and measured workloads. Historical changelog and release archives remain in source control, not as public product routes. |
| Inaccurate management-surface claims | Rewrote platform, architecture and service documentation to distinguish the complete CLI, Native GTK Manager, loopback Browser Control Center and optional read-only manager socket. |
| Stale local-inference figures and HTP wording | Updated compute panels and evidence copy to the 2026-12-15 sustained Vulkan record; HTP remains research-only, managed installation disabled, with its broker/launcher and correctness/thermal gates disclosed. |
| Installer pin duplication and drift | Removed installer commands from both homepages; they link to the canonical installation guide. English and Bengali installation routes now share the same pinned curl/wget fallback command. |
| Bilingual route/navigation parity | Updated shared navigation, evidence and qualification routes, reciprocal language metadata and Bengali architecture/service documentation. |
| SEO and archive discovery | Current accelerator qualification is a public documentation page; historical planning/release trees are source-only or noindex and excluded from sitemap/navigation. |
| Legacy visual cascade | Added one responsive graphite/green identity layer across global navigation, homepage, overview pages, capability cards, architecture, distribution details, evidence panels, documentation cards, code blocks, footer and mobile layouts. |

This implementation record is not a claim of production deployment. Build, source/documentation checks, browser qualification and repository contracts must pass on the final PR head; merge and GitHub Pages deployment remain separate actions.
