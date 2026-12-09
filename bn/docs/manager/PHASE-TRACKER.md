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
| 6. Backup, recovery ও security | `BLOCKED` | PR #397-এ unmerged backup/restore প্রস্তাব | adversarial traversal/symlink/digest/rollback/interruption test; rollback error গোপন নয়; CI pass |
| 7. GUI/theme/UX | `IN_PROGRESS` | Native GTK Manager merged; test hook আছে | device-এ Green/Crimson ও responsive layout গ্রহণ; common API client প্রমাণ |
| 8. TernuxX consolidation ও PR | `BLOCKED` | #397 খোলা ও blocked; #393 খোলা, checks সফল; #398 খোলা docs-only | source/dependency/test/provenance/overlap review; মালিকের স্পষ্ট অনুমতি ছাড়া TernuxX archive নয় |
| 9. পূর্ণ regression ও device verification | `NOT_STARTED` | CI ও device evidence baseline-এ আলাদা করা হয়েছে | automated cross-interface/security/regression suite এবং মালিক-পরিচালিত Termux/Android evidence |
| 10. Stable release qualification | `NOT_STARTED` | ঐতিহাসিক v3.0.0 pre-release অক্ষত; tag-এ asset নেই | বর্তমান gate, recovery artifact, docs, CI ও বাধ্যতামূলক device check pass |

## পরবর্তী সুনির্দিষ্ট handoff

**TASK-MGR-001 — Baseline সম্পূর্ণ করা ও backup restore blocker যাচাই।**

1. PR #397 head `7456962cea695b49660bcce2f95443300be93f45` পুনরায় যাচাই করা হয়েছে। বর্তমান Validate run-এর `Run focused regressions` ধাপ ব্যর্থ; GitHub run log archive আনা যায়নি (results receiver EOF)।
2. Branch বা shared history না বদলে PR-এর ওই head-এ backup/restore source audit ও temporary archive-এ পরীক্ষা করা হয়েছে।
3. Manifest path traversal পুনরুৎপাদন করে `TERNUX_STATE_DIR`-এর বাইরে file লেখা হয়েছে। Stored digest বিশ্বাস, rollback error উপেক্ষা, rollback journal নিঃশর্ত মুছে ফেলা ও নতুন তৈরি file rollback-এ না থাকার ত্রুটিও চিহ্নিত। Feature `BLOCKED`; সংশোধন ও adversarial test pass না হওয়া পর্যন্ত #397 integrate নয়।
4. Extracted PR-এর `tests/focused.sh`: ২৫০/২৫৩ pass, ৩ fail; sandbox-এ host facility অনুপস্থিত/permission সীমা এবং SSH lifecycle failure দেখা গেছে। বিচ্ছিন্ন `tests/manager_api.sh`: ২৮/২৯ pass; SSH start/stop test ব্যর্থ। Log না পাওয়ায় GitHub CI ব্যর্থতার সুনির্দিষ্ট কারণ স্থির হয়নি।
5. SKB policy ও KR-2026-12-10-001 এখনো অপ্রাপ্য: `soobujmiah/skb`-এর read-only GitHub access 403 দিয়েছে। Governance compliance বা knowledge return দাবি নয়। পুনরুৎপাদনযোগ্য P0 PR #397-এ [review comment #issuecomment-7565458230](https://github.com/soobujmiah/ternux/pull/397#issuecomment-7565458230)-এ জানানো হয়েছে। পরবর্তী কাজ: dedicated test-সহ নিরাপদ fix প্রস্তুত করা; ত্রুটি ও required CI failure ঠিক না হওয়া পর্যন্ত #397 merge নয়।

**যাচাই command:** `python3 tests/docs_check.py`; `python3 tests/manager_protocol.py`; `python3 tests/manager_service.py`; `python3 tests/manager_supervisor.py`; runtime assumptions যাচাই করে `bash tests/manager_api.sh` চালান এবং সুনির্দিষ্ট ফল লিখুন। এগুলোকে physical-device validation বলা যাবে না।

## এই সেশনের সম্পন্ন কাজ

- Branch ও baseline commit যাচাই; শুরুতে স্থানীয় পরিবর্তন ছিল না।
- Open PR ও check পুনরায় দেখা: #397-এ Validate ব্যর্থ; #393-এর check সফল; #398 খোলা।
- v3.0.0 pre-release ও tag dereference `db094f09649e8f8ecea35069335f66b9f32c942a` যাচাই; asset নেই।
- English engineering inventory, architecture decision, একক tracker এবং Bengali mirror যোগ।
- পরীক্ষা: `bash tests/manager_api.sh` ১৭/১৭ pass; `python3 tests/manager_protocol.py` ১৭/১৭ pass; `python3 tests/manager_service.py` ৭/৭ pass; `python3 tests/manager_supervisor.py` ৪/৪ pass। `python3 tests/docs_check.py` চালানো হয়েছিল, কিন্তু generated `dist/` না থাকায় ব্যর্থ (Astro build output অনুপস্থিত); `node_modules` নেই, তাই dependency download বা site build করা হয়নি। এগুলো host-side automated ফল, physical-device evidence নয়।
- PR #397-এর backup restore exploit temporary extracted checkout-এ পুনরুৎপাদন করা হয়েছে: traversal manifest configured state root-এর বাইরে লিখেছে। SKB repository-তে `git ls-remote` 403 দিয়েছে; canonical policy/review record পাওয়া যায়নি।
- বর্তমান checkout-এ `tests/manager_protocol.py` ১৭/১৭, `tests/manager_service.py` ৭/৭ এবং `tests/manager_supervisor.py` ৪/৪ পুনরায় pass। সম্পাদনার পর `git diff --check` pass।
- কোনো application implementation, device operation, PR merge/close, release বা SKB knowledge return করা হয়নি।

## ভবিষ্যৎ প্রতিটি slice-এর update

Phase/task, পরিবর্তিত file, maturity আগে/পরে, test command ও raw ফল, device evidence (না থাকলে স্পষ্ট অনুপস্থিতি), docs/mirror/link update, commit SHA, PR reference, blocker এবং পরবর্তী সুনির্দিষ্ট কাজ লিখুন। Generated `.repo` state হাতে সম্পাদনা করবেন না।
