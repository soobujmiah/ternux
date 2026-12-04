---
title: "Ternux release ও package-এর অবস্থা"
description: "বর্তমান release record এবং অনুপলভ্য package channel-এর তথ্য।"
lang: "bn"
alt_url: "/docs/project/RELEASE-STATUS.html"
---

## বর্তমান অবস্থা

- **সর্বশেষ GitHub Release:** v3.0.0, pre-release হিসেবে প্রকাশিত (v2.0.0-র
  মতো একই বহু-দিনের, ২০-gate physical-device qualification process পার
  হয়নি; দেখুন `docs/release-gates.json`)। এটি কী দেয় তার জন্য
  [সম্পূর্ণ changelog](../../CHANGELOG.html) দেখুন।
- **আগের release:** v1.4.0 এখনো প্রকাশিত GitHub Release হিসেবে আছে; এর
  artifact ও documentation অপরিবর্তিত রাখুন। v2.0.0-র GitHub Release entry
  প্রত্যাহারের পর সরানো হয়েছে; তার জায়গায় v2.0.1 প্রকাশিত হয়েছিল, কিন্তু
  v2.0.1-এর নিজের entry-ও পরে প্রত্যাহার হয়েছে (আজ `gh release list`-এ
  দুটোই নেই)। দুটো source tag শুধু provenance-এর জন্য Git-এ রাখা আছে,
  উপলভ্য GitHub Release হিসেবে নয়।
- **APT/package channel:** অনুপলভ্য। `pkg install ternux` কার্যকর install পথ নয়।
  [Package channel-এর অবস্থা](../TERMUX-APT.html) দেখুন।
- **রক্ষিত desktop setup:** Debian, Ubuntu, Kali Linux ও Alpine। setup recipe
  এবং device-verification evidence এক বিষয় নয়; [feature matrix](../../../docs/audit/FEATURE-MATRIX.md)
  ও [device verification record](../../../docs/audit/DEVICE-VERIFICATION.md) দেখুন।
- **বর্তমান install নির্দেশনা:** [installation guide](../INSTALLATION.html)-এর
  pinned source route ব্যবহার করুন।

ঐতিহাসিক release report-এ তারিখসহ evidence ও provenance রাখা হয়েছে। সেগুলো
বর্তমান install বা package availability-এর নির্দেশনা নয়:
[release archive](../release/README.html)।
