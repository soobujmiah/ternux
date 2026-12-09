# Unified Manager বাস্তবায়ন ট্র্যাকার

**ট্র্যাকার:** Ternux engineering · **Baseline:** `b4f2fd0cfa654507861503946633bfcea635983f` · **হালনাগাদ:** ২০২৬-১২-০৯

[English original](../../../docs/manager/PHASE-TRACKER.md) · [প্রমাণ-ভিত্তিক inventory](ENGINEERING-BASELINE.md) · [স্থাপত্য সিদ্ধান্ত](ARCHITECTURE-DECISION.md)

Unified-management কাজের একমাত্র authoritative progress ledger এটি। অন্য current-state নথি আলাদা task status না রেখে এখানে link করবে। Status: `NOT_STARTED`, `IN_PROGRESS`, `IMPLEMENTED`, `VALIDATED`, `BLOCKED`, `DEFERRED`, `COMPLETED`। শুধু code লেখা হলেই `COMPLETED` নয়; acceptance প্রমাণ প্রয়োজন।

## বর্তমান অবস্থা

- **বর্তমান phase:** Phase 0 — baseline ও orientation যাচাই।
- **বর্তমান task:** source/PR/SKB reconciliation শেষ করে shared architecture contract নির্ধারণ।
- **সামগ্রিক:** `IN_PROGRESS`; প্রকল্প সম্পন্ন—এ দাবি নয়।
- **Release:** v3.0.0 pre-release ঐতিহাসিক recovery reference হিসেবে অক্ষত; stable release যোগ্যতা বা অনুমোদন নেই।
- **SKB:** canonical policy/review record workspace-এ নেই এবং app সংযুক্ত নয়; governance review/return `BLOCKED`। Repository-local handoff পাওয়া গেছে, কিন্তু তা canonical policy নয়।

## Phase ও গ্রহণযোগ্যতা

| Phase | অবস্থা | সম্পন্ন কাজ / প্রমাণ | বাকি গ্রহণযোগ্যতা |
|---|---|---|---|
| 0. Repository ও knowledge orientation | `IN_PROGRESS` | বর্তমান checkout, PR #393/#397/#398, v3.0.0 tag/release যাচাই; প্রাথমিক source baseline লেখা | canonical SKB policy ও KR-2026-12-10-001 পড়া; প্রাসঙ্গিক source/remote PR পূর্ণ review; generated state নির্ধারিত workflow-এ হালনাগাদ |
| 1. Unified architecture | `IMPLEMENTED` | ধাপে ধাপে Unix-socket API ও এক registry-র সিদ্ধান্ত নথিবদ্ধ | contract ও operation model গ্রহণ; schema ও compatibility test |
| 2. Documentation baseline | `IN_PROGRESS` | EN baseline, decision, tracker ও BN mirror তৈরি | সক্রিয় নথি inventory, canonical/duplicate সিদ্ধান্ত, mirror/link audit; implementation-এর সঙ্গে নথি হালনাগাদ |
| 3. Shared Management Core/API | `NOT_STARTED` | read-only daemon ও Shell operation চিহ্নিত | versioned typed contract, registry, health/capability, common execution ও test |
| 4. CLI/TUI/GTK/Web client | `NOT_STARTED` | CLI/GTK/Web আছে; dedicated TUI পাওয়া যায়নি | সব management action common API-তে; capability স্পষ্ট; parity test |
| 5. Service, Boot, Cron, SSH, ADB, local hosting | `BLOCKED` | কিছু slice ও PR #397-এর unmerged কাজের বিবরণ আছে | CI/security gate পেরিয়ে review; বাস্তব Termux companion/scheduler/SSH/ADB evidence; local/public hosting পার্থক্য |
| 6. Backup, recovery ও security | `IN_PROGRESS` | PR-informed backup inventory/create এই branch-এ এসেছে; restore এখন strict allowlist, dirfd/O_NOFOLLOW, recomputed hash, atomic write, absent/existing target journal ও interrupted-restore recovery-সহ Python helper ব্যবহার করে; ৮ adversarial test pass | স্বাধীন security review; CI ও package install validation; বাস্তব device test; Android/Python compatibility ও recovery failure পরীক্ষা |
| 7. GUI/theme/UX | `IN_PROGRESS` | Native GTK Manager merged; test hook আছে | device-এ Green/Crimson ও responsive layout গ্রহণ; common API client প্রমাণ |
| 8. TernuxX consolidation ও PR | `BLOCKED` | #397 খোলা ও blocked; #393 খোলা, checks সফল; #398 খোলা docs-only | source/dependency/test/provenance/overlap review; মালিকের স্পষ্ট অনুমতি ছাড়া TernuxX archive নয় |
| 9. পূর্ণ regression ও device verification | `NOT_STARTED` | CI ও device evidence baseline-এ আলাদা করা হয়েছে | automated cross-interface/security/regression suite এবং মালিক-পরিচালিত Termux/Android evidence |
| 10. Stable release qualification | `NOT_STARTED` | ঐতিহাসিক v3.0.0 pre-release অক্ষত; tag-এ asset নেই | বর্তমান gate, recovery artifact, docs, CI ও বাধ্যতামূলক device check pass |

## পরবর্তী সুনির্দিষ্ট handoff

**TASK-MGR-002 — Hardened backup restore স্বাধীনভাবে review ও qualify করা।**

1. PR #397 head `7456962cea695b49660bcce2f95443300be93f45` এখনও খোলা ও blocked; Validate-এর `Run focused regressions` fail। এই environment থেকে Actions log archive আনা যায়নি (results receiver EOF)।
2. PR-এর path traversal `TERNUX_STATE_DIR`-এর বাইরে write ঘটায়—এটি reproduce করে [PR review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230)-এ জানানো হয়েছে।
3. এই branch-এ PR-informed read-only ADB ও backup inventory/create slice এসেছে; restore এখন `lib/manager/backup_restore.py`: strict allowlist, no-follow dirfd traversal, manifest/payload SHA-256 পুনর্গণনা, lock, atomic write, existing/absent target journal, rollback এবং rollback failure-এ journal retention; নতুন restore-এর আগে pending journal recovery।
4. বর্তমান branch-এর পরীক্ষা: full `tests/focused.sh` ২৫২/২৫৩ (একমাত্র failure devilspie2 window-fit fallback; sandbox-এ Lua runtime নেই); `tests/backup_restore_security.py` ৯/৯; `bash tests/manager_api.sh` ২৬/২৬; package manager dispatch pass; `tests/manager_service.py` ৭/৭; protocol ১৭/১৭; supervisor ৪/৪; `tests/document_scope.py` ২২৫ tracked path-এ pass; workflow pin policy pass; Python compile, Bash syntax, packaging manifest contract ও `git diff --check` pass। CI এখনো হয়নি; physical-device evidence নেই। অবস্থা `IMPLEMENTED`, `VALIDATED` নয়।
5. Commit `afb42c3cb42705dcaa5c7a628e23086ce9ae9f97` `arena/f78bbfda-ternux` branch-এ push হয়েছে। #397-এ unresolved manager work-এর সঙ্গে overlap থাকায় এখনো PR খোলা হয়নি; এই slice-এর GitHub CI-ও তাই শুরু হয়নি।
6. পরবর্তী কাজ: Android/Termux Python compatibility ও race/error path independent review; package staging/install test; প্রয়োজনীয় fault-injection; PR maintainer-এর সঙ্গে overlap পরিকল্পনা স্থির করে CI চালানো। মালিকের safe test state দিয়ে বাস্তব device backup/restore যাচাই। SKB policy/KR-2026-12-10-001 অপ্রাপ্য (403); knowledge return claim নয়।

**যাচাই command:** `python3 tests/docs_check.py`; `python3 tests/manager_protocol.py`; `python3 tests/manager_service.py`; `python3 tests/manager_supervisor.py`; runtime assumptions যাচাই করে `bash tests/manager_api.sh` চালান এবং সুনির্দিষ্ট ফল লিখুন। এগুলোকে physical-device validation বলা যাবে না।

## এই সেশনের সম্পন্ন কাজ

- English ও বাংলা initial engineering baseline, architecture decision এবং একক tracker যোগ; v3.0.0 pre-release যাচাই।
- PR #397-এর restore traversal, integrity ও rollback ত্রুটি temporary checkout-এ reproduce করে [review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230)-এ জানানো হয়েছে।
- এই branch-এ ADB diagnostic ও backup inventory/create আনা; `lib/manager/backup_restore.py`-তে strict allowlist, no-follow dirfd, hash recompute, atomic write, rollback ও pending-journal recovery যোগ।
- পরীক্ষা: security suite ৮/৮; `tests/manager_api.sh` ২৬/২৬; package manager dispatch pass; Python compile, Bash syntax, packaging contract, `git diff --check` pass। আগের protocol/service/supervisor পরীক্ষা ১৭/১৭, ৭/৭ ও ৪/৪ pass। Docs site check-এ `dist/` অনুপস্থিত; dependency download হয়নি। সব ফল host-side; device test নয়।
- SKB repository read-only access 403; canonical policy অপ্রাপ্য। কোনো PR merge, release বা SKB knowledge return হয়নি।

## ভবিষ্যৎ প্রতিটি slice-এর update

Phase/task, পরিবর্তিত file, maturity আগে/পরে, test command ও raw ফল, device evidence (না থাকলে স্পষ্ট অনুপস্থিতি), docs/mirror/link update, commit SHA, PR reference, blocker এবং পরবর্তী সুনির্দিষ্ট কাজ লিখুন। Generated `.repo` state হাতে সম্পাদনা করবেন না।
