# Management স্থাপত্যের সিদ্ধান্ত

**সিদ্ধান্ত:** বিদ্যমান Ternux manager boundary-কে ধাপে ধাপে ভিত্তি হিসেবে রেখে versioned local API ও এক authoritative operation registry তৈরি হবে। পুরো Python rewrite নয়; interface-এ business logic নকল নয়।

[English original](../../../docs/manager/ARCHITECTURE-DECISION.md) · [প্রাথমিক inventory](ENGINEERING-BASELINE.md) · [অগ্রগতি](PHASE-TRACKER.md)

## প্রেক্ষাপট

Baseline commit `b4f2fd0`-এ `lib/manager.sh`-এ guest/display/status পরিচালনা ও প্রতিষ্ঠিত CLI compatibility আছে। `lib/managerd.py` সীমাবদ্ধ local Unix socket transport; অল্প read-only operation-এর জন্য CLI চালায়। `lib/control_center.py` ও `lib/ternux-gui.py` নিজস্ব presentation adapter, যাদের কার্যকারিতা ও নিরাপত্তা/পরীক্ষায় বিনিয়োগ রয়েছে। সব interface পূর্ণ common API ব্যবহার করে—এমন প্রমাণ এখনো নেই।

Python Unix-domain-socket service Termux-এর local control plane-এর উপযোগী প্রার্থী; কিন্তু এটিকে দ্বিতীয় operation implementation বানালে duplication বাড়বে। প্রতিটি operation নিরাপদে স্থানান্তরের আগে বর্তমান Shell contract ও compatibility path বজায় থাকবে।

## সিদ্ধান্ত ও contract-এর দিকনির্দেশ

1. **এক operation model:** প্রতিটি operation-এর স্থিতিশীল namespaced ID, typed argument, capability requirement, mutation/destructive classification, authorization policy, bounded execution, structured result/error এবং audit event থাকবে। Registry-ই authoritative; UI semantics পুনরায় লিখবে না।
2. **এক transport:** versioned JSON over permission-restricted Unix socket প্রধান local IPC প্রার্থী। অজানা field/operation, duplicate JSON key, অতিরিক্ত/অসীম request, অসমর্থিত schema ও অনির্ভরযোগ্য peer UID প্রত্যাখ্যান করতে হবে। Health/version/capability discovery arbitrary shell চালানো ছাড়াই পাওয়া উচিত।
3. **এক executor:** `managerd.py` registered operation dispatch করবে, কেবল subprocess passthrough নয়। Migration চলাকালে সরু adapter দিয়ে পুরোনো CLI function ব্যবহার করা যেতে পারে। নতুন operation একবার বাস্তবায়ন করে `tx`, TUI, GTK ও Web-এ প্রকাশ হবে।
4. **Compatibility:** `ternux`, `tx`, `tx gui`, `tx control` ও বিদ্যমান manager command বজায় থাকবে। Background service না থাকলেও standalone command চলবে; ভিন্ন আচরণ নীরবে না দেখিয়ে capability/availability স্পষ্ট হবে।
5. **Jobs:** দীর্ঘ operation job ID ও state (`queued`, `running`, `succeeded`, `failed`, `cancelled`) দেবে; log bounded, নিরাপদ cancellation, process ownership এবং restart/recovery semantics থাকবে। rollback না থাকলে cancellation-কে rollback বলা যাবে না।
6. **অনুমোদন ও confirmation:** socket permission ও caller identity দরকারি, কিন্তু যথেষ্ট নয়। Mutating/destructive কাজে operation-ভিত্তিক authorization, validated parameter, ঝুঁকি অনুযায়ী preview/confirmation এবং secret-বিহীন নিরাপদ audit দরকার।
7. **Interface:** CLI scriptable; TUI ভবিষ্যৎ client; GTK ও Web API adapter। Web boundary-তে loopback, same-origin, CSRF, bearer session এবং one-use action confirmation বজায় থাকবে।
8. **Lifecycle:** startup/shutdown, single-instance lock, stale socket, graceful termination ও Termux:Boot স্পষ্ট capability হবে। ব্যবহারকারী চালু না করলে service সবসময় চালু করা হবে না; Android lifecycle নথিবদ্ধ হবে।

## ফলাফল

- Android ছাড়াও fixture দিয়ে API boundary পরীক্ষা সম্ভব; owner-operated device validation না হওয়া পর্যন্ত device-specific capability `EXPERIMENTAL` থাকবে।
- Migration চলাকালে `manager.sh` compatibility ও operation boundary হিসেবে থাকবে। সব supported script-এর parity এবং regression test না হওয়া পর্যন্ত সরানো যাবে না।
- `control_center.py` ও GTK স্বাধীন management engine হবে না। Welcome Center onboarding ও health guidance-এ সীমিত থাকবে।
- Shell operation-এ interpolated command নয়, structured argument দরকার। Python subprocess-এ argument array, strict executable path ও bounded execution আবশ্যক।
- সব supported interface management action-এ common contract না ব্যবহার করা পর্যন্ত স্থাপত্য সম্পন্ন নয়; অনুপलब্ধ capability স্পষ্টভাবে দেখাতে হবে।

## প্রত্যাখ্যাত বিকল্প

- **এক বিশাল Manager source file:** coupling, review risk ও interface branching বাড়ায়।
- **সব Shell operation তাৎক্ষণিক Python-এ rewrite:** প্রমাণ ছাড়া migration ঝুঁকি এবং compatibility ভাঙার আশঙ্কা।
- **প্রতিটি UI সরাসরি Shell ডাকে:** dispatch, authorization, error ও job semantics নকল হয়।
- **daemon-কে চিরকাল read-only রাখা:** service job/mutation পরিচালনা করতে পারবে না; unified objective পূরণ হবে না।

## গ্রহণযোগ্যতার শর্ত

- Contract schema/version ও compatibility নথিবদ্ধ এবং পরীক্ষিত।
- এক authoritative operation/capability registry সব interface ব্যবহার করে।
- Shared test-এ CLI, TUI, GTK, Web-এ operation ID, capability state ও error parity প্রমাণিত।
- কোনো interface operation business logic নকল করে না।
- Security test socket ownership/permission, peer identity, malformed request, authorization, concurrency, cancellation ও তথ্য ফাঁস রোধ যাচাই করে।
- Android lifecycle ও companion integration-এর আলাদা physical-device evidence থাকে।

## পুনর্বিবেচনার শর্ত

Android/Termux আচরণে Unix socket অবিশ্বস্ত প্রমাণিত হলে, API version CLI-র সঙ্গে incompatible হলে, বা পরিমাপযোগ্য maintenance cost অন্য transport ন্যায্য করলে পুনর্বিবেচনা হবে। Shell ownership operation ধরে পর্যালোচনা হবে, blanket rewrite নয়।
