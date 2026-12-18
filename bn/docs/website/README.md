# Ternux ওয়েবসাইট

<https://soobujmiah.github.io/ternux/> ঠিকানায় প্রকাশিত অফিসিয়াল
ওয়েবসাইটের স্থাপত্য ও রক্ষণাবেক্ষণ নোট। এটি শুধু অবদানকারীদের জন্য
রিপোজিটরি ডকুমেন্টেশন; প্রকাশিত সাইটের অংশ নয়।

[English version](../../../docs/website/README.md)

## স্ট্যাক ও বিল্ড

- Astro 7 static site। উৎস `src/`-এ, তৈরি output `dist/`-এ।
- `astro.config.mjs` GitHub Pages-এর site/base URL ও directory-style route
  নির্ধারণ করে। `npm run build` Astro এবং `scripts/finalize-site.mjs`
  চালায়; এটি asset কপি, directory route finalization এবং canonical ও
  language-alternate metadata-সহ sitemap তৈরি করে।
- Deployment workflow `main` থেকে চলে। এটি site build করে, আগে প্রকাশিত
  দুইটি signed APT channel সংরক্ষণ করে, Pages artifact upload করে, তারপর
  deploy করে। APT preservation ধাপ বাদ দিয়ে শুধু `dist/` upload করবেন না।

## তথ্য-স্থাপত্য

| অংশ | Route | উদ্দেশ্য |
| --- | --- | --- |
| পরিচিতি | `/`, `/bn/` | প্রকল্পের ধারণা, সক্ষমতার মানচিত্র, environment ও evidence |
| সিস্টেম | `/platform/` | Android host ও Linux guest-এর সম্পর্ক |
| পরিবেশ | `/distributions/` | চারটি maintained desktop profile ও সীমা |
| সক্ষমতা | `/capabilities/` | workload অনুযায়ী সক্ষমতা ও maturity |
| স্থাপত্য | `/architecture/` | Android, Termux, Ternux control ও Linux guest স্তর |
| Evidence lab | `/evidence/` | পরিমাপ করা workload, device context ও qualification |
| HTP field report | `/evidence/htp-soak/` | দশ মিনিটের Hexagon HTP0 inference, chart ও raw data |
| Field manual | `/docs/` | কাজভিত্তিক technical documentation |
| ইনস্টলেশন | `/installation/` | source-pinned installation ও প্রথম চালনা |
| প্রকল্প | `/about/` | প্রকল্পের নীতি ও দিকনির্দেশনা |
| Community | `/community/` | অবদান ও community তথ্য |
| 404 | `/404.html` | পৃষ্ঠা না পেলে recovery route |

প্রকাশিত প্রতিটি product surface-এর বাংলা ও ইংরেজি সংস্করণ আছে এবং
canonical/language metadata পরস্পরের সঙ্গে যুক্ত। HTP field report দুই
ভাষাতেই প্রকাশিত। Documentation sidebar আলাদা পাঁচটি group ও ২২টি
সমান্তরাল destination নিয়ে `src/data/navigation.ts`-এ থাকে।

## ভিজ্যুয়াল সিস্টেম

বর্তমান ভিজ্যুয়াল দিকনির্দেশনা হলো **immersive engineering field system**।
এটি প্রচলিত software landing page নয় এবং আগের navigation-এর reskin-ও নয়।
Shared shell-এ রয়েছে:

- Desktop-এ স্থায়ী numbered engineering rail, compact context bar এবং
  মোবাইলে আলাদা navigation index।
- Android, native Termux, managed Linux guest ও compute backend-এর সম্পর্ক
  বোঝাতে orbital system visualization।
- Data strip, capability module, environment card, evidence panel এবং
  স্পষ্ট maturity label।
- Dark graphite/green field, phosphor-lime focus, mint/cyan telemetry,
  experimental সতর্কতায় amber, সূক্ষ্ম border ও সংযত motion।
- Responsive layout, keyboard focus এবং reduced-motion support।

`src/layouts/SiteLayout.astro` global shell, navigation, metadata,
language alternate ও footer নিয়ন্ত্রণ করে। `src/styles/site.css` একমাত্র
global stylesheet। অবসরপ্রাপ্ত refresh/redesign/reconstruction CSS stack
এখানে আর import হয় না। Shared style এই একক system-এ রাখুন; পুরোনো
design patch করতে দ্বিতীয় cascade layer যোগ করবেন না।

বাংলা ও ইংরেজি landing page আলাদাভাবে লেখা, তবে তথ্যের ক্রম ও সমতুল্য
link একই। HTP report দুই ভাষায় একই measurement, chart, সীমাবদ্ধতা ও
source artifact দেখায়।

## Evidence নীতি

1. Repository ও experiment artifact-ই সত্যের উৎস। feature, command,
   benchmark, release fact বা hardware support উদ্ভাবন করবেন না।
2. Maintained, available, optional, device-dependent, preview ও
   experimental অবস্থা আলাদা রাখুন। গবেষণায় সফল run মানেই supported
   product feature নয়।
3. HTP এখনো experimental। ১৫ ডিসেম্বর ২০২৬-এর দশ মিনিটের record একটি
   device-এ করা; একই সময়ে অন্য app চলছিল এবং HTP frequency telemetry
   পাওয়া যায়নি। তাই “probable thermal throttling” লিখুন, নিশ্চিত নয়।
4. Model identity caveat রাখুন: GGUF filename/metadata-তে 0.5B,
   runtime-এ model type 1B ও 630.17M parameter।
5. Device, model, backend, test duration ও limitation ছাড়া raw
   performance number প্রকাশ করবেন না।
6. বাংলা page ইংরেজি information architecture অনুসরণ করবে; technical
   নাম, command ও code প্রয়োজনমতো ইংরেজিতে থাকবে।

## যাচাই

রিপোজিটরির মূল ফোল্ডার থেকে চালান:

```bash
npm ci
npm run build
python3 tests/docs_check.py
python3 tests/palette_consistency.py
npm run format:check
```

Website validation route parity, canonical/hreflang metadata, SEO field,
unique ID, image alt text, internal link, evidence route content ও
generated sitemap পরীক্ষা করে। Production deployment PR validation থেকে
আলাদা; Pages workflow-এর ফল দেখে প্রকাশ নিশ্চিত করতে হবে।
