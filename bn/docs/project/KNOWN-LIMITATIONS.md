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
- Native GTK Manager থেকে guest start/stop/restart, manager service ও boot control এবং graphics backend action করা যায়। এটি পূর্ণ guest installation বা removal wizard নয়।
- Browser Control Center শুধু loopback-এ চলে এবং বর্তমানে confirmation-সহ guest start/stop, durable job ও cancellation দেয়। এটি LAN বা remote administration service নয়।
- ঐচ্ছিক manager socket আলাদা supervised Unix-socket service; চারটি read-only operation দেয়। এটি বৃহত্তর CLI manager interface নয়।
- Configuration backup-এ guest root filesystem থাকে না। SSH শুধু loopback-এ। Cron-এ বর্তমানে একটি Ternux-owned backup job আছে; arbitrary scheduled task নয়।
- Termux storage permission দিলে managed guest Android shared storage ব্যবহার করতে পারে। একবারের guest command-এ <code>--no-shared-storage</code> দিয়ে এটি বন্ধ করা যায়; shared storage default-এ isolated—এমন ধরে নেবেন না।
- Camera integration Termux:API দিয়ে প্রয়োজনমতো still photo তোলে। এটি continuous V4L2 webcam stream নয়।
- Shared Termux/PRoot host-এ ADT build-to-device যাচাই করা; Xfce guest-এর ভেতর থেকে ওই workflow আনুষ্ঠানিকভাবে qualified নয়।

বর্তমান বিস্তারিত জানতে [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html), [service architecture](SERVICE-ARCHITECTURE.html), [benchmark](../BENCHMARKS.html) এবং [package channel-এর অবস্থা](../TERMUX-APT.html) দেখুন।
