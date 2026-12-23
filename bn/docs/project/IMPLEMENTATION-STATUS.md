---
title: "Ternux-এর বাস্তবায়ন ও সক্ষমতার অবস্থা"
description: "Android Linux workstation Ternux-এর বর্তমান source implementation, প্রমাণের সীমা এবং সমর্থনের অবস্থা।"
lang: "bn"
alt_url: "/docs/project/IMPLEMENTATION-STATUS.html"
---

## বর্তমান বাস্তবায়ন

এই পৃষ্ঠায় Ternux-এর বর্তমান source এবং pinned source-installer path-এর অবস্থা বলা হয়েছে। প্রতিটি Android ডিভাইসে সব feature সমানভাবে qualified—এমন দাবি করা হচ্ছে না। Source-এ code থাকা, নির্দিষ্ট test পাস করা এবং বাস্তব ডিভাইসে workload মাপা—এগুলো আলাদা প্রমাণের স্তর।

| ক্ষেত্র | বর্তমান অবস্থা | সীমাবদ্ধতা |
| --- | --- | --- |
| Host ও runtime | Native ARM64 Termux host-এর ওপর পরিচালিত PRoot Linux guest | Root, bootloader unlock, kernel patch বা hardware-virtualized VM লাগে না। PRoot security boundary নয়। |
| পরিচালিত desktop profile | Debian, Ubuntu, Kali Linux, Alpine | চারটি পরিচালিত desktop recipe। আরও এগারোটি নামযুক্ত recipe চেষ্টা করা যায়, কিন্তু একই maintained/qualified baseline নয়। Generic OCI image কেবল shell guest হতে পারে। |
| Desktop | Termux:X11 দিয়ে Xfce, PulseAudio routing, window-fit service, পরিচালিত profile-এ বাংলা input | Android background policy ও নির্মাতার power management প্রযোজ্য। |
| Graphics | সমর্থিত হলে Zink/Freedreno/Turnip; compatibility route VirGL; software fallback llvmpipe | Renderer ডিভাইস ও guest-নির্ভর; সক্রিয় guest-এ <code>glxinfo -B</code> দিয়ে যাচাই করুন। |
| Development | ঐচ্ছিক Git, Python, Node.js, compiler, editor, Android SDK/NDK workload | Shared Termux/PRoot host-এ ADT build-to-device যাচাই করা; Xfce-এর ভেতর থেকে ব্যবহার আনুষ্ঠানিকভাবে qualified নয়। |
| Blender ও 3D | ঐচ্ছিক Blender EEVEE Next, headless render helper, MPFB2 character workflow, local Blender GPU MCP | প্রকাশিত performance নির্দিষ্ট scene ও reference device-এ সীমাবদ্ধ। Cycles GPU সমর্থন প্রমাণিত নয়। |
| Local LLM | পরিচালিত llama.cpp CPU ও Adreno Vulkan extension; ব্যবহারকারীর দেওয়া GGUF weight | Vulkan-এর পরিমাপ নির্দিষ্ট workload ও device-এর ফল। |
| Image generation | Stable Diffusion CPU/Vulkan extension preview | একটি সীমিত সফল output-এর প্রমাণ; সব model বা image quality-এর qualification নয়। |
| Hexagon HTP / QNN | শুধু research tooling ও local artifact | Public extension package-এ broker/launcher নেই, তাই managed HTP installation বন্ধ। Operator coverage, numerical correctness ও thermal qualification অসম্পূর্ণ; supported NPU acceleration বলা যাবে না। |
| Native GTK Manager | `tx gui`: guest lifecycle ও install wizard, manager service, boot, SSH, backup, scheduled job, backend ও diagnostics; Operations পাতায় বাকি প্রতিটি manager operation। | এই রূপে reference device-এ এখনো চালানো হয়নি। Install wizard-এ workload picker নেই। |
| Terminal UI | `tx tui`: X11 বা browser ছাড়াই terminal-এ একই operation, আটটি tab-এ, যা background-এ load হয়। | PTY-তে যাচাই করা, reference device-এ নয়। |
| Termux desktop program | `tx app` ও `tx install`: browser, Synaptic ও Termux-এর নিজস্ব repository-র আরও ৩৯টা program। | Ternux দিয়ে reference device-এ এখনো install করা হয়নি। কয়েকটি ৩২-বিট processor-এর জন্য নেই। |
| Browser Control Center | `tx web`: state-bound plan, confirmation, durable job ও cancellation-সহ guest start/stop/restart; বাকি প্রতিটি manager operation তালিকায় আছে এবং পরিবর্তনের আগে সম্মতি চায়। | শুধু loopback। Manager service চালু বা বন্ধ করতে পারে না। Guest start/stop/restart ছাড়া অন্য রানের হিসাব memory-তে থাকে। |
| Unified manager operation catalog | একটি registry-তে ৮৯টা operation, প্রতিটির access class, argument kind ও অনুমোদিত client-সহ। GTK, terminal ও browser client একই table ব্যবহার করে, যা CI registry-র সাথে মেলায়। | Native Android adapter পরে হবে। `uninstall`, password, microphone, camera ও interactive shell শুধু CLI-তে। |
| Manager socket | ঐচ্ছিক supervised Unix-socket service; status, guests, displays ও capabilities—চারটি read-only operation | বৃহত্তর CLI manager operation registry থেকে আলাদা। Termux:Boot integration ঐচ্ছিক। |
| Backup, SSH ও cron | Configuration backup/restore, loopback-only SSH service, scheduled backup, health check ও update check job, run-now ও history-সহ | Backup-এ guest root filesystem থাকে না। Scheduled job নিজের command চালাতে পারে না এবং বাতিল করা যায় না। |
| Android integration | Audio routing, Termux:API দিয়ে still-photo capture, permission দিলে shared storage | Camera live webcam stream নয়। একবারের guest command-এ shared-storage mount বন্ধ করা যায়। |
| Installer ও package channel | Pinned source installer নথিভুক্ত বসানোর পথ | Stable Termux APT package channel unavailable; <code>pkg install ternux</code> কার্যকর install path নয়। |

## প্রমাণ ও ডিভাইসের পরিসর

প্রকাশিত benchmark ও device verification মূলত কনফিগার করা Redmi Turbo 4 Pro / SM8735 / Adreno 825 এবং Android 16-এ করা। এতে বাস্তব ডিভাইসে desktop, guest, graphics, audio এবং সীমিত workload পরীক্ষা আছে। এটি সব Android ফোন বা SoC-এর compatibility guarantee নয়।

- [Benchmark পদ্ধতি ও ফলাফল](../BENCHMARKS.html)
- [ডিভাইস যাচাইয়ের ইতিহাস](https://github.com/soobujmiah/ternux/blob/main/docs/audit/DEVICE-VERIFICATION.md)
- [Feature ও qualification matrix](https://github.com/soobujmiah/ternux/blob/main/docs/audit/FEATURE-MATRIX.md)
- [Service architecture](SERVICE-ARCHITECTURE.html)
- [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html)

## ইনস্টলেশনের অবস্থা

বর্তমান নথিভুক্ত installation path একটি অপরিবর্তনীয় source snapshot ব্যবহার করে। উপযুক্ত উৎস থেকে Termux ও Termux:X11 ইনস্টল করুন, ডিভাইসের শর্ত যাচাই করুন, তারপর [installation guide](../INSTALLATION.html) অনুসরণ করুন। পুরোনো APT package command বা পরিবর্তনশীল branch থেকে কপি করা unpinned script ব্যবহার করবেন না।

## Status label-এর অর্থ

- **বাস্তবায়িত:** code ও command path আছে।
- **যাচাইকৃত:** সীমিত পরীক্ষায় প্রত্যাশিত ফল এসেছে।
- **পরিমাপিত:** নির্দিষ্ট workload-এর ফল device ও condition-সহ নথিভুক্ত।
- **ঐচ্ছিক:** ব্যবহারকারী আলাদাভাবে বেছে বা ইনস্টল করেন।
- **Preview / পরীক্ষামূলক:** গুরুত্বপূর্ণ qualification gate এখনো খোলা।
- **ডিভাইসভেদে:** Android build, SoC, GPU, guest package বা নির্মাতার policy অনুযায়ী সমর্থন বদলায়।

[প্রকল্পের বর্তমান দিকনির্দেশ](PROJECT-ROADMAP.html)-এ version number নয়, প্রকৌশল অগ্রাধিকার নথিভুক্ত করা হয়।
