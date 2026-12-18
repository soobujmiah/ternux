# Ternux website

Architecture and maintenance notes for the official website at
<https://soobujmiah.github.io/ternux/>. Repository-only contributor
documentation; it is not part of the published site.

[বাংলা সংস্করণ](../../bn/docs/website/README.md)

## Stack and build

- Astro 7 static site. Sources live in `src/`; generated output is `dist/`.
- `astro.config.mjs` sets the GitHub Pages site/base URL and directory-style
  routes. `npm run build` runs Astro and `scripts/finalize-site.mjs`, which
  copies assets, finalizes directory routes, and writes the sitemap with
  canonical and language-alternate metadata.
- The deployment workflow runs from `main`. It builds the site, preserves
  both previously published signed APT channels, uploads the Pages artifact,
  then deploys it. Do not replace the APT preservation step with a plain
  `dist/` upload.

## Information architecture

| Surface | Route | Purpose |
| --- | --- | --- |
| Overview | `/`, `/bn/` | Product thesis, capability map, environment matrix and evidence entry points |
| System | `/platform/` | Host/guest relationship and supported operating model |
| Environments | `/distributions/` | Four maintained desktop profiles and their boundaries |
| Capabilities | `/capabilities/` | Workload-level capability and maturity map |
| Architecture | `/architecture/` | Android, Termux, Ternux control and Linux guest layers |
| Evidence lab | `/evidence/` | Measured workloads, device context and qualification status |
| HTP field report | `/evidence/htp-soak/` | Ten-minute Hexagon HTP0 sustained inference, charts and raw data |
| Field manual | `/docs/` | Task-oriented technical documentation |
| Installation | `/installation/` | Source-pinned installation and first-run guidance |
| Project | `/about/` | Project principles and direction |
| Community | `/community/` | Contribution and community information |
| 404 | `/404.html` | Recovery route |

All published product surfaces have English and Bengali counterparts with
reciprocal canonical/language metadata. The HTP field report is published in
both languages. The documentation sidebar remains a separate five-group,
22-destination mirrored index in `src/data/navigation.ts`.

## Visual system

The current visual direction is an **immersive engineering field system**,
not a conventional software landing page and not a reskin of the previous
navigation. The shared shell uses:

- A persistent numbered engineering rail on desktop, a compact context bar,
  and a dedicated mobile index.
- An orbital system visualization to explain the relationship between
  Android, native Termux, managed Linux guests and compute backends.
- Data strips, capability modules, environment cards, evidence panels and
  explicit maturity labels.
- A dark graphite/green field, phosphor-lime focus, mint/cyan telemetry,
  amber experimental warnings, hairline borders and restrained motion.
- Responsive layouts, keyboard-visible focus and reduced-motion behavior.

`src/layouts/SiteLayout.astro` owns the global shell, navigation, metadata,
language alternates and footer. `src/styles/site.css` is the single global
stylesheet. It intentionally does not import the retired refresh/redesign/
reconstruction CSS stack. Keep shared tokens and component styles in this
one system; do not add a second cascade layer to patch the previous design.

The English and Bengali landing pages are independently authored but keep
matching information order and equivalent links. The HTP report pages expose
the same measurements, charts, limitations and source artifacts in both
languages.

## Evidence rules

1. The repository and experiment artifacts are the source of truth. Do not
   invent features, commands, benchmarks, release facts or hardware support.
2. Separate maintained, available, optional, device-dependent, preview and
   experimental states. A successful research run is not a supported product
   feature.
3. HTP remains experimental. The 15 December 2026 ten-minute record is a
   single-device run with concurrent-app confounds and no HTP frequency
   telemetry. State “probable thermal throttling”, not confirmed throttling.
4. Preserve model identity caveats: the GGUF filename/metadata says 0.5B,
   while the runtime reports model type 1B and 630.17M parameters.
5. Do not publish raw performance numbers without the test device, model,
   backend, time window and relevant limitations.
6. Bengali pages mirror English information architecture; technical names,
   commands and code remain in English where appropriate.

## Checks

Run from the repository root:

```bash
npm ci
npm run build
python3 tests/docs_check.py
python3 tests/palette_consistency.py
npm run format:check
```

The website validation also checks route parity, canonical/hreflang metadata,
SEO fields, unique IDs, image alt text, internal links, the evidence route
content, and the generated sitemap. Production deployment remains separate
from PR validation and must be verified through the Pages workflow result.
