---
title: "ঐতিহাসিক release record"
description: "সংরক্ষিত প্রমাণ এবং বর্তমান release channel-এর অবস্থা।"
lang: "bn"
alt_url: "/docs/project/RELEASE-STATUS.html"
---

## বর্তমান release

বর্তমান release [v3.6.0](https://github.com/soobujmiah/ternux/releases/tag/v3.6.0)।
ঠিক ওই version ইনস্টলের কমান্ড সেই পাতাতেই আছে; আগে থেকে ইনস্টল থাকলে
`tx update` চালালেই এই version আসে। GitHub-এ এর আগের সর্বশেষ release ছিল v1.4.0।

## Package channel

Stable Termux APT channel এখনো উপলভ্য নয়। মালিক পুনঃপ্রকাশ অনুমোদন
করেছেন এবং release workflow-এ owner-gated stable publication mode আছে, যা এখন
v3.6.0-এর জন্য ঠিক করা। তবে stable channel প্রকাশ করতে workflow এখনো চালানো হয়নি।
Signed v3.6.0 repository deploy ও স্বাধীনভাবে যাচাই না হওয়া পর্যন্ত pinned
source installer-ই সমর্থিত installation পথ; [installation guide](../../docs/INSTALLATION.html) দেখুন।

## ঐতিহাসিক record

Ternux-এর release artifact, source tag ও তারিখসহ qualification note provenance-এর
জন্য রাখা হয়েছে। এগুলো বর্তমান capability map নয় এবং package channel
উপলভ্য থাকার প্রমাণও নয়।

বর্তমান implementation ও support scope-এর জন্য দেখুন:

- [Capability implementation status](IMPLEMENTATION-STATUS.html)
- [বর্তমান প্রকল্পের দিকনির্দেশ](PROJECT-ROADMAP.html)
- [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html)
- [Benchmark ও device evidence](../../docs/BENCHMARKS.html)

ঐতিহাসিক release archive docs/release/ ও source changelog-এ রয়েছে। এটি
ইচ্ছাকৃতভাবে প্রধান product navigation বা homepage narrative-এ ব্যবহার করা হয় না।
