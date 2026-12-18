---
title: "Ternux নথি"
description: "Android Linux workstation Ternux ইনস্টল, ব্যবহার, বোঝা ও যাচাই করার কাজভিত্তিক নির্দেশিকা।"
lang: "bn"
alt_url: "/docs/"
---

Ternux-এর নথি ব্যবহারকারীর প্রয়োজন অনুযায়ী সাজানো: কীভাবে শুরু করবেন, কীভাবে workstation ব্যবহার করবেন, কী যোগ করা যায়, platform কীভাবে কাজ করে এবং পরীক্ষার প্রমাণ আসলে কী প্রতিষ্ঠা করে।

> **বর্তমান ইনস্টল-পদ্ধতি:** stable Termux APT channel অপ্রাপ্য। <code>pkg install ternux</code> কোনো সমর্থিত ইনস্টল-পদ্ধতি নয়। [দ্রুত শুরু](QUICK-START.html) অথবা [ইনস্টল নির্দেশিকা](INSTALLATION.html)-এর নির্দিষ্ট commit-এ pinned source installer ব্যবহার করুন। বর্তমান product overview হলো [সক্ষমতার মানচিত্র](/bn/capabilities/)।

**রক্ষণাবেক্ষণ করা desktop profile:** Debian, Ubuntu, Kali Linux ও Alpine। শুরু করার জন্য Debian প্রস্তাবিত। Repository-তে আরও এগারোটি নামযুক্ত profile/recipe রয়েছে; এগুলো চারটি maintained desktop profile-এর অংশ নয় এবং একই qualification status-ও নেই। [Feature ও qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md) দেখুন।

## ০১ — Workstation চালু করুন

| আপনার লক্ষ্য | এখান থেকে শুরু |
|---|---|
| প্রস্তাবিত Debian desktop ইনস্টল | [দ্রুত শুরু](QUICK-START.html) |
| Guest profile ও installer option তুলনা | [ইনস্টল নির্দেশিকা](INSTALLATION.html) |
| প্রতিটি command দেখে হাতে ইনস্টল | [ম্যানুয়াল ইনস্টল](MANUAL.html) |
| পূর্বশর্ত, সামঞ্জস্য ও সাধারণ প্রশ্ন | [সাধারণ প্রশ্ন](FAQ.html) |
| Package channel কেন অপ্রাপ্য তা জানা | [Termux package status](TERMUX-APT.html) |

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
<a class="doc-card" href="ACCELERATOR-QUALIFICATION.html"><span class="doc-card__icon">AI</span><strong>AI ও accelerator qualification</strong><span>ঐচ্ছিক CPU/Vulkan workload, image-generation preview এবং experimental HTP/QNN আলাদা করে বুঝুন।</span></a>
</div>

## ০৪ — Platform বুঝে নিন

<div class="doc-grid">
<a class="doc-card" href="ARCHITECTURE.html"><span class="doc-card__icon">SYS</span><strong>System architecture</strong><span>Host/guest boundary, PRoot, display, audio, storage ও graphics route.</span></a>
<a class="doc-card" href="project/SERVICE-ARCHITECTURE.html"><span class="doc-card__icon">OPS</span><strong>Service architecture</strong><span>Manager daemon, GTK Manager, loopback Control Center ও সীমাবদ্ধ operation.</span></a>
<a class="doc-card" href="../capabilities/"><span class="doc-card__icon">MAP</span><strong>সক্ষমতার মানচিত্র</strong><span>বর্তমানে কী বাস্তবায়িত, ঐচ্ছিক, পরিমাপিত, সীমিত বা পরীক্ষামূলক।</span></a>
<a class="doc-card" href="ANDROID-PHANTOM-PROCESS.html"><span class="doc-card__icon">OS</span><strong>Android background সীমা</strong><span>Vendor scheduling, process lifetime ও foreground behavior বুঝুন।</span></a>
</div>

## ০৫ — প্রকল্প ও প্রমাণ

<div class="doc-grid">
<a class="doc-card" href="ORIGIN.html"><span class="doc-card__icon">STORY</span><strong>শুরুর গল্প</strong><span>Ternux ও আলাদা ADT প্রকল্পের পেছনের mobile-only workflow.</span></a>
<a class="doc-card" href="project/IMPLEMENTATION-STATUS.html"><span class="doc-card__icon">STATE</span><strong>বাস্তবায়নের অবস্থা</strong><span>বর্তমান source capability, support scope ও qualification-এর সীমা।</span></a>
<a class="doc-card" href="project/KNOWN-LIMITATIONS.html"><span class="doc-card__icon">LIMIT</span><strong>পরিচিত সীমাবদ্ধতা</strong><span>Device, graphics, workload, storage ও Android policy-এর সীমা।</span></a>
<a class="doc-card" href="BENCHMARKS.html"><span class="doc-card__icon">DATA</span><strong>Benchmark ও প্রমাণ</strong><span>পরিমাপ করা ফল, device context, test পদ্ধতি ও স্পষ্ট সীমাবদ্ধতা।</span></a>
</div>

Repository-তে ঐতিহাসিক release record ও পরীক্ষামূলক engineering proposal provenance-এর জন্য রাখা হয়েছে। এগুলো বর্তমান product specification নয়। বর্তমান আচরণের জন্য capability map ও implementation status দেখুন।
