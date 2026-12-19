---
title: "Native Android Workstation — স্থাপত্য ও বাস্তবায়ন পরিকল্পনা"
description: "Ternux v3.1.0-এর অন্তর্ভুক্ত মালিক-অনুমোদিত Native Android Workstation উদ্যোগের পরিকল্পনা।"
lang: "bn"
alt_url: "/docs/next/native-android-workstation/PLAN.html"
---

## Native Android Workstation — স্থাপত্য ও বাস্তবায়ন পরিকল্পনা

**অবস্থা: v3.1.0-এর জন্য মালিক-অনুমোদিত scope — ধাপে ধাপে বাস্তবায়ন; এই PR architecture review-এর জন্য Draft। এই নথি নিজে destructive operation-এর অনুমতি নয়।**

**মালিকের scope সংশোধন (২০ ডিসেম্বর ২০২৬):** এই PR-এর Native Android Workstation উদ্যোগটি স্পষ্টভাবে Ternux v3.1.0-এর অন্তর্ভুক্ত। V3 stable release-এর পর শুরু করার আগের শর্তটি বাতিল হয়েছে। বাস্তবায়ন v3.1.0 execution plan অনুসরণ করবে; Unified Typed Management API (MANAGER-013), security model এবং বর্তমান Termux/PRoot পরিবেশ সংরক্ষণ prerequisite। এই সিদ্ধান্ত PR merge, Termux প্রতিস্থাপন, user data migration/delete, heavyweight runtime install বা বিদ্যমান environment পরিবর্তনের স্বয়ংক্রিয় অনুমতি নয়। ছোট reviewable ধাপে কাজ হবে; destructive বা network-exposed operation-এর জন্য স্পষ্ট অনুমোদন লাগবে।

এই নথিতে Native Android Workstation নিয়ে আলোচনা করা সিদ্ধান্ত, architecture, সীমাবদ্ধতা, গবেষণা ও বাস্তবায়নের ধাপ একত্র করা হয়েছে। এটি v3.1.0-এর অনুমোদিত scope ও architecture intent নথিভুক্ত করে; তবে কোনো feature বাস্তবায়িত, qualified বা shipped হয়েছে—তার প্রমাণ নয় এবং বিদ্যমান installation পরিবর্তনের অনুমতিও নয়।

## ১. পণ্যের লক্ষ্য

Ternux ধীরে ধীরে Termux/PRoot-নির্ভর Linux desktop থেকে **Native Android App দ্বারা পরিচালিত Mobile Workstation Platform**-এ উন্নীত হবে। ফোনটি Personal Computer, multi-distro development workstation, local AI ও multimodal inference machine, home server/development host এবং automation platform হিসেবে কাজ করবে। সাধারণ কাজের জন্য Linux command জানা বাধ্যতামূলক হবে না।

Native App হবে মূল entry point ও control plane। Graphical Dashboard হবে default interface। একই অ্যাপে optional কিন্তু পূর্ণাঙ্গ Terminal থাকবে। Dashboard ও Terminal একে অপরের ওপর নির্ভরশীল হবে না। সব status বাস্তব তথ্য ও evidence-এর ভিত্তিতে দেখাতে হবে।

## ২. কাজের ক্রম ও সীমা

1. এই উদ্যোগ v3.1.0-এর অংশ; requirements tracker ও execution plan-এর সঙ্গে এর scope সমন্বয় করতে হবে।
2. Architecture ও scope review না হওয়া পর্যন্ত এই proposal আলাদা Draft PR-এ থাকবে; আগের post-stable gate আর প্রযোজ্য নয়।
3. আগে repository/source audit, ADR, threat model, compatibility matrix ও সীমিত prototype করতে হবে। UI integration-এর আগে shared typed Management API প্রস্তুত করতে হবে।
4. বর্তমান Termux এবং Debian/Ubuntu/Kali/Alpine PRoot environment সংরক্ষণ করতে হবে। reviewed migration plan ও স্পষ্ট অনুমোদন ছাড়া Termux প্রতিস্থাপন, data migration, heavyweight runtime install বা বিদ্যমান environment পরিবর্তন করা যাবে না।
5. Debian, Ubuntu, Kali ও Alpine PRoot এবং data সংরক্ষণ করতে হবে। নীরবে reinstall, overwrite, delete বা migrate নয়। Migration opt-in, reversible ও verified হবে।
6. Termux independence দীর্ঘমেয়াদি লক্ষ্য। Proven replacement ও অনুমোদিত migration না হওয়া পর্যন্ত বর্তমান Termux/PRoot adapter থাকবে।
7. Android/OEM/kernel/PRoot/GPU/NPU/runtime ভেদে support আলাদা করে detect ও qualify করতে হবে।

## ৩. Native App অভিজ্ঞতা

### ৩.১ Graphical Dashboard

প্রধান বিভাগ: Dashboard/Control Center, Workspaces/Distributions, Desktop/Display, Terminal, Software Center, AI Center, Hosting/Services, Automation Lab, System Monitor, Storage/Backup, Network/Remote Access, Security/Permissions, Logs/Diagnostics/Recovery, Settings/Profiles/Extensions।

Visual direction হবে black/dark foundation ও crimson accent। Typography, icon, spacing, contrast ও navigation consistent হবে। Phone, landscape ও external display-এ responsive হতে হবে। Lazy loading, state preservation, reduced motion, scalable text, TalkBack, keyboard navigation ও visible focus লাগবে। Idle polling ও অপ্রয়োজনীয় animation এড়াতে হবে।

Distro চালু, runtime install, model নির্বাচন, website চালু, log দেখা ও job schedule—সব Dashboard থেকে করা যাবে; Terminal বাধ্যতামূলক নয়।

### ৩.২ Integrated Terminal

Terminal হবে Native App-এর optional first-class বিভাগ। এটি Dashboard নয়; Dashboard-কে terminal wrapper-ও করা হবে না।

এতে Native Ternux CLI (ternux ও tx), Debian/Ubuntu/Kali/Alpine shell, একাধিক tab/session, distro selection, persistence/reconnect, TUI, script, SSH/SFTP, environment inspection, logs, copy/paste, scrollback, search, font scaling, shortcuts, external keyboard ও soft-keyboard support থাকবে। Active distro, shell, user ও working directory স্পষ্ট থাকবে। Advanced rendering না চললে plain terminal fallback থাকবে।

Terminal হবে app-hosted emulator, shell/process adapter-এর সঙ্গে যুক্ত। Native graphical management এটি ছাড়াই চলবে। CLI-তে scriptable JSON, stable exit code ও non-interactive mode থাকবে।

### ৩.৩ State ও Job

Not Installed, Installing, Installed, Configured, Stopped, Starting, Running, Stopping, Degraded, Failed, Unsupported, Partially Supported ও Not Yet Tested—প্রয়োজন অনুযায়ী পৃথক state থাকবে।

Install না থাকা component Software Center-এ purpose, source, license, size, dependency, RAM/storage, permission ও compatibility সহ দেখা যাবে। Install সফল না হওয়া পর্যন্ত management action চালু হবে না।

দীর্ঘ কাজের জন্য durable Job ID, phase, progress, log, result ও cancellation status থাকবে। Dashboard, Terminal, API ও Automation একই job দেখবে। Destructive action-এর আগে target, ownership ও rollback দেখাতে হবে।

## ৪. লক্ষ্য স্থাপত্য ও ownership

চারটি স্তর:
1. **Native Android App:** Dashboard, Terminal, Software Center, AI Center, settings ও monitor।
2. **Android Integration Layer:** Storage Access Framework, URI grant, foreground service, boot receiver, notification, audio, camera/microphone, input, display, network, battery ও thermal।
3. **Ternux Platform Core:** versioned API, state/registry, event bus, job queue, authorization, policy, runtime supervisor, workspace adapter, display manager, package adapter, AI manager, scheduler, hosting, security, monitoring, diagnostics, backup ও extension SDK।
4. **Execution adapter:** Native Android workload, transition period-এর Termux host, এবং Debian/Ubuntu/Kali/Alpine Linux workspace।

একটি versioned Ternux Management API Android UI, CLI, Terminal, Linux client, Automation, optional Web UI ও MCP ব্যবহার করবে। UI typed API call করবে; সরাসরি system file পরিবর্তন বা arbitrary shell string গ্রহণ করবে না। Core state, policy, authorization ও job পরিচালনা করবে; adapter platform-specific কাজ করবে।

Dashboard বন্ধ হলেও নির্বাচিত server, AI job বা scheduler চলবে। একটি guest/UI crash অন্য guest/service বন্ধ করবে না। Stable ID ও schema version identity হবে। API local default; remote access explicit authenticated scope-এ।

Kotlin, Rust, C/C++ বা combination—কোনটি হবে তা V3-এর পর research/prototype করে ADR-এ নির্ধারণ করতে হবে। Android lifecycle, process control, JNI/FFI, maintainability, performance, test ও library maturity তুলনা করতে হবে। Kotlin UI/lifecycle ও isolated native core একটি candidate, চূড়ান্ত সিদ্ধান্ত নয়।

## ৫. Hybrid Storage ও Linux Workspace

Storage হবে **Hybrid**:
- বর্তমান Termux/PRoot data ও path সংরক্ষণ।
- নতুন Native component-এর app-managed storage।
- User এক বা একাধিক model, project, media, backup ও artifact folder নির্বাচন করবেন।
- Android Storage Access Framework grant ব্যবহার; Android যে permission দেয় শুধু সেটিই persist।
- প্রতিটি location read/write, offline/removable availability ও বড় model file-এর উপযোগিতা দেখাবে।
- Android URI-কে Linux path ধরে নেওয়া যাবে না; প্রয়োজনে broker বা file handoff।
- Model discovery read-only; import/copy/move explicit, free-space/hash/rollback check সহ।
- Approved migration/export-এ manifest, hash, resume ও restore verification।

Model folder user নির্বাচন করবেন; default সুপারিশ করা যাবে, বাধ্যতামূলক নয়। Multiple model root ও configurable default থাকবে। Model weights, runtime installation ও converted artifact-এর ownership আলাদা। Compatible runtime একই model ব্যবহার করবে; duplicate copy নয়।

Debian, Ubuntu, Kali ও Alpine PRoot first-class workspace থাকবে। প্রতিটির stable ID, distro/profile, rootfs/home ownership, package adapter, mount/grant, shell, desktop, resource policy, lifecycle, log ও backup state থাকবে। Install/update/start/stop/restart/shell/package/storage/health/backup/restore/safe uninstall থাকবে।

PRoot-এ systemd, kernel namespace, cgroup, privileged networking, kernel module, DRM/KMS বা Docker কাজ করবে—এমন অনুমান নয়। প্রতিটি capability Supported/Limited/Unsupported/Not tested হবে।

## ৬. Runtime Supervisor

Supervisor process tree, process identity, startup order, dependency, restart policy, health check, timeout, cancellation, shutdown ও crash recovery পরিচালনা করবে। Android App, Foreground Service, Ternux Core, Linux Runtime, Desktop Session এবং পৃথক server/AI/automation process-এর lifecycle আলাদা।

Stale PID file দেখে Running বলা যাবে না। Process identity ও bounded health check দিয়ে state reconcile করতে হবে। Restart loop এড়াতে হবে; crash cause ও log রাখতে হবে। Desktop বন্ধ করলেই Linux runtime বা background service বন্ধ হবে না।

## ৭. AI ও Multimodal Runtime Platform

AI হবে optional কিন্তু first-class subsystem: **Native AI Runtime and Model Management Platform**। CPU/GPU/NPU ব্যবহার হবে কেবল নির্দিষ্ট runtime/model/device combination সমর্থিত হলে।

### ৭.১ এক Model Registry, সব Interface

User একবার model ও storage location নির্বাচন করবেন। Registry-তে model ID, task, format, architecture, quantization, source, license, digest, file location, size, tokenizer/processor, compatible runtime/backend, constraint, conversion artifact ও evidence থাকবে।

Dashboard, CLI, PRoot, Desktop GUI, Cron, API ও MCP একই registry ও Runtime Manager ব্যবহার করবে। Dashboard থেকে চালু model CLI দিয়ে দেখা/বন্ধ করা যাবে; Cron একই service ব্যবহার করবে; PRoot scoped local API দিয়ে request পাঠাবে। আলাদা interface-এ আলাদা model config থাকবে না।

Discovery read-only। Import, move, convert, delete ও cleanup explicit action। Runtime uninstall করলে model file মুছবে না। Model delete করার আগে dependent job/artifact দেখাতে হবে।

### ৭.২ Model-এর ধরন

Catalog extensible হবে: Text generation/chat/reasoning/translation/classification; embeddings/reranking/retrieval; image generation/editing/inpainting/upscaling/understanding; OCR/document extraction; speech-to-text/transcription/audio classification; text-to-speech/voice/audio generation; music/sound generation; video understanding/frame analysis/summarization/generation; multimodal text/image/audio/video।

এগুলো catalog category ও research target; সব model ফোনে চলবে এমন দাবি নয়। Video/diffusion-এ বেশি RAM, storage, সময় ও thermal headroom লাগতে পারে।

### ৭.৩ Runtime Ecosystem

এক runtime-এ সীমাবদ্ধ নয়। Extensible adapter/catalog থাকবে। গবেষণার উদাহরণ: llama.cpp/GGUF, Ollama, Stable Diffusion-compatible engine, ONNX Runtime ও verified provider, Qualcomm QNN/QAIRT, Android-native AI API যেমন NNAPI, MNN, TFLite/LiteRT, MediaPipe এবং audit-পরবর্তী L.AI component।

প্রতিটি adapter task, model format, quantization, backend, OS/API, ABI, dependency, permission, resource, conversion, lifecycle, cancellation, log, update/rollback ও uninstall ownership ঘোষণা করবে। Runtime optional; base install lean থাকবে।

### ৭.৪ CPU, GPU ও NPU

Detection, initialization, execution, correctness, benchmark ও qualification আলাদা state।
- CPU compatibility baseline।
- GPU-তে Vulkan ও verified Android/Qualcomm path। Adreno/Mesa/Turnip/Zink graphics evidence মানেই AI compute support নয়।
- NPU-তে QNN/QAIRT বা supported backend। Android App NPU access পেলেই PRoot Linux সরাসরি NPU পাবে না।
- Device name নয়, capability probe ও operation test।
- Valid হলে explicit backend selection ও documented auto policy।
- Accelerator fail করলে declared compatible fallback এবং actual backend report।
- Runtime/driver, model digest, input/task, correctness, memory, latency, thermal ও failure log।
- Queue, priority, concurrency, pause/cancel এবং thermal/battery policy।

### ৭.৫ L.AI Audit ও Reuse

মালিক আলাদা L.AI project-এর native GPU, native graphics ও NPU কাজ audit করে উপযুক্ত অংশ reuse-এর অনুমতি দিয়েছেন। এটি audit/reuse authorization; সব experiment stable বা L.AI runtime dependency হবে—এমন নয়।

V3 gate-এর পর সঠিক L.AI repository/source ও branch/commit নিশ্চিত করতে হবে; module, build, native library, Android API, GPU/NPU backend, model format, device target, test, failure, license ও third-party provenance audit করতে হবে। Relevant result physical device-এ reproduce করতে হবে। প্রতিটি item Reusable, Adaptation Required, Research Only, Incompatible, License Unclear বা Unverified হবে। File/module reuse matrix ও ADR তৈরি করতে হবে। Justified component Ternux-owned adapter/module হিসেবে port হবে; attribution ও license মানতে হবে।

Ternux-এর AI/accelerator docs ও experiment-এর সঙ্গে findings reconcile করতে হবে। Build success বা একবার inference sustained correctness নয়।

### ৭.৬ AI Job

Job lifecycle: QUEUED → VALIDATING → PREPARING → LOADING → RUNNING → SUCCEEDED / FAILED / CANCELLED / INTERRUPTED।

প্রতিটি job-এ model/runtime/backend, input/output reference, progress, timestamp, resource, cancellation, error ও log থাকবে। Prompt/media local থাকবে; consent ছাড়া diagnostics-এ export নয়। Local authenticated endpoint থাকবে; public inference default নয়।

## ৮. Desktop, Display ও Graphics

Desktop session Linux runtime ও background service থেকে আলাদা। Open/Resume, Hide Display (session চলবে), Minimize/Floating (সমর্থিত হলে), Suspend, Stop Desktop, Stop Linux Runtime এবং Stop selected service পৃথক action হবে।

Dashboard-এ ফিরলে Desktop/server/AI বন্ধ হবে না। Multiple distro desktop session লক্ষ্য, তবে RAM/GPU/thermal/window সীমা মেনে।

Android Surface-এ nested Wayland compositor, legacy app-এর জন্য XWayland এবং compatibility-র জন্য X11 fallback গবেষণা করতে হবে। Weston, Smithay-based compositor, Mir বা অন্য candidate prototype দিয়ে তুলনা করতে হবে। সাধারণ Android app বা PRoot থেকে direct DRM/KMS ধরে নেওয়া যাবে না। Wayland মানেই GPU acceleration নয়; buffer sharing, actual renderer, input, audio ও frame stability পরীক্ষা করতে হবে।

Fullscreen, status/navigation bar, gesture, DPI/resolution, portrait/landscape, keyboard/mouse/touch, clipboard, soft keyboard, external monitor ও reconnect support লাগবে। Window visible area-এর বাইরে গেলে recover/center করতে হবে।

Floating mode Android/OEM অনুযায়ী পরীক্ষা করতে হবে: freeform/resizable Activity, in-app floating panel বা explicit overlay permission। PiP desktop window manager নয়। সব device-এ floating চলবে—এমন দাবি নয়। Graphics ও AI GPU compute আলাদা capability; resource arbitration লাগবে।

## ৯. Software Center

Software Center হবে multi-source catalog: Native Android/Ternux, Debian/Ubuntu/Kali APT, Alpine APK, PRoot-compatible binary/runtime, Python/Node ecosystem, AI runtime, desktop environment, server software ও extension।

প্রতিটি entry-তে source, version, license, ABI, dependency, install/temporary size, RAM/storage, permission, compatibility, install/update/remove/configure/start/stop, health check, log ও rollback থাকবে।

Flow: preflight → dependency/space/permission review → confirmation → staged download → digest/signature verify → install → post-install probe → activate → report। Failure-এ log ও recovery plan থাকবে। Uninstall-এ exact owned files/data preview। Heavy optional component default install নয়।

## ১০. Hosting ও Network

Device, Android lifecycle, network ও ISP অনুমতি দিলে ফোন personal development/home server হিসেবে কাজ করবে। সম্ভাব্য service: SSH/SFTP, Nginx/Apache/Caddy, static site, reverse proxy, virtual host, domain/TLS, PHP-FPM, MariaDB/PostgreSQL/SQLite, Git deployment ও supported language toolchain। Container adapter কেবল kernel/runtime compatibility প্রমাণিত হলে।

Dashboard workflow: Add Website, Deploy Project, Create Database, Configure TLS, Manage Backups, View Logs, Monitor Traffic। Backend-এ কোনো item unavailable হলে কারণ দেখাতে হবে।

Local-network ও public/remote access আলাদা। Local default। Public exposure-এ explicit consent, DNS/TLS/authentication ও risk summary লাগবে। Carrier NAT, dynamic IP, router/ISP restriction inbound hosting আটকাতে পারে। WireGuard, Tailscale, Cloudflare Tunnel ইত্যাদি security, license, reliability ও Android compatibility দেখে বিবেচনা।

কোনো web server/database/SSH/model endpoint public হবে না default-ভাবে। PRoot মানেই firewall, iptables, privileged port, cgroup বা container networking নয়।

Docker Engine PRoot-এ কাজ করবে ধরে নেওয়া যাবে না। Kernel/cgroup/namespace/storage/network probe করে বিকল্প যাচাই করতে হবে। Remote Docker host adapter হতে পারে, on-device container claim নয়। Podman-ও test ছাড়া supported নয়।

## ১১. Automation, Scheduler ও MCP

Dashboard থেকে স্বাধীন persistent automation service থাকবে: scheduled/cron-like job; নির্দিষ্ট workspace/identity/environment/permission scope-সহ script; webhook/event, retry, timeout, concurrency ও notification; একই AI Manager দিয়ে AI job; website check, Git sync, backup, deployment ও data processing; run history, logs ও failure diagnosis।

Visual Workflow Builder-এ trigger, condition, delay, action, retry, approval ও notification থাকবে। Cron syntax জানা বাধ্যতামূলক নয়। Unauthenticated webhook-এ arbitrary shell command নয়।

Distro crond ও Ternux scheduler তুলনা করতে হবে। Android background limit মানতে হবে। Service/device restart-এর পর job recovery পরীক্ষা করতে হবে।

MCP server/tool/resource registry optional। প্রতিটি server capability, secret, network/filesystem scope ও approval ঘোষণা করবে। MCP privilege bypass নয়।

## ১২. Android Boot ও Background Service

Auto Start চালু করলে reboot-এর পর নির্বাচিত profile/service restore করার supported boot flow হতে পারে। Foreground Service runtime status এবং Open Dashboard/Open Desktop/Stop/Restart action দেখাতে পারে।

Android App, Ternux service, Linux runtime, Desktop ও workload-এর lifecycle আলাদা। UI hide করলে selected service বন্ধ হবে না; Desktop stop করলেও AI/server/automation চলতে পারে।

Android 12+ FGS rule/type, Android 15/16 boot restriction ও job quota, Doze, battery optimization, notification permission, thermal shutdown ও Force Stop behavior গবেষণা করতে হবে। FGS type অপব্যবহার নয়। Persistent notification process kill আটকানোর নিশ্চয়তা নয়। Force Stop-এর পর user app না খোলা পর্যন্ত auto-start বন্ধ থাকতে পারে।

Developer, Home Server, AI Lab, Desktop, Lightweight ও Full Workstation editable Profile থাকবে।

## ১৩. Monitoring, Security, Backup ও Recovery

Monitoring-এ CPU, RAM, storage, battery, thermal, network, process/service, uptime, per-workspace ও AI job resource, GPU/NPU metric—যেখানে reliable API আছে। Unsupported metric স্পষ্টভাবে দেখাতে হবে। Idle sensor polling নয়।

Security:
- Android app sandbox মূল host boundary; PRoot kernel container নয়।
- Least-privilege storage grant ও revocation।
- Authenticated scoped local API।
- Secure storage-এ secrets; log/manifest/shell history-তে নয়।
- SSH key, DB credential, API key, certificate ও model endpoint-এর ownership/rotation।
- Public exposure-এ explicit action ও active indicator।
- Extension/runtime manifest-এ capability, provenance, license, digest ও rollback।
- Destructive action-এ preview; recovery unknown file recursive delete করবে না।
- Diagnostic export-এ prompt, media, token, private path ও credential redact।

Backup-এ workspace, user-selected model/config, database, service config, app settings, component manifest ও restore point থাকবে। Selective/full restore, integrity verification, encryption, device migration ও storage estimate। Restore test ছাড়া backup complete নয়। Runtime uninstall/distro removal-এ model weights default-ভাবে থাকবে।

## ১৪. Capability Matrix ও Evidence

প্রতিটি feature-এর device/runtime-specific record: operation, Android API/OEM, kernel, runtime/ABI/driver/SDK, permission, model/distro compatibility, detection method, initialization/execution/correctness, resource/thermal limit, limitation, test date ও evidence।

Status: DETECTED, AVAILABLE, EXECUTED, CORRECTNESS_VERIFIED, MEASURED, QUALIFIED, LIMITED, UNSUPPORTED, NOT_TESTED। Detection execution নয়; execution correctness নয়; একটি run stability নয়।

প্রাথমিক reference device হতে পারে Redmi Turbo 4 Pro, Android 16, Snapdragon 8s Gen 4, Adreno 825। এটি test target, universal support claim নয়। NPU, Android graphics, audio, floating window ও boot behavior সরাসরি device-এ test করতে হবে।

## ১৫. Reliability ও Quality

শূন্য defect-এর প্রতিশ্রুতি বাস্তবসম্মত নয়। Invariant, fault isolation, reproducible test, recovery ও evidence বাধ্যতামূলক।

মূল invariants:
1. Core service-এর জন্য UI বাধ্যতামূলক নয়।
2. Guest/extension নীরবে host permission বাড়াবে না।
3. Post-install check ছাড়া component Ready নয়।
4. Backend fallback নীরব নয়; actual backend record হবে।
5. নির্বাচিত ownership boundary-এর বাইরে data delete নয়।
6. Long operation-এর durable job ও log থাকবে।
7. Public service default-ভাবে expose নয়।
8. Desktop/display/runtime/service lifecycle আলাদা।
9. User model folder জোর করে relocate নয়।
10. Unsupported feature working বলে দেখানো নয়।
11. Validation-এর আগে last known-good update overwrite নয়।
12. Release claim exact device/runtime/workload evidence-এর বেশি নয়।

Test layers: unit, API/schema contract, fake-adapter integration, fault injection, security, reference ও second-OEM device test, long-duration soak, backup/restore, upgrade/downgrade, accessibility, localization, low-memory ও battery test। প্রতিটি report-এ commit/device/Android/runtime/steps/expected/actual/artifact থাকবে। CI physical-device qualification-এর বিকল্প নয়।

## ১৬. v3.1.0-এর ধাপে ধাপে বাস্তবায়ন

Feasibility ও resource baseline মাপার আগে তারিখ নির্ধারণ নয়।

| Phase | Scope | Exit evidence |
|---|---|---|
| 0. Research & Architecture | Ternux manager, AI/graphics ও L.AI audit; license, Android lifecycle/storage, capability matrix, threat model, ADR, prototype | Owner-approved architecture, alternatives/rejections, reproducible evidence |
| 1. Native Foundation | Android app, navigation, state, versioned API, permission broker, capability registry, jobs/logs/diagnostics | Guest ছাড়াই app; UI/core separation; recovery; secure API; idle budget |
| 2. Runtime & Terminal | Supervisor, terminal emulator, CLI bridge, distro shell adapter, session recovery | Dashboard terminal ছাড়া; Terminal Dashboard ছাড়া; safe shell/session |
| 3. Workspace & Storage | Hybrid grants, multi-root, PRoot discovery/adapter, migration preview, backup | Existing environment অক্ষত; grant/revoke; model root selectable |
| 4. Display & Graphics | Android Surface, Wayland/XWayland, X11 fallback, input/audio, fullscreen/floating/external display | Device frame/input/audio test, window bounds, measured GPU path |
| 5. Software Center | Multi-source package adapter, transactional install/update/remove, distro/profile management | Idempotence, safe rollback, compatibility matrix |
| 6. AI Platform | Model registry, user-selected roots, runtime SDK, CPU/GPU/NPU, multimodal catalog, L.AI reuse | Task correctness, memory/thermal/soak, cancellation, cleanup |
| 7. Hosting & Automation | SSH/web/DB, local/remote hosting, scheduler, visual workflow, MCP | Private default, authenticated access, reboot/recovery, NAT docs |
| 8. Hardening & Release | Security, accessibility, performance, battery/thermal, migration, docs/support | Exact commit gates pass, restore/rollback proven, owner approval |

## ১৭. v3.1.0-এর জন্য প্রয়োজনীয় ADR

Native app/core language ও process; API transport/authentication; Termux migration; Storage URI ও model registry; Terminal/shell ownership; Wayland/Surface/XWayland/X11; GPU compute বনাম graphics; Qualcomm NPU/QNN/QAIRT; runtime adapter ও extension security; scheduler ও Android background execution; hosting/remote access; state migration/backup encryption/recovery; package provenance/signing/update/rollback।

প্রতিটি ADR-এ context, constraint, alternative, chosen/rejected option, security impact, test evidence, migration ও revisit condition থাকবে।

## ১৮. v3.1.0 বাস্তবায়ন নির্দেশনা

Lead agent:
1. বর্তমান AI_ASSISTANT.md, AGENT-INSTRUCTIONS.md, master assignment ও requirements tracker পড়বে।
2. Stable release-এর পর repository state যাচাই করবে।
3. Code-এর আগে manager, Control Center, display, workload, accelerator, QNN/Vulkan, installer ও migration audit করবে।
4. Owner-confirmed L.AI source খুঁজে audit করবে; পরিচয় অনুমান করবে না।
5. Plan-সংশ্লিষ্ট backlog, component ID, ADR, risk, test ও acceptance evidence তৈরি করবে।
6. ছোট reviewable PR করবে; giant PR নয়।
7. Stable source ও user data রক্ষা করবে; scope, release policy বা public exposure নীরবে বদলাবে না।
8. বাস্তব test ছাড়া evidence update করবে না।
9. শুধু source/evidence থেকে সিদ্ধান্ত সম্ভব নয় এমন বিষয়ে owner-এর সিদ্ধান্ত নেবে।
10. Handoff-এ commit, file, test, pending test, risk, next dependency ও recovery দেবে।

## ১৯. মালিকের নিশ্চিত সিদ্ধান্ত

- লক্ষ্য: Native Android-নিয়ন্ত্রিত Mobile Workstation।
- Main UX: Integrated Native Graphical Dashboard।
- Terminal: একই App-এর optional first-class বিভাগ; Native CLI ও distro shell।
- Storage: Hybrid; User-selected একাধিক model folder।
- AI: Extensible multimodal runtime; verified CPU/GPU/NPU।
- Model control: Dashboard, CLI, PRoot, Desktop, Cron, API ও MCP—এক Model Registry/Runtime Manager।
- Existing distro: Debian, Ubuntu, Kali ও Alpine PRoot সংরক্ষণ; gradual opt-in migration।
- Hosting: Local network ও secure remote/public hosting—security/NAT সীমাসহ।
- Display: Fullscreen, hide/continue, supported floating, suspend ও stop আলাদা।
- Background: Dashboard/Desktop থেকে independent নির্বাচিত service, AI ও automation; Android limits মানতে হবে।
- L.AI: Native GPU, graphics ও NPU কাজ audit ও selective reuse অনুমোদিত; verification/license review বাধ্যতামূলক।
- Visual: Black/dark foundation, crimson accents, accessible UI।
- Scope: ২০ ডিসেম্বর ২০২৬-এর স্পষ্ট মালিক-সিদ্ধান্ত অনুযায়ী Native Android Workstation v3.1.0-এর অন্তর্ভুক্ত; MANAGER-013, security review ও preservation gate মেনে ধাপে ধাপে বাস্তবায়ন করতে হবে।

## ২০. Non-goals ও unresolved research

এই নথি root access, unrestricted Android hardware, direct DRM/KMS, full kernel container, systemd, Docker Engine, arbitrary firewall, guaranteed public inbound networking, universal NPU, সব model/backend compatibility, Force Stop/Doze/OEM kill/thermal shutdown-এর পর guaranteed persistence, সব OEM-এ floating window বা zero bug দাবি করে না।

প্রথম research phase-এ Android API/OEM behavior, L.AI provenance, runtime license, GPU/NPU interface, storage, process supervision, display composition, networking ও resource budget প্রমাণসহ যাচাই করতে হবে।
