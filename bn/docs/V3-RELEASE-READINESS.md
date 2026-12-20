---
title: "Ternux v3 release readiness"
description: "Current v3.0.0 pre-release status, what's been verified so far, and what's still open before a stable v3 release."
lang: "bn"
alt_url: "/docs/V3-RELEASE-READINESS.html"
---

## বর্তমান অবস্থা — 2026-12-10

**v3.0.0 একটি GitHub pre-release।** `docs/release-gates.json`-এ v2.0.0-এর
জন্য রেকর্ড করা বহু-দিনের, 20-gate physical-device qualification process
এটি পার হয়নি — ওই ফাইলের `target_release` স্পষ্টভাবে `"2.0.0"`, এবং সেটিকে
v3-এর evidence হিসেবে পড়া ঠিক হবে না। এখনো সমমানের v3 gate ফাইল নেই; এই
document একটি readiness snapshot, ওই process-এর বিকল্প নয়। Stable APT
channel এখনো অনুপলব্ধ; source installation-ই একমাত্র distribution route
(দেখুন [release status](../../docs/project/RELEASE-STATUS.md))।

[PR #400](https://github.com/soobujmiah/ternux/pull/400)-এর আগের
post-stable gate মালিকের ২০ ডিসেম্বর ২০২৬-এর scope সংশোধনে বাতিল হয়েছে:
Native Android Workstation এখন v3.1.0-এর অন্তর্ভুক্ত। PR #400-এর plan ও
description সংশোধন করা হয়েছে এবং architecture review-এর জন্য Draft আছে।
এই readiness snapshot Native Android app বাস্তবায়িত বা device-qualified
হয়েছে—এমন দাবি করে না।

## এখন পর্যন্ত v3-এর জন্য যা যাচাই হয়েছে

- **PR #397** (ternuxx consolidation — manager.adb/backup/ssh/cron) এই
  branch-এ merge হয়ে গেছে, বর্তমান `main`-এর সাথে conflict-মুক্ত, এবং এর
  জানা safety defect গুলো ঠিক করা হয়েছে:
  - Backup-restore এখন main-এর independently-hardened
    `lib/manager/backup_restore.py` ব্যবহার করে (path-traversal/symlink
    validation, hash recomputation, proper rollback) — branch-এর আগের pure-bash
    implementation-এর বদলে, যেটা একটি আগের SKB audit (KR-2026-12-10-001)
    এই checks-এর অভাব হিসেবে flag করেছিল।
  - Cron enable এখন `crond` যাচাই করে (এবং installed কিন্তু idle থাকলে চালু
    করে), job চালানোর কিছু না থাকলেও নিশ্চুপে success report করার বদলে; cron
    disable এখন crontab write confirm হওয়ার আগে নয়, পরে registry marker সরায়।
  - সেই একই hardened `backup_restore.py`-তে একটি real-device-only bug ঠিক করা
    হয়েছে: এটি ধরে নিয়েছিল filesystem root-এ `os.open()` সফল হবে, যা Android-এর
    app sandbox permission denied করে — এটি CI-তে pass করলেও (Ubuntu-র root
    সেখানে readable) real-device restore/recover ভেঙে দিত। দেখুন
    [device verification](../../docs/audit/DEVICE-VERIFICATION.md)-এর 2026-12-10 entry।
  - একই audit-এর recommendation অনুযায়ী `lib/manager.sh` ভাগ করে
    `lib/manager/{adb,backup,ssh,cron}.sh`-এ রাখা হয়েছে, যাচাই করা হয়েছে এটি
    behavior-এ কিছু পরিবর্তন করেনি (split-এর আগের ফাইলের সাথে diff করে), এবং এই
    device-এর real `tx manager {adb,backup,ssh,cron}` output-এর বিরুদ্ধে
    end-to-end recheck করা হয়েছে, শুধু `tests/manager_api.sh`-এর mock না।
  - Manager GUI-এর hardcoded Green palette এখন active Green/Crimson colorway
    পড়ে, `lib/ternux-welcome-gui.py`-এর বিদ্যমান pattern-এর সাথে মিলিয়ে।
  - একই audit-flagged কিছু stale doc claim ঠিক করা হয়েছে: API-DESIGN.md এবং
    CONTROL-CENTER-ARCHITECTURE.md (English + Bengali) আর বলছে না যে
    `DELETE`/job-cancellation implement হয়নি (এটি `lib/control_center.py`-তে
    আছে); REQUIREMENTS-TRACKER.md-এর Phase 2 heading এবং AGENT-INSTRUCTIONS.md-এর
    phase-gate note আর tracker-এর নিজের header-এর সাথে contradict করে না
    (Phase 2 owner-approved হয়েছিল 2026-12-07-এ এবং এর বেশিরভাগ Manager domain
    `COMPLETED`)।
- `tests/focused.sh` (full regression suite) এবং `tests/manager_api.sh`,
  `tests/gui_cli.sh`, `tests/manager_supervisor.py`, `tests/docs_check.py`,
  `tests/document_scope.py`, `tests/palette_consistency.py` — সবই উপরের fix-এর
  পর এই real device-এ pass করেছে।
- এই real device-এ কিছু test-suite-only failure শেষ পর্যন্ত agent harness-এর
  নিজের sandboxed shell-এর artifact বলে প্রমাণিত হয়েছে (এটি `LD_PRELOAD`
  override করে, termux-exec-এর shim সরিয়ে দেয়, তাই test-generated mock script-এর
  `#!/usr/bin/env bash` shebang resolve হয় না) — ternux-এর নিজের shipped
  script-এর bug না, যেগুলো real Termux session ও CI-তে এই একই shebang সঠিকভাবে
  ব্যবহার করে। সেই test mock গুলোর shebang এখন চলমান shell থেকে generate করা হয়,
  কোনো production code পরিবর্তন ছাড়াই।
- **PR #397-এর GitHub Actions CI এখন প্রথমবারের মতো সম্পূর্ণ green** (সব 6টি
  check SUCCESS: Build/inspect package artifact, Clean v2 browser
  qualification, Shell/behavior/documentation, repo-contract, sync, test)।
  এর আগের সেরা রেকর্ড ছিল 252/253, যার একটি failure আগেই SKB audit flag করেছিল।
  এটি ঠিক করতে গিয়ে আরও তিনটি real, CI-environment-only bug পাওয়া গেছে, যার
  একটিও এই session-এর sandboxed shell-এ reproduce হয় না: একটি stale
  self-referential bootstrap source pin (install.sh/lib/core.sh/uninstall.sh
  এই session-এর নিজের source change-এর পর refresh হয়নি — `tests/bootstrap_source_sync.sh`
  ও `tests/documented_install_pin.sh` ঠিক এই জিনিস ধরার জন্যই আছে); ssh
  start/stop lifecycle test-এ একটি test-only missing `TMPDIR`, যা
  `TERNUX_LOG_DIR`-কে একটি hardcoded Termux path-এ fallback করিয়ে Ubuntu-তে
  `mkdir` fail করিয়েছিল; এবং একটি duplicate `<h1>`/missing Bengali mirror/missing
  `alt_url`-এর সমন্বয়, যা শুধু পূর্ণ Astro-build-then-check pipeline-ই ধরতে পারে
  (একা `tests/docs_check.py` না)।

## "stable"-এর আগে এখনো যা বাকি

- **Independent review।** PR #397-এর কোনো সফল independent review এখনো রেকর্ড
  নেই (একটি আগের চেষ্টা tool usage limit-এ fail করেছিল, SKB audit অনুযায়ী)। Real
  key-auth SSH login, real `cronie` execution, এবং একটি live multi-guest host-এর
  বিরুদ্ধে real-device backup-restore cycle — এই session-এর read-only
  `tx manager ssh|cron|backup` spot check-এর বাইরে এখনো বাকি (দেখুন উপরের device
  verification)।
- **এই session শুরুতে host-এর `alpine` guest `lifecycle: FAILED` রিপোর্ট
  করেছিল** (read-only root-cause করা হয়েছে এই session-এই — নিচে device
  verification দেখুন: একটি stale `READY` registry entry, যার desktop
  `tx stop` না করেই বন্ধ হয়ে গিয়েছিল, `lib/desktop.sh`-এর নিজের live-check
  সঠিকভাবে downgrade করেছে, কোনো code defect না)। Recheck read-only রাখতে এটি
  এখানে clear করা হয়নি; এই device-কে clean v3 real-device baseline ধরার আগে
  `tx stop alpine` বা `tx start alpine` চালিয়ে এটি normalize করা উচিত।
- **DOC-005** (owner-এর bn-mirror scope decision, `docs/audit/`/`docs/project/`-এর
  জন্য) REQUIREMENTS-TRACKER.md অনুযায়ী `NOT_STARTED`/open রয়ে গেছে। **DOC-006**
  (current-state System/Component/Repo-Structure/Native-Android/CLI/
  Installer/Theme/Service-Architecture docs, একটি current Security Model,
  ও একটি Risk Register) এখন `COMPLETED` — এই session-এ লেখা হয়েছে,
  owner-authorized 2026-12-10; দেখুন `docs/project/`-এর নতুন দশটি document,
  REQUIREMENTS-TRACKER.md-এর DOC-006 entry থেকে cross-link করা। এগুলো *এই
  session* source থেকে যা inspect করেছে তা বর্ণনা করে; ভবিষ্যতের প্রতিটি
  commit-এর বিরুদ্ধে স্বয়ংক্রিয়ভাবে re-verify হয় না।
- **কোনো v3-specific 20-gate-style record নেই।** সততার সাথে একটি বানাতে হলে
  প্রতিটি gate v3-এর বর্তমান head-এর বিরুদ্ধে নতুন করে যাচাই করতে হবে, ঠিক যেভাবে
  `docs/release-gates.json` v2.0.0-এর জন্য করেছিল — ওই ফাইলের label বদলানো নয়।
  এটি নিজেই একটি substantial audit এবং এই session-এ তা করা হয়নি।
- v2-era evidence-এর কিছু gap যা v3-এর জন্য independently re-verify হয়নি: Kali
  clean-install/browser CI matrix, এবং AI-workload/camera/microphone coverage
  depth — ঠিক কী check হয়েছে ও হয়নি তার জন্য দেখুন
  [device verification](../../docs/audit/DEVICE-VERIFICATION.md) ও
  [feature matrix](../../docs/audit/FEATURE-MATRIX.md)।

## সারকথা

এই session-এর আগের তুলনায় v3 এখন mergeable/stable-এর অনেক কাছে (PR #397
merge-ready ও পূর্ণ green, তিনটি real CI-only bug ঠিক হয়েছে, docs ঠিক
হয়েছে, DOC-006-এর architecture/security/risk documentation লেখা হয়ে
গেছে), কিন্তু এটি stable ঘোষণা করার মতো **এখনো প্রস্তুত নয়**। একটি second
independent reviewer-এর sign-off, `alpine` lifecycle cleanup, DOC-005-এর
owner policy decision, এবং একটি honest v3-specific gate record — এগুলোই
বাকি আছে সেই ঘোষণার আগে, এবং তার কোনোটিই দ্রুত পৌঁছানোর জন্য স্কিপ করা
উচিত না।
