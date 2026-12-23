---
title: "Ternux-এর পরিচিত সীমাবদ্ধতা"
description: "বর্তমান support, package, device verification ও workload-এর সীমা।"
lang: "bn"
alt_url: "/docs/project/KNOWN-LIMITATIONS.html"
---

## পরিচিত সীমাবদ্ধতা

- Stable Termux APT/package channel unavailable। <code>pkg install ternux</code> সমর্থিত বা কার্যকর install method নয়; pinned source installer ব্যবহার করুন।
- Debian, Ubuntu, Kali Linux ও Alpine—এই চারটি পরিচালিত desktop profile। আরও এগারোটি নামযুক্ত recipe চেষ্টা করা যায়, কিন্তু একই maintenance ও qualification status নেই। Generic OCI guest কেবল shell দিতে পারে।
- বাস্তব device evidence মূলত কনফিগার করা Redmi Turbo 4 Pro / SM8735 / Adreno 825 এবং Android 16-এ কেন্দ্রীভূত। Android version, SoC, GPU বা নির্মাতার build ভেদে আচরণ বদলায়।
- PRoot user-space Linux environment; এটি security boundary, privileged container বা virtual machine নয়। Kernel ও hardware-এর নিয়ন্ত্রণ Android-এর কাছেই থাকে।
- Graphics acceleration device ও guest-নির্ভর। Zink/Turnip, VirGL ও llvmpipe আলাদা route; desktop চালু হওয়া hardware acceleration-এর প্রমাণ নয়।
- Android background limit, battery optimisation, memory pressure এবং নির্মাতার thermal policy দীর্ঘ session বা workload বন্ধ করতে পারে।
- Public extension package-এ broker/launcher না থাকায় managed Hexagon HTP extension বন্ধ। HTP/QNN পরীক্ষামূলক গবেষণা; operator coverage, numerical correctness, নিরাপদ lifecycle ও thermal qualification অসম্পূর্ণ। এক স্থানীয় soak-এ একসঙ্গে অনিয়ন্ত্রিত workload চলার সময় সম্ভাব্য thermal decline দেখা গেছে। এটি supported NPU acceleration নয়।
- Stable Diffusion সীমিত CPU/Vulkan preview; কিছু output-এর প্রমাণ আছে, কিন্তু সব model বা image quality নিশ্চিত নয়।
- Native GTK Manager, `tx tui` ও `tx web` প্রতিটি `tx` operation দেয়, কিন্তু Operations অংশ যোগ হওয়ার পর তিনটির কোনোটিই reference device-এ শুরু থেকে শেষ পর্যন্ত চালানো হয়নি। নতুন tab-সহ `tx tui`-ও সেখানে চালানো হয়নি।
- `tx info`-র companion app check ও মনে রাখা graphics উত্তর, এবং `tx app` ও `tx install`-এর native desktop অংশ শুধু Android package manager ও Termux `pkg`-এর নকলের বিরুদ্ধে পরীক্ষা করা হয়েছে, ফোনে নয়। কোনো app সম্পর্কে Android উত্তর নাও দিতে পারে; তখন `tx info` জানায় যে check করা যায়নি।
- Browser Control Center শুধু loopback-এ চলে এবং manager service চালু বা বন্ধ করতে পারে না। শুধু guest start, stop ও restart-এর durable, cancellable job আছে; ব্রাউজারের অন্য রানের হিসাব memory-তে থাকে এবং server বন্ধ হলে হারায়। এটি LAN বা remote administration service নয়।
- `tx uninstall`, `tx password`, `tx auth`, `tx mic`, `tx cam`, `tx logs tail` ও interactive guest shell-এর manager operation নেই; এগুলো শুধু CLI-তে।
- ঐচ্ছিক manager socket আলাদা supervised Unix-socket service; চারটি read-only operation দেয়। এটি বৃহত্তর CLI manager interface নয়।
- Configuration backup-এ guest root filesystem থাকে না। SSH শুধু loopback-এ। Scheduled job তিনটি operation চালাতে পারে: backup, health check ও update check। নিজের command চালানো যায় না, চলমান রান বাতিল করা যায় না, বাদ পড়া রান পরে চলে না, এবং cron ডিভাইসের timezone ব্যবহার করে।
- Termux storage permission থাকলেও managed guest default-এ Android shared storage mount করে না। নির্দিষ্ট subdirectory-র জন্য `tx storage grant /sdcard/DIRECTORY`, সংরক্ষিত grant প্রয়োগ করতে `tx storage scoped-only`, আর পুরো `/sdcard` সত্যিই দরকার হলে `tx storage allow-all` ব্যবহার করুন। `tx storage deny-all` পরের session-এর সব bind বন্ধ করে, grant মুছে ফেলে না।
- Camera integration Termux:API দিয়ে প্রয়োজনমতো still photo তোলে। এটি continuous V4L2 webcam stream নয়।
- Shared Termux/PRoot host-এ ADT build-to-device যাচাই করা; Xfce guest-এর ভেতর থেকে ওই workflow আনুষ্ঠানিকভাবে qualified নয়।

বর্তমান বিস্তারিত জানতে [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html), [service architecture](SERVICE-ARCHITECTURE.html), [benchmark](../BENCHMARKS.html) এবং [ইনস্টল নির্দেশিকা](../INSTALLATION.html) দেখুন।
