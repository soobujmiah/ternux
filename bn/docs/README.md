# টার্নাক্স নথির উৎস

এই ডিরেক্টরিতে প্রকাশিত নথির বাংলা উৎস রয়েছে। ইংরেজি সমান্তরাল নথি হলো
[`docs/`](../../docs/README.md); ব্যবহারকারীর জন্য দৃশ্যমান আচরণ, নেভিগেশনের ক্রম,
সতর্কতা, কমান্ড ও প্রমাণের সীমা দুই ভাষায় একই রাখতে হবে।

**প্রকাশিত নথি কেন্দ্র:** <https://soobujmiah.github.io/ternux/bn/docs/>

## নথির বিন্যাস

| বিভাগ | পৃষ্ঠা |
|---|---|
| শুরু করুন | `index.md`, `QUICK-START.md`, `INSTALLATION.md`, `MANUAL.md` |
| প্রকল্পের গল্প | [`ORIGIN.md`](ORIGIN.md) — মোবাইল-অনলি কম্পিউটিং যাত্রা এবং Ternux ও ADT প্রকল্পের বাংলা বিবরণ |
| বর্তমান সক্ষমতা ও প্রকল্পের দিকনির্দেশ | [`project/IMPLEMENTATION-STATUS.md`](project/IMPLEMENTATION-STATUS.md)-এ source-ভিত্তিক বর্তমান capability matrix; [`project/PROJECT-ROADMAP.md`](project/PROJECT-ROADMAP.md)-এ প্রকৌশল অগ্রাধিকার ও qualification gap; [`project/SERVICE-ARCHITECTURE.md`](project/SERVICE-ARCHITECTURE.md)-এ বর্তমান management surface। ঐতিহাসিক release ও planning archive শুধু source control-এ থাকে; public website route বা product navigation হিসেবে প্রকাশিত হয় না। |
| শুধু সংগ্রহশালায় থাকা নিরীক্ষার প্রমাণ | [`audit/WEBSITE-CAPABILITY-AUDIT-2026-12-19.md`](../../docs/audit/WEBSITE-CAPABILITY-AUDIT-2026-12-19.md)-এ বর্তমান source-ভিত্তিক website capability baseline আছে। আগের audit-গুলো তারিখযুক্ত snapshot; blanket device qualification দাবি নয়। |
| প্ল্যাটফর্মের স্থাপত্য ও প্রমাণ | [`ARCHITECTURE.md`](ARCHITECTURE.md), [`project/SYSTEM-ARCHITECTURE.md`](project/SYSTEM-ARCHITECTURE.md), [`project/SERVICE-ARCHITECTURE.md`](project/SERVICE-ARCHITECTURE.md) এবং [`BENCHMARKS.md`](BENCHMARKS.md)-এ বর্তমান ব্যবস্থা ও পরিমাপ করা workload আছে। |
| প্যাকেজ বিতরণ | [`TERMUX-APT.md`](TERMUX-APT.md) (প্যাকেজ-সংগ্রহস্থলের বিশ্বাসযোগ্যতা ও ইনস্টল); [`../packaging/termux/README.md`](../packaging/termux/README.md) (তৈরি ও প্রকাশ) |
| সংগ্রহশালার বিস্তারিত নির্দেশিকা | [`../guides/device-benchmark-evidence.md`](../guides/device-benchmark-evidence.md), [`../guides/llama-vulkan-extension.md`](../guides/llama-vulkan-extension.md), এবং `../../guides/`-এর সংশ্লিষ্ট ইংরেজি পৃষ্ঠা (শুধু উৎস সংগ্রহশালায়; ওয়েবসাইটে প্রকাশিত নয়) |
| পরিচালনা | `USAGE.md`, `WORKLOADS.md`, `BLENDER-MCP.md`, `CONFIGURATION.md`, `GRAPHICS-PERSISTENCE.md`, [`ANDROID-PHANTOM-PROCESS.md`](ANDROID-PHANTOM-PROCESS.md), `TROUBLESHOOTING.md` |
| ধারণা ও ব্যাখ্যা | `ARCHITECTURE.md`, `BENCHMARKS.md`, `FAQ.md` |
| তথ্যসূত্র | `CLI.md`, মূল `CHANGELOG.md`, মূল `CONTRIBUTING.md` |
| নথির scope | [`DOCUMENT-SCOPE.md`](../../docs/DOCUMENT-SCOPE.md)-এ বর্তমান, ঐতিহাসিক, ভবিষ্যৎ, shared, deprecated ও review-needed শ্রেণি আছে। |

`QUICK-START.md` ওয়েবসাইটে `llama.cpp` extension-এর সংক্ষিপ্ত পথ দেখায়। এর
সমান্তরাল repository guide-এ publication verification এবং automated বা manual
installation-এর বিস্তারিত আছে। `index.md` হলো কাজভিত্তিক প্রকাশিত নথি-কেন্দ্র।
`src/pages/`-এর Astro route উৎস-পৃষ্ঠাকে আগের `.html` ঠিকানায় প্রকাশ করে;
`src/data/navigation.ts`-এ bilingual navigation model আছে। বর্তমান product
identity `assets/site-identity-2026.css`-এ সংজ্ঞায়িত এবং homepage, overview,
documentation ও error route-এ প্রয়োগ করা হয়েছে। English ও বাংলা পৃষ্ঠার বিষয়,
বিভাগের ক্রম এবং navigation একইভাবে সাজান।

## নথি লেখার নিয়ম

1. প্রতিটি সমান্তরাল পৃষ্ঠায় পরস্পরের ঠিকানা-সহ `alt_url` ফ্রন্টম্যাটার দিন।
2. ফ্রন্টম্যাটারের শিরোনাম পৃষ্ঠার ভেতরে `#` শিরোনাম হিসেবে আবার লিখবেন না; ওয়েবসাইটের খোলস নিজেই একটিমাত্র `<h1>` দেখায়।
3. অনুবাদে কমান্ড, শনাক্তকারী, সংখ্যাসূচক প্রমাণ ও সতর্কতার গুরুত্ব অপরিবর্তিত রাখুন।
4. ফলাফলকে **পরিমাপ করা**, **পর্যবেক্ষণ করা**, **তৈরি হওয়ার প্রতিবেদন** অথবা **পরীক্ষা করা হয়নি**—এইভাবে চিহ্নিত করুন।
5. শুধু সফলভাবে তৈরি হওয়া বা রেন্ডারার শনাক্ত হওয়া থেকে গতি বা কর্মদক্ষতার সিদ্ধান্ত টানবেন না।
6. বিদ্যমান শিরোনামের সংযোগ-খণ্ড স্থির রাখুন; বদলালে সেটিতে আসা প্রতিটি সংযোগও হালনাগাদ করুন।
7. কাজের ধরন বা সরঞ্জামের কার্ডকে মূল প্রকল্পের সংগ্রহশালায় সংযুক্ত করুন।
8. প্রয়োজন হলে দুই ভাষার সূচনাপৃষ্ঠা, রিডমি-তালিকা, নেভিগেশন-তথ্য ও সাইটম্যাপ একসঙ্গে হালনাগাদ করুন।
9. [`CONTRIBUTING.md`](../CONTRIBUTING.md)-এ উল্লেখিত যাচাই চালান।
10. প্রকাশিত কর্মদক্ষতা-পরীক্ষার পৃষ্ঠা সংক্ষিপ্ত রাখুন। যন্ত্রে পরীক্ষার সম্পূর্ণ পদ্ধতি,
    নিরীক্ষার বিবরণ, কাঁচা লগের অবস্থান ও তারিখসহ পরীক্ষার ইতিহাস সংগ্রহশালার
    নির্দেশিকা বা পরীক্ষার নথিতে রাখুন; ওয়েবসাইটে কপি না করে মূল নথিতে সংযোগ দিন।

যৌথ পৃষ্ঠা-খোলস `src/layouts/SiteLayout.astro`-এ, নকশার ধরন `src/styles/site.css`-এ,
আর বিষয় লোড ও রুট-নিরাপদ সংযোগ রূপান্তর `src/lib/content.ts`-এ রয়েছে। অ্যাস্ট্রো
তৈরি করা `dist/` ফল `.github/workflows/deploy.yml` দিয়ে প্রকাশিত হয়; নির্দিষ্ট
কর্মপ্রবাহ হাতে চালু না করা পর্যন্ত মূল ওয়েবসাইটে প্রকাশ হয় না। চালনার ভার কম
রাখুন এবং কম অ্যানিমেশনের পছন্দকে সম্মান করুন।
