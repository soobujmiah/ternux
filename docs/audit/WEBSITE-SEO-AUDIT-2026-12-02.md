# Ternux Website & SEO Audit — 2026-12-02

Scope: read-only Phase 0 inspection of the website source in this clone (`main`,
commit `f562beb69fc43ffff85b1f5c22f6e699395f7688`). No files were modified,
committed, or deployed as part of this audit; this report is the only new file
written.

## Executive summary

The English and Bengali homepages (`src/pages/index.astro`,
`src/pages/bn/index.astro`) are **current**, not stale. Both explicitly name the
v3.0.0 release and its shipped features — Green/Crimson themes, the 15-concept
wallpaper gallery, the advanced log viewer, the GTK Welcome Center, the Terfetch
rewrite, and the installer dashboard's live per-package progress — and both
carry a "PROJECT STATUS · 30 NOV 2026" dateline (`index.astro:269`,
`bn/index.astro:286`), one day before the audited commit's merge date (1 Dec
2026). SEO mechanics are mostly in good shape: canonical URLs, hreflang
alternates, OG/Twitter tags, and JSON-LD are present sitewide via the shared
layout; a custom sitemap generator runs at build time; `robots.txt` is
correct. The Google Search Console verification question is answered directly
in the repo: `docs/SEO.md` records that no verification token is configured
here because the owner stated this site is covered by the portfolio
property's verification — this is a documented decision, not a gap, but it
still means **no independent GSC property exists for the Ternux site itself**
unless the owner confirms otherwise. Two concrete bn/en parity bugs were
found (see below). Deployment is a manually-dispatched GitHub Actions
workflow, not push-triggered, so "is it currently deployed" cannot be
confirmed from repo state alone.

## Content accuracy (vs. shipped v3.0.0)

- `src/pages/index.astro:270` — h2: "v3.0.0 published: Green and Crimson
  themes, a wallpaper gallery, and an advanced log viewer." Body text
  (`index.astro:277-289`) enumerates: four manager CLI commands, foreground
  Unix-socket service, `tx control` dashboard, Green/Crimson themes, 15-concept
  wallpaper gallery in both colorways, advanced log viewer (search/export/live
  follow), native GTK Welcome Center, graffiti brand identity, Terfetch
  rewrite, installer dashboard with live per-package progress. This matches
  the v3.0.0 feature set described in the project's own release notes
  (consistent with `CHANGELOG.md` and the merge commit title "v3.0.0 shipped").
- `src/pages/bn/index.astro:287-306` carries the equivalent Bengali content and
  is dated "৩০ নভেম্বর ২০২৬" (30 Nov 2026) — same date as the English page.
- v2 withdrawal is correctly reflected on both pages: "Ternux v2.0.0 ... were
  withdrawn on 2026-11-14" (`index.astro:233`, `bn/index.astro:240`).
- `index.astro:426`/`484` and the bn equivalents link to
  `docs/BENCHMARKS.html`, `docs/audit/FEATURE-MATRIX.md`, and
  `docs/audit/REPOSITORY-FULL-AUDIT-2026-11-20.md`. All three exist in
  `docs/audit/` and `docs/` at this commit.

**Verdict: homepage content (EN and BN) is current, not stale pre-v3 content.**

## SEO mechanics

- **Meta/canonical/hreflang**: `src/layouts/SiteLayout.astro:34-55` sets
  charset, viewport (`width=device-width,initial-scale=1,viewport-fit=cover`),
  theme-color, title, description, robots (`index,follow,...` or `noindex,follow`
  when `noIndex` prop is set), canonical link, and reciprocal `hreflang`
  `en`/`bn`/`x-default` alternates computed from `canonical`/`altUrl` props
  (`SiteLayout.astro:15-26`). This is wired into every page that uses the
  layout (homepage, CHANGELOG, CONTRIBUTING, docs pages).
- **Open Graph / Twitter cards**: present on every page using `SiteLayout`,
  at `SiteLayout.astro:56-85` — `og:type`, `og:site_name`, `og:title`,
  `og:description`, `og:url`, `og:image` (`/ternux/assets/img/og-card.png`,
  1200×630), `og:image:alt` (localized), `og:locale`, and
  `twitter:card=summary_large_image` with matching title/description/image.
  Same image is reused for all pages (no per-page custom OG image).
- **JSON-LD**: present on every `SiteLayout`-based page,
  `SiteLayout.astro:125-148` — `SoftwareApplication` (or `TechArticle` when
  `article` prop is true) with `name`, `headline`, `description`,
  `inLanguage`, `url`, `isPartOf.WebSite`, `author.Person`, `codeRepository`,
  and `license`.
- **robots.txt**: `public/robots.txt` — `User-agent: *` / `Allow: /` /
  `Sitemap: https://soobujmiah.github.io/ternux/sitemap.xml`. Correct and
  simple.
- **Sitemap mechanism**: not `@astrojs/sitemap` (not in `package.json`
  dependencies). It is a **custom generator**: `scripts/finalize-site.mjs`
  runs after `astro build` (wired via `package.json:6` `"build": "astro build
  && node scripts/finalize-site.mjs"`), scans the built HTML routes, skips
  any page whose rendered `<meta name="robots" content="noindex,follow">` is
  present (`finalize-site.mjs:39`), and writes `dist/sitemap.xml` with
  per-URL `hreflang` alternates and `lastmod`/`priority`
  (`finalize-site.mjs:73-76`). This is correctly wired to the build.
  - **Stale artifact found**: a `sitemap.xml` also exists tracked in git at
    the **repo root** (`git ls-files` confirms it is tracked; `git log
    --oneline -- sitemap.xml` shows it was last touched by old commits
    `da28365`/`db939a7`/`fd70682`, nothing from the v3 era). Its entries carry
    `<lastmod>2026-08-17</lastmod>` — well before the 30 Nov 2026 v3.0.0
    release. `dist/` is gitignored (`.gitignore:20`) and is not used by the
    build/deploy pipeline (the deploy workflow uploads `dist/` as a build
    artifact, not from git). This root-level `sitemap.xml` is dead weight: it
    is not referenced by `astro.config.mjs`, not read by
    `finalize-site.mjs`, and not part of the served site (GitHub Pages
    serves from the `dist` artifact published by the workflow, not from the
    repo root). It should be flagged to the owner as an orphaned/stale file
    worth deleting, since a human skimming the repo root could mistake it for
    the live sitemap.
- **Google Search Console verification token**: searched the entire repo
  (`grep -rni "google-site-verification"` and variants, all directories, not
  just `src/`) and found **no verification meta tag, no `googleXXXX.html`
  file at any site root** (`public/`, repo root, `dist/` is not tracked).
  The only hit is prose, not a token: `docs/SEO.md:12` — "Google Search
  Console verification is not configured here because the owner confirmed
  this site is covered by the portfolio property's verification. Do not add
  a token without an explicit request." **This is a documented decision in
  the repo, not an oversight** — but it means there is currently no
  independent GSC property for `soobujmiah.github.io/ternux/` as far as this
  repo's contents show. I did not find, and am not claiming to have found,
  any verification token or file. **This needs explicit owner confirmation**
  that portfolio-level verification is still the intended arrangement before
  treating GSC coverage of the Ternux site as settled.

## Pages inventory (`src/pages/` and `src/pages/bn/`)

| EN file | BN counterpart | Notes |
|---|---|---|
| `src/pages/index.astro` | `src/pages/bn/index.astro` | Homepage; current (see above) |
| `src/pages/CHANGELOG.astro` | `src/pages/bn/CHANGELOG.astro` | Both are thin wrappers (5 lines) around `MarkdownPage` rendering `CHANGELOG.md` / `bn/CHANGELOG.md`; no stale hardcoded content |
| `src/pages/CONTRIBUTING.astro` | `src/pages/bn/CONTRIBUTING.astro` | Same pattern, `CONTRIBUTING.md` / `bn/CONTRIBUTING.md` |
| `src/pages/docs/index.astro` | `src/pages/bn/docs/index.astro` | 8 lines each, docs landing list |
| `src/pages/docs/[...slug].astro` | `src/pages/bn/docs/[...slug].astro` | 28 lines each, generic markdown-doc renderer via `src/lib/content.ts` |

No page outside the homepage carries hand-written prose likely to go stale
independently of the underlying `.md` source files — content freshness for
those pages is a function of the referenced Markdown files, not the `.astro`
wrappers, and was not separately re-audited page-by-page beyond confirming
structural EN/BN symmetry.

## EN/BN parity

Structural parity is good — same section IDs, same component usage
(`WorkstationDiagram`, `ComputeBench`, `RenderBench`), same number of
sections, same dateline. Two concrete content-parity bugs found:

1. **Project-status card target mismatch.** EN's "PROJECT ROADMAP" card
   (`src/pages/index.astro:309-316`) links to
   `/ternux/docs/project/PROJECT-ROADMAP.html` with strap "post-v3 scope" /
   "Current status & next steps". The BN equivalent card
   (`src/pages/bn/index.astro:322-326`) uses the matching label
   ("প্রকল্পের কর্মপরিকল্পনা" / "v3-পরবর্তী কাজ" / "বর্তমান অবস্থা ও পরবর্তী
   ধাপ") but links to `/ternux/bn/docs/V3-ARCHITECTURE.html` instead of
   `/ternux/bn/docs/project/PROJECT-ROADMAP.html`. Both target files exist
   (`docs/project/PROJECT-ROADMAP.md` and `bn/docs/V3-ARCHITECTURE.md`
   confirmed present), so this is not a broken link, but a Bengali reader
   clicking the "roadmap/next steps" card lands on the architecture doc
   instead of the roadmap doc that the English version points to.
2. **GPU stack naming mismatch in the system-map section.** EN's stage 05
   (`src/pages/index.astro:153-160`) names the GPU layer "VirGL · Zink" with
   body "Native distro Mesa · four installed profiles checked on Adreno 825".
   BN's equivalent (`src/pages/bn/index.astro:155-162`) names it "Zink ·
   Turnip" with body "Adreno 825-এ ইনস্টল করা চারটি প্রোফাইল পরীক্ষা". The two
   languages list different GPU driver stacks for the same diagram stage
   (VirGL+Zink vs. Zink+Turnip) — this is either a translation error or an
   indication one language's copy was updated after a driver-stack decision
   and the other wasn't. Worth a direct fact-check against current
   `docs/BENCHMARKS.html` / architecture docs to see which is accurate, then
   fixing whichever language is wrong.

No other wording/date/version divergences were found between the two
homepages; both consistently say v3.0.0 published, v2.0.0 withdrawn
2026-11-14, four verified desktop profiles (Debian/Ubuntu/Kali/Alpine) plus
eleven unqualified recipes (15 named profiles total).

## Mobile responsiveness

- Viewport meta is present and correct:
  `src/layouts/SiteLayout.astro:36-38` —
  `width=device-width,initial-scale=1,viewport-fit=cover`.
- Media queries exist across most stylesheets under `src/styles/`:
  `home-refinements.css` (12), `site-atmosphere.css` (6),
  `foundation.css` (4), `evidence-components.css` (4),
  `site-redesign.css` (4), `home-story.css` (3), `site-refresh.css` (3).
  `site.css` itself has none (0), but it is the oldest/base stylesheet and is
  layered under the later `site-refresh.css`/`site-redesign.css` files which
  do carry breakpoints — I did not trace cascade order to confirm no
  regressions, only that responsive rules exist somewhere in the stack.
- `SiteLayout.astro:218-262` and the accompanying script
  (`SiteLayout.astro:424-430`, a `matchMedia("(max-width: 760px)")` listener)
  implement a dedicated mobile nav/menu (`<details class="mobile-nav">`) and
  collapse sidebar `<details>` elements on narrow viewports — direct evidence
  of mobile-specific behavior, not just responsive CSS.

This audit did not render the site in a browser or at specific breakpoints;
findings are limited to source-level evidence (viewport meta, presence of
media queries, mobile-specific DOM/JS).

## Deployment

- `.github/workflows/deploy.yml` — **trigger is `workflow_dispatch` only**
  (`deploy.yml:3-5`, explicit comment: "Production Pages deployment requires
  an explicit workflow dispatch"). It is **not** triggered on push to `main`.
  Build steps: checkout → setup-node 22 → `actions/configure-pages` →
  `npm ci` → `npm run build` → preserve signed APT channels
  (`packaging/termux/preserve-pages-apt.sh`) → upload `dist/` as the Pages
  artifact → separate `deploy` job runs `actions/deploy-pages`.
- `.github/workflows/ci.yml` (name: "Validate") triggers on `push` to `main`,
  `pull_request`, and `workflow_dispatch`. It runs an action-pin policy
  check, npm lock integrity check, `npm run build` (so a broken Astro build
  would fail CI on every push/PR to main), then installs Bats/shellcheck and
  runs the broader shell/behavior/doc test suite.
- **No recorded run results are present in the repo** (no committed CI logs,
  no badge referencing a specific run, no `.github` status cache) — I could
  not confirm from repo contents alone whether the most recent CI run on
  `main` passed or whether the site has actually been deployed since v3.0.0
  merged. The homepage links to the live CI workflow
  (`https://github.com/soobujmiah/ternux/actions/workflows/ci.yml`,
  `index.astro:452`) for anyone checking current run status, but that is an
  external GitHub URL, not evidence available from the clone itself.

## Open items for owner input

- Confirm whether portfolio-level GSC verification (per `docs/SEO.md:12`) is
  still the intended arrangement, or whether the Ternux site should get its
  own GSC property/token.
- Resolve the VirGL·Zink vs. Zink·Turnip GPU-stack naming discrepancy between
  `index.astro:155` and `bn/index.astro:157`.
- Decide whether to point the Bengali "project roadmap" card
  (`bn/index.astro:322`) at `bn/docs/project/PROJECT-ROADMAP.html` to match
  the English card's target, or whether `V3-ARCHITECTURE.html` is
  intentional.
- Consider deleting the stale root-level `sitemap.xml` (last meaningfully
  touched pre-v3, `lastmod` dated 2026-08-17) since it is not used by the
  build and could mislead anyone reading the repo root.
