# Ternux website

Architecture and maintenance notes for the official website served at
<https://soobujmiah.github.io/ternux/>. This is repository-only contributor
documentation; it is not part of the published site.

[বাংলা সংস্করণ](../../bn/docs/website/README.md)

## Stack

- **Astro 7** static site, no client framework. Source lives in `src/`,
  output in `dist/`.
- `astro.config.mjs` sets `site: https://soobujmiah.github.io`,
  `base: /ternux`, `build.format: "file"`, and `trailingSlash: "always"`.
  Top-level pages therefore publish as directory routes
  (`/ternux/platform/` → `dist/platform/index.html`).
- `npm run build` runs `astro build` and then
  `scripts/finalize-site.mjs`, which copies fonts and images, converts
  generated `docs.html` files to directory indexes, performs the 28
  directory-route copies declared in `directoryRoutes`, and writes
  `sitemap.xml` with `noindex`/404 exclusions plus `hreflang` alternates.

## Information architecture

| Area                   | English                                                     | Bengali                                         |
| ---------------------- | ----------------------------------------------------------- | ----------------------------------------------- |
| Landing                | `src/pages/index.astro`                                     | `src/pages/bn/index.astro`                      |
| Platform               | `src/pages/platform.astro`                                  | `src/pages/bn/platform.astro`                   |
| Distributions overview | `src/pages/distributions.astro`                             | `src/pages/bn/distributions.astro`              |
| Distribution detail    | `src/pages/distributions/{debian,ubuntu,kali,alpine}.astro` | `src/pages/bn/distributions/*.astro`            |
| Capabilities           | `src/pages/capabilities.astro`                              | `src/pages/bn/capabilities.astro`               |
| Architecture           | `src/pages/architecture.astro`                              | `src/pages/bn/architecture.astro`               |
| Installation           | `src/pages/installation.astro`                              | `src/pages/bn/installation.astro`               |
| Releases               | `src/pages/releases.astro`                                  | `src/pages/bn/releases.astro`                   |
| Community              | `src/pages/community.astro`                                 | `src/pages/bn/community.astro`                  |
| About                  | `src/pages/about.astro`                                     | `src/pages/bn/about.astro`                      |
| Documentation          | `src/pages/docs/**` (renders `docs/*.md`)                   | `src/pages/bn/docs/**` (renders `bn/docs/*.md`) |
| 404                    | `src/pages/404.astro`                                       | (shared, excluded from the sitemap)             |

Every top-level page must exist in both languages with reciprocal
`canonical`/`altUrl` props; `tests/docs_check.py` enforces the pairing,
the sitemap count, and the three `hreflang` alternates per URL.

## Design system

The visual language is "rack & rule": rectangular hairline panels,
monospace system chrome, numbered modules (`MOD-01`, `OPT-01`), blueprint
grids, window-chrome title bars, and LED status chips — a Linux-workstation
console aesthetic, not a marketing gradient site.

- `src/styles/tokens.css` is the single source of truth: fonts, both custom
  property families, type/layout/shape/elevation/gradient/motion/focus
  tokens (shape tokens are squared: `--r-sm` 2px … `--r-pill` 2px), the
  blueprint `--grid-line`, and semantic colors (deep green-tinted graphite
  surfaces with the phosphor-green accent of the product's Green colorway).
  `src/styles/site.css` imports it first.
- CSS cascade order in `SiteLayout.astro` is decisive: legacy layers
  (`site.css` → `site-refresh` → `site-redesign` → `site-v4` →
  `reconstruction`) load first, then `pages.css` (interior-only
  components), then `workstation.css` (the shared surfaces: topbar, footer,
  buttons, section heads/kickers, code, crumbs, docs shell, tables), and
  finally `home-console.css` (homepage-only `ws-*` classes: hero console
  readout, spec bar, profile/capability modules, pipeline, blueprint frame,
  rack units, bands, claims, install terminal). The last import wins on
  shared selectors — extend `workstation.css`/`home-console.css` rather
  than editing legacy layers.
- The homepages use fresh `ws-*` markup only. Do not reintroduce legacy
  homepage classes (`home-hero`, `proof-rail`, `matrix-title`,
  `device-orbit`, `distro-grid`, `capability-grid`, `install-layout`, …);
  they remain in legacy CSS only for historical layers.
- Do not add raw hex colors to component or page CSS. Semantic states keep
  their own tokens (`--ok`, `--warn`, `--danger`, `--cyan`, `--amber`).
- Shared components: `SiteLayout` (shell, nav, footer, copy handler,
  breadcrumbs JSON-LD), `DocumentationLayout` (docs shell, sidebar search,
  prev/next), `MarkdownPage`, `DistroDetail` (bilingual detail renderer
  fed by `src/data/distributions.ts`), `WorkstationDiagram`, `ComputeBench`,
  `RenderBench`, `MeshGlyph`.
- The docs sidebar order lives in `src/data/navigation.ts` (five groups,
  23 destinations per language, same order in both). Prev/next on docs
  pages derives from that list.

## Content rules

1. Original copy only — never reuse legacy site text.
2. The repository is the source of truth: no invented features, commands,
   benchmarks, or release facts. Classify evidence honestly
   (verified / implemented-untested / experimental / planned / unsupported).
3. Brand spelling is `Ternux` everywhere.
4. The homepage must keep its eleven landing section ids in order
   (`platform … install`) and its documented status phrases;
   `tests/docs_check.py` asserts them.
5. Bengali pages mirror the English structure (same sections, same
   heading levels) and keep code/commands in English.

## Checks and validation

Run from the repository root:

```bash
npm ci
npm run build
python3 tests/docs_check.py
python3 tests/palette_consistency.py
npm run format:check
```

`tests/docs_check.py` covers: bilingual pair/`alt_url` reciprocity,
navigation mirror, per-page SEO metadata, duplicate ids, empty links,
image alt text, internal links and fragments across all built HTML,
GitHub blob-link targets, the landing section order, and the sitemap
formula — which includes the explicit `site_page_pairs` list for the
top-level directory routes. CI (`.github/workflows/ci.yml`) runs all of
the above on every push and pull request.

## Adding a top-level page

1. Create the English page in `src/pages/<name>.astro` and the Bengali
   page in `src/pages/bn/<name>.astro` with reciprocal `canonical` and
   `altUrl` and `breadcrumbs` props.
2. Add both routes to `directoryRoutes` in `scripts/finalize-site.mjs`.
3. Add the slug to the `site_page_pairs` list in `tests/docs_check.py`
   (the sitemap formula validates the corresponding EN/BN source files).
4. Link the page from the footer/navigation data (`SiteLayout`) and, where
   relevant, from both homepages — without removing landing section ids or
   required phrases.
5. Build, run `docs_check`, then commit.

## Deployment

`.github/workflows/deploy.yml` builds and publishes to GitHub Pages on
every push to `main`. The production origin
(`https://soobujmiah.github.io/ternux`) and the Pages infrastructure are
fixed; verify a deploy through the GitHub Pages API rather than assuming
success from a green workflow. Never delete or fabricate Google Search
Console verification assets — none currently exist in the repository.

## Related documents

- [Site SEO notes](../SEO.md) — indexing and structured-data intent.
- [Contributing](../../CONTRIBUTING.md) — documentation standards and the
  full validation list.
- [Architecture](../ARCHITECTURE.md) — the product the site documents.
