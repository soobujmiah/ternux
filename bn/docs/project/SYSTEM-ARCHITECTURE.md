---
title: "Ternux-এর বর্তমান system architecture"
description: "Android host, Termux, PRoot guest, display, graphics, storage ও management layer-এর বর্তমান স্থাপত্য।"
lang: "bn"
alt_url: "/docs/project/SYSTEM-ARCHITECTURE.html"
---

## স্থাপত্যের সারাংশ

Ternux Android-কে প্রতিস্থাপন করে না। Android kernel, hardware driver, process isolation, power management ও app permission-এর মালিক থাকে। Ternux Termux app-এর ভেতরে native ARM64 host tools এবং PRoot user-space Linux guest চালায়।

## Layers

| স্তর | দায়িত্ব | গুরুত্বপূর্ণ সীমা |
| --- | --- | --- |
| Android | Kernel, GPU driver, app sandbox, power policy, permission | Ternux kernel বা system partition পরিবর্তন করে না। |
| Termux host | Native ARM64 package, shell, CLI, service ও host-side tool | Android-এর app sandbox ও process policy-এর অধীন। |
| PRoot guest | Debian, Ubuntu, Kali Linux, Alpine এবং অতিরিক্ত recipe | User-space filesystem ও package environment; security boundary বা VM নয়। |

PRoot guest নিজস্ব root filesystem ও package manager ব্যবহার করে, কিন্তু Android kernel ভাগ করে। Guest-এর ভেতরে root user দেখা গেলেও এটি Android root privilege নয়। PRoot user-space-এ filesystem ও process behavior translate করে; kernel-level isolation দেয় না।

## Display allocation

Termux:X11 Android host-এ display server চালায়। Guest-এর Xfce ও application X11 client হিসেবে যুক্ত হয়। Window fitting, per-guest display assignment এবং Android-side display lifecycle Termux host-এ পরিচালিত হয়।

## GPU backend routing

Graphics path নির্বাচিত Mesa package, host GPU driver এবং guest environment-এর ওপর নির্ভর করে:

- Zink/Freedreno/Turnip — সমর্থিত Adreno route।
- VirGL — compatibility route; আলাদা server/client component লাগে।
- llvmpipe — CPU software rendering; hardware acceleration নয়।

একটি desktop session চালু হলেই GPU acceleration প্রমাণ হয় না। সক্রিয় guest-এ <code>glxinfo -B</code> দিয়ে renderer যাচাই করুন।

## Management surfaces

- CLI হলো guest lifecycle, diagnostics, repair, extension ও recovery-এর প্রধান interface।
- Native GTK Manager নির্দিষ্ট guest lifecycle, service/boot ও graphics action দেয়।
- Browser Control Center loopback-only; confirmation ও durable cancellable job-সহ guest start/stop করে।
- Optional manager socket চারটি read-only operation দেয়; এটি পূর্ণ CLI manager interface নয়।

## Typed operation core

CLI command-ই পূর্ণ operational workflow-এর উৎস। GTK Manager ও Browser Control Center নির্দিষ্ট action-এর জন্য CLI ও local service ব্যবহার করে। Manager socket শুধু status, guests, displays ও capabilities পড়ে; এটি guest start/stop বা backup operation চালায় না।

## এই নথির পরিসর ও ডিভাইসের সীমা

- Audio Termux host-এর PulseAudio route দিয়ে Android-এ যায়; Android audio focus ও permission প্রযোজ্য।
- Shared storage ব্যবহার করতে Termux storage permission লাগে। একবারের guest command-এ <code>--no-shared-storage</code> দিয়ে mount বন্ধ করা যায়।
- Configuration backup guest root filesystem অন্তর্ভুক্ত করে না; পূর্ণ guest snapshot আলাদা <code>proot-distro backup</code> operation।
- প্রকাশিত device evidence মূলত Redmi Turbo 4 Pro / SM8735 / Adreno 825 এবং Android 16-এ কেন্দ্রীভূত। অন্য SoC, GPU, Android build বা নির্মাতার power policy-তে আচরণ ভিন্ন হতে পারে।
- HTP/QNN research-only; managed HTP extension বন্ধ।

বর্তমান সক্ষমতা ও সীমাবদ্ধতার জন্য [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html), [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html), [service architecture](SERVICE-ARCHITECTURE.html) এবং [benchmark](../BENCHMARKS.html) দেখুন।
