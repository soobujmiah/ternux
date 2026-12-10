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

1. PR #397 এখনও খোলা ও blocked; head `7456962cea695b49660bcce2f95443300be93f45`। আগের Validate ব্যর্থ হয়েছিল, run log পাওয়া যায়নি। কাজটি PR #399-এ `arena/f78bbfda-ternux` branch-এ চলছে।
2. PR #397-এর path traversal `TERNUX_STATE_DIR`-এর বাইরে write ঘটায়—এটি reproduce করে [PR review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230)-এ জানানো হয়েছে।
3. PR #399-এ read-only ADB ও backup inventory/create আছে। Restore helper `lib/manager/backup_restore.py` strict allowlist, no-follow dirfd traversal, manifest/payload SHA-256 পুনর্গণনা, exclusive state lock, atomic write, existing/absent target journal, rollback এবং rollback ব্যর্থ হলে journal রাখে। Review-এ ধরা পড়ে, crash-এর পর journal থাকলেও সাধারণ guest start চলতে পারত। Commit `6735a476885a1f93689a1483bfaecaa005132cc9`-এ `tx manager backup recover`, guest start-এর আগে automatic recovery এবং lifecycle active থাকলে profile ফেরানোয় বাধা যোগ হয়। Focused regression-এ চারটি compatibility failure ধরা পড়ার পর `d2415b7cb2c17e20cd2d6e0eae38b1fb75520430`-এ সাধারণ start-এ manager/desktop function পুনরায় load বন্ধ করা হয়েছে। এখন local security test ১১/১১, manager API ২৮/২৮, full focused suite ২৫২/২৫৩ (শুধু Lua না থাকায় পরিচিত devilspie2 test ব্যর্থ), syntax, source snapshot, docs inventory ও documented installer check pass।
4. আগের `0f02198` head-এ CI Validate pass—focused regression, restore security, socket/supervisor, documentation ও পুরো PR whitespace gate-সহ; clean-v2 browser qualification, unsigned Termux APT artifact build/inspection, repository contract ও knowledge-sync test-ও pass। `6735a47`-এর CI-তে source freshness fail, কারণ installer/core pin পুরোনো snapshot-এ ছিল। `04d9477f3810f15bfa5d66950ab0c247dcb76edd` verified `d2415b7` source archive-এ pin আপডেট করে; documented installer link `04d9477`-এ আপডেট হচ্ছে। Recovery change ও সর্বশেষ pin/docs এখনও CI-তে pass করেনি। physical-device evidence নেই; অবস্থা `IMPLEMENTED`, security `VALIDATED` নয়।
5. PR #399 খোলা; PR #397 অমীমাংসিত। কোনো merge বা release হয়নি। পুরোনো head-এর pass-কে সর্বশেষ code-এর প্রমাণ বলা যাবে না।
6. পরবর্তী কাজ: recovery ও চূড়ান্ত source/doc pin-এর CI; Android/Termux Python compatibility ও race/error handling-এর independent security review; artifact build/inspect-এর পরে install test; মালিক-অনুমোদিত physical-device restore qualification। SKB policy/KR-2026-12-10-001 অপ্রাপ্য (read access 403); knowledge return দাবি নয়। blocker না মেটা পর্যন্ত maturity বাড়াবেন না।

**যাচাই command:** `python3 tests/docs_check.py`; `python3 tests/manager_protocol.py`; `python3 tests/manager_service.py`; `python3 tests/manager_supervisor.py`; runtime assumptions যাচাই করে `bash tests/manager_api.sh` চালান এবং সুনির্দিষ্ট ফল লিখুন। এগুলোকে physical-device validation বলা যাবে না।

## এই সেশনের সম্পন্ন কাজ

- English ও বাংলা initial engineering baseline, architecture decision এবং একক tracker যোগ; v3.0.0 pre-release যাচাই।
- PR #397-এর restore traversal, integrity ও rollback ত্রুটি temporary checkout-এ reproduce করে [review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230)-এ জানানো হয়েছে।
- এই branch-এ ADB diagnostic ও backup inventory/create আনা; `lib/manager/backup_restore.py`-তে strict allowlist, no-follow dirfd, hash recompute, atomic write, rollback ও pending-journal recovery যোগ।
- পরীক্ষা: security suite ৮/৮; `tests/manager_api.sh` ২৬/২৬; package manager dispatch pass; Python compile, Bash syntax, packaging contract, `git diff --check` pass। আগের protocol/service/supervisor পরীক্ষা ১৭/১৭, ৭/৭ ও ৪/৪ pass। Docs site check-এ `dist/` অনুপস্থিত; dependency download হয়নি। সব ফল host-side; device test নয়।
- SKB repository read-only access 403; canonical policy অপ্রাপ্য। কোনো PR merge, release বা SKB knowledge return হয়নি।

## ভবিষ্যৎ প্রতিটি slice-এর update

Phase/task, পরিবর্তিত file, maturity আগে/পরে, test command ও raw ফল, device evidence (না থাকলে স্পষ্ট অনুপস্থিতি), docs/mirror/link update, commit SHA, PR reference, blocker এবং পরবর্তী সুনির্দিষ্ট কাজ লিখুন। Generated `.repo` state হাতে সম্পাদনা করবেন না।
