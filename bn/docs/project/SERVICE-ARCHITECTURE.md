---
title: "Ternux-এর service ও management স্থাপত্য"
description: "CLI, Native GTK Manager, loopback Browser Control Center এবং read-only manager socket-এর বর্তমান কাজ ও নিরাপত্তার সীমা।"
lang: "bn"
alt_url: "/docs/project/SERVICE-ARCHITECTURE.html"
---

## Ternux-এর service architecture

Ternux-এর ব্যবস্থাপনা একটি interface বা daemon-এ সীমাবদ্ধ নয়। বর্তমানে একটি প্রধান CLI, দুটি focused user interface এবং একটি ঐচ্ছিক read-only local API service রয়েছে। প্রতিটির কাজ ও trust boundary আলাদা।

## তিনটি user-facing surface আলাদা

| Surface | কাজ | সীমা |
| --- | --- | --- |
| Ternux CLI | Guest install/resume, start/stop/restart, status, doctor/verify/repair, graphics ও extension management, logs, backup/restore, SSH/cron এবং display migration | প্রধান operational interface; command-ই পূর্ণ workflow-এর উৎস। |
| Native GTK Manager | Local guest start/stop/restart, manager service ও Termux:Boot control, graphics backend action | Native Termux display-এ GTK3 window। এটি পূর্ণ guest install/uninstall wizard নয়। |
| Browser Control Center | Installed guest-এর start/stop, state-bound plan, explicit confirmation, durable job ও cancellation | শুধু loopback-এ listen করে। LAN বা remote administration নয়। |

GUI interface-গুলো নিজেদের মধ্যে আলাদা installer বা privileged execution path তৈরি করে না; তারা নির্দিষ্ট কাজের জন্য CLI ও সংশ্লিষ্ট local service ব্যবহার করে।

## managerd.py — ঐচ্ছিক status daemon

Manager daemon একটি supervised local Unix-socket service। এর read-only operation:

- <code>manager.status</code> — manager service-এর অবস্থা।
- <code>manager.guests</code> — guest inventory।
- <code>manager.displays</code> — display assignment।
- <code>manager.capabilities</code> — ঘোষিত capability inventory।

এই socket-কে CLI-এর পূর্ণ manager operation registry মনে করা যাবে না। Guest lifecycle mutation বা backup/SSH/cron action এই read-only socket দিয়ে চালানো যায় না। Termux:Boot integration ঐচ্ছিক এবং আলাদাভাবে নিয়ন্ত্রিত।

## tx control — loopback Browser Control Center

Control Center একটি local web interface। এটি guest start/stop-এর আগে বর্তমান state পড়ে একটি সীমাবদ্ধ plan তৈরি করে, ব্যবহারকারীর explicit confirmation নেয়, তারপর operation চালায়। Job-এর state স্থায়ীভাবে নথিভুক্ত হয় এবং চলমান job বাতিল করা যায়। এটি loopback-এ সীমাবদ্ধ; কোনো LAN listener বা remote-control endpoint নয়।

## tx gui — Native GTK3 Manager

Native GTK3 Manager Termux-এর নিজস্ব display-এ চলে। এটি guest-এর বর্তমান অবস্থা দেখায় এবং guest start, stop ও restart করতে পারে। একই interface থেকে supervised manager service, Termux:Boot startup এবং graphics backend setting নিয়ন্ত্রণ করা যায়। Guest install ও uninstall-এর জন্য CLI ব্যবহার করতে হয়।

## বর্তমান সীমা ও ভবিষ্যৎ একীকরণ

- Configuration backup/restore allowlisted configuration data নিয়ে কাজ করে; guest root filesystem backup-এর অন্তর্ভুক্ত নয়।
- SSH service loopback-only; এটিকে LAN-এ উন্মুক্ত remote server হিসেবে ব্যবহার করার কথা নয়।
- Cron বর্তমানে একটি Ternux-owned backup job সমর্থন করে; এটি সাধারণ-purpose scheduler নয়।
- Display migration একটি আলাদা CLI operation; read-only manager socket দিয়ে এটি চালানো যায়।
- Android kernel ও app sandbox-এর নিয়ন্ত্রণ Android-এর কাছেই থাকে; Ternux root privilege দাবি করে না।
- PRoot guest user-space Linux environment, security boundary নয়।
- Android shared storage ব্যবহার করতে Termux permission লাগে; প্রয়োজন হলে একবারের guest command-এ shared storage mount বন্ধ করা যায়।

একটি shared typed manager contract-এর অধীনে GTK ও Browser interface একত্র করার প্রস্তাব রয়েছে। এটি বর্তমান implementation নয়। ভবিষ্যতে এমন পরিবর্তন হলে প্রতিটি interface-এর trust boundary, explicit confirmation, job semantics এবং regression test অক্ষুণ্ণ রাখতে হবে।

বর্তমান capability জানতে [সক্ষমতার মানচিত্র](/bn/capabilities/), [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html) এবং [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html) দেখুন।
