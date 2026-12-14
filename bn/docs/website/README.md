# Ternux ওয়েবসাইট

<https://soobujmiah.github.io/ternux/> ঠিকানায় প্রকাশিত অফিসিয়াল
ওয়েবসাইটের স্থাপত্য ও রক্ষণাবেক্ষণ নোট। এটি শুধু সংগ্রহশালার
অবদানকর্তা-ডকুমেন্টেশন; প্রকাশিত সাইটের অংশ নয়।

[English version](../../../docs/website/README.md)

## স্ট্যাক

- **Astro 7** স্ট্যাটিক সাইট, কোনো ক্লায়েন্ট ফ্রেমওয়ার্ক নয়। উৎস
  `src/`-এ, আউটপুট `dist/`-এ।
- `astro.config.mjs`-এ `site: https://soobujmiah.github.io`,
  `base: /ternux`, `build.format: "file"` এবং
  `trailingSlash: "always"` নির্ধারিত। তাই শীর্ষস্তরের পাতাগুলো
  ডিরেক্টরি রুট হিসেবে প্রকাশিত হয়
  (`/ternux/platform/` → `dist/platform/index.html`)।
- `npm run build` প্রথমে `astro build`, তারপর
  `scripts/finalize-site.mjs` চালায় — ফন্ট ও ছবি কপি, তৈরি `docs.html`
  ফাইলগুলোকে ডিরেক্টরি ইনডেক্সে রূপান্তর, `directoryRoutes`-এ ঘোষিত
  ২৮টি ডিরেক্টরি-রুট কপি, এবং `noindex`/404 বাদ ও `hreflang`
  বিকল্পসহ `sitemap.xml` লেখা।

## তথ্য-স্থাপত্য

| অংশ                      | ইংরেজি                                                      | বাংলা                                           |
| ------------------------ | ----------------------------------------------------------- | ----------------------------------------------- |
| ল্যান্ডিং                | `src/pages/index.astro`                                     | `src/pages/bn/index.astro`                      |
| প্ল্যাটফর্ম              | `src/pages/platform.astro`                                  | `src/pages/bn/platform.astro`                   |
| ডিস্ট্রিবিউশন সারসংক্ষেপ | `src/pages/distributions.astro`                             | `src/pages/bn/distributions.astro`              |
| ডিস্ট্রিবিউশন বিবরণ      | `src/pages/distributions/{debian,ubuntu,kali,alpine}.astro` | `src/pages/bn/distributions/*.astro`            |
| সক্ষমতা                  | `src/pages/capabilities.astro`                              | `src/pages/bn/capabilities.astro`               |
| স্থাপত্য                 | `src/pages/architecture.astro`                              | `src/pages/bn/architecture.astro`               |
| ইনস্টলেশন                | `src/pages/installation.astro`                              | `src/pages/bn/installation.astro`               |
| রিলিজ                    | `src/pages/releases.astro`                                  | `src/pages/bn/releases.astro`                   |
| কমিউনিটি                 | `src/pages/community.astro`                                 | `src/pages/bn/community.astro`                  |
| সম্পর্কে                 | `src/pages/about.astro`                                     | `src/pages/bn/about.astro`                      |
| ডকুমেন্টেশন              | `src/pages/docs/**` (`docs/*.md` রেন্ডার)                   | `src/pages/bn/docs/**` (`bn/docs/*.md` রেন্ডার) |
| 404                      | `src/pages/404.astro`                                       | (সাঝা; সাইটম্যাপ থেকে বাদ)                      |

প্রতিটি শীর্ষস্তরের পাতা দুই ভাষায় থাকবে এবং `canonical`/`altUrl`
প্রস পরস্পরের দিকে যাবে; `tests/docs_check.py` জোড়া, সাইটম্যাপ-সংখ্যা
এবং প্রতি URL-এ তিনটি `hreflang` বিকল্প যাচাই করে।

## ডিজাইন সিস্টেম

ভিজ্যুয়াল ভাষা "rack & rule": আয়তকৃত হেয়ারলাইন প্যানেল, মনোস্পেস
সিস্টেম ক্রোম, নম্বরযুক্ত মডিউল (`MOD-01`, `OPT-01`), ব্লুপ্রিন্ট গ্রিড,
উইন্ডো-ক্রোম টাইটেলবার ও LED স্ট্যাটাস চিপ — একটি লিনাক্স-ওয়ার্কস্টেশন
কনসোল নান্দনিকতা, মার্কেটিং গ্রেডিয়েন্ট সাইট নয়।

- `src/styles/tokens.css` এক-উৎস সত্য: ফন্ট, দুটি কাস্টম প্রপার্টি
  পরিবার, টাইপ/লেআউট/শেপ/এলিভেশন/গ্রেডিয়েন্ট/মোশন/ফোকাস টোকেন
  (শেপ টোকেন চৌকো: `--r-sm` 2px … `--r-pill` 2px), ব্লুপ্রিন্ট
  `--grid-line` ও সিমান্টিক কালর (গাঢ় সবুজ-টিনটেড গ্রাফাইট সারফেস +
  পণ্যের Green কালরওয়ে-সহ ফসফর-সবুজ অ্যাকসেন্ট)। `src/styles/site.css`
  সবার আগে এটি ইম্পোর্ট করে।
- `SiteLayout.astro`-তে CSS ক্যাস্কেড ক্রম সিদ্ধান্তমূলক: লেগেসি লেয়ার
  (`site.css` → `site-refresh` → `site-redesign` → `site-v4` →
  `reconstruction`) আগে, তারপর `pages.css` (শুধু অভ্যন্তরীণ পাতার
  কম্পোনেন্ট), তারপর `workstation.css` (সাঝা সারফেস: টপবার, ফুটার,
  বোতন, সেকশন-হেড/কিকার, কোড, ক্রাম্ব, ডকস শেল, টেবিল), সবার শেষে
  `home-console.css` (শুধু হোমপেজের `ws-*` ক্লাস: হিরো কনসোল রিডআউট,
  স্পেসবার, প্রোফাইল/সক্ষমতা মডিউল, পাইপলাইন, ব্লুপ্রিন্ট ফ্রেম,
  র্যাক ইউনিট, ব্যান্ড, ক্লেইম, ইনস্টল টার্মিনাল)। শেষ ইম্পোর্টই
  সাঝা সিলেক্টরে জয়ী — লেগেসি লেয়ার নয়, `workstation.css`/
  `home-console.css` বাড়ান।
- হোমপেজ শুধু নতুন `ws-*` মার্কআপ ব্যবহার করে। লেগেসি হোমপেজ ক্লাস
  (`home-hero`, `proof-rail`, `matrix-title`, `device-orbit`,
  `distro-grid`, `capability-grid`, `install-layout`, …) ফিরিয়ে আনবেন
  না; সেগুলো কেবল লেগেসি CSS-এ ঐতিহাসিক লেয়ার হিসেবে টিকে আছে।
- কম্পোনেন্ট বা পাতার CSS-এ অক্স-হেক্স রঙ যোগ করবেন না। স্টেট সিমান্টিক
  টোকেন রাখে (`--ok`, `--warn`, `--danger`, `--cyan`, `--amber`)।
- সাঝা কম্পোনেন্ট: `SiteLayout` (শেল, নেভ, ফুটার, কপি হ্যান্ডলার,
  ব্রেডক্রাম্ব JSON-LD), `DocumentationLayout` (ডকস শেল, সাইডবার সার্চ,
  আগের/পরবর্তী), `MarkdownPage`, `DistroDetail`
  (`src/data/distributions.ts` থেকে চলা দ্বিভাষিক বিবরণ রেন্ডারার),
  `WorkstationDiagram`, `ComputeBench`, `RenderBench`, `MeshGlyph`।
- ডকস সাইডবারের ক্রম `src/data/navigation.ts`-এ (পাঁচটি গ্রুপ, প্রতি
  ভাষায় ২৩টি গন্তব্য, দুই ভাষায় একই ক্রম)। ডকস পাতার আগের/পরবর্তী
  লিংক সেই তালিকা থেকেই আসে।

## বিষয়বস্তু নীতি

1. মৌলিক লেখা শুধু — পুরনো সাইটের কোনো অংশ কপি করবেন না।
2. সংগ্রহশালাই সত্যের উৎস: উদ্ভাবিত ফিচার, কমান্ড, বেঞ্চমার্ক বা
   রিলিজ-তথ্য নয়। প্রমাণ সৎভাবে শ্রেণিবদ্ধ করুন (যাচাইকৃত /
   বাস্তবায়িত-অপরীক্ষিত / পরীক্ষামূলক / পরিকল্পিত / অসমর্থিত)।
3. ব্র্যান্ড বানান সর্বদা `Ternux`।
4. হোমপেজের এগারোটি ল্যান্ডিং সেকশন-আইডি ক্রমসহ থাকতে হবে
   (`platform … install`) এবং নথিভুক্ত স্ট্যাটাস-বাক্যাংশ থাকবে;
   `tests/docs_check.py` সেগুলে যাচাই করে।
5. বাংলা পাতা ইংরেজি কাঠামোর অনুরূপ (একই সেকশন, একই শিরোনাম-স্তর)
   রাখবে; কোড/কমান্ড ইংরেজিতেই থাকবে।

## যাচাই

সংগ্রহশালার মূল ফোল্ডার থেকে চালান:

```bash
npm ci
npm run build
python3 tests/docs_check.py
python3 tests/palette_consistency.py
npm run format:check
```

`tests/docs_check.py` যা কভার করে: দ্বিভাষিক জোড়া/`alt_url` পারস্পর্য,
নেভিগেশন-মিরর, প্রতি-পাতার SEO মেটাডেটা, ডুপ্লিকেট আইডি, খালি লিংক,
ছবির alt, সব তৈরি HTML-তে ইন্টারনাল লিংক ও ফ্র্যাগমেন্ট, GitHub
ব্লব-লিংক-লক্ষ্য, ল্যান্ডিং সেকশন-ক্রম এবং সাইটম্যাপ সূত্র — যেখানে
ডিরেক্টরি-রুটগুলোর জন্য স্পষ্ট `site_page_pairs` তালিকা আছে। CI
(`.github/workflows/ci.yml`) প্রতিটি পুশ ও পুল রিকোয়েস্টে সবগুলো
চালায়।

## নতুন শীর্ষস্তরের পাতা যোগ করা

1. ইংরেজি পাতা `src/pages/<name>.astro`-তে এবং বাংলা পাতা
   `src/pages/bn/<name>.astro`-তে লিখুন — পারস্পরিক `canonical` ও
   `altUrl` এবং `breadcrumbs` প্রসসহ।
2. `scripts/finalize-site.mjs`-এর `directoryRoutes`-এ দুই রুট যোগ
   করুন।
3. `tests/docs_check.py`-এর সাইটম্যাপ সূত্রের `site_page_pairs`
   তালিকায় স্লাগটি যোগ করুন (সূত্রটি সংশ্লিষ্ট EN/BN উৎস-ফাইল
   যাচাই করে)।
4. পাতাটি ফুটার/নেভিগেশন ডেটা (`SiteLayout`) থেকে এবং প্রাসঙ্গিক
   হলে দুই হোমপেজ থেকে লিংক করুন — ল্যান্ডিং সেকশন-আইডি বা
   প্রয়োজনীয় বাক্যাংশ অপসারণ ছাড়াই।
5. বিল্ড, `docs_check` চালান, তারপর কমিট করুন।

## ডিপ্লয়মেন্ট

`.github/workflows/deploy.yml` `main`-এ প্রতিটি পুশে বিল্ড করে GitHub
Pages-এ প্রকাশ করে। প্রোডাকশন অরিজিন
(`https://soobujmiah.github.io/ternux`) ও Pages অবকাঠামো স্থির —
সবুজ ওয়ার্কফ্লো দেখে ডিপ্লয় সফল ধরবেন না, বরং GitHub Pages API
দিয়ে যাচাই করুন। Google Search Console যাচাইকরণ-সম্পত্তি কখনো মুছবেন
না বা উদ্ভাবন করবেন না — সংগ্রহশালায় বর্তমানে কোনোটি নেই।

## সম্পর্কিত নথি

- [সাইট SEO নোট](../SEO.md) — ইনডেক্সিং ও স্ট্রাকচারড-ডেটা অভিপ্রায়।
- [অবদানকর্তা নির্দেশিকা](../../CONTRIBUTING.md) — ডকুমেন্টেশন
  নীতি ও পূর্ণ যাচাই-তালিকা।
- [স্থাপত্য](../ARCHITECTURE.md) — যে পণ্যটির জন্য সাইটটি লেখা।
