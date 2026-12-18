---
title: "Ternux-এর বর্তমান system architecture"
description: "Android host, Termux, PRoot guest, display, graphics, storage ও management layer-এর বর্তমান স্থাপত্য।"
lang: "bn"
alt_url: "/docs/project/SYSTEM-ARCHITECTURE.html"
---

## স্থাপত্যের সারাংশ

Ternux Android-কে প্রতিস্থাপন করে না। Android kernel, hardware driver, process isolation, power management ও app permission-এর মালিক থাকে। Ternux Termux app-এর ভেতরে native ARM64 host tools এবং PRoot user-space Linux guest চালায়।

## স্তরগুলো

| স্তর | দায়িত্ব | গুরুত্বপূর্ণ সীমা |
| --- | --- | --- |
| Android | Kernel, GPU driver, app sandbox, power policy, permission | Ternux kernel বা system partition পরিবর্তন করে না। |
| Termux host | Native ARM64 package, shell, CLI, service ও host-side tool | Android-এর app sandbox ও process policy-এর অধীন। |
| PRoot guest | Debian, Ubuntu, Kali Linux, Alpine এবং অতিরিক্ত recipe | User-space filesystem ও package environment; security boundary বা VM নয়। |
| Display | Termux:X11-এর মাধ্যমে Xfce desktop | Display server Android/Termux host-এ; guest application X11 client। |
| Audio | Termux host-এর PulseAudio route | Android audio focus, permission ও device policy প্রযোজ্য। |
| Graphics | Guest Mesa, Zink/Turnip, VirGL বা software renderer | Renderer guest ও device-নির্ভর; বাস্তব session-এ পরীক্ষা আবশ্যক। |
| Shared storage | Termux storage permission পেলে Android shared storage guest-এ দেখা যায় | Android permission লাগে; একবারের command-এ mount opt-out করা যায়। |
| Workload | Development, Blender, local LLM ও image-generation extension | Optional; model, asset ও বড় dependency ব্যবহারকারীকে আলাদাভাবে যোগ করতে হয়। |

## Guest ও host-এর পার্থক্য

PRoot guest নিজস্ব root filesystem ও package manager ব্যবহার করে, কিন্তু Android kernel ভাগ করে। Guest-এর ভেতরে root user দেখা গেলেও এটি Android root privilege নয়। PRoot filesystem, process ও syscall-কে user-space-এ translate করে; kernel-level isolation দেয় না।

## Display ও graphics

Termux:X11 Android host-এ display server চালায়। Guest-এর Xfce ও application client হিসেবে যুক্ত হয়। Graphics path নির্বাচিত Mesa package, host GPU driver এবং guest environment-এর ওপর নির্ভর করে:

- Zink/Freedreno/Turnip — সমর্থিত Adreno route।
- VirGL — compatibility route; আলাদা server/client component লাগে।
- llvmpipe — CPU software rendering; hardware acceleration নয়।

একটি desktop session চালু হলেই GPU acceleration প্রমাণ হয় না। সক্রিয় guest-এ <code>glxinfo -B</code> দিয়ে renderer যাচাই করুন।

## Management ও trust boundary

- CLI হলো guest lifecycle, diagnostics, repair, extension ও recovery-এর প্রধান interface।
- Native GTK Manager নির্দিষ্ট guest lifecycle, service/boot ও graphics action দেয়।
- Browser Control Center loopback-only; confirmation ও durable cancellable job-সহ guest start/stop করে।
- Optional manager socket চারটি read-only operation দেয়; এটি পূর্ণ CLI manager interface নয়।
- Backup allowlisted configuration data নিয়ে কাজ করে; guest root filesystem স্বয়ংক্রিয়ভাবে backup হয় না।
- SSH loopback-only; cron বর্তমানে একটি Ternux-owned backup job চালায়।

## বাস্তব ডিভাইসের সীমা

প্রকাশিত device evidence মূলত Redmi Turbo 4 Pro / SM8735 / Adreno 825 এবং Android 16-এ কেন্দ্রীভূত। অন্য SoC, GPU, Android build বা নির্মাতার power policy-তে আচরণ ভিন্ন হতে পারে। HTP/QNN research-only; managed HTP extension বন্ধ।

বর্তমান সক্ষমতা ও সীমাবদ্ধতার জন্য [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html), [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html), [service architecture](SERVICE-ARCHITECTURE.html) এবং [benchmark](../BENCHMARKS.html) দেখুন।
