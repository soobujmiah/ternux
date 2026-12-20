---
title: "Ternux নথি"
description: "Android-এ Ternux ইনস্টল, ব্যবহার ও বোঝার সহজ নির্দেশিকা।"
lang: "bn"
alt_url: "/docs/"
---

আপনি যে কাজটি করতে চান, সেখান থেকেই শুরু করুন। প্রতিটি নির্দেশিকায় একটি কাজ সহজভাবে দেখানো হয়েছে।

> **ইনস্টলের আগে:** Termux-এর স্থিতিশীল APT package বর্তমানে পাওয়া যায় না। `pkg install ternux` ব্যবহার করবেন না। [দ্রুত শুরু](QUICK-START.html)-এর নির্দিষ্ট commit-এ pinned source installer অনুসরণ করুন। প্রথম desktop হিসেবে Debian প্রস্তাবিত।

## শুরু করুন

| আপনার কাজ | নির্দেশিকা |
|---|---|
| প্রস্তাবিত Debian desktop ইনস্টল | [দ্রুত শুরু](QUICK-START.html) |
| চারটি পরিচালিত Linux profile তুলনা | [ইনস্টল নির্দেশিকা](INSTALLATION.html) |
| ধাপে ধাপে হাতে ইনস্টল | [ম্যানুয়াল ইনস্টল](MANUAL.html) |
| সাধারণ প্রশ্নের উত্তর | [সাধারণ প্রশ্ন](FAQ.html) |

## ব্যবহার করুন ও সমস্যা ঠিক করুন

<div class="doc-grid">
<a class="doc-card" href="USAGE.html"><strong>দৈনন্দিন ব্যবহার</strong><span>Desktop চালু করুন, profile বদলান ও ফাইল পরিচালনা করুন।</span></a>
<a class="doc-card" href="CLI.html"><strong>কমান্ড নির্দেশিকা</strong><span>কোন command কী কাজ করে, তা জানুন।</span></a>
<a class="doc-card" href="CONFIGURATION.html"><strong>সেটিংস</strong><span>Display, audio, storage ও graphics সাজান।</span></a>
<a class="doc-card" href="TROUBLESHOOTING.html"><strong>সমস্যা সমাধান</strong><span>Log দেখুন, ত্রুটি খুঁজুন এবং নিরাপদে মেরামত করুন।</span></a>
</div>

## প্রয়োজনীয় টুল যোগ করুন

<div class="doc-grid">
<a class="doc-card" href="WORKLOADS.html"><strong>Development tools</strong><span>প্রয়োজনীয় programming ও desktop tool ইনস্টল করুন।</span></a>
<a class="doc-card" href="GRAPHICS-PERSISTENCE.html"><strong>Graphics driver</strong><span>Graphics-এর বিকল্প ও update সম্পর্কে জানুন।</span></a>
<a class="doc-card" href="BLENDER-MCP.html"><strong>Blender</strong><span>পরীক্ষিত GPU rendering পদ্ধতি অনুসরণ করুন।</span></a>
<a class="doc-card" href="ACCELERATOR-QUALIFICATION.html"><strong>AI ও accelerator</strong><span>কোনটি চলে, কোনটি পরীক্ষামূলক এবং কোনটি সমর্থিত নয়—জানুন।</span></a>
</div>

## Ternux কীভাবে কাজ করে

<div class="doc-grid">
<a class="doc-card" href="/bn/capabilities/"><strong>এখন কী কী চলে</strong><span>সক্ষমতা, সীমাবদ্ধতা ও পরীক্ষামূলক ফিচারের সহজ তালিকা।</span></a>
<a class="doc-card" href="ARCHITECTURE.html"><strong>ভেতরে কীভাবে কাজ করে</strong><span>Android, Termux ও Linux guest-এর ভূমিকা বুঝুন।</span></a>
<a class="doc-card" href="project/SERVICE-ARCHITECTURE.html"><strong>Background service</strong><span>Manager ও Control Center কী করতে পারে, জানুন।</span></a>
<a class="doc-card" href="ANDROID-PHANTOM-PROCESS.html"><strong>Android-এর background সীমা</strong><span>দীর্ঘ সময়ের কাজ Android কেন বন্ধ করতে পারে, বুঝুন।</span></a>
<a class="doc-card" href="BENCHMARKS.html"><strong>পরীক্ষার ফল</strong><span>কোন device ও পদ্ধতিতে ফল পাওয়া গেছে, সীমাসহ দেখুন।</span></a>
<a class="doc-card" href="project/KNOWN-LIMITATIONS.html"><strong>পরিচিত সীমাবদ্ধতা</strong><span>Device, graphics ও workload-এর বর্তমান সীমা জানুন।</span></a>
</div>

প্রকল্পের ইতিহাস ও অবদান রাখার নিয়ম জানতে [শুরুর গল্প](ORIGIN.html), [বাস্তবায়নের অবস্থা](project/IMPLEMENTATION-STATUS.html) এবং [অবদান](../CONTRIBUTING.md) দেখুন।

পুরোনো release record ও গবেষণার প্রস্তাব ইতিহাসের জন্য রাখা হয়েছে। এগুলো বর্তমান product guide নয়।