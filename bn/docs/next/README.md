---
title: "প্রকৌশল প্রস্তাব ও গবেষণার আর্কাইভ"
description: "সংরক্ষিত প্রকৌশল প্রস্তাব, স্থাপত্য নোট ও qualification পরিকল্পনা; বর্তমান product specification নয়।"
lang: "bn"
alt_url: "/docs/next/README.html"
---

এটি পরীক্ষামূলক প্রকৌশল প্রস্তাব ও acceptance note-এর আর্কাইভ। এটি বর্তমান product specification, সমর্থিত feature list বা package channel চালু থাকার প্রমাণ নয়। এখানে থাকা কিছু প্রস্তাব বর্তমান source-এ বাস্তবায়িত হয়েছে; অন্যগুলো এখনো খোলা বা পুরোনো। কোনো তথ্য ব্যবহার করার আগে বর্তমান implementation status ও capability map দেখুন। পরিচালিত desktop baseline হলো Debian, Ubuntu, Kali Linux ও Alpine। Termux package repository বর্তমানে unavailable।

## পরিকল্পনার নথি

- [বাস্তবায়ন পরিকল্পনা](IMPLEMENTATION-ROADMAP.html): ধাপ, প্রমাণের শর্ত ও
  সিদ্ধান্তের পর্যায়।
- [Native Android Workstation পরিকল্পনা](native-android-workstation/PLAN.html):
  V3 stable release-এর পর শুরু হবে এমন পৃথক platform proposal।
- [স্থাপত্য ও প্রস্তাব](../NEXT-ARCHITECTURE.html): সম্ভাব্য উপাদান ও সীমা।
- [বিস্তারিত স্থাপত্য সূচি](architecture/README.html): manager, workspace,
  device bridge, security ও acceptance নকশা।
- [সুবিধার প্রস্তাব](../NEXT-PROPOSALS.html): feasibility ও owner review দরকার এমন ধারণা।
- [বিতরণ-যোগ্যতা](architecture/APT-DISTRIBUTION-FEASIBILITY.html): package channel নিয়ে
  বিবেচনা; ব্যবহারযোগ্য channel-এর দাবি নয়।
- [Manager API schema](https://github.com/soobujmiah/ternux/tree/main/docs/next/architecture/schemas):
  source test-এ ব্যবহৃত machine-readable contract।

পুরোনো release record-গুলো provenance ও তারিখযুক্ত প্রমাণের জন্য রাখা হয়েছে;
সেগুলো বর্তমান support নির্ধারণ করে না। [প্রকল্পের বর্তমান দিকনির্দেশ](../project/PROJECT-ROADMAP.html)
ও [সমর্থন-তালিকা](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md) বর্তমান অবস্থা জানায়।
