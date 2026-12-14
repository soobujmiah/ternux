---
title: "Ternux নথি"
description: "অ্যান্ড্রয়েড লিনাক্স ওয়ার্কস্টেশন Ternux ইনস্টল, ব্যবহার, বোঝা ও যাচাই করার কাজভিত্তিক নির্দেশিকা।"
lang: "bn"
alt_url: "/docs/"
---

Ternux-এর নথি ব্যবহারকারীর প্রয়োজন অনুযায়ী সাজানো: কীভাবে শুরু করবেন, কীভাবে workstation ব্যবহার করবেন, কী যোগ করা যায়, platform কীভাবে কাজ করে এবং পরীক্ষার প্রমাণ আসলে কী প্রতিষ্ঠা করে।

> **বর্তমান ইনস্টল-পদ্ধতি:** stable Termux APT channel অপ্রাপ্য। `pkg install ternux` কোনো সমর্থিত ইনস্টল-পদ্ধতি নয়। [দ্রুত শুরু](QUICK-START.html) অথবা [ইনস্টল নির্দেশিকা](INSTALLATION.html)-এর নির্দিষ্ট commit-এ pinned source installer ব্যবহার করুন। Ternux v3.0.0 pre-release হিসেবে প্রকাশিত; [release status](project/RELEASE-STATUS.html) দেখুন।

## ০১ — Workstation চালু করুন

| আপনার লক্ষ্য | এখান থেকে শুরু |
|---|---|
| প্রস্তাবিত Debian desktop ইনস্টল | [দ্রুত শুরু](QUICK-START.html) |
| Guest profile ও installer option তুলনা | [ইনস্টল নির্দেশিকা](INSTALLATION.html) |
| প্রতিটি command দেখে হাতে ইনস্টল | [ম্যানুয়াল ইনস্টল](MANUAL.html) |
| পূর্বশর্ত, সামঞ্জস্য ও সাধারণ প্রশ্ন | [সাধারণ প্রশ্ন](FAQ.html) |
| Package channel কেন অপ্রাপ্য তা জানা | [Termux package status](TERMUX-APT.html) |

**রক্ষণাবেক্ষণ করা desktop profile:** ডেবিয়ান, উবুন্টু, কালি লিনাক্স, আল্পাইন। শুরু করার জন্য Debian প্রস্তাবিত। Repository-তে আরও ১১টি named profile/recipe রয়েছে; সব মিলিয়ে ১৫টি named profile, তবে এই অতিরিক্ত recipe-গুলো চারটি maintained desktop profile-এর অংশ নয় এবং একই qualification status-ও নেই। [Feature ও qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md) দেখুন।

## ০২ — ব্যবহার ও পরিচালনা

<div class="doc-grid">
<a class="doc-card" href="USAGE.html"><span class="doc-card__icon">০১</span><strong>দৈনন্দিন ব্যবহার</strong><span>Desktop চালু/বন্ধ, guest বদল, ফাইল পরিচালনা ও ফোনের পর্দা ব্যবহার।</span></a>
<a class="doc-card" href="CLI.html"><span class="doc-card__icon">০২</span><strong>CLI নির্দেশিকা</strong><span>Command, alias, option, exit behavior ও machine-readable output.</span></a>
<a class="doc-card" href="CONFIGURATION.html"><span class="doc-card__icon">০৩</span><strong>কনফিগারেশন</strong><span>Environment variable, audio, font, locale, storage ও graphics নির্বাচন।</span></a>
<a class="doc-card" href="TROUBLESHOOTING.html"><span class="doc-card__icon">০৪</span><strong>সমস্যা সমাধান</strong><span>ত্রুটি নির্ণয়, log দেখা, নিরাপদ repair এবং guest data সুরক্ষা।</span></a>
</div>

## ০৩ — Workstation-এর সক্ষমতা বাড়ান

<div class="doc-grid">
<a class="doc-card" href="WORKLOADS.html"><span class="doc-card__icon">DEV</span><strong>Development ও software workload</strong><span>ঐচ্ছিক toolchain, Android SDK/NDK utility, media tool ও desktop software.</span></a>
<a class="doc-card" href="GRAPHICS-PERSISTENCE.html"><span class="doc-card__icon">GPU</span><strong>Graphics স্থায়িত্ব</strong><span>Mesa, Zink/Turnip, VirGL এবং update-এর পর driver টিকিয়ে রাখার পদ্ধতি।</span></a>
<a class="doc-card" href="BLENDER-MCP.html"><span class="doc-card__icon">3D</span><strong>Blender GPU MCP</strong><span>নথিভুক্ত headless rendering route ও তার evidence দেখুন।</span></a>
<a class="doc-card" href="ACCELERATOR-RELEASE-PLAN.html"><span class="doc-card__icon">AI</span><strong>AI ও accelerator-এর অবস্থা</strong><span>ঐচ্ছিক CPU/Vulkan workload, image-generation preview এবং experimental HTP/QNN আলাদা করে বুঝুন।</span></a>
</div>

## ০৪ — Platform বুঝে নিন

<div class="doc-grid">
<a class="doc-card" href="ARCHITECTURE.html"><span class="doc-card__icon">SYS</span><strong>System architecture</strong><span>Host/guest boundary, PRoot, display, audio, storage ও graphics route.</span></a>
<a class="doc-card" href="V3-ARCHITECTURE.html"><span class="doc-card__icon">V3</span><strong>V3 architecture</strong><span>বর্তমান নকশার দিক, component boundary ও migration constraint.</span></a>
<a class="doc-card" href="next/README.html"><span class="doc-card__icon">NEXT</span><strong>পরবর্তী সংস্করণের পরিকল্পনা</strong><span>প্রস্তাব ও নকশা—প্রকাশিত feature-এর তালিকা নয়।</span></a>
<a class="doc-card" href="ANDROID-PHANTOM-PROCESS.html"><span class="doc-card__icon">OS</span><strong>Android background সীমা</strong><span>Vendor scheduling, process lifetime ও foreground behavior বুঝুন।</span></a>
</div>

<div class="doc-grid">
<a class="doc-card" href="ORIGIN.html"><span class="doc-card__icon">STORY</span><strong>শুরুর গল্প</strong><span>Ternux ও আলাদা ADT প্রকল্পের পেছনের mobile-only workflow.</span></a>
<a class="doc-card" href="project/PROJECT-ROADMAP.html"><span class="doc-card__icon">PLAN</span><strong>Project roadmap</strong><span>বর্তমান বাস্তবায়নের অবস্থা, বাকি কাজ ও পরবর্তী milestone.</span></a>
<a class="doc-card" href="project/RELEASE-STATUS.html"><span class="doc-card__icon">REL</span><strong>Release status</strong><span>কী প্রকাশিত, কী pre-release এবং package channel-এর বর্তমান অবস্থা।</span></a>
</div>

## ০৫ — প্রমাণ, অবস্থা ও প্রকল্পের ইতিহাস

- [Benchmark ও evidence](BENCHMARKS.html) — মাপজোখ, device context, পুনরাবৃত্তির ধাপ ও সতর্কতা।
- [Feature ও qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md) — কোনটি বাস্তবায়িত, আংশিক যাচাইকৃত, experimental, planned বা unsupported।
- [বর্তমান project roadmap](project/PROJECT-ROADMAP.html) ও [release status](project/RELEASE-STATUS.html) — source, package ও release-এর অবস্থা আলাদা করে।
- [শুরুর গল্প](ORIGIN.html) — Ternux-এর পেছনের mobile-only workflow এবং আলাদা ADT প্রকল্প।
- [Changelog](../CHANGELOG.html) ও [contributing guide](../CONTRIBUTING.html) — প্রকল্পের ইতিহাস ও অবদান রাখার উপায়।

## Status label সঠিকভাবে বুঝুন

- **Maintained profile:** নামযুক্ত desktop setup-এর recipe রক্ষণাবেক্ষণ করা হয়; সব device-এ certification বোঝায় না।
- **Optional:** base workstation থেকে আলাদাভাবে workload ইনস্টল করতে হয়।
- **Preview:** সীমিত evidence রয়েছে; সাধারণ ব্যবহারের নিশ্চয়তা নয়।
- **Experimental:** correctness, compatibility বা performance-এর শর্ত এখনো বাকি।
- **Planned:** শুধু design বা roadmap-এ আছে; এখনো shipped functionality নয়।

পুনরুৎপাদনযোগ্য bug বা নথির ঘাটতির জন্য [GitHub issue template](https://github.com/soobujmiah/ternux/issues/new/choose) ব্যবহার করুন। Security report-এর জন্য [security policy](https://github.com/soobujmiah/ternux/security/policy) অনুসরণ করুন।
