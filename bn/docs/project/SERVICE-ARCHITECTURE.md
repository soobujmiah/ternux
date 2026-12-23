---
title: "Ternux-এর service ও management স্থাপত্য"
description: "CLI, Native GTK Manager, loopback Browser Control Center এবং read-only manager socket-এর বর্তমান কাজ ও নিরাপত্তার সীমা।"
lang: "bn"
alt_url: "/docs/project/SERVICE-ARCHITECTURE.html"
---

## Ternux-এর service architecture

Ternux-এর ব্যবস্থাপনা একটি interface বা daemon-এ সীমাবদ্ধ নয়। বর্তমানে একটি প্রধান CLI, একই operation চালানো তিনটি user interface এবং একটি ঐচ্ছিক read-only local API service রয়েছে। প্রতিটির কাজ ও trust boundary আলাদা।

## User-facing surface

| Surface | কাজ | সীমা |
| --- | --- | --- |
| Ternux CLI | Guest install/resume, start/stop/restart, status, doctor/verify/repair, graphics ও extension management, logs, backup/restore, SSH/cron এবং display migration | প্রধান operational interface; command-ই পূর্ণ workflow-এর উৎস। |
| Native GTK Manager (`tx gui`) | Guest lifecycle ও install wizard, manager service, Termux:Boot, SSH, backup, scheduled job, backend, diagnostics এবং Operations পাতায় বাকি প্রতিটি manager operation | Native Termux display-এ GTK3 window; কোনো network listener নেই। |
| Terminal UI (`tx tui`) | Terminal-এ একই operation | X11 বা browser লাগে না; SSH দিয়েও চলে। |
| Browser Control Center (`tx web`) | State-bound plan ও durable job-সহ guest start/stop/restart, এবং বাকি প্রতিটি manager operation সম্মতি-সহ | শুধু loopback-এ listen করে। Manager service চালু/বন্ধ করা যায় না। LAN বা remote administration নয়। |

GUI interface-গুলো নিজেদের মধ্যে আলাদা installer বা privileged execution path তৈরি করে না; তারা নির্দিষ্ট কাজের জন্য CLI ও সংশ্লিষ্ট local service ব্যবহার করে।

## managerd.py — ঐচ্ছিক status daemon

Manager daemon একটি supervised local Unix-socket service। এর read-only operation:

- <code>manager.status</code> — manager service-এর অবস্থা।
- <code>manager.guests</code> — guest inventory।
- <code>manager.displays</code> — display assignment।
- <code>manager.capabilities</code> — ঘোষিত capability inventory।

এই socket-কে CLI-এর পূর্ণ manager operation registry মনে করা যাবে না। Guest lifecycle mutation বা backup/SSH/cron action এই read-only socket দিয়ে চালানো যায় না। Termux:Boot integration ঐচ্ছিক এবং আলাদাভাবে নিয়ন্ত্রিত।

## tx web — loopback Browser Control Center

`tx control` একই কমান্ডের পুরোনো নাম। Control Center একটি local web interface। Guest start, stop ও restart-এর আগে এটি বর্তমান state পড়ে একটি plan তৈরি করে, সম্মতি নেয়, তারপর operation চালায়; সেই job স্থায়ীভাবে নথিভুক্ত হয় এবং বাতিল করা যায়। বাকি operation নির্দিষ্ট ID ও যাচাই করা parameter দিয়ে চলে, পরিবর্তনের আগে সম্মতি লাগে এবং একসঙ্গে একটিই পরিবর্তন চলে; এগুলোর হিসাব memory-তে থাকে এবং বাতিল করা যায় না। এটি loopback-এ সীমাবদ্ধ; কোনো LAN listener বা remote-control endpoint নয়।

## tx gui — Native GTK3 Manager

Native GTK3 Manager Termux-এর নিজস্ব display-এ চলে। Services ও System পাতায় guest, install wizard, manager service, boot, SSH, backup, scheduled job ও backend; Operations পাতায় বাকি প্রতিটি manager operation।

## একটিই operation contract

`lib/manager.sh`-এর registry-তে প্রতিটি operation-এর access class, argument kind, handler ও অনুমোদিত client লেখা থাকে। `lib/manager_actions.py` সেটিকে মানুষের জন্য দল, নাম, field ও ঝুঁকির স্তরে সাজায় এবং CLI argument তৈরি করে। GTK, terminal ও browser একই table ব্যবহার করে; `tests/manager_actions.py` registry-র সাথে অমিল পেলে ব্যর্থ হয়। প্রতিটি client `TERNUX_MANAGER_CLIENT`-এ নিজের নাম জানায় এবং তার তালিকায় নেই এমন operation প্রত্যাখ্যাত হয়। এটি authentication নয়, কারণ সব client একই Termux user হিসেবে চলে।

## বর্তমান সীমা

- Configuration backup/restore allowlisted configuration data নিয়ে কাজ করে; guest root filesystem backup-এর অন্তর্ভুক্ত নয়।
- SSH service loopback-only; এটিকে LAN-এ উন্মুক্ত remote server হিসেবে ব্যবহার করার কথা নয়।
- Scheduled job তিনটি operation চালায়: backup, health check ও update check; নিজের command চালানো যায় না।
- Display migration একটি আলাদা CLI operation; read-only manager socket দিয়ে এটি চালানো যায় না।
- Android kernel ও app sandbox-এর নিয়ন্ত্রণ Android-এর কাছেই থাকে; Ternux root privilege দাবি করে না।
- PRoot guest user-space Linux environment, security boundary নয়।
- Android shared storage ব্যবহার করতে Termux permission লাগে; প্রয়োজন হলে একবারের guest command-এ shared storage mount বন্ধ করা যায়।

Native Android adapter (PR #400) পরে হবে। কোনো পরিবর্তনে প্রতিটি interface-এর trust boundary, explicit confirmation, job semantics এবং regression test অক্ষুণ্ণ রাখতে হবে।

বর্তমান capability জানতে [সক্ষমতার মানচিত্র](/bn/capabilities/), [বাস্তবায়নের অবস্থা](IMPLEMENTATION-STATUS.html) এবং [পরিচিত সীমাবদ্ধতা](KNOWN-LIMITATIONS.html) দেখুন।
