---
title: "Native Termux research archive (from ternuxx)"
description: "Dated device-level Vulkan/GPU research findings folded forward from the retired soobujmiah/ternuxx project."
lang: "bn"
alt_url: "/docs/NATIVE-TERMUX-RESEARCH-ARCHIVE.html"
---

## Native Termux research archive (from ternuxx)

এই ফাইলটি `soobujmiah/ternuxx` ("Native Termux desktop — no PRoot required")
থেকে device-level research finding সংরক্ষণ করে — এটি একটি আলাদা, স্বাধীন প্রজেক্ট,
যা owner 2026-12-09-এ retire করেছেন, এর ternux-relevant finding গুলো এখানে
fold করার পর। Ternuxx-এর নিজের architecture, product vision, phase tracking,
ও process/CI docs এখানে reproduce করা হয়নি — সেগুলো ternuxx-এর product বর্ণনা
করে, ternux-এর নয়। নিচে যা আছে তা empirical device evidence, একই class-এর
hardware-এ (Redmi Turbo 4 Pro, Adreno 825 / SM8735, Android 16) সংগ্রহ করা যা
ternux-এর নিজের docs-এ আগে ছিল না। এটিকে একটি sibling project-এর dated research
snapshot হিসেবে দেখুন, ternux দ্বারা independently re-verified না।

## এই hardware-এ Native (non-PRoot) Vulkan reject হয়

Ternuxx-এর read-only native Termux `vulkaninfo --summary` (কোনো PRoot guest-এর
ভেতরে না) Adreno 825 / SM8735-এ `mesa-vulkan-icd-freedreno` 26.2.4-এর সাথে fail
করেছে:

```text
TU: error: .../tu_device.cc:1686: device (chip_id = 44030000, gpu_id = 6830)
is unsupported (VK_ERROR_INCOMPATIBLE_DRIVER)
```

পরের একটি live OpenGL follow-up নিশ্চিত করেছে যে native Termux:X11 desktop
নিজেই `llvmpipe (LLVM 21.1.8, 128 bits)`, `Accelerated: no` দিয়ে render করে —
মানে software-only। এটি ternux-এর নিজের `docs/GRAPHICS-PERSISTENCE.md`-এর
observation-এর সাথে মেলে যে Termux host Vulkan probe একই ভাবে fail করে, যখন
Debian PRoot guest Turnip-এর মাধ্যমে Adreno 825 enumerate করে। দুটি independent
project একই device class-এ একই result-এ পৌঁছেছে: **native Termux Vulkan এই
hardware-এ usable না; PRoot Zink/Turnip guest route-ই কাজ করে।** এটি ternux-এর
বিদ্যমান architecture choice-কে reinforce করে, কোনো পরিবর্তনের পরামর্শ দেয় না।

## Nested Xephyr (`:2`)-এ DRI3 নেই — GLX fail করে, Vulkan তখনও কাজ করে

Nested PRoot GUI session-এ (Xephyr display `:2`) বারবার ternuxx device check-এ
একটি consistent split পাওয়া গেছে: Vulkan draw call ও audio endpoint pass করে,
কিন্তু GLX initialization fail করে `couldn't find RGB GLX visual or fbconfig`
দিয়ে, কারণ nested Xephyr server-এর কোনো DRI3 নেই। সেই একই guest-এর **standalone**
(`:0`) বা **Native-handoff** (`:1`) display, বিপরীতে, পূর্ণ Zink/Turnip GLX draw
pass করে। এটি Debian ও Ubuntu guest এবং একাধিক XFCE session-এ reproduce করা
হয়েছে। Ternux যদি nested/Xephyr display mode অফার করে বা extend করে, GLX-নির্ভর
app সেখানে fail করবে বলে আশা করুন — এটি একটি Xephyr limitation, guest Mesa/driver
problem না, এবং rendering environment variable পরিবর্তন করে এটি ঠিক হয় না।

## এই device class-এ NPU (Hexagon HTP) thermal launch gate

Ternuxx তার experimental SM8735 HTP backend-এর জন্য (ternux-এর নিজের HTP/HVX
correctness কাজ থেকে আলাদা, `ACCELERATOR-RELEASE-PLAN.md`-তে) একটি empirical
pre-launch thermal gate instrument করেছে: inference শুরুর আগে CPU 40°C-এর নিচে
এবং HTP 40°C-এর নিচে থাকতে হবে (Vulkan: 45°C; আরেকটি pass-এ আলাদা GPU/HTP launch
ceiling 50°C/40°C)। এই device-এ, 2026-10-30 পর্যন্ত বারবার preflight sample
প্রায় সবসময় এই gate fail করেছে — observed CPU/HTP reading rest অবস্থায়ই সাধারণত
41–54°C range-এ ছিল, এবং passive cooling 52.8°C থেকে শুধু 41.2°C-এ পৌঁছাতে 79
মিনিট লেগেছে। Ternux যদি একই hardware-এ আরও HTP/accelerator thermal কাজ করে,
তাহলে এটি useful corroborating evidence: device এত গরম চলবে বলে আশা করুন যে একটি
conservative thermal gate casual-use-time-এর বেশিরভাগ launch attempt-ই reject
করবে, শুধু sustained-load-এর না।

## Android thermal status একটি Termux process থেকে reachable না

একটি direct check-এ Native Termux থেকে কোনো usable Android thermal-status bridge
পাওয়া যায়নি: `termux-thermal-status` ও `dumpsys` অনুপলব্ধ ছিল, এবং NDK-এর
`AThermal_*` call Termux app-এর linker namespace থেকে প্রয়োজনীয় system library
(`libandroid.so`, `libbinder_ndk.so`) link/dlopen করতে পারেনি। `termux-battery-status`
শুধু battery data দেখায়, thermal headroom না। ভবিষ্যতে ternux-এর কোনো thermal
automation-এর জন্য একটি আলাদা Android-side bridge (companion app বা সমতুল্য)
লাগবে — এই Android version-এ plain Termux API-এর মাধ্যমে এটি উপলব্ধ না, PRoot বা
native context যেটাই হোক।

## Native Blender (PRoot ছাড়া) — KGSL render artifact, production-ready না

Ternuxx native Termux-এ (PRoot ছাড়া) directly Blender 4.5 চালিয়েছে experimental
`kgsl-freedreno` driver path-এর বিরুদ্ধে, ternux-এর নিজের PRoot Zink/Turnip
Blender route (`docs/BLENDER-MCP.md`)-এর সাথে তুলনার জন্য। একটি single-frame
EEVEE Next render যথেষ্ট সফল হয়ে `Vendor: freedreno`, `Renderer: Adreno (TM) 825`
identify করেছে, কিন্তু output-এ severe repeated black/colored tile artifact ও
missing scene element ছিল — পূর্ণ animation render-এর জন্য usable না। এটি শুধু
native path-এর জন্য একটি negative result; ternux-এর PRoot-based Blender route-এর
উপর এর কোনো প্রভাব নেই, এবং এখানে শুধু এই কারণে রেকর্ড করা হয়েছে যাতে native
alternative ভবিষ্যতে না জেনে আবার শুরু থেকে explore করা না হয়, যেহেতু এটি আগেই
try করে reject করা হয়েছে।

## Wine/Hangover — শুধু research, কোথাও implement করা হয়নি

Ternuxx বা ternux কেউই Wine/Hangover implement করে না। Ternuxx-এর research
(আগে ternux-এর docs-এ ছিল না) Termux:X11-repo candidate `hangover`,
`hangover-wine`, `hangover-libarm64ecfex`, `hangover-libwow64fex`,
`hangover-wowbox64` version 11.16-এ পেয়েছে (TUR-এ পুরনো 10.0-1), check-এর সময়
সবই uninstalled। Hangover upstream তার DXVK (x86/x86-64 Windows app) path-এর
জন্য Vulkan 1.3+ দাবি করে। যেহেতু এই device-এ native Vulkan reject হয় (উপরে
দেখুন), native DXVK unverified/unavailable; PRoot Zink/Turnip route Wine-এর
জন্য একটি আলাদা, untested প্রশ্ন (Ternuxx PRoot guest-এর ভেতরে Wine test করেনি)।
Official Termux package issue এই package-এর version-specific x86/x86-64 launch
ও update failure রিপোর্ট করেছে — এগুলো risk signal, প্রমাণ না যে current
candidate ভাঙা। ternux যদি কখনো Wine support বিবেচনা করে, শূন্য থেকে package
availability re-research করার বদলে এখান থেকে শুরু করুন।

## NPU/NNAPI runtime research lead (background, নতুন capability না)

নিশ্চিত করে যে Android NNAPI Android 15-এ deprecated হয়েছে এবং এটি নতুন
foundation হওয়া উচিত না। ternux-এর ইতিমধ্যে implement ও test করা llama.cpp
Hexagon/HVX path-এর বাইরে দুটি runtime candidate document করে: Google-এর LiteRT
Qualcomm NPU delegate (নিজেই NNAPI-backed, তাই একই deprecation caveat) এবং
Qualcomm-এর নিজের QAIRT/QNN AI Engine Direct runtime। কোনোটিই একটি Termux shell
বা PRoot guest থেকে callable দেখানো যায়নি — এগুলো unverified lead, working path
না। Snapdragon device-এ Hexagon/HTP session-এর জন্য দুটি upstream llama.cpp
issue risk signal হিসেবে flag করা হয়েছে: [#27677](https://github.com/ggml-org/llama.cpp/issues/27677)
(একটি নির্দিষ্ট Termux `LD_LIBRARY_PATH`-এ session failure) এবং
[#25876](https://github.com/ggml-org/llama.cpp/issues/25876) (একটি আলাদা
device-এ HTP operation correctness bug)। Ternux-এর নিজের HTP কাজ ইতিমধ্যে আরও
এগিয়ে গেছে (HVX/HMX/flash-attention empirical result), তাই এগুলো শুধু external
risk pointer হিসেবে useful, কোনো capability upgrade না।

---
*2026-12-09-এ `soobujmiah/ternuxx` থেকে retirement-এর আগে archive করা। Source:
ternuxx `docs/PROOT-GPU.md`, `RESEARCH.md`, `WINE-NATIVE.md`,
`BLENDER-NATIVE-ANIMATION-PIPELINE.md`, `CURRENT_STATE.md`, ও
`PHASE-STATUS.md` (P12 evidence)।*
