#!/usr/bin/env python3
"""Dependency-free structural checks for ternux documentation and website."""

from __future__ import annotations

import html
from html.parser import HTMLParser
from pathlib import Path
import re
import sys
import unicodedata
from urllib.parse import unquote, urlparse
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".md", ".html", ".yml", ".yaml", ".css", ".js", ".xml", ".txt"}
errors: list[str] = []
checks = 0

# The site is published under a baseurl (GitHub Pages project sites), so a
# site-absolute href carries that prefix while the file it points at lives at
# the repository root. Read the prefix from the site configuration instead of
# hardcoding it, so the links are checked as the deployed site will serve them.
_config = (ROOT / "_config.yml").read_text(encoding="utf-8") if (ROOT / "_config.yml").exists() else ""
BASEURL = ((re.search(r"^baseurl:\s*(\S+)\s*$", _config, re.M) or [None, ""])[1] or "").rstrip("/")


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    if not condition:
        errors.append(message)


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except (UnicodeError, OSError) as exc:
        errors.append(f"{path.relative_to(ROOT)}: cannot read as UTF-8: {exc}")
        return ""


def front_matter(path: Path) -> dict[str, str]:
    text = read(path)
    if not text.startswith("---\n"):
        return {}
    end = text.find("\n---\n", 4)
    if end < 0:
        errors.append(f"{path.relative_to(ROOT)}: unclosed front matter")
        return {}
    result: dict[str, str] = {}
    for line in text[4:end].splitlines():
        match = re.match(r"^([A-Za-z_][\w-]*):\s*(.*?)\s*$", line)
        if not match:
            continue
        value = match.group(2).strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
            value = value[1:-1]
        result[match.group(1)] = value
    return result


def gh_slug(value: str) -> str:
    value = re.sub(r"<[^>]+>", "", value)
    value = re.sub(r"`([^`]*)`", r"\1", value).strip().lower()
    chars = []
    for char in value:
        category = unicodedata.category(char)
        if char in " -_" or category[0] in "LN" or category.startswith("M"):
            chars.append(char)
    return "".join(chars).replace(" ", "-")


def markdown_headings(path: Path) -> list[tuple[int, str]]:
    """Return ATX headings outside front matter and fenced code blocks."""
    text = read(path)
    if text.startswith("---\n"):
        end = text.find("\n---\n", 4)
        if end >= 0:
            text = text[end + 5 :]
    headings: list[tuple[int, str]] = []
    fence: str | None = None
    for line in text.splitlines():
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if marker:
            token = marker.group(1)
            if fence is None:
                fence = token[0]
            elif fence == token[0]:
                fence = None
            continue
        if fence is not None:
            continue
        match = re.match(r"^(#{1,6})\s+(.+?)\s*#*$", line)
        if match:
            headings.append((len(match.group(1)), match.group(2)))
    return headings


def document_heading_levels(path: Path) -> list[int]:
    """Return rendered heading levels in source order, including raw HTML headings."""
    text = read(path)
    if text.startswith("---\n"):
        end = text.find("\n---\n", 4)
        if end >= 0:
            text = text[end + 5 :]
    levels: list[int] = []
    fence: str | None = None
    for line in text.splitlines():
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if marker:
            token = marker.group(1)
            if fence is None:
                fence = token[0]
            elif fence == token[0]:
                fence = None
            continue
        if fence is not None:
            continue
        markdown = re.match(r"^(#{1,6})\s+", line)
        if markdown:
            levels.append(len(markdown.group(1)))
            continue
        levels.extend(int(match.group(1)) for match in re.finditer(r"<h([1-6])\b", line, re.I))
    return levels


def anchors(path: Path) -> set[str]:
    if not path.exists() or path.suffix.lower() not in {".md", ".html"}:
        return set()
    text = read(path)
    found = set(re.findall(r"<a\s+[^>]*(?:id|name)=[\"']([^\"']+)", text, re.I))
    found.update(re.findall(r"\sid=[\"']([^\"']+)", text, re.I))
    if path.suffix.lower() == ".md":
        seen: dict[str, int] = {}
        for _, heading in markdown_headings(path):
            title = re.sub(r"\s+\{#[^}]+\}\s*$", "", heading)
            slug = gh_slug(title)
            if not slug:
                continue
            count = seen.get(slug, 0)
            seen[slug] = count + 1
            found.add(slug if count == 0 else f"{slug}-{count}")
    return found


def resolve_target(source: Path, raw_path: str) -> Path | None:
    if raw_path.startswith("/"):
        site_path = raw_path
        if BASEURL and (site_path == BASEURL or site_path.startswith(BASEURL + "/")):
            site_path = site_path[len(BASEURL) :] or "/"
        candidate = ROOT / site_path.lstrip("/")
    else:
        candidate = (source.parent / raw_path).resolve()
    candidates = [candidate]
    if candidate.suffix.lower() == ".html":
        candidates.extend((candidate.with_suffix(".md"), candidate.parent / candidate.stem / "index.html"))
    elif not candidate.suffix:
        candidates.extend((candidate.with_suffix(".md"), candidate.with_suffix(".html"), candidate / "index.html", candidate / "index.md"))
    for item in candidates:
        try:
            item.relative_to(ROOT)
        except ValueError:
            continue
        if item.exists():
            return item
    # Resolve top-level Astro directory routes used by the bilingual product site.
    if raw_path.startswith("/"):
        route = ROOT / "src/pages" / site_path.lstrip("/")
        route_text = site_path.strip("/")
        if route_text:
            route_parts = Path(route_text).parts
            route_file = ROOT / "src/pages" / Path(*route_parts[:-1]) / (route_parts[-1] + ".astro")
            if route_file.is_file():
                return route_file
            index_file = route / "index.astro"
            if index_file.is_file():
                return index_file
    return None


class IdParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: list[str] = []
        self.tags: dict[str, int] = {}
        self.empty_links = 0
        self.images_without_alt = 0

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = dict(attrs)
        self.tags[tag] = self.tags.get(tag, 0) + 1
        if values.get("id"):
            self.ids.append(values["id"] or "")
        # Markdown heading anchors use <a id="..."> without a destination;
        # only reject an explicitly present but empty href attribute.
        if tag == "a" and "href" in values and not (values.get("href") or "").strip():
            self.empty_links += 1
        if tag == "img" and "alt" not in values:
            self.images_without_alt += 1


# UTF-8 and replacement-character scan.
def is_local_artifact(path: Path) -> bool:
    """Ignore preserved, generated, or vendored files during source-doc checks."""
    return bool({"artifacts", "node_modules", "dist", ".superdesign"} & set(path.relative_to(ROOT).parts))


text_files = [p for p in ROOT.rglob("*") if p.is_file() and ".git" not in p.parts and not is_local_artifact(p) and p.suffix.lower() in TEXT_SUFFIXES]
for path in text_files:
    text = read(path)
    check("\ufffd" not in text, f"{path.relative_to(ROOT)}: contains Unicode replacement character")

# Paired published pages and reciprocal language metadata. Discover pairs
# recursively (not just top-level docs/*.md) so nested bilingual trees such
# as docs/next/**/*.md are covered too; a top-level docs/README.md has no
# front matter at all (it's a plain repo-navigation note, not a published
# page) so filter by "has alt_url", not by filename, to decide what counts
# as a checkable page.
pairs: list[tuple[Path, Path]] = []
for english in sorted((ROOT / "docs").rglob("*.md")):
    if not front_matter(english).get("alt_url"):
        continue
    bengali = ROOT / "bn" / english.relative_to(ROOT)
    if bengali.exists():
        pairs.append((english, bengali))
pairs.extend(((ROOT / "CONTRIBUTING.md", ROOT / "bn/CONTRIBUTING.md"), (ROOT / "CHANGELOG.md", ROOT / "bn/CHANGELOG.md")))

for english, bengali in pairs:
    check(english.exists(), f"missing English page: {english.relative_to(ROOT)}")
    check(bengali.exists(), f"missing Bengali mirror: {bengali.relative_to(ROOT)}")
    if not english.exists() or not bengali.exists():
        continue
    en_meta, bn_meta = front_matter(english), front_matter(bengali)
    for field in ("title", "description", "lang", "alt_url"):
        check(bool(en_meta.get(field)), f"{english.relative_to(ROOT)}: missing {field} front matter")
        check(bool(bn_meta.get(field)), f"{bengali.relative_to(ROOT)}: missing {field} front matter")
    check(en_meta.get("lang") == "en", f"{english.relative_to(ROOT)}: lang must be en")
    check(bn_meta.get("lang") == "bn", f"{bengali.relative_to(ROOT)}: lang must be bn")
    # alt_url must actually point at the cross-language sibling, not just be
    # present: an English doc's alt_url must target its /bn/... counterpart,
    # and a Bengali doc's alt_url must target the English page with no /bn/
    # prefix. A self-referential or same-language alt_url is a real bug
    # (found in bn/docs/ANDROID-PHANTOM-PROCESS.md: it pointed at itself).
    def web_path(path: Path) -> str:
        # Directory index pages route to a trailing-slash directory URL
        # (e.g. docs/index.md -> /docs/), not an index.html suffix.
        rel = str(path.relative_to(ROOT))
        if path.name == "index.md":
            return "/" + rel.rsplit("index.md", 1)[0]
        return "/" + rel.rsplit(".", 1)[0] + ".html"

    expected_en_alt_url = web_path(bengali)
    expected_bn_alt_url = web_path(english)
    check(
        en_meta.get("alt_url") == expected_en_alt_url,
        f"{english.relative_to(ROOT)}: alt_url {en_meta.get('alt_url')!r} "
        f"must point to its Bengali sibling ({expected_en_alt_url!r})",
    )
    check(
        bn_meta.get("alt_url") == expected_bn_alt_url,
        f"{bengali.relative_to(ROOT)}: alt_url {bn_meta.get('alt_url')!r} "
        f"must point to its English sibling ({expected_bn_alt_url!r}), not back into bn/",
    )
    en_heading_levels = document_heading_levels(english)
    bn_heading_levels = document_heading_levels(bengali)
    check(
        en_heading_levels == bn_heading_levels,
        f"{english.relative_to(ROOT)} / {bengali.relative_to(ROOT)}: "
        f"heading structures differ ({en_heading_levels} != {bn_heading_levels})",
    )
    for path in (english, bengali):
        if path.suffix.lower() == ".md":
            body_h1s = [heading for level, heading in markdown_headings(path) if level == 1]
            check(not body_h1s, f"{path.relative_to(ROOT)}: shell-rendered title must not be duplicated as a body H1")

# Canonical navigation has the same grouping and destination order in both languages.
nav_text = read(ROOT / "src/data/navigation.ts")
nav_sections = re.split(r"^  bn:\s*\[", nav_text, maxsplit=1, flags=re.M)
check(len(nav_sections) == 2, "src/data/navigation.ts: expected en and bn navigation arrays")
if len(nav_sections) == 2:
    en_part, bn_part = nav_sections
    en_groups = re.findall(r"^\s+label:", en_part, re.M)
    bn_groups = re.findall(r"^\s+label:", bn_part, re.M)
    en_urls = re.findall(r'\[\s*"[^"]+"\s*,\s*"([^"]+)"\s*,?\s*\]', en_part)
    bn_urls = re.findall(r'\[\s*"[^"]+"\s*,\s*"([^"]+)"\s*,?\s*\]', bn_part)
    check(len(en_groups) == len(bn_groups) == 5, "documentation navigation must have five mirrored groups")
    check(len(en_urls) == len(bn_urls) == 22, "documentation navigation must have 22 destinations per language")
    expected_bn = ["/bn" + url for url in en_urls]
    check(expected_bn == bn_urls, "English/Bengali navigation destinations are not structural mirrors")
    check("/docs/ORIGIN.html" in en_urls, "English origin story must be in site navigation")

for prefix in ("", "bn/"):
    check((ROOT / f"{prefix}docs/ORIGIN.md").exists(), f"{prefix}docs/ORIGIN.md: origin story is missing")
    check("ORIGIN.html" in read(ROOT / f"{prefix}docs/index.md"), f"{prefix}docs/index.md: origin story link is missing")
    check((ROOT / f"dist/{prefix}docs/ORIGIN.html").exists(), f"dist/{prefix}docs/ORIGIN.html: origin story route was not built")

# Current project documentation is generated for maintainers but marked noindex.
# Historical planning/release archives remain in source control only.
nested_pages = [
    page
    for page in sorted((ROOT / "docs/project").rglob("*.md"))
    if page.name not in {"DEVICE-VERIFICATION.md", "NEXT-ACTIONS.md", "RELEASE-STATUS.md"}
]
bn_next_overview = ROOT / "bn/docs/V3-ARCHITECTURE.md"
check(bn_next_overview.exists(), "historical Bengali architecture source must remain in the repository archive")
for source in nested_pages:
    route = ROOT / "dist" / source.relative_to(ROOT).with_suffix(".html")
    check(route.is_file(), f"missing built current project documentation route: {route.relative_to(ROOT)}")
for archived_route in (
    "docs/next",
    "bn/docs/next",
    "docs/release",
    "bn/docs/release",
):
    check(not (ROOT / "dist" / archived_route).exists(),
          f"historical archive must not be published as a product route: {archived_route}")
for archived_page in (
    "docs/V3-ARCHITECTURE.html",
    "bn/docs/V3-ARCHITECTURE.html",
    "docs/DOCUMENT-SCOPE.html",
    "bn/docs/DOCUMENT-SCOPE.html",
    "docs/NEXT-ARCHITECTURE.html",
    "bn/docs/NEXT-ARCHITECTURE.html",
    "docs/NEXT-PROPOSALS.html",
    "bn/docs/NEXT-PROPOSALS.html",
    "docs/V2-RELEASE-READINESS.html",
    "bn/docs/V2-RELEASE-READINESS.html",
    "docs/V3-RELEASE-READINESS.html",
    "bn/docs/V3-RELEASE-READINESS.html",
    "docs/V2-RELEASE-REPORT.html",
    "bn/docs/V2-RELEASE-REPORT.html",
    "docs/V3-PROPOSALS.html",
    "bn/docs/V3-PROPOSALS.html",
    "docs/TERMUX-APT.html",
    "bn/docs/TERMUX-APT.html",
    "docs/project/DEVICE-VERIFICATION.html",
    "bn/docs/project/DEVICE-VERIFICATION.html",
    "docs/project/NEXT-ACTIONS.html",
    "bn/docs/project/NEXT-ACTIONS.html",
    "docs/project/RELEASE-STATUS.html",
    "bn/docs/project/RELEASE-STATUS.html",
):
    check(not (ROOT / "dist" / archived_page).exists(),
          f"version-led architecture archive must not be published: {archived_page}")

# Internal links and fragments.
links_checked = 0
for source in [p for p in ROOT.rglob("*") if p.is_file() and ".git" not in p.parts and not is_local_artifact(p) and p.suffix.lower() in {".md", ".html"}]:
    text = read(source)
    links: list[str] = []
    if source.suffix.lower() == ".md":
        links.extend(re.findall(r"(?<!!)\[[^\]]*\]\(([^)\s]+)(?:\s+[\"'][^)]*[\"'])?\)", text))
    links.extend(re.findall(r"\bhref=[\"']([^\"']+)", text, re.I))
    for raw in links:
        raw = html.unescape(raw)
        if raw.startswith(("http://", "https://", "mailto:", "tel:", "data:")):
            continue
        # `{{ '/docs/x.html' | relative_url }}` is how the pages address each
        # other under the site baseurl, so the path inside the filter IS the
        # link — extracting it keeps those links under validation instead of
        # skipping every one of them.
        liquid = re.search(r"\{\{\s*'([^']+)'\s*\|\s*(?:relative_url|absolute_url)\s*\}\}", raw)
        if liquid:
            raw = liquid.group(1)
        elif "{{" in raw or "{%" in raw:
            continue
        target, _, fragment = raw.partition("#")
        target, fragment = unquote(target), unquote(fragment)
        destination = source if not target else resolve_target(source, target.split("?", 1)[0])
        if destination is None:
            errors.append(f"{source.relative_to(ROOT)}: missing target {raw}")
            continue
        links_checked += 1
        if fragment and fragment not in anchors(destination):
            errors.append(f"{source.relative_to(ROOT)}: missing #{fragment} in {destination.relative_to(ROOT)}")
check(links_checked >= 170, f"unexpectedly few internal links checked: {links_checked}")

# Astro's build output is the public source of truth. It is checked by the
# deployment build and by the generated-link audit below.
site_pages = sorted((ROOT / "dist").rglob("*.html")) if (ROOT / "dist").exists() else []
check(len(site_pages) >= 34, "Astro build output is missing: run npm run build before website checks")
for path in site_pages:
    source = read(path)
    parser = IdParser()
    try:
        parser.feed(source)
        parser.close()
    except Exception as exc:
        errors.append(f"{path.relative_to(ROOT)}: HTML parse failed: {exc}")
        continue
    duplicates = sorted({value for value in parser.ids if parser.ids.count(value) > 1})
    check(not duplicates, f"{path.relative_to(ROOT)}: duplicate IDs: {duplicates}")
    check(parser.tags.get("main", 0) == 1, f"{path.relative_to(ROOT)}: expected one main element")
    check(parser.tags.get("h1", 0) == 1, f"{path.relative_to(ROOT)}: expected one H1")
    check(parser.empty_links == 0, f"{path.relative_to(ROOT)}: contains empty href")
    check(parser.images_without_alt == 0, f"{path.relative_to(ROOT)}: image missing alt")
    for required in ('<title>', 'name="description"', 'rel="canonical"', 'property="og:image:alt"', 'name="twitter:image:alt"', 'application/ld+json'):
        check(required in source, f"{path.relative_to(ROOT)}: missing SEO metadata {required}")

# The product's public results page is capability evidence, not release history.
for rel, canonical in (
    ("dist/evidence/index.html", "/evidence/"),
    ("dist/bn/evidence/index.html", "/bn/evidence/"),
):
    page = read(ROOT / rel)
    check(f'<link rel="canonical" href="https://soobujmiah.github.io/ternux{canonical}">' in page,
          f"{rel}: evidence route canonical mismatch")
    check("Measured Ternux Capabilities" in page or "পরিমাপিত" in page,
          f"{rel}: evidence page content missing")
for obsolete in (
    "dist/releases",
    "dist/bn/releases",
    "dist/CHANGELOG.html",
    "dist/bn/CHANGELOG.html",
    "dist/docs/ACCELERATOR-RELEASE-PLAN.html",
    "dist/bn/docs/ACCELERATOR-RELEASE-PLAN.html",
):
    check(not (ROOT / obsolete).exists(),
          f"obsolete release/version route must not be published: {obsolete}")
check((ROOT / "docs/ACCELERATOR-QUALIFICATION.md").is_file() and
      (ROOT / "bn/docs/ACCELERATOR-QUALIFICATION.md").is_file(),
      "bilingual accelerator qualification guide must exist")

LANDING_SECTIONS = ["capabilities", "profiles", "evidence"]
for rel in ("dist/index.html", "dist/bn/index.html"):
    text = read(ROOT / rel)
    ids = re.findall(r'<section[^>]*\bid="([^"]+)"', text)
    check(ids == LANDING_SECTIONS, f"{rel}: landing section order changed ({ids})")
for rel, active_target in (
    ("dist/docs/index.html", '/ternux/docs/'),
    ("dist/docs/QUICK-START.html", '/ternux/docs/QUICK-START.html'),
    ("dist/bn/docs/index.html", '/ternux/bn/docs/'),
    ("dist/bn/docs/QUICK-START.html", '/ternux/bn/docs/QUICK-START.html'),
):
    page = read(ROOT / rel)
    check('class="article-shell docs-shell"' in page, f"{rel}: shared documentation layout missing")
    check('data-doc-search' in page and 'type="search"' in page, f"{rel}: searchable documentation navigation missing")
    check('data-doc-empty' in page and 'data-doc-search' in page, f"{rel}: searchable empty-state region missing")
    check('class="docs-nav"' in page, f"{rel}: documentation guide navigation missing")
    check(f'href="{active_target}" aria-current="page"' in page, f"{rel}: current navigation destination is not marked")
search_script = read(ROOT / "src/components/DocumentationLayout.astro")
for token in (
    'addEventListener("input"',
    'toLocaleLowerCase()',
    'event.key !== "/"',
    'search?.closest("details")',
    'search?.focus()',
):
    check(token in search_script, f"DocumentationLayout.astro: documentation search behavior missing {token}")
for source, required in (
    ("docs/index.md", ("pkg install ternux",)),
    ("bn/docs/index.md", ("pkg install ternux",)),
    ("docs/QUICK-START.md", ("Debian, Ubuntu, Kali Linux, and Alpine", "Eleven additional named recipes")),
    ("bn/docs/QUICK-START.md", ("ডেবিয়ান, উবুন্টু, কালি লিনাক্স ও আল্পাইন", "আরও ১১টি নামযুক্ত")),
    ("docs/BENCHMARKS.md", ("35.1",)),
    ("bn/docs/BENCHMARKS.md", ("৩৫.১",)),
    ("src/pages/index.astro", ("The stable Termux package channel is currently unavailable.",)),
    ("src/pages/bn/index.astro", ("Termux-এর stable package channel বর্তমানে পাওয়া যাচ্ছে না",)),
):
    # Prettier reflows long lines, so match against whitespace-normalized
    # source instead of raw line-broken text.
    page = re.sub(r"\s+", " ", read(ROOT / source))
    for phrase in required:
        check(phrase in page, f"{source}: current capability/evidence copy missing {phrase}")
site_css = read(ROOT / "src/styles/site.css")
check(re.search(r"@media\s*\(prefers-reduced-motion:\s*reduce\)", site_css) is not None,
      "site.css: reduced-motion support missing")
check("fonts.googleapis.com" not in site_css and site_css.count("@font-face") >= 3,
      "site.css: site fonts must be self-hosted")
check(":focus-visible" in site_css,
      "site.css: keyboard focus styles missing")
site_shell = read(ROOT / "src/layouts/SiteLayout.astro")
for token in ("data-copy", "aria-live", 'execCommand("copy")', "window.setTimeout", "কপি হয়েছে"):
    check(token in site_shell, f"site shell: accessible clipboard behavior missing {token}")
bengali_home_source = read(ROOT / "src/pages/bn/index.astro")
check(bengali_home_source.count("<span>রুটবিহীন নকশা</span>") == 1 and
      "ROOTLESS BY DESIGN" not in bengali_home_source and
      "OPEN SOURCE" not in bengali_home_source,
      "Bengali homepage: duplicate or untranslated hero labels")
for source, required in (
    ("src/pages/index.astro", ("ANDROID / ARM64 / ROOTLESS LINUX", "NO BOOTLOADER CHANGES", "EVIDENCE-LED")),
    ("src/pages/bn/index.astro", ("অ্যান্ড্রয়েড / এআরএম৬৪ / রুটহীন লিনাক্স", "রুটবিহীন নকশা", "প্রমাণভিত্তিক")),
):
    page = re.sub(r"\s+", " ", read(ROOT / source))
    for phrase in required:
        check(phrase in page, f"{source}: missing localized capability-led landing content {phrase}")
readme_text = read(ROOT / "README.md")
install_start_marker = "pkg update -y && pkg upgrade -y && pkg install -y curl wget && bash -c '"
check(readme_text.count(install_start_marker) == 1, "README.md: expected one canonical pinned installer command")
install_start = readme_text.find(install_start_marker)
install_end = readme_text.find("\n" + chr(96) * 3, install_start) if install_start != -1 else -1
install_command = readme_text[install_start:install_end].rstrip() if install_end != -1 else ""
bootstrap_commits = re.findall(
    r"https://raw\.githubusercontent\.com/soobujmiah/ternux/([0-9a-f]{40})/install\.sh",
    install_command,
)
check(len(bootstrap_commits) == 2 and len(set(bootstrap_commits)) == 1,
      "README.md: installer and wget fallback must use one immutable 40-character commit")
for source in (
    "bn/README.md",
    "docs/INSTALLATION.md",
    "bn/docs/INSTALLATION.md",
    "docs/QUICK-START.md",
    "bn/docs/QUICK-START.md",
    "docs/TROUBLESHOOTING.md",
    "bn/docs/TROUBLESHOOTING.md",
):
    check(install_command in read(ROOT / source),
          f"{source}: current one-command installer does not match README.md")
for source, route in (
    ("src/pages/index.astro", "/installation/"),
    ("src/pages/bn/index.astro", "/bn/installation/"),
):
    page = read(ROOT / source)
    check(route in page, f"{source}: homepage must link to the canonical installation guide")
    check("installCommand" not in page, f"{source}: homepage should not duplicate a pinned installer command")
english_home = re.sub(r"\s+", " ", read(ROOT / "src/pages/index.astro"))
bengali_home = re.sub(r"\s+", " ", read(ROOT / "src/pages/bn/index.astro"))
check("generic OCI guests" not in english_home,
      "English homepage: remove unnecessary OCI qualification detail from the overview")
check(english_home.count('code: "') == 3 and bengali_home.count('code: "') == 3,
      "Bilingual homepages should show only three concise capability cards")
check('id="boundaries"' not in english_home and 'id="boundaries"' not in bengali_home,
      "Homepages should link to the architecture page instead of repeating its summary")
check("Native GTK Manager" in read(ROOT / "src/pages/architecture.astro") and "Control Center" in read(ROOT / "src/pages/architecture.astro"),
      "English architecture page must describe the current management surfaces")
check("প্রস্তাবিত ডিফল্ট" in bengali_home and "পরিচালিত প্রোফাইল" in bengali_home,
      "Bengali homepage: profile status labels must be localized")
check("GTK Manager" in read(ROOT / "src/pages/bn/architecture.astro") and "Control Center" in read(ROOT / "src/pages/bn/architecture.astro"),
      "Bengali architecture page must describe the current management surfaces")
check("HTP remains experimental and is not a supported feature" in english_home,
      "English homepage must not present HTP as supported NPU acceleration")
check("HTP এখনো পরীক্ষামূলক; সাধারণ ব্যবহারের জন্য চালু নয়" in bengali_home,
      "Bengali homepage must not present HTP as supported NPU acceleration")
english_install_page = read(ROOT / "src/pages/installation.astro")
bengali_install_page = read(ROOT / "src/pages/bn/installation.astro")
install_pin_pattern = r"https://raw\.githubusercontent\.com/soobujmiah/ternux/([0-9a-f]{40})/install\.sh"
english_page_pins = re.findall(install_pin_pattern, english_install_page)
bengali_page_pins = re.findall(install_pin_pattern, bengali_install_page)
check(len(english_page_pins) == 2 and english_page_pins == bengali_page_pins,
      "English/Bengali installation pages must use the same immutable installer pin")
check("main কমান্ড এখন কাজ করে না" not in bengali_install_page,
      "Bengali installation page must not claim the pinned installer route is broken")
check("bash install.sh --distros debian,ubuntu,kali,alpine" in bengali_install_page,
      "Bengali installation page must use --distros for all maintained guest profiles")
check("--all</code> সব optional workload নির্বাচন করে" in bengali_install_page,
      "Bengali installation page must distinguish all workloads from all guest profiles")
for page in ("docs/QUICK-START.md", "bn/docs/QUICK-START.md"):
    text = read(ROOT / page)
    check("Debian + Xfce4" not in text,
          f"{page}: quick start still implies Debian is the only selectable guest")
check("Kali Linux" in read(ROOT / "docs/QUICK-START.md") and "Eleven additional named recipes" in read(ROOT / "docs/QUICK-START.md"),
      "English quick start must identify the current four-profile baseline and eleven unqualified recipes")
check("কালি লিনাক্স" in read(ROOT / "bn/docs/QUICK-START.md") and "আরও ১১টি নামযুক্ত" in read(ROOT / "bn/docs/QUICK-START.md"),
      "Bengali quick start must identify the current four-profile baseline and eleven unqualified recipes")
check("বর্তমান সক্ষমতা ও বাস্তবায়নের অবস্থা" in read(ROOT / "bn/README.md"),
      "Bengali README must direct readers to current capability status")
for source in ("README.md", "bn/README.md", "CHANGELOG.md", "bn/CHANGELOG.md"):
    text = read(ROOT / source)
    # Dependency versions such as the Nerd Font's v3.5.1 remain factual; the
    # removed labels are the project's major-version names in prose and headers.
    product_labels = re.findall(r"\bv[23](?:\.\d+)*\b", text, re.I)
    product_labels = [label for label in product_labels if label.lower() != "v3.5.1"]
    check(not product_labels,
          f"{source}: obsolete major-version product labels must not define the current product")
check((ROOT / "docs/next/README.md").is_file() and
      (ROOT / "bn/docs/next/README.md").is_file(),
      "English and Bengali historical planning archives must remain in source control")
for page in ("docs/INSTALLATION.md", "bn/docs/INSTALLATION.md"):
    text = read(ROOT / page)
    check("--distros debian,ubuntu,kali,alpine" in text,
          f"{page}: missing copyable multi-profile install example")


def shell_blocks(path: Path) -> list[str]:
    """Return fenced shell examples with comments removed for bilingual parity."""
    text = read(path)
    blocks: list[str] = []
    current: list[str] = []
    fence_char: str | None = None
    collect = False
    for line in text.splitlines():
        fence = re.match(r"^\s*(`{3,}|~{3,})(\w*)", line)
        if fence:
            marker = fence.group(1)[0]
            if fence_char is None:
                fence_char = marker
                collect = fence.group(2).lower() in {"", "bash", "sh", "shell"}
                current = []
            elif marker == fence_char:
                if collect:
                    blocks.append("\n".join(current))
                fence_char = None
                collect = False
                current = []
            continue
        if fence_char is not None and collect:
            current.append(line)
    return blocks


def tagged_shell_blocks(path: Path) -> list[str]:
    """Return explicitly tagged shell blocks, excluding unlabeled diagrams."""
    text = read(path)
    blocks: list[str] = []
    current: list[str] = []
    fence_char: str | None = None
    collect = False
    for line in text.splitlines():
        fence = re.match(r"^\s*(`{3,}|~{3,})(\w*)", line)
        if fence:
            marker = fence.group(1)[0]
            if fence_char is None:
                fence_char = marker
                collect = fence.group(2).lower() in {"bash", "sh", "shell"}
                current = []
            elif marker == fence_char:
                if collect:
                    blocks.append("\n".join(current))
                fence_char = None
                collect = False
                current = []
            continue
        if fence_char is not None and collect:
            current.append(line)
    return blocks


def shell_without_comments(source: str) -> str:
    """Strip shell comments outside quotes while retaining command strings."""
    output: list[str] = []
    for line in source.splitlines():
        quote = ""
        escaped = False
        kept: list[str] = []
        for char in line:
            if escaped:
                kept.append(char)
                escaped = False
                continue
            if char == "\\" and quote != "'":
                kept.append(char)
                escaped = True
                continue
            if quote:
                if char == quote:
                    quote = ""
                kept.append(char)
                continue
            if char in ("'", '"'):
                quote = char
                kept.append(char)
            elif char == "#":
                break
            else:
                kept.append(char)
        value = "".join(kept).rstrip()
        if value:
            output.append(value)
    return "\n".join(output)


english_manual = shell_blocks(ROOT / "docs/MANUAL.md")
bengali_manual = shell_blocks(ROOT / "bn/docs/MANUAL.md")
check(len(english_manual) == len(bengali_manual) > 0,
      "English/Bengali manual shell example counts differ")
for index, (english_block, bengali_block) in enumerate(zip(english_manual, bengali_manual), 1):
    check(shell_without_comments(english_block) == shell_without_comments(bengali_block),
          f"English/Bengali manual shell example {index} differs")

english_cli = tagged_shell_blocks(ROOT / "docs/CLI.md")
bengali_cli = tagged_shell_blocks(ROOT / "bn/docs/CLI.md")
check(len(english_cli) == len(bengali_cli) > 0,
      "English/Bengali CLI shell example counts differ")
for index, (english_block, bengali_block) in enumerate(zip(english_cli, bengali_cli), 1):
    check(shell_without_comments(english_block) == shell_without_comments(bengali_block),
          f"English/Bengali CLI shell example {index} differs")

english_install = shell_blocks(ROOT / "docs/INSTALLATION.md")
bengali_install = shell_blocks(ROOT / "bn/docs/INSTALLATION.md")
check(len(english_install) == len(bengali_install) > 0,
      "English/Bengali installation shell example counts differ")
for index, (english_block, bengali_block) in enumerate(zip(english_install, bengali_install), 1):
    check(shell_without_comments(english_block) == shell_without_comments(bengali_block),
          f"English/Bengali installation shell example {index} differs")

english_quickstart = shell_blocks(ROOT / "docs/QUICK-START.md")
bengali_quickstart = shell_blocks(ROOT / "bn/docs/QUICK-START.md")
check(len(english_quickstart) == len(bengali_quickstart) > 0,
      "English/Bengali quick-start shell example counts differ")
for index, (english_block, bengali_block) in enumerate(zip(english_quickstart, bengali_quickstart), 1):
    check(shell_without_comments(english_block) == shell_without_comments(bengali_block),
          f"English/Bengali quick-start shell example {index} differs")

english_usage = shell_blocks(ROOT / "docs/USAGE.md")
bengali_usage = shell_blocks(ROOT / "bn/docs/USAGE.md")
check(len(english_usage) == len(bengali_usage) > 0,
      "English/Bengali usage shell example counts differ")
for index, (english_block, bengali_block) in enumerate(zip(english_usage, bengali_usage), 1):
    check(shell_without_comments(english_block) == shell_without_comments(bengali_block),
          f"English/Bengali usage shell example {index} differs")

bengali_manual_text = read(ROOT / "bn/docs/MANUAL.md")
bengali_manual_text = re.sub(r"^---\n.*?\n---\n", "", bengali_manual_text, count=1, flags=re.S)
bengali_manual_text = re.sub(r"`[^`]*`", " ", bengali_manual_text, flags=re.S)
manual_in_fence = False
manual_latin: set[str] = set()
for line in bengali_manual_text.splitlines():
    if re.match(r"^\s*(`{3,}|~{3,})", line):
        manual_in_fence = not manual_in_fence
        continue
    if manual_in_fence:
        continue
    line = re.sub(r"!?\[[^\]]*\]\([^)]*\)|https?://\S+|<[^>]*>", " ", line)
    manual_latin.update(
        word for word in re.findall(r"\b[A-Za-z][A-Za-z0-9+.#:/_-]*\b", line)
        if word.lower() not in {"ternux", "copyright", "c", "sobuj", "miah", "soobujmiah", "gpl-3.0-or-later"}
    )
check(not manual_latin,
      f"bn/docs/MANUAL.md: Latin prose remains outside code/identifiers: {sorted(manual_latin)}")

bengali_cli_text = read(ROOT / "bn/docs/CLI.md")
bengali_cli_text = re.sub(r"^---\n.*?\n---\n", "", bengali_cli_text, count=1, flags=re.S)
bengali_cli_text = re.sub(r"`[^`]*`", " ", bengali_cli_text, flags=re.S)
cli_in_fence = False
cli_latin: set[str] = set()
for line in bengali_cli_text.splitlines():
    if re.match(r"^\s*(`{3,}|~{3,})", line):
        cli_in_fence = not cli_in_fence
        continue
    if cli_in_fence:
        continue
    line = re.sub(r"!?\[[^\]]*\]\([^)]*\)|https?://\S+|<[^>]*>", " ", line)
    cli_latin.update(
        word for word in re.findall(r"\b[A-Za-z][A-Za-z0-9+.#:/_-]*\b", line)
        if word.lower() not in {"ternux", "copyright", "c", "sobuj", "miah", "gpl-3.0-or-later"}
        and not re.fullmatch(r"v\d+(?:\.\d+)*", word.lower())
    )
check(not cli_latin,
      f"bn/docs/CLI.md: Latin prose remains outside code/identifiers: {sorted(cli_latin)}")

bengali_install_text = read(ROOT / "bn/docs/INSTALLATION.md")
bengali_install_text = re.sub(r"^---\n.*?\n---\n", "", bengali_install_text, count=1, flags=re.S)
bengali_install_text = re.sub(r"`[^`]*`", " ", bengali_install_text, flags=re.S)
install_in_fence = False
install_latin: set[str] = set()
for line in bengali_install_text.splitlines():
    if re.match(r"^\s*(`{3,}|~{3,})", line):
        install_in_fence = not install_in_fence
        continue
    if install_in_fence:
        continue
    line = re.sub(r"!?\[[^\]]*\]\([^)]*\)|https?://\S+|<[^>]*>", " ", line)
    install_latin.update(
        word for word in re.findall(r"\b[A-Za-z][A-Za-z0-9+.#:/_-]*\b", line)
        if word.lower() not in {"ternux", "copyright", "c", "sobuj", "miah", "gpl-3.0-or-later"}
        and not re.fullmatch(r"v?\d+(?:\.\d+)*", word.lower())
    )
check(not install_latin,
      f"bn/docs/INSTALLATION.md: Latin prose remains outside code/identifiers: {sorted(install_latin)}")

bengali_quickstart_text = read(ROOT / "bn/docs/QUICK-START.md")
bengali_quickstart_text = re.sub(r"^---\n.*?\n---\n", "", bengali_quickstart_text, count=1, flags=re.S)
bengali_quickstart_text = re.sub(r"`[^`]*`", " ", bengali_quickstart_text, flags=re.S)
bengali_quickstart_text = re.sub(r"\]\([^)]*\)", "]", bengali_quickstart_text, flags=re.S)
quickstart_in_fence = False
quickstart_latin: set[str] = set()
for line in bengali_quickstart_text.splitlines():
    if re.match(r"^\s*(`{3,}|~{3,})", line):
        quickstart_in_fence = not quickstart_in_fence
        continue
    if quickstart_in_fence:
        continue
    line = re.sub(r"!?\[[^\]]*\]\([^)]*\)|https?://\S+|<[^>]*>", " ", line)
    quickstart_latin.update(
        word for word in re.findall(r"\b[A-Za-z][A-Za-z0-9+.#:/_-]*\b", line)
        if word.lower() not in {"ternux", "copyright", "c", "sobuj", "miah", "soobujmiah", "gpl-3.0-or-later"}
        and not re.fullmatch(r"v?\d+(?:\.\d+)*", word.lower())
    )
check(not quickstart_latin,
      f"bn/docs/QUICK-START.md: Latin prose remains outside code/identifiers: {sorted(quickstart_latin)}")

bengali_usage_text = read(ROOT / "bn/docs/USAGE.md")
bengali_usage_text = re.sub(r"^---\n.*?\n---\n", "", bengali_usage_text, count=1, flags=re.S)
bengali_usage_text = re.sub(r"`[^`]*`", " ", bengali_usage_text, flags=re.S)
usage_in_fence = False
usage_latin: set[str] = set()
for line in bengali_usage_text.splitlines():
    if re.match(r"^\s*(`{3,}|~{3,})", line):
        usage_in_fence = not usage_in_fence
        continue
    if usage_in_fence:
        continue
    line = re.sub(r"!?\[[^\]]*\]\([^)]*\)|https?://\S+|<[^>]*>", " ", line)
    usage_latin.update(
        word for word in re.findall(r"\b[A-Za-z][A-Za-z0-9+.#:/_-]*\b", line)
        if word.lower() not in {"ternux", "copyright", "c", "sobuj", "miah", "soobujmiah", "gpl-3.0-or-later"}
        and not re.fullmatch(r"v?\d+(?:\.\d+)*", word.lower())
    )
check(not usage_latin,
      f"bn/docs/USAGE.md: Latin prose remains outside code/identifiers: {sorted(usage_latin)}")

profile_match = re.search(r'^TERNUX_DISTRO_KNOWN="([^"]+)"', read(ROOT / "lib/core.sh"), re.M)
known_profiles = profile_match.group(1).split() if profile_match else []
for page in ("docs/CLI.md", "bn/docs/CLI.md"):
    text = read(ROOT / page)
    missing = [profile for profile in known_profiles if f"`{profile}`" not in text]
    check(len(known_profiles) == 15 and not missing,
          f"{page}: CLI profile list differs from runtime profile catalog ({missing})")
installer_source = read(ROOT / "install.sh")
check('--distros LIST' in installer_source,
      "install.sh: help omits multi-profile selection")
check('    --distros)' in installer_source and 'INSTALL_ARGS+=(--distros "$DISTROS_CHOICE")' in installer_source,
      "install.sh: --distros is not forwarded to the multi-profile installer")
for rel in ("dist/docs/ACCELERATOR-QUALIFICATION.html", "dist/bn/docs/ACCELERATOR-QUALIFICATION.html", "dist/docs/GRAPHICS-PERSISTENCE.html"):
    check('<div class="table-scroll"><table>' in read(ROOT / rel), f"{rel}: wide tables need a scroll container")

english_docs_index = read(ROOT / "docs/index.md")
bengali_docs_index = read(ROOT / "bn/docs/index.md")
for required in ("## Get started", "## Use and fix your system", "## Add tools and workloads", "## Understand Ternux"):
    check(required in english_docs_index, f"English docs index missing simple task group: {required}")
for required in ("## শুরু করুন", "## ব্যবহার করুন ও সমস্যা ঠিক করুন", "## প্রয়োজনীয় টুল যোগ করুন", "## Ternux কীভাবে কাজ করে"):
    check(required in bengali_docs_index, f"Bengali docs index missing simple task group: {required}")
check(english_docs_index.count("(INSTALLATION.html)") == 1 and bengali_docs_index.count("(INSTALLATION.html)") == 1,
      "Documentation indexes must not repeat the installation link")
docs_layout_source = read(ROOT / "src/components/DocumentationLayout.astro")
check('class="docs-toc"' not in docs_layout_source and 'class="article-pagination"' not in docs_layout_source,
      "Documentation pages should not repeat the right-side TOC and bottom navigation")
check("<details data-doc-details>" in docs_layout_source,
      "Documentation navigation should be collapsible on mobile")
markdown_page_source = read(ROOT / "src/components/MarkdownPage.astro")
check('import DocumentationLayout' in markdown_page_source and 'import SiteLayout' not in markdown_page_source,
      "MarkdownPage.astro: contributor pages must reuse the shared documentation layout")
distro_detail_source = read(ROOT / "src/components/DistroDetail.astro")
check('অ্যান্ড্রয়েডে ${name}' in distro_detail_source,
      "DistroDetail.astro: Bengali profile heading must be localized")
check("চারটি মূল স্তর, ছয়টি কার্যকর উপাদান" in read(ROOT / "src/pages/bn/architecture.astro"),
      "Bengali architecture page must explain the four-layer/six-component hierarchy")
for required in ("পরীক্ষার সারাংশ", "কর্মক্ষমতার রেখাচিত্র", "ডিভাইস ও মডেল", "যোগ্যতার সীমা"):
    check(required in read(ROOT / "src/pages/bn/evidence/htp-soak.astro"),
          f"Bengali HTP report missing localized section label: {required}")
social_source = read(ROOT / "src/layouts/SiteLayout.astro")
check('lang === "bn" ? "ইং" : "BN"' in social_source,
      "SiteLayout.astro: language switcher labels must match the active UI language")
check('property="og:locale"' in social_source,
      "SiteLayout.astro: localized Open Graph locale missing")
for required in ('property="og:image"', 'property="og:image:width"', 'property="og:image:height"', 'property="og:image:alt"', 'name="twitter:card"', 'name="twitter:image"', 'name="twitter:image:alt"', '"BreadcrumbList"'):
    check(required in social_source, f"SiteLayout.astro: missing social metadata {required}")
card = (ROOT / "assets/img/og-card.png").read_bytes()
check(card[:8] == b"\x89PNG\r\n\x1a\n" and card[12:16] == b"IHDR", "assets/img/og-card.png: invalid PNG header")
if len(card) >= 26 and card[:8] == b"\x89PNG\r\n\x1a\n":
    card_size = (int.from_bytes(card[16:20], "big"), int.from_bytes(card[20:24], "big"))
    check(card_size == (1200, 630), f"assets/img/og-card.png: expected 1200x630, got {card_size}")
    check(card[24:26] == bytes((8, 2)), "assets/img/og-card.png: expected 8-bit RGB color")

for source in site_pages:
    for raw in re.findall(r"\bhref=[\"']([^\"']+)", read(source), re.I):
        raw = html.unescape(raw)
        parsed = urlparse(raw)
        repository_prefix = "/soobujmiah/ternux/blob/main/"
        if parsed.netloc == "github.com" and parsed.path.startswith(repository_prefix):
            evidence_path = unquote(parsed.path[len(repository_prefix):])
            evidence_target = (ROOT / evidence_path).resolve()
            check(
                evidence_target.is_relative_to(ROOT) and evidence_target.is_file(),
                f"{source.relative_to(ROOT)}: missing repository evidence {raw}",
            )
        if raw.startswith(("http://", "https://", "mailto:", "tel:", "data:", "javascript:")):
            continue
        target, _, fragment = raw.partition("#")
        target = unquote(target.split("?", 1)[0])
        if target.startswith("/ternux/"):
            candidate = ROOT / "dist" / target[len("/ternux/"):]
        elif target == "/ternux":
            candidate = ROOT / "dist/index.html"
        elif target.startswith("/"):
            candidate = ROOT / "dist" / target.lstrip("/")
        else:
            candidate = (source.parent / target).resolve()
        choices = [candidate]
        if candidate.is_dir(): choices.append(candidate / "index.html")
        elif not candidate.suffix: choices.extend((candidate.with_suffix(".html"), candidate / "index.html"))
        resolved = next((item for item in choices if item.exists()), None)
        check(resolved is not None, f"{source.relative_to(ROOT)}: missing generated target {raw}")
        if resolved and fragment and resolved.suffix == ".html":
            check(unquote(fragment) in anchors(resolved), f"{source.relative_to(ROOT)}: missing fragment #{fragment}")

# Benchmark invariants: 33 combined rows and matching evidence in both languages.
def benchmark_rows(path: Path) -> list[tuple[str, str]]:
    text = read(path)
    table_match = re.search(r"\| Scene \|.*?\n\|---\|---\|---:\|---:\|\n(.*?)(?=\n### )", text, re.S)
    if not table_match:
        return []
    rows = []
    for line in table_match.group(1).splitlines():
        if not line.startswith("|"):
            continue
        cells = [cell.strip() for cell in line.strip("|").split("|")]
        if len(cells) == 4:
            rows.append((cells[2], cells[3]))
    return rows

en_rows = benchmark_rows(ROOT / "guides/device-benchmark-evidence.md")
bn_rows = benchmark_rows(ROOT / "bn/guides/device-benchmark-evidence.md")
check(len(en_rows) == len(bn_rows) == 33, "repository benchmark archive must contain 33 GL/ES scene rows in each language")
check(en_rows == bn_rows, "English/Bengali benchmark numeric rows differ")
for path in (ROOT / "guides/device-benchmark-evidence.md", ROOT / "bn/guides/device-benchmark-evidence.md"):
    text = read(path)
    for required in ("**140**", "**364**", "zink Vulkan 1.4(Adreno (TM) 825 (MESA_TURNIP))", "45 FPS", "465 FPS"):
        check(required in text, f"{path.relative_to(ROOT)}: missing benchmark invariant {required}")

# Published compute panel must match the latest sustained workload record
# and must label the local HTP result as research-only.
compute_site = read(ROOT / "src/components/ComputeBench.astro")
for required in ("Qwen2.5 0.5B-named", "35.1", "600", "25 / 25", "50.5", "Managed extension", "Disabled", "not be presented as supported NPU acceleration"):
    check(required in compute_site, f"compute panel missing current evidence or boundary: {required}")

for benchmark_path in (ROOT / "docs/BENCHMARKS.md", ROOT / "bn/docs/BENCHMARKS.md"):
    benchmark_text = read(benchmark_path)
    check("| `stable-diffusion.cpp` Vulkan | **Verified:**" in benchmark_text, f"{benchmark_path.relative_to(ROOT)} must report the completed Vulkan image workload")
    check("Inference, image output, and seconds/image are **untested**" not in benchmark_text, f"{benchmark_path.relative_to(ROOT)} retains superseded Stable Diffusion status")

# Sitemap and canonical-host configuration.
config = read(ROOT / "_config.yml")
check(re.search(r"^url:\s+https://soobujmiah\.github\.io\s*$", config, re.M) is not None, "_config.yml: url must not duplicate baseurl")
check(re.search(r"^baseurl:\s+/ternux\s*$", config, re.M) is not None, "_config.yml: expected /ternux baseurl")
try:
    sitemap = ET.parse(ROOT / "dist/sitemap.xml").getroot()
    namespace = {"s": "http://www.sitemaps.org/schemas/sitemap/0.9", "x": "http://www.w3.org/1999/xhtml"}
    entries = sitemap.findall("s:url", namespace)
    source_only = {
        ROOT / "docs/SEO.md", ROOT / "docs/index.md", ROOT / "docs/DOCUMENT-SCOPE.md", ROOT / "CHANGELOG.md",
        ROOT / "docs/V3-ARCHITECTURE.md", ROOT / "docs/NEXT-ARCHITECTURE.md", ROOT / "docs/NEXT-PROPOSALS.md",
        ROOT / "docs/V2-RELEASE-READINESS.md", ROOT / "docs/V3-RELEASE-READINESS.md",
        ROOT / "docs/V2-RELEASE-REPORT.md", ROOT / "docs/V3-PROPOSALS.md",
        ROOT / "docs/TERMUX-APT.md",
    }
    # docs/next/**, docs/release/** and docs/project/** are noindex and
    # are not included in the public sitemap.
    nested_published = {ROOT / "docs/release", ROOT / "docs/next", ROOT / "docs/project"}

    def _is_nested_published(path: Path) -> bool:
        return any(root in path.parents for root in nested_published)

    # Includes the English and Bengali docs index routes emitted from the
    # generated docs.html / bn/docs.html pages.
    expected_urls = 4 + 2 * sum(
        english not in source_only and not _is_nested_published(english) for english, _ in pairs
    )
    # Nested planning, project and historical release trees are noindex
    # and therefore do not contribute URLs to the public sitemap.
    # Top-level Astro site pages rendered as directory routes (see
    # scripts/finalize-site.mjs `directoryRoutes`): each route ships as an
    # EN/BN pair, so every entry contributes two sitemap URLs. 404.html is
    # excluded from the sitemap by the finalizer.
    site_page_pairs = [
        "platform",
        "distributions",
        "distributions/debian",
        "distributions/ubuntu",
        "distributions/kali",
        "distributions/alpine",
        "capabilities",
        "architecture",
        "installation",
        "evidence",
        "evidence/htp-soak",
        "community",
        "about",
    ]
    for slug in site_page_pairs:
        check(
            (ROOT / "src/pages" / f"{slug}.astro").exists(),
            f"src/pages/{slug}.astro: site page listed in the sitemap formula is missing",
        )
        check(
            (ROOT / "src/pages/bn" / f"{slug}.astro").exists(),
            f"src/pages/bn/{slug}.astro: Bengali sibling listed in the sitemap formula is missing",
        )
    expected_urls += 2 * len(site_page_pairs)
    check(len(entries) == expected_urls, f"dist/sitemap.xml: expected {expected_urls} bilingual URLs")
    for entry in entries:
        check(len(entry.findall("x:link", namespace)) == 3, "dist/sitemap.xml: every URL needs en, bn, and x-default alternates")
except (ET.ParseError, OSError) as exc:
    errors.append(f"dist/sitemap.xml: parse failed: {exc}")

# Markdown fence balance and rendered-ID uniqueness catch common documentation regressions.
for schema in sorted((ROOT / "docs/next/architecture/schemas").glob("*.schema.json")):
    public_schema = ROOT / "public/schemas" / schema.name
    built_schema = ROOT / "dist/schemas" / schema.name
    check(public_schema.is_file() and public_schema.read_bytes() == schema.read_bytes(),
          f"{public_schema.relative_to(ROOT)}: published schema must match {schema.relative_to(ROOT)}")
    check(built_schema.is_file() and built_schema.read_bytes() == schema.read_bytes(),
          f"{built_schema.relative_to(ROOT)}: built schema must match {schema.relative_to(ROOT)}")

for path in [p for p in ROOT.rglob("*.md") if ".git" not in p.parts and not is_local_artifact(p)]:
    text = read(path)
    count = sum(1 for line in text.splitlines() if re.match(r"^\s*```", line))
    check(count % 2 == 0, f"{path.relative_to(ROOT)}: unbalanced fenced code blocks")
    rendered_ids = re.findall(r"\sid=[\"']([^\"']+)", text, re.I)
    seen_slugs: dict[str, int] = {}
    for _, heading in markdown_headings(path):
        title = re.sub(r"\s+\{#[^}]+\}\s*$", "", heading)
        slug = gh_slug(title)
        if slug:
            ordinal = seen_slugs.get(slug, 0)
            seen_slugs[slug] = ordinal + 1
            rendered_ids.append(slug if ordinal == 0 else f"{slug}-{ordinal}")
    duplicates = sorted({value for value in rendered_ids if rendered_ids.count(value) > 1})
    check(not duplicates, f"{path.relative_to(ROOT)}: duplicate rendered IDs: {duplicates}")

if errors:
    print(f"documentation checks failed ({len(errors)} errors / {checks} assertions):", file=sys.stderr)
    for error in errors:
        print(f"- {error}", file=sys.stderr)
    raise SystemExit(1)

print(f"documentation checks passed: {checks} assertions, {links_checked} internal links, {len(pairs)} bilingual page pairs")
