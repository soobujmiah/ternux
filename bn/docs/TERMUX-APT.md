---
title: "টার্নাক্স টার্মাক্স এপিটি সংগ্রহস্থলের বর্তমান অবস্থা"
description: "টার্নাক্স প্যাকেজ বিতরণ ও v3.1.0 প্রকাশের মালিক-নিয়ন্ত্রিত প্রক্রিয়া।"
lang: "bn"
alt_url: "/docs/TERMUX-APT.html"
---

পুরোনো stable APT বিতরণ ২০২৬-১১-১৪ তারিখে প্রত্যাহার করা হয়েছিল। উৎসের
প্রমাণ হিসেবে source tag রাখা হয়েছে। প্রকাশ্য /apt bootstrap, key, index ও
package path এখনো কার্যকর install পথ নয়; আগে থেকে ইনস্টল করা Ternux অক্ষত।

মালিক ২০২৬-১২-১৬ তারিখে APT পুনঃপ্রকাশের সিদ্ধান্ত দেন এবং Ternux v3.1.0-এর
জন্য তা পুনরায় নিশ্চিত করেন। Release workflow এখন v3.1.0-এর signed candidate
তৈরি ও যাচাই করতে এবং তিনটি manual mode সমর্থন করে:

- verify-signing: signed candidate তৈরি ও যাচাই করে, কিন্তু প্রকাশ করে না।
- publish-rc: stable repository অক্ষত রেখে candidate-কে আলাদা /apt-rc পথে প্রকাশ করে।
- publish-stable: RC channel অক্ষত রেখে signed v3.1.0 repository-কে /apt-এ প্রকাশ করে।
  এই mode শুধু repository owner চালাতে পারবেন; আলাদা confirmation input এবং
  সুরক্ষিত apt-release ও github-pages environment approval প্রয়োজন।

এই workflow পরিবর্তন প্রকাশের পথ প্রস্তুত করে; নিজে থেকে কিছু প্রকাশ করে না।
RC candidate main branch থেকে প্রকাশ করা যায়। Stable publication কেবল
অপরিবর্তনীয় v3.1.0 tag থেকে repository owner-এর explicit confirmation ও
protected environment approval নিয়ে চালানো যাবে। এই পরিবর্তনের অংশ হিসেবে
stable publication চালানো হয়নি। মালিক স্পষ্টভাবে
workflow চালিয়ে অনুমোদন না দেওয়া এবং প্রকাশিত key, signed index, package
metadata ও URL যাচাই না হওয়া পর্যন্ত stable APT অনুপলব্ধ থাকবে। এখনই
pkg install ternux ব্যবহার করবেন না। আপাতত [প্রধান installation guide](../README.md)-এর
pinned source installer-ই সমর্থিত পথ।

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

## RC channel

RC bootstrap ও key URL আলাদাভাবে reachable হলেও signed index কার্যকর না হলে
channel ব্যবহারযোগ্য নয়। প্রকাশের আগে signed InRelease, public key, package
index, package checksum ও bootstrap—সব যাচাই করতে হবে। নিয়মিত website
deployment-এ কেবল signature ও checksum পরীক্ষায় উত্তীর্ণ repository রাখা হবে।
