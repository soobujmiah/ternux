# Ternux public website — full review

**Audit date:** 2026-12-19  
**Baseline:** `main` at `10f91c3cea2298d5aecb6f9bb58bddd5afdeb617`  
**Remediation:** PR [#428](https://github.com/soobujmiah/ternux/pull/428)  
**Scope:** public English/Bengali website and its generated documentation routes. This is a product/content/UX/SEO/maintainability review, not a new runtime security audit or a fresh physical-device qualification.

## Review coverage

The review inspected the complete tracked website route inventory and the relevant shared implementation:

- All principal English/Bengali page families: home, platform, distributions, capabilities, architecture, evidence, HTP field report, installation, about and community, including the four data-driven distribution detail routes.
- Shared page shell, documentation layout, contributor Markdown wrapper, language/navigation data, distribution content data and global stylesheet. The documentation navigation contains 22 English and 22 Bengali destinations, with no duplicate target paths.
- Astro route generation, Markdown publication rules, deployment finalizer, sitemap generation and the website/documentation validation suite.
- Documentation parity: 18 core guide routes and 5 project-guide routes have English/Bengali counterparts. Thirteen additional English-only project engineering notes are generated as noindex pages and excluded from the public sitemap; they are internal engineering references, not user-facing translated guides.
- Live public-site content for the home, capabilities, platform, architecture, distributions, evidence, about and installation routes.

The repository tree at the baseline contained 2,330 entries. The review used the tree for route/file inventory; it did not claim to manually read every non-website runtime file.

## Findings

| ID | Severity | Finding | Resolution |
|---|---|---|---|
| WEB-01 | Low | English homepage repeated the exact phrase “generic OCI guests” in one sentence. | Removed the duplicate and added a regression assertion. |
| WEB-02 | Medium | `MarkdownPage.astro` reimplemented the documentation sidebar, search, keyboard shortcut, TOC and article navigation already owned by `DocumentationLayout.astro`. | Contributor pages now use the shared layout, removing a second implementation of the same behavior. |
| WEB-03 | Medium | Data-driven Bengali distribution detail pages rendered an English “on Android” title and H1. | Localized the title and H1 for Bengali. |
| WEB-04 | Medium | Bengali evidence and HTP report surfaces retained several English navigation labels, chart captions and section labels despite Bengali body copy. | Localized the user-facing labels and chart captions while retaining technical identifiers and file formats. |
| WEB-05 | Low | Bengali architecture described six rows as six layers while the English architecture explains four primary layers. The underlying descriptions were not necessarily contradictory, but the abstraction level was unclear. | Clarified that four primary layers are described through six implementation components. |
| WEB-06 | Low | The language switcher showed Bengali script on English pages and English text on Bengali pages. Shared source links were also English-only in the Bengali shell. | Language-switch labels and shared source labels now follow the active interface language. |
| WEB-07 | Low | Breadcrumb data passed by pages was not emitted as `BreadcrumbList` structured data. | Added breadcrumb JSON-LD for pages with breadcrumb trails. |
| WEB-08 | Low | Open Graph locale metadata was absent, and unpaired pages could receive an incorrect fallback English alternate. | Added localized Open Graph locale metadata and emit language alternates only when a counterpart exists. |
| WEB-09 | Low | Mobile navigation lacked its own localized accessible name and current-page indication. | Added localized navigation labels and `aria-current` state. |
| WEB-10 | Medium | The homepage repeated the four-profile summary in both the capability cards and the profile section, while a separate architecture summary repeated the architecture page. | Reduced the homepage to three user-facing capability cards, kept the four profiles in one dedicated section, and removed the repeated architecture block. |
| WEB-11 | Medium | The documentation landing page repeated the installation link and split the guide index into five dense sections with long technical descriptions. | Rebuilt it around four plain-language tasks: get started, use/fix, add tools, and understand Ternux. Each guide now appears once in the index. |
| WEB-12 | Low | Documentation pages used a three-column layout with a right-side heading index, previous/next cards and a second bottom navigation block. On mobile, the full guide list opened by default. | Removed the redundant right-side index and bottom navigation block, retained previous/next reading, and made the mobile guide list collapsible by default.

## Duplication assessment

Not every repeated fact is a defect. The same core product facts intentionally appear as short summaries on the home, platform, capabilities, architecture and evidence pages, with the detailed explanation held in the relevant guide. Those are separate entry points, not duplicate routes.

The pinned installer command is repeated in the README, quick-start, installation documentation and website because each is a standalone entry point. Existing validation checks that the command and immutable commit pin remain identical across those copies. This is controlled duplication, but it remains a maintenance risk if the parity test is ever removed.

The repeated `:root` and `.article-shell` selectors in the global stylesheet are not evidence of a second legacy stylesheet cascade: the additional occurrences are responsive overrides. The current Astro site imports one global stylesheet and does not import the retired CSS stacks.

## Existing safeguards found

The repository validation checks generated routes and internal links, fragment targets, unique IDs, one main landmark and one H1 per generated page, image alt text, SEO metadata, bilingual route parity, sitemap entries and required evidence copy. It also checks reduced-motion support, visible keyboard focus, self-hosted fonts, bilingual shell-command parity and current installer pin parity.

## Remaining validation boundaries

- CI for PR #428 must complete before the remediation is considered accepted.
- The live-site inspection was a content/route spot-check, not a screenshot-by-screenshot visual review of every page at every viewport width.
- No independent screen-reader audit or physical-device browser session was performed in this review.
- External links were not exhaustively crawled for availability; repository-local links and generated internal routes are covered by the automated checks.
- Thirteen English-only engineering notes under `docs/project/` are generated as `noindex` pages and remain reachable by direct URL. `noindex` prevents search indexing; it is not access control. The source repository is public, so this is not a secret leak, but the website should move to an explicit publication allowlist if those notes are intended to remain maintainer-only. This policy decision was not made unilaterally in this pass.
- Runtime capability claims and benchmark values were not re-measured on hardware; they remain bounded by the project's existing evidence records.

## Acceptance

The changes in PR #428 address the concrete source-level findings above, including the additional readability pass on the homepage and documentation index. The documentation layout is now two-column on desktop and collapsible on mobile. Final acceptance requires the full validation workflow to pass, merge to `main`, and a successful GitHub Pages deployment followed by a live check of the updated English and Bengali routes.
