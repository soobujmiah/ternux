---
title: "Ternux-এর বর্তমান প্রকল্প-দিকনির্দেশ"
description: "Ternux-এর বর্তমান প্রকৌশল অগ্রাধিকার, প্রমাণের ঘাটতি এবং সক্ষমতার সীমা।"
lang: "bn"
alt_url: "/docs/project/PROJECT-ROADMAP.html"
---

## বর্তমান দিকনির্দেশ

Ternux Android-এর জন্য capability-led, rootless ARM64 Linux workstation হিসেবে তৈরি হচ্ছে। পণ্যের পরিচয়ে version number বা ভবিষ্যৎ release-এর প্রতিশ্রুতি নয়—ব্যবহারকারী কী করতে পারবেন, কী যাচাই হয়েছে এবং কোথায় সীমা আছে, সেটিই বলা উচিত।

পরিচালিত baseline হলো Debian, Ubuntu, Kali Linux ও Alpine। Source-এ আরও distribution recipe, desktop integration, ঐচ্ছিক development ও creative workload, local compute extension এবং management interface রয়েছে। কোনো কিছু source-এ থাকা আর সমানভাবে qualified হওয়া এক নয়; [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html)-তে বর্তমান সারাংশ আছে। সম্পূর্ণ status index-এর জন্য [all features](ALL-FEATURES.html) এবং সিদ্ধান্তের রেকর্ডের জন্য [REQUIREMENTS-TRACKER.md](https://github.com/soobujmiah/ternux/blob/main/docs/project/REQUIREMENTS-TRACKER.md) দেখুন।

পরবর্তী release **শুধু Termux-এর জন্য**: CLI, native GTK Manager, loopback browser Control Center এবং manager daemon। Native Android Workstation app একটি আলাদা, পরবর্তী initiative — এই release-এর অংশ নয়।

## প্রকৌশল অগ্রাধিকার

১. **মূল workstation নির্ভরযোগ্য রাখা।** Pinned source installer, Termux host setup, resumable guest provisioning, Xfce lifecycle, audio, input, log এবং নিরাপদ recovery অক্ষুণ্ণ রাখা।

২. **চারটি পরিচালিত desktop profile-এর দাবি সঠিক রাখা।** Debian, Ubuntu, Kali Linux ও Alpine-এর clean install ও upgrade পরীক্ষা করা; সমপর্যায়ের প্রমাণ না পাওয়া পর্যন্ত অন্য recipe-কে অতিরিক্ত ও unqualified হিসেবে চিহ্নিত করা।

৩. **Graphics-এর correctness বজায় রাখা।** বাস্তব renderer শনাক্ত করা, Zink/Turnip package route-কে নীরবে Mesa বদলে যাওয়া থেকে রক্ষা করা এবং VirGL ও llvmpipe-এর পার্থক্য স্পষ্ট রাখা।

৪. **পুনরায় করা যায় এমন workload evidence প্রকাশ।** AI ও 3D ফলাফলে device, model বা scene, backend, run duration, temperature condition, output validation এবং সীমাবদ্ধতা নথিভুক্ত করা।

৫. **Management operation-এর সীমা নির্দিষ্ট রাখা।** CLI প্রধান operational interface। GTK Manager, Browser Control Center ও read-only manager socket—প্রতিটির কাজ ও trust boundary আলাদা থাকবে।

৬. **ঐচ্ছিক workload ঐচ্ছিক রাখা।** বড় AI, media, graphics ও development package যেন base desktop ভারী না করে বা নীরবে host resource ব্যবহার না করে।

৭. **দুই ভাষার documentation ও automated check বজায় রাখা।** English ও বাংলা route-এ একই সক্ষমতা ও সীমাবদ্ধতা, মিলযুক্ত navigation এবং command example থাকতে হবে।

৮. **নতুন সম্প্রসারণের আগে desktop experience পরিমার্জন করা।** একটি মাত্র theme (Green), অল্প কিছু অর্থবহ wallpaper concept, বাস্তব resize/rotate-এ টিকে থাকা window-fit service, এবং সত্যিকারের কার্যকর live তথ্য দেখানো Welcome Center — নতুন কিছু যোগ করার আগে।

## যে qualification এখনো বাকি

| ক্ষেত্র | বর্তমান সীমা | কোন প্রমাণে অবস্থা বদলাবে |
| --- | --- | --- |
| আরও Android device | অধিকাংশ বাস্তব device evidence একটি Redmi Turbo 4 Pro / SM8735 / Adreno 825-এ | আরও SoC ও Android build-এ clean install, graphics, desktop lifecycle ও সীমিত workload পুনরায় পরীক্ষা। |
| Hexagon HTP / QNN | শুধু পরীক্ষামূলক research; managed HTP extension বন্ধ | Public extension package-এ broker/launcher যোগ করা, operator coverage, numerical correctness, নিরাপদ lifecycle, thermal control, reproducible package এবং স্বাধীন clean-device test এখনো বাকি। |
| Stable Diffusion | সীমিত CPU/Vulkan preview | একাধিক model, memory budget, guest profile ও দীর্ঘ run-এ পুনরাবৃত্ত output validation। |
| Xfce থেকে ADT | Shared Termux/PRoot host-এ build-to-device যাচাই; Xfce থেকে আনুষ্ঠানিকভাবে qualified নয় | Guest desktop-এর ভেতর থেকে build, signing, deploy ও device verification যাচাই। |
| Native GTK Manager | Guest lifecycle, install wizard, service/boot, SSH, backup, scheduled job, diagnostics এবং বাকি প্রতিটি manager operation-এর Operations পাতা আছে | Reference device-এ চালিয়ে দেখা; install wizard-এ workload picker। |
| Browser Control Center | শুধু loopback; durable cancellable job-সহ guest start/stop/restart, এবং manager service control ছাড়া বাকি প্রতিটি manager operation, পরিবর্তনের আগে সম্মতি-সহ | Reference device-এ চালিয়ে দেখা; remote/LAN access লক্ষ্য নয়। |
| Termux package channel | Stable APT package channel unavailable | ভবিষ্যৎ package route-এর জন্য reproducible build, signing, repository metadata, update/rollback test এবং আলাদা publishing verification। |

## সম্প্রসারণের আগে প্রমাণ

কোনো script, package, API বা device library থাকলেই সেটিকে supported বলা যায় না। প্রমাণের স্তর:

- **বাস্তবায়িত:** source ও ব্যবহারযোগ্য command path আছে।
- **যাচাইকৃত:** সীমিত automated বা manual test প্রত্যাশিত ফল দিয়েছে।
- **পরিমাপিত:** নির্দিষ্ট workload-এর ফল device ও condition-সহ নথিভুক্ত।
- **Qualified:** উল্লেখ করা device/profile পরিসরে failure ও recovery-সহ পুনরাবৃত্ত ফল পাওয়া গেছে।
- **পরীক্ষামূলক:** এক বা একাধিক qualification gate এখনো খোলা।

[Benchmark](../BENCHMARKS.html), [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html), [Service architecture](SERVICE-ARCHITECTURE.html) এবং [সক্ষমতার বাস্তবায়ন তালিকা](IMPLEMENTATION-STATUS.html) দেখুন।

## পরিকল্পনার আর্কাইভ

পরীক্ষামূলক architecture proposal ও পুরোনো acceptance note প্রকৌশল-ইতিহাস হিসেবে repository-তে রাখা হয়েছে। এগুলো বর্তমান product specification নয় এবং কোনো feature, package channel, release বা device support-এর প্রতিশ্রুতি দেয় না।
