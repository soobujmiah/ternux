---
title: "Ternux প্রকল্পের roadmap"
description: "বর্তমান প্রকল্পের অবস্থা ও প্রস্তাবনাভিত্তিক পরবর্তী সংস্করণ পরিকল্পনা।"
lang: "bn"
alt_url: "/docs/project/PROJECT-ROADMAP.html"
---

## বর্তমান দিকনির্দেশ

বর্তমান source ও user-facing support claim যেন প্রমাণভিত্তিক থাকে। **v3.0.0
ইতিমধ্যে প্রকাশিত হয়েছে** একটি tagged, published GitHub pre-release
হিসেবে — আগের "ভবিষ্যৎ নম্বরওয়ালা সংস্করণকে release হিসেবে দেখাবেন না"
নিয়মটি v3.0.0-র জন্য আর প্রযোজ্য নয়, তবে v3.0.0-র পরের কাজের জন্য এখনো
প্রযোজ্য। ভবিষ্যৎ স্থাপত্য ও feature proposal (v3.0.0-র পরে) **Next
Version / পরবর্তী সংস্করণ** অংশে থাকবে।

### বর্তমান তথ্য

- v1.4.0 release artifact ও documentation অপরিবর্তিত থাকবে।
- **v3.0.0 বর্তমান সর্বশেষ release**, GitHub pre-release হিসেবে প্রকাশিত
  (v2.0.0-র মতো সম্পূর্ণ ২০-gate qualification ছাড়াই)। এটি কী দেয় তার
  জন্য [changelog](../../CHANGELOG.html) এবং বর্তমান evidence-এর জন্য
  [release status](RELEASE-STATUS.html) দেখুন।
- v2.0.0-র GitHub Release entry প্রত্যাহার হয়েছিল; তার জায়গায় v2.0.1
  প্রকাশিত হয়েছিল, কিন্তু v2.0.1-এর নিজের entry-ও পরে প্রত্যাহার হয়েছে।
  দুটো source tag শুধু provenance-এর জন্য Git-এ রাখা আছে।
- Termux APT/package channel অনুপলভ্য; `pkg install ternux` এখন কাজ করে না।
  [Installation guide](../INSTALLATION.html)-এ থাকা pinned source route ব্যবহার করুন।
- Debian, Ubuntu, Kali Linux ও Alpine হলো নাম-উল্লেখিত desktop setup target।
  recipe থাকা এবং physical device-এ qualification আলাদা করে জানান।
- APT timeout/dpkg recovery আচরণ ও test সংরক্ষণ করুন।

### পরবর্তী সংস্করণের পরিকল্পনা

দ্বিভাষিক [পরবর্তী সংস্করণের সূচি](../next/README.html)-তে proposal, architecture
note ও acceptance gate আছে। এগুলো কোনো release, package channel বা device
support-এর প্রতিশ্রুতি নয়। আরও দেখুন
[implementation status](IMPLEMENTATION-STATUS.html),
[known limitations](KNOWN-LIMITATIONS.html), এবং
[release status](RELEASE-STATUS.html)।

তারিখসহ ঐতিহাসিক evidence ও source-tag provenance
[release archive](../release/README.html)-এ রাখা হয়েছে।
