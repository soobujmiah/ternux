---
title: "Ternux-এর সম্পূর্ণ ফিচার তালিকা"
description: "Ternux-এর প্রতিটি ফিচার, status-সহ, requirements tracker-এর সাথে cross-linked।"
lang: "bn"
alt_url: "/docs/project/ALL-FEATURES.html"
---

## Ternux-এর সম্পূর্ণ ফিচার তালিকা

এই পাতাটি প্রকল্পের প্রতিটি ফিচারের একক তালিকা, প্রতিটি একটি status-ট্যাগ-সহ।
[REQUIREMENTS-TRACKER.md](https://github.com/soobujmiah/ternux/blob/main/docs/project/REQUIREMENTS-TRACKER.md) হলো *কেন* এবং *প্রমাণ*-এর
authoritative রেকর্ড; এই পাতাটি *কী আছে আর কী নেই*-এর দ্রুত index। দুটো file-কে
sync রাখতে হবে — tracker-এর কোনো ID-র status বদলালে, একই commit-এ এই পাতার
মিলযুক্ত row-ও বদলাতে হবে।

Status লেবেল: `IMPLEMENTED` (বাস্তব, কাজ-করা কোড, কিছু qualification gap খোলা
থাকতে পারে — সঠিক প্রমাণের জন্য tracker ID দেখুন), `IN_PROGRESS`, `PLANNED`
(শুরু হয়নি, এখনো scope-এ আছে), `DROPPED` (owner-এর explicit সিদ্ধান্তে scope
থেকে সরানো হয়েছে, শুধু deferred না), `DEFERRED_POST_RELEASE` (scope-এ আছে,
কিন্তু বর্তমান Termux-only release-এর পরে, এই release-কে block করছে না)।

**এই release-এর scope (owner সিদ্ধান্ত, 2026-12-23): শুধু Termux-এর জন্য** —
CLI, native GTK Manager, loopback browser Control Center, ও manager daemon।
Native Android Workstation app ও তার Management-API adapter আলাদা, পরবর্তী
initiative — এই release-কে block করে না।

## মূল host ও runtime
| ফিচার | Status | Tracker ID |
|---|---|---|
| Native ARM64 Termux host, root/bootloader-unlock/VM লাগে না | IMPLEMENTED | — |
| Managed PRoot guest: Debian, Ubuntu, Kali, Alpine (৪টা maintained) | IMPLEMENTED | — |
| Pinned, SHA-256-verified source installer, resume সহ | IMPLEMENTED | — |
| Mirror auto-selection (Termux + Debian archive, failover-সহ) | IMPLEMENTED | — |

## Desktop
| ফিচার | Status | Tracker ID |
|---|---|---|
| Xfce4 via Termux:X11, PulseAudio routing | IMPLEMENTED | — |
| বাংলা input (Avro phonetic, IBus) | IMPLEMENTED | — |
| Window-fit service (phone-size work area) | IMPLEMENTED — code review করা হয়েছে, কোনো defect পাওয়া যায়নি; real-device dynamic-resize ২০২৬-১২-২৩ তারিখে verify হয়েছে (`xdotool`-driven forced off-bounds move/resize, daemon log ও screenshot দিয়ে confirmed); physical rotation gesture আলাদাভাবে test করা হয়নি | WINDOWFIT-001 |
| Theme: Green (একমাত্র theme) | IMPLEMENTED — professionally polished (keyboard-focus indicator যোগ হয়েছে) | THEME-002 |
| ~~Theme: Crimson~~ | DROPPED (2026-12-23 owner সিদ্ধান্ত) | THEME-002 |
| Wallpaper gallery | IMPLEMENTED — ৫টা নতুন Green-only concept (৩০টা wallpaper, ১৫ concept × 2 colorway গ্যালারি বদলে) | WALLPAPER-002 |
| Native GTK Welcome Center | IMPLEMENTED — live backend/renderer/guest-count info, improved layout | WELCOME-001 |
| Camera / Sound Recorder (Termux:API) | IMPLEMENTED, permission UX পরিমার্জিত | PERM-001 |

## Graphics
| ফিচার | Status | Tracker ID |
|---|---|---|
| Zink/Freedreno, Turnip, VirGL, llvmpipe fallback chain | IMPLEMENTED (device-dependent) | — |

## Development / ঐচ্ছিক workload
| ফিচার | Status | Tracker ID |
|---|---|---|
| Dev toolchain, Android SDK/NDK, Blender, local LLM (CPU+Vulkan) | IMPLEMENTED | — |
| Stable Diffusion preview | IMPLEMENTED (preview-ই শুধু) | — |
| Stable Diffusion পূর্ণ hardware-acceleration qualification | PLANNED | ACCEL-SD-001 |
| Hexagon HTP/QNN production readiness | PLANNED | ACCEL-HTP-001 |

## Manager API / CLI
| ফিচার | Status | Tracker ID |
|---|---|---|
| Typed manager operation catalog (৮৯টা operation) | IMPLEMENTED | MANAGER-013 |
| `tx -h` help text সম্পূর্ণতা | IMPLEMENTED — প্রতিটি top-level command ও ৮৯টা registered operation-ই documented, regression-guarded | HELP-001 |
| প্রতিটি operation সরাসরি `tx COMMAND`, মাঝখানে `manager` নেই; পুরোনো বানানও চলে | IMPLEMENTED | CLI-002 |
| `tx info`: পাশাপাশি check, মনে রাখা graphics probe, companion app পাওয়া গেছে বা জানা যায়নি | IMPLEMENTED (reference device-এ এখনো চালানো হয়নি) | CLI-003 |
| `tx app`: native Termux desktop-এর ৪১টা program, `tx install`-ও এগুলো দেখায় | IMPLEMENTED (reference device-এ এখনো চালানো হয়নি) | APPS-001 |
| GTK, `tx tui` ও `tx web`-এর জন্য একটাই operation table, CLI registry-র সাথে মিলিয়ে দেখা | IMPLEMENTED | GUI-005 |
| MANAGER-013 unified API (CLI/browser/GTK/TUI) | IN_PROGRESS — শুধু Native Android adapter বাকি | MANAGER-013 |
| MANAGER-013 Native Android adapter | DEFERRED_POST_RELEASE | MANAGER-013 |

## Native GTK Manager (GUI-002)
| ফিচার | Status | Tracker ID |
|---|---|---|
| Guest start/stop/restart/uninstall | IMPLEMENTED | GUI-002 |
| Diagnostics | IMPLEMENTED | GUI-002 |
| Boot autostart toggle | IMPLEMENTED | GUI-002 |
| GPU backend control | IMPLEMENTED | GUI-002 |
| Guest install wizard | IMPLEMENTED (v1: ৪টা maintained profile, workload picker এখনো নেই; অন্য distro Operations থেকে) | GUI-002 |
| SSH management panel | IMPLEMENTED | GUI-004 |
| Backup ও scheduled-job panel | IMPLEMENTED | GUI-005 |
| Operations পাতা: প্রতিটি manager operation, দল অনুযায়ী | IMPLEMENTED (reference device-এ এখনো চালানো হয়নি) | GUI-005 |
| `tx gui` default fresh install-এ কাজ করা | IMPLEMENTED — installer client file-গুলো বসায় এবং `tx gui` পুরো package set offer করে; clean device-এ এখনো চালানো হয়নি | GUI-003 |

## Terminal UI (`tx tui`)
| ফিচার | Status | Tracker ID |
|---|---|---|
| Desktop, program, backup, job, service, setup ও health-এর আলাদা tab, background-এ পড়া হয় | IMPLEMENTED (reference device-এ এখনো চালানো হয়নি) | TUI-001 |
| All: প্রতিটি operation দল অনুযায়ী, খোঁজার সুবিধাসহ | IMPLEMENTED | GUI-005 |

## Browser Control Center
| ফিচার | Status | Tracker ID |
|---|---|---|
| Loopback-only guest start/stop/restart, plan+confirmation+durable job+cancellation | IMPLEMENTED | — |
| Operations: বাকি প্রতিটি manager operation, পরিবর্তনের আগে সম্মতি-সহ (manager service start/stop/restart বাদ) | IMPLEMENTED | GUI-005 |
| LAN / remote administration | DROPPED (2026-12-23 owner সিদ্ধান্ত) | REMOTE-001 |

## Manager socket
| ফিচার | Status | Tracker ID |
|---|---|---|
| Optional read-only Unix socket (status/guests/displays/capabilities) | IMPLEMENTED | — |
| Termux:Boot autostart integration | IMPLEMENTED | MANAGER-004 |

## Backup / SSH / Cron
| ফিচার | Status | Tracker ID |
|---|---|---|
| Config backup/restore (allowlisted, guest rootfs বাদ) | IMPLEMENTED, এখন আর কাজ পরিকল্পনা নেই | MANAGER-006, MANAGER-009 |
| SSH diagnostics/enroll/start/stop (CLI, loopback-only) | IMPLEMENTED | MANAGER-007, MANAGER-010 |
| Cron: `backup-create` shortcut | IMPLEMENTED | MANAGER-008, MANAGER-011 |
| Scheduled job: তৈরি, বদল, চালু, এখনই চালানো, history, overlap বন্ধ | IMPLEMENTED | SCHED-001 |
| Scheduled job: cancel, preview, একসঙ্গে সর্বোচ্চ দুটি, অনুমোদিত script job | IMPLEMENTED (reference device-এ এখনো চালানো হয়নি) | SCHED-001 |
| Scheduled job: device-এর বাইরের অন্য timezone | আপনার নিজের job-এ প্রভাব না ফেলে cron এটি পারে না; command-গুলো তা জানিয়ে দেয় | SCHED-001 |

## Android integration
| ফিচার | Status | Tracker ID |
|---|---|---|
| Termux:API camera/mic/wake-lock/storage | IMPLEMENTED | — |
| Install-time mic/camera permission request | IMPLEMENTED | PERM-001 |
| GTK app থেকে runtime permission re-prompt | IMPLEMENTED — camera app-এ one-click retry; recorder-এর নিজস্ব retry (main action button) এখন hint text-এ explicit | PERM-001 |

## Security
| ফিচার | Status | Tracker ID |
|---|---|---|
| Pinned/SHA-verified fetch, constant-time password compare | IMPLEMENTED | — |
| PRoot security-model hardening | IMPLEMENTED | PROOT-SEC-001 |
| Startup password Argon2id দিয়ে hash করা, পুরোনো record-এর migration-সহ | IMPLEMENTED (ফোনে memory-pressure পরীক্ষাটি এখনো চালানো হয়নি) | SECURITY-006 |
| ঐচ্ছিক পাসওয়ার্ড-ছাড়া ইনস্টল: স্টার্টআপ পাসওয়ার্ড নেই, গেস্টের `sudo` পাসওয়ার্ডলেস; পরে `tx password on`/`off` দিয়ে বদলানো যায় | IMPLEMENTED (রেফারেন্স device-এ এখনো চালানো হয়নি) | — |

## Distribution / release
| ফিচার | Status | Tracker ID |
|---|---|---|
| GPL-3.0-or-later licensing | IMPLEMENTED | — |
| Device qualification (৪টা guest, real-device) | IMPLEMENTED | DEVICE-001, DEVICE-002 |
| Stable Termux APT republication | DEFERRED_POST_RELEASE — এই release-এ দরকার নেই | RELEASE-001 |

## Native Android Workstation (আলাদা, পরবর্তী initiative)
| ফিচার | Status | Tracker ID |
|---|---|---|
| Native Android Workstation app | DEFERRED_POST_RELEASE | NATIVE-001 |
