import fs from "node:fs";
import path from "node:path";
import { marked } from "marked";
import { gfmHeadingId } from "marked-gfm-heading-id";

marked.use(gfmHeadingId());
const root = process.cwd();
const base = "/ternux";

function rewriteHtml(html: string, route: string) {
  const sourceDir = path.dirname(path.join(root, route));
  return html
    .replace(
      /\b(href|src)=(['"])(\/[^#][^'"]*)\2/g,
      (_m, attr, quote, value) => ` ${attr}=${quote}${base}${value}${quote}`,
    )
    .replace(
      /href=(['"])((?![a-z][a-z0-9+.-]*:|\/\/)[^:'"#][^'"]*?)\.md(#[^'"]*)?\1/gi,
      (_m, q, value, hash = "") => {
        const target = path.resolve(sourceDir, `${value}.md`);
        const relative = path.relative(root, target).split(path.sep).join("/");
        const publicDoc =
          /^(docs|bn\/docs)\/(?!README|SEO\.md|DOCUMENT-SCOPE\.md|V2-RELEASE-READINESS\.md|V3-RELEASE-READINESS\.md|V2-RELEASE-REPORT\.md|V3-PROPOSALS\.md|V3-ARCHITECTURE\.md|NEXT-ARCHITECTURE\.md|NEXT-PROPOSALS\.md|TERMUX-APT\.md)[^/]+\.md$/.test(
            relative,
          ) ||
          /^(docs|bn\/docs)\/project\/(?!DEVICE-VERIFICATION\.md|NEXT-ACTIONS\.md|RELEASE-STATUS\.md).+\.md$/.test(
            relative,
          ) ||
          /^(CONTRIBUTING|bn\/CONTRIBUTING)\.md$/.test(relative);
        if (!publicDoc)
          return `href=${q}https://github.com/soobujmiah/ternux/blob/main/${relative}${hash}${q}`;
        return `href=${q}${value}.html${hash}${q}`;
      },
    )
    .replace(/<table>/g, '<div class="table-scroll"><table>')
    .replace(/<\/table>/g, "</table></div>");
}

export type Page = {
  route: string;
  title: string;
  description: string;
  lang: string;
  alt_url?: string;
  source: string;
  html: string;
};
export function getPage(route: string): Page {
  const source = path.join(root, route);
  const raw = fs.readFileSync(source, "utf8");
  const match = raw.match(/^---\s*\n([\s\S]*?)\n---\s*\n/);
  const data: Record<string, string> = {};
  if (match) {
    for (const line of match[1].split(/\r?\n/)) {
      const field = line.match(/^([A-Za-z_][\w-]*):\s*(.*?)\s*$/);
      if (!field) continue;
      const scalar = field[2];
      const wrapped =
        (scalar.startsWith('"') && scalar.endsWith('"')) ||
        (scalar.startsWith("'") && scalar.endsWith("'"));
      data[field[1]] = wrapped ? scalar.slice(1, -1) : scalar;
    }
  }
  const content = match ? raw.slice(match[0].length) : raw;
  const title = String(data.title || path.basename(route, ".md"));
  const description = String(
    data.description || "Ternux technical documentation and device evidence.",
  );
  const html = rewriteHtml(marked.parse(content) as string, route);
  return {
    route,
    title,
    description,
    lang: String(data.lang || (route.startsWith("bn/") ? "bn" : "en")),
    alt_url: data.alt_url,
    source: route,
    html,
  };
}
export function allPages(lang: "en" | "bn") {
  const dir = path.join(root, lang === "bn" ? "bn/docs" : "docs");
  const files: string[] = [];
  function visit(current: string) {
    const currentRelative = path
      .relative(dir, current)
      .split(path.sep)
      .join("/");
    const inPublishedTree = ["project"].some(
      (section) =>
        currentRelative === section ||
        currentRelative.startsWith(`${section}/`),
    );
    for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
      const absolute = path.join(current, entry.name);
      if (
        entry.isDirectory() &&
        (current === dir ? ["project"].includes(entry.name) : inPublishedTree)
      ) {
        visit(absolute);
      } else if (entry.isFile() && entry.name.endsWith(".md")) {
        const relative = path.relative(dir, absolute).split(path.sep).join("/");
        if (
          [
            "README.md",
            "SEO.md",
            "DOCUMENT-SCOPE.md",
            "V2-RELEASE-READINESS.md",
            "V3-RELEASE-READINESS.md",
            "V2-RELEASE-REPORT.md",
            "V3-PROPOSALS.md",
            "V3-ARCHITECTURE.md",
            "NEXT-ARCHITECTURE.md",
            "NEXT-PROPOSALS.md",
            "TERMUX-APT.md",
            "project/DEVICE-VERIFICATION.md",
            "project/NEXT-ACTIONS.md",
            "project/RELEASE-STATUS.md",
          ].includes(relative)
        )
          continue;
        files.push(path.relative(root, absolute).split(path.sep).join("/"));
      }
    }
  }
  visit(dir);
  return files.map((route) => getPage(route));
}
export function baseUrl(pathname: string) {
  return `${base}${pathname.startsWith("/") ? pathname : `/${pathname}`}`;
}
export function pageUrl(page: Page) {
  const local = page.route
    .replace(/\.md$/, ".html")
    .replace(/^bn\//, "/bn/")
    .replace(/^docs\//, "/docs/");
  return baseUrl(local.startsWith("/") ? local : `/${local}`);
}
