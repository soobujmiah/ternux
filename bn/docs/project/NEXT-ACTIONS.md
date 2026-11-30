---
title: "Ternux-এর পরবর্তী কাজ"
description: "রক্ষণাবেক্ষণ, evidence এবং proposal review-এর অগ্রাধিকার।"
lang: "bn"
alt_url: "/docs/project/NEXT-ACTIONS.html"
---

## অগ্রাধিকার

1. Release, installation ও package channel-এর বক্তব্য উপলভ্য evidence-এর সঙ্গে
   মিলিয়ে রাখুন। বর্তমান APT/package channel অনুপলভ্য; `pkg install ternux`
   প্রচার করবেন না।
2. APT timeout/dpkg recovery আচরণ অক্ষত রাখুন এবং regression test চালিয়ে যান।
3. Debian, Ubuntu, Kali Linux ও Alpine setup recipe নথিভুক্ত রাখুন; physical
   device qualification থেকে recipe-কে স্পষ্টভাবে আলাদা করুন।
4. পরবর্তী সংস্করণের proposal ছোট, পরীক্ষাযোগ্য ধাপে পর্যালোচনা করুন; proposal-কে
   বাস্তবায়িত feature বা release commitment বলবেন না।
5. English ও বাংলা user guidance মিলিয়ে রাখুন; documentation edit-এর পর link ও
   build পরীক্ষা করুন।
6. v3.0.0 pre-release হিসেবে প্রকাশিত হয়েছে, v2.0.0-র মতো পূর্ণ ২০-gate
   physical-device qualification (`docs/release-gates.json`) ছাড়াই। মুছে
   ফেলা V3 handoff record থেকে বাকি থাকা কাজ:
   - চারটি প্রোফাইলেই (Debian, Ubuntu, Kali Linux, Alpine) নতুন করে
     physical-device install করা, শুধু এই release-এ পরীক্ষিত একটি
     প্রোফাইল নয়।
   - দীর্ঘ-সময় ব্যবহারে device testing: desktop lifecycle (start/stop/
     crash recovery), audio, storage, এবং নতুন theme/wallpaper/
     log-viewer/Welcome Center feature বাস্তব multi-hour ব্যবহারে, শুধু
     fresh install নয়।
   - v3.0.0-এর জন্য APT-channel qualification (stable channel বর্তমানে
     প্রত্যাহৃত; এই pre-release-কে পূর্ণ release করার আগে v3-এর জন্য তা
     আবার প্রকাশ করা হবে কিনা/কীভাবে তা ঠিক করা দরকার)।
   - বাস্তব ডিভাইসে v2.0.1-থেকে-v3.0.0 upgrade-এর
     `tests/update_transaction.sh`-ধাঁচের যাচাই, শুধু local transaction
     fixture নয়।
   - সম্পূর্ণ bn/en documentation A-Z পাস, `docs/audit/` ও
     `docs/project/`-এর দীর্ঘদিনের মুলতুবি থাকা বাংলা-মিরর scope প্রশ্নসহ
     (মালিককে জিজ্ঞাসা করুন, নিজে থেকে ঠিক করবেন না)।

বর্তমান অবস্থা: [release status](RELEASE-STATUS.html),
[implementation status](IMPLEMENTATION-STATUS.html), এবং
[known limitations](KNOWN-LIMITATIONS.html)। তারিখসহ release evidence
[release archive](../release/README.html)-এ অক্ষত রাখুন।
