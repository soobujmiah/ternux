# ternux documentation source

The root README is the concise install and basic-usage entry point. The bilingual
website homes introduce Ternux's device architecture and verified workloads.
This directory contains the technical reference and published documentation pages. The Bengali mirror
is [`bn/docs/`](../bn/docs/README.md); behavior, commands and warnings must stay
aligned across the paired pages.

The GitHub repository is the canonical home for deep technical documentation.
The website landing page and root README provide the same compact install and
basic-usage path, then link here for details.

## Information architecture

| Section | Pages |
|---|---|
| Start here | `index.md`, `QUICK-START.md`, `INSTALLATION.md`, `MANUAL.md` |
| Project story | [`ORIGIN.md`](ORIGIN.md) — English account of the mobile-only computing journey and the Ternux/ADT projects |
| Current capability and project direction | [`project/IMPLEMENTATION-STATUS.md`](project/IMPLEMENTATION-STATUS.md) is the current source-backed capability matrix; [`project/PROJECT-ROADMAP.md`](project/PROJECT-ROADMAP.md) tracks engineering priorities and qualification gaps; [`project/SERVICE-ARCHITECTURE.md`](project/SERVICE-ARCHITECTURE.md) describes the current management surfaces. Historical release and planning archives remain in source control only; they are not built as public website routes or product navigation. |
| Platform architecture and evidence | [`ARCHITECTURE.md`](ARCHITECTURE.md), [`project/SYSTEM-ARCHITECTURE.md`](project/SYSTEM-ARCHITECTURE.md), [`project/SERVICE-ARCHITECTURE.md`](project/SERVICE-ARCHITECTURE.md), and [`BENCHMARKS.md`](BENCHMARKS.md) describe the current system and measured workloads. |
| Repository-only audit evidence | [`audit/WEBSITE-CAPABILITY-AUDIT-2026-12-19.md`](audit/WEBSITE-CAPABILITY-AUDIT-2026-12-19.md) records the current source-backed website capability baseline. Earlier audits remain dated snapshots, not blanket device qualification claims. |
| Package distribution | [`TERMUX-APT.md`](TERMUX-APT.md) (repository trust and install); [`../packaging/termux/README.md`](../packaging/termux/README.md) (build and publish) |
| Repository deep guides | [`../guides/device-benchmark-evidence.md`](../guides/device-benchmark-evidence.md), [`../guides/llama-vulkan-extension.md`](../guides/llama-vulkan-extension.md), [`../guides/stable-diffusion-vulkan-extension.md`](../guides/stable-diffusion-vulkan-extension.md), [`../guides/llama-htp-experimental.md`](../guides/llama-htp-experimental.md), matching `../bn/guides/` pages (source repository only; not rendered on the website) |
| Operate | `USAGE.md`, `WORKLOADS.md`, `BLENDER-MCP.md`, `CONFIGURATION.md`, `GRAPHICS-PERSISTENCE.md`, [`ANDROID-PHANTOM-PROCESS.md`](ANDROID-PHANTOM-PROCESS.md), `TROUBLESHOOTING.md` |
| Understand | `ARCHITECTURE.md`, `BENCHMARKS.md`, `FAQ.md` |
| Reference | `CLI.md`, root `CHANGELOG.md`, root `CONTRIBUTING.md` |
| Document scope | [`DOCUMENT-SCOPE.md`](DOCUMENT-SCOPE.md) classifies current, historical, future, shared, deprecated, and review-needed material. |

`index.md` provides the documentation hub. Astro routes in `src/pages/` render
these sources at the established `.html` URLs; `src/data/navigation.ts` is the
shared bilingual navigation model. The current product identity is defined in
`assets/site-identity-2026.css` and applied across the homepage, overview pages,
documentation and error routes. Keep English and Bengali guides structurally
paired. The landing page introduces capabilities and links here for detail.

## Authoring contract

1. Use reciprocal `alt_url` front matter on every paired page.
2. Do not repeat the front-matter title as a body-level `#` heading; the site shell renders the single page `<h1>`.
3. Preserve commands, identifiers, numeric evidence, and warning severity in translation.
4. Classify results as **measured**, **observed**, **reported build**, or **untested**.
5. Never infer performance from a successful build or renderer detection alone.
6. Keep existing heading fragments stable, or update every inbound link.
7. Link workload/tool cards to the upstream repositories.
8. Update both landing pages, README maps, navigation data, and sitemap when relevant.
9. Run the validation listed in [`CONTRIBUTING.md`](../CONTRIBUTING.md).
10. Keep published benchmark pages to concise result summaries; put full device
    procedures, audit details, raw-log locations and dated experiment history in
    repository-only guides or experiment records, then link to that canonical
    detail instead of copying it into the site page.

## Build and documentation updates

CI automatically refreshes the machine-generated operational state in `.repo/`
after eligible builds on `main` (or a manual workflow dispatch). Pull-request
runs validate and report state but do not commit generated updates. CI cannot
infer human-authored explanations, decisions, limitations or reproduction
steps: update those canonical docs in the same change that alters the behavior.

The shared page shell is `src/layouts/SiteLayout.astro`; documentation pages use
`src/components/DocumentationLayout.astro`. `src/styles/site.css` preserves the
ordered style layers under `src/styles/`, and `site-refresh.css` holds the active
visual system. Content loading and route-safe link rewriting live in
`src/lib/content.ts`. Astro builds the static site into `dist/` for deployment by
`.github/workflows/deploy.yml`; production deployment runs only after an explicit
workflow dispatch. Keep the runtime light and respect reduced-motion preferences.
