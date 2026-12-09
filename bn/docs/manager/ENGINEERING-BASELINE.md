# Ternux Manager প্রকৌশলগত প্রাথমিক অবস্থা

**তারিখ:** ২০২৬-১২-০৯ · **রিপোজিটরি ভিত্তি:** `b4f2fd0cfa654507861503946633bfcea635983f` (`main`)  
**অবস্থা:** প্রাথমিক সোর্স/GitHub পর্যালোচনা; পূর্ণ ডিভাইস-যোগ্যতা যাচাই নয়।

[English original](../../../docs/manager/ENGINEERING-BASELINE.md) · [স্থাপত্য সিদ্ধান্ত](ARCHITECTURE-DECISION.md) · [একক অগ্রগতি ট্র্যাকার](PHASE-TRACKER.md)

## প্রমাণের সীমা

- **সোর্স প্রমাণ:** পর্যালোচিত checkout-এ সংশ্লিষ্ট আচরণের কোড আছে।
- **স্বয়ংক্রিয় পরীক্ষার প্রমাণ:** নির্দিষ্ট পরীক্ষা আচরণ যাচাই করে; এটি Android-এ কাজের প্রমাণ নয়।
- **ডিভাইস প্রমাণ:** মালিক-পরিচালিত বাস্তব ডিভাইসে পরীক্ষার ফল আবশ্যক। এই সেশনে তা সংগ্রহ করা হয়নি।
- **PR প্রমাণ:** unmerged পরিবর্তনের বর্ণনা; এটি বর্তমান checkout-এর অংশ নয়।

Checkoutটি `b4f2fd0`-এ shallow; এর আগের স্থানীয় ইতিহাস নেই। বর্তমান branch `arena/f78bbfda-ternux`। ২০২৬-১২-০৯ তারিখে GitHub-এর অবস্থা নতুন করে যাচাই করা হয়েছে।

## বর্তমান সক্ষমতা ও পরিপক্বতা

| সক্ষমতা | অবস্থান / বাস্তবায়ন | ব্যবহারকারী ইন্টারফেস | সোর্স অবস্থা | স্বয়ংক্রিয় প্রমাণ | ডিভাইস প্রমাণ | প্রধান ঘাটতি / পদক্ষেপ |
|---|---|---|---|---|---|---|
| Management operation | `lib/manager.sh`, `tx manager` কমান্ড; Shell-এ অনেক অপারেশন ও state | CLI; কিছু adapter CLI ব্যবহার করে | বিদ্যমান কমান্ড `IMPLEMENTED`; একীভূত core লক্ষ্য `EXPERIMENTAL` | `tests/manager_api.sh`, `manager_protocol.py`, `manager_service.py`, `manager_supervisor.py` আছে; এই সেশনে চালানো হয়নি | এখানে প্রতিষ্ঠিত নয় | typed contract ও এক registry; duplicate business logic এড়ানো |
| Manager daemon/API | `lib/managerd.py`; সীমাবদ্ধ Unix socket JSON protocol, UUID, peer UID ও socket/lock সুরক্ষা; অল্প read-only operation-এ CLI চালায় এবং capability response-এ শুধু socket-এ dispatch করা যায় এমন operation দেখায় | Unix socket client | সীমিত transport `IMPLEMENTED`; পূর্ণ API `PLANNED` | protocol/service/supervisor পরীক্ষা আছে | প্রতিষ্ঠিত নয় | mutating operation, job model, পূর্ণ lifecycle ও contract অসম্পূর্ণ |
| CLI | `bin/tx`, `bin/ternux`, `lib/manager.sh` | terminal/script | বিদ্যমান কমান্ড `IMPLEMENTED` | manager ও focused পরীক্ষা আছে; পুরো suite এই সেশনে চালানো হয়নি | প্রতিষ্ঠিত নয় | compatibility বজায় রেখে API client করা |
| TUI | নিবেদিত Manager TUI এই checkout-এ শনাক্ত হয়নি | প্রযোজ্য নয় | unified client হিসেবে `NOT_STARTED` | শনাক্ত হয়নি | নেই | API contract-এর পর scope স্থির ও বাস্তবায়ন |
| GTK Manager | `lib/ternux-gui.py`; GUI ও launcher integration আছে | GTK desktop | অ্যাপ `IMPLEMENTED`; shared API ব্যবহার `EXPERIMENTAL` | `tests/gui_cli.sh` ও GUI contract পরীক্ষা আছে | এই সেশনে নেই | action path নিরীক্ষা, management logic core-এ নেওয়া, ডিভাইসে theme/layout যাচাই |
| Control Center / Web UI | `lib/control_center.py`, `lib/control-center/` | স্থানীয় browser | আলাদা adapter `IMPLEMENTED`; shared core ব্যবহার প্রমাণিত নয় | `tests/control_center.py` | এই সেশনে নেই | loopback, origin/CSRF, confirmation ও job নিরাপত্তা বজায় রেখে core-এ dispatch নিশ্চিত করা |
| Welcome Center | `lib/ternux-welcome-gui.py`, `lib/ternux-welcome.sh` | GTK onboarding | onboarding UI `IMPLEMENTED` | পূর্ণ end-to-end পরীক্ষা এই নিরীক্ষায় নিশ্চিত নয় | নেই | onboarding ও health guidance-এ সীমিত রাখা; management-এর কর্তৃত্ব নয় |
| Guest ও display | `lib/manager.sh` এবং distro/state/display module | CLI ও নির্বাচিত GUI/browser পথ | Shell-এ `IMPLEMENTED`; interface parity `EXPERIMENTAL` | manager/display পরীক্ষা আছে | এই সেশনে নেই | সব client-এ API এবং স্পষ্ট capability availability |
| Service ও boot | `managerd.py`, `manager.sh`, Termux:Boot সংক্রান্ত ফাইল/পরীক্ষা | CLI/service script | অংশে `IMPLEMENTED`; পূর্ণ registry `EXPERIMENTAL` | `tests/manager_supervisor.py` ও অনুরূপ পরীক্ষা আছে | Android boot প্রমাণ নেই | companion, boot script, restart/recovery বাস্তব Termux-এ যাচাই |
| ADB ও backup | বর্তমান branch-এ PR-informed read-only ADB diagnostic, allowlisted backup inventory/create এবং hardened restore helper `lib/manager/backup_restore.py` যোগ হয়েছে | CLI direct dispatch; shared daemon/UI mutation integration নেই | এই branch-এ source `IMPLEMENTED`; পূর্ণ lifecycle/device আচরণ `EXPERIMENTAL` | `tests/manager_api.sh` ২৬/২৬; `tests/backup_restore_security.py` ৮/৮; syntax ও packaging manifest check pass | এই সেশনে নেই | স্বাধীন code review, interruption/failure recovery verification, CI ও package পরীক্ষা, বাস্তব device test; PR #397 unmerged |
| Cron ও SSH | এই branch-এ পূর্ণ implementation merge হয়নি; PR #397-এ প্রস্তাব আছে | শুধু proposed CLI/UI integration | baseline-এ `PLANNED`; PR আলাদা | Extracted PR: manager API ২৮/২৯, focused ২৫০/২৫৩; SSH lifecycle-সহ failure; GitHub Validate ব্যর্থ | স্বাধীনভাবে যাচাই নয় | operation review, CI ঠিক করা, বাস্তব scheduler/SSH authentication test |
| Recovery / release | v3.0.0 tag ও release | GitHub | ঐতিহাসিক reference `IMPLEMENTED`; সম্পূর্ণ system backup `NOT_VALIDATED` | tag commit `db094f09649e8f8ecea35069335f66b9f32c942a`-তে resolve; asset নেই | প্রযোজ্য নয় | tag/pre-release অক্ষত; stable-এর আগে স্বতন্ত্র যাচাইযোগ্য backup ও recovery নির্দেশিকা |
| EN/BN documentation | `docs/` এবং বিস্তৃত `bn/docs/` | প্রকল্প নথি | `IMPLEMENTED`; পূর্ণতা/সমতা `EXPERIMENTAL` | `tests/docs_check.py` আছে | প্রযোজ্য নয় | সক্রিয় EN নথি, BN mirror ও একক tracker নিরীক্ষা |

## রিপোজিটরি ও PR অবস্থা

- PR #393 (repo-state synchronization): খোলা, base `main`; সর্বশেষ দেখা GitHub check সফল। Generated state হাতে পরিবর্তন নয়, নির্ধারিত workflow অনুসরণ করতে হবে।
- PR #397 (TernuxX consolidation, ADB/backup/SSH/cron): খোলা, base `main`, merge state **BLOCKED**; সর্বশেষ দেখা Validate check ব্যর্থ। বাকি দেখা check সফল। PR লেখক cron stub-test ও device সীমাবদ্ধতা উল্লেখ করেছেন। এটি baseline-এ অন্তর্ভুক্ত নয়।
- PR #398 (SKB context brief): খোলা, কেবল documentation; baseline-এ অন্তর্ভুক্ত নয়।
- সাম্প্রতিক merged PR #392 (supervision/boot), #394 (GTK Manager), #395 ও #396 (desktop integration)। এগুলো physical-device acceptance-এর বিকল্প নয়।
- `v3.0.0` GitHub pre-release; attached asset নেই। Annotated tag commit `db094f09649e8f8ecea35069335f66b9f32c942a` নির্দেশ করে। এটি অক্ষত থাকবে; stable release এই নথি অনুমোদন করে না।
- Remote-এ বহু পুরোনো/সক্রিয় branch আছে। এই নিরীক্ষায় প্রত্যেকটির সম্পূর্ণ patch review হয়নি; নির্দিষ্ট PR ও সাম্প্রতিক merged কাজ পর্যালোচিত হয়েছে।

## স্থাপত্য পর্যবেক্ষণ

1. বিদ্যমান command surface, সীমিত socket daemon, browser control center এবং GTK GUI আছে; চারটি client পূর্ণ shared API ব্যবহার করে—এমন প্রমাণ নেই।
2. `managerd.py` নির্বাচিত `tx manager ... --json` subprocess চালায়। অতএব operation semantics Shell-এ থাকে, daemon transport ও allowlist দেয়। Compatibility বজায় রেখে এই boundary ধাপে ধাপে রূপান্তর করা উচিত।
3. সর্বনিম্ন ঝুঁকির লক্ষ্য: versioned local Unix-socket API, typed request/response/error এবং capability discovery। CLI compatibility wrapper/fallback থাকবে; এক registry এবং executor অপারেশনের অর্থ নির্ধারণ করবে।
4. Termux-এর per-app UID-তে Unix socket উপযোগী হতে পারে, যদি permission, peer identity, request bounds, lifecycle ও stale-socket recovery যাচাই হয়। এটি নিজে destructive operation অনুমোদনের যথেষ্ট ব্যবস্থা নয়।
5. এই baseline কোনো stable release, destructive migration, branch integration বা TernuxX archive করেনি।

## অগ্রাধিকার ঝুঁকি ও যাচাই ঘাটতি

- **PR #397-এ নিশ্চিত P0; এই branch-এ mitigation লেখা হয়েছে, কিন্তু স্বাধীনভাবে গ্রহণ/যাচাই এখনো বাকি।** PR head `7456962cea695b49660bcce2f95443300be93f45` crafted manifest traversal গ্রহণ করে `TERNUX_STATE_DIR`-এর বাইরে লিখেছিল। Source-এ manifest digest পুনর্গণনা না করা, rollback copy error উপেক্ষা, rollback-এর পর journal মুছে ফেলা এবং partial failure-এ নতুন file cleanup না করার সমস্যাও ছিল। এই branch-এ restore এখন `lib/manager/backup_restore.py` দিয়ে চলে: strict allowlist, dirfd + `O_NOFOLLOW`, manifest ও payload hash পুনর্গণনা, atomic write, existing/absent target journal, rollback error প্রকাশ এবং journal retention। আটটি adversarial test স্থানীয়ভাবে pass। এটি `IMPLEMENTED`, `VALIDATED` নয়—পূর্ণ CI, স্বাধীন review, Android/Python runtime ও physical-device যাচাই এখনো আবশ্যক। PR #397-এর নিজস্ব পরিবর্তন ঠিক না হওয়া পর্যন্ত merge করা যাবে না। GitHub Actions log archive পাওয়া যায়নি (results receiver EOF); metadata ব্যর্থতাকে `Run focused regressions` ধাপে চিহ্নিত করে।
- **P1: একীভূত API।** daemon সংকীর্ণ read-only; সব interface এক operation model ব্যবহার করে—এমন প্রমাণ নেই।
- **P1: device evidence।** Termux:Boot, Termux:X11, বাস্তব scheduler, SSH authentication handshake, ADB pairing/connection, GUI theme/layout এই সেশনে যাচাই হয়নি।
- **PR blocker:** #397-এর সর্বশেষ দেখা Validate workflow ব্যর্থ; integration-এর আগে নির্দিষ্ট job পরীক্ষা ও সংশোধনের পর পুনরায় চালাতে হবে।
- **Repository state:** `.repo/STATUS.md`-এর generated snapshot বর্তমান baseline commit-এর চেয়ে পুরোনো। হাতে সম্পাদনা না করে প্রতিষ্ঠিত deterministic sync workflow ব্যবহার করতে হবে।

## নির্ভরতা ও সীমা

বর্তমান manager boundary মূলত Bash/Python ও Unix socket। GUI-এর জন্য GTK/Termux:X11; browser control স্থানীয়; Android companion-এর জন্য Termux:API/Termux:Boot ও ব্যবহারকারীর অনুমতি লাগতে পারে। এই audit-এ optional companion ইনস্টল আছে বলে ধরা হয়নি। বাস্তব ডিভাইস পাওয়া যায়নি।

## নিরীক্ষার সীমা ও পরবর্তী কাজ

এই checkout-এ SKB নেই এবং কথোপকথনে কোনো app সংযুক্ত নয়। তাই উল্লেখিত SKB policy ও knowledge review record পড়ে স্বাধীনভাবে মেলানো সম্ভব হয়নি। Repository-local handoff নির্দেশনা `SKB_KNOWLEDGE_RETURN.md` ও `SKB_KNOWLEDGE_SYNC.md` আছে; এগুলো canonical SKB policy-র বিকল্প নয়। PR #398-এর context ব্যবহার করলেও বর্তমান অবস্থা ও বিষয়বস্তু আগে যাচাই করতে হবে। SKB knowledge return সম্পন্ন হয়েছে—এ দাবি করা যাবে না।

এটি এই engineering effort-এর প্রাথমিক authoritative baseline; সব source file, remote branch, TernuxX file, কিংবা সক্রিয় EN/BN নথি সম্পূর্ণ পর্যালোচনার দাবি নয়। এই প্রচেষ্টার একমাত্র অগ্রগতি রেজিস্টার হলো phase tracker।

## সূত্র

- [একীভূত স্থাপত্য সিদ্ধান্ত](ARCHITECTURE-DECISION.md)
- [একক phase tracker](PHASE-TRACKER.md)
- [Repository architecture](../../../docs/ARCHITECTURE.md)
- [Control Center architecture](../../../docs/next/architecture/CONTROL-CENTER-ARCHITECTURE.md)
- [Shared manager contract ADR](../../../docs/next/architecture/ADR/0004-shared-manager-contract.md)
- [SKB knowledge return নির্দেশনা](../../../SKB_KNOWLEDGE_RETURN.md)
