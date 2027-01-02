---
title: "টার্নাক্স টার্মাক্স এপিটি সংগ্রহস্থলের বর্তমান অবস্থা"
description: "সাইন করা stable, RC ও development এপিটি চ্যানেলজুড়ে টার্নাক্স প্যাকেজ বিতরণের বর্তমান অবস্থা।"
lang: "bn"
alt_url: "/docs/TERMUX-APT.html"
---

পুরোনো stable APT বিতরণ ২০২৬-১১-১৪ তারিখে প্রত্যাহার করা হয়েছিল। উৎসের
প্রমাণ হিসেবে source tag রাখা হয়েছে; ওই v2.0.0 পথগুলো install route নয়।
বর্তমান টার্নাক্স রিলিজ প্রকল্পের Pages host-এ রাখা তিনটি সাইন করা চ্যানেল
দিয়ে বিতরণ করা হয়, প্রতিটি নিজের bootstrap script দিয়ে একবার সেটআপ করতে
হয় ([installation guide](../README.md) দেখুন):

- **Stable** (`/apt`, প্যাকেজ `ternux`): সর্বশেষ ট্যাগ করা রিলিজ। একবারের
  সেটআপের পরে `pkg install ternux` এটি ইনস্টল করে।
- **RC** (`/apt-rc`, প্যাকেজ `ternux`): `main` থেকে তৈরি প্রি-রিলিজ
  candidate, শুধু যাচাই-পরীক্ষার জন্য।
- **Development** (`/apt-dev`, প্যাকেজ `ternux-dev`): বর্তমান `main` ব্রাঞ্চ
  থেকে তৈরি, আর প্যাকেজযুক্ত কোড বদলালেই স্বয়ংক্রিয়ভাবে প্রকাশিত হয়; ফলে
  `pkg install ternux-dev` একই কোড ট্র্যাক করে যা `curl`/`wget` ইনস্টলার
  নামায়। `ternux-dev` প্যাকেজ `ternux`-এর সঙ্গে দ্বন্দ্ব করে ও তা প্রতিস্থাপন
  করে; bootstrap ইনস্টলের আগে অন্য চ্যানেলের প্যাকেজ সরিয়ে দেয়, তাই চ্যানেল
  বদল করা যায় সহজে।

রিলিজ প্রকাশে মালিকের নিয়ন্ত্রণ থাকে: stable কেবল `TERNUX_VERSION`-এর সঙ্গে
মেলা `v<version>` tag থেকে, repository owner-এর explicit confirmation নিয়ে,
সুরক্ষিত `apt-release` ও `github-pages` environment পার হয়ে প্রকাশ করা যায়।
RC ও development build-ও একই key দিয়ে সাইন করা হয়। প্রতিটি website
deployment বিদ্যমান প্রতিটি চ্যানেলের signature ও checksum পুনরায় যাচাই করে
তবেই তা সংরক্ষণ করে; signed index যাচাইয়ে ব্যর্থ হলে সেই চ্যানেল নতুন
deployment-এ নেওয়া হয় না।

## আস্থার ছাপ

প্রকল্পের Pages host থেকে key নেওয়ার আগে নিচের পূর্ণ OpenPGP primary-key
fingerprint গিটহাবের source page-এর fingerprint-এর সঙ্গে মিলিয়ে নিন।
GitHub repository ও Pages-hosted APT repository আলাদা endpoint।

```text
E552 7F4D 5B83 037F F77B 65AE 5E89 4BBB 8116 8B1D
```

এটি RSA 4096 signing key; তৈরি ২০২৬-১১-০৬, মেয়াদ শেষ ২০৩১-১১-০৫।
সুরক্ষিত private key GitHub Actions-এর apt-release environment-এ রাখা আছে;
repository-তে শুধু public key প্রকাশ করা হবে।

## পুরোনো stable package

প্রত্যাহার করা repository-তে ternux_2.0.0_all.deb ছিল; SHA-256
4ef03210c71e3d5671671e9a49fc83f6aebf7cdb5e5a28cb32db61d49e85c89f।
এগুলো audit-এর জন্য রাখা হয়েছে; বর্তমান download route নয়।

## RC ও development চ্যানেল

RC ও development bootstrap-ও stable-এর একই নিয়ম মানে: signed `InRelease`,
public key, package index, package checksum ও bootstrap—সব যাচাই হলেই
চ্যানেল ব্যবহারযোগ্য। নিয়মিত website deployment এই পরীক্ষায় তিনটি
চ্যানেলই সংরক্ষণ করে, তাই শুধু documentation বদল প্রকাশ করলে কার্যকর
package channel অপ্রকাশিত হয়ে যায় না।
