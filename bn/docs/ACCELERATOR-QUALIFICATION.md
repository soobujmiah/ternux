---
title: ত্বরণ সক্ষমতার যোগ্যতা
description: Local LLM, image generation, GPU ও Hexagon HTP/QNN workload-এর বর্তমান প্রমাণ এবং qualification gate।
lang: bn
alt_url: /docs/ACCELERATOR-QUALIFICATION.html
---

## বর্তমান accelerator scope

Ternux-এ local compute হলো rootless workstation-এর ওপর ঐচ্ছিক workload। কোনো package, API বা local experiment থাকলেই সেটি supported accelerator path হয়ে যায় না। বর্তমান অবস্থা:

| Workload | বর্তমান প্রমাণ | সমর্থনের সীমা |
| --- | --- | --- |
| llama.cpp CPU | ব্যবহারকারীর দেওয়া GGUF weight-সহ managed optional extension | CPU route ব্যবহারযোগ্য; গতি model, quantization, memory ও thermal condition-এর ওপর নির্ভরশীল। |
| llama.cpp Adreno Vulkan | Reference device-এ ৬০০ সেকেন্ডের sustained run-এ গড় ৩৫.১ tokens/s; ২৫/২৫ layer offload | একটি Redmi Turbo 4 Pro / SM8735 / Adreno 825 configuration-এ মাপা; সব device-এর guarantee নয়। |
| Stable Diffusion CPU/Vulkan | ৫১২×৫১২, ১০-step একটি সীমিত output ৯২.৯১ সেকেন্ডে তৈরি; clean guest-এ দ্বিতীয় run-এ output hash মিলে | শুধু preview evidence। বহু model, quality বা দীর্ঘ run-এর stability প্রমাণ করে না। |
| Hexagon HTP / QNN | Local research run-এ ৬০০ সেকেন্ডে ৩৭৯ batch-এর গড় ৫০.৫ tokens/s। Managed-extension known-answer re-test (2026-12-21), Redmi Turbo 4 Pro / SM8735: `llama-htp-experimental` install হয় এবং `What is 2 + 2?`-এর উত্তর `4`, HVX matmul, flash attention off, সব layer HTP0-এ, broker `closeSession [0, 0]` পরিষ্কার। | শুধু এই একটি pinned configuration-এর জন্য supported (HVX matmul, flash attention off, SM8735)। নিচে উল্লিখিত HMX matmul ও flash-attention numerical failure এখনও open ও unqualified; broad operator coverage ও অন্য SoC out of scope। |

## প্রমাণের অর্থ

Sustained Vulkan ফলটি বর্তমান local-inference benchmark reference। আলাদা cooldown run-এ controlled test-এর baseline throughput-এর ১০২.৮% ফিরে পাওয়া গিয়েছিল। এর অর্থ এই নয় যে প্রতিটি model বা device একই গতি ধরে রাখবে।

HTP managed extension-এর broker/launcher (`tools/llama-htp/{htp-run,htp-broker.py,broker_open.c}`) এখন packaged ও published release asset-এ bundled, এবং উপরের known-answer path আসল `tx extension install llama-htp-experimental` flow দিয়ে freshly re-verify করা হয়েছে, শুধু research tooling দিয়ে নয়। এটি একমাত্র pinned safe configuration-এর জন্য packaging/lifecycle gate বন্ধ (close) করে। এটি প্রতিটি operator-এর numerical-correctness gate বন্ধ করে **না**: default HMX matmul selection এখনও fail করে (529/529 `MUL_MAT` case `inf` ফেরত দেয়), এবং explicit HVX flash attention এখনও 5,332 unique `FLASH_ATTN_EXT` case-এর মধ্যে 7 টি finite-numerical-error case reproduce করে। shipped launcher flash attention off রাখে এবং HVX matmul force করে ঠিক এই open failure-গুলোর কারণে — একে general-purpose supported NPU acceleration হিসেবে প্রচার করা যাবে না, শুধু একটি qualified configuration হিসেবে।

Stable Diffusion ফল প্রমাণ করে যে পরীক্ষিত environment-এ একটি নির্দিষ্ট output তৈরি হয়েছে। এটি সব image-generation model-এর compatibility statement নয়।

## v3.5.0 qualification scope

মালিক HTP/QNN production readiness এবং Stable Diffusion-এর পূর্ণ hardware-acceleration qualification v3.1.0-এর অন্তর্ভুক্ত করেছেন। বর্তমান reference device ও নির্দিষ্ট software/runtime combination-এ পরীক্ষা বাধ্যতামূলক। অতিরিক্ত SoC বা device family-এর বিস্তৃত qualification/support দাবি স্পষ্টভাবে scope-এর বাইরে। তবে in-scope feature-কে production-ready বলতে reference device-এ correctness, lifecycle, performance, memory ও thermal gate পাস করতে হবে।

## Qualification gate

কোনো accelerator path-কে supported বলার আগে প্রযোজ্য gate পাস করতে হবে:

১. **Packaging ও lifecycle:** পুনরুৎপাদনযোগ্য source, immutable dependency pin, নিরাপদ install/uninstall, clean recovery এবং অঘোষিত host-side service না থাকা।

২. **Numerical correctness:** Tokenizer ও input-conditioning test, operator coverage, reference output, numerical drift limit এবং পুনরাবৃত্ত validation।

৩. **দীর্ঘমেয়াদি performance:** দীর্ঘ run, batch count, throughput distribution, memory use, temperature ও cooldown record।

৪. **Concurrency ও thermal safety:** বাস্তব প্রতিদ্বন্দ্বী workload-সহ পরীক্ষা; ছোট run দেখে throttling বা safety অনুমান নয়।

৫. **Reference-device compatibility:** ঘোষিত reference device, Android build, GPU driver, guest profile এবং নির্দিষ্ট runtime/backend version-এ clean test। একটি Adreno ফল অন্য GPU বা HTP implementation-কে qualify করে না। অতিরিক্ত SoC-এর বিস্তৃত qualification v3.1.0-এর শর্ত নয়।

৬. **Model ও asset governance:** Model provenance, license, ব্যবহারকারীর weight location এবং storage requirement নথিভুক্ত করা। স্পষ্ট license review ছাড়া model weight bundle করা যাবে না।

৭. **ব্যবহারকারীর নিয়ন্ত্রণ:** Accelerator package ঐচ্ছিক, দৃশ্যমান, অপসারণযোগ্য এবং base desktop থেকে পৃথক থাকবে।

## বর্তমান বাস্তবায়ন অগ্রাধিকার

- CPU ও Adreno Vulkan llama.cpp route ঐচ্ছিক রাখুন এবং মাপজোখের পদ্ধতি অক্ষুণ্ণ রাখুন।
- একাধিক model ও দীর্ঘ run যাচাই না হওয়া পর্যন্ত Stable Diffusion-কে সীমিত preview হিসেবে চিহ্নিত রাখুন।
- HTP broker/launcher এখন packaged, published release asset-এ bundled, এবং reference device-এ managed `tx extension install llama-htp-experimental` path দিয়ে verified। Launcher HVX matmul / flash-attention-off-এ pinned রাখুন; নিচের open HMX ও flash-attention correctness gate পাস না হওয়া পর্যন্ত default configuration বিস্তৃত করবেন না।
- v3.5.0-এ বাকি HTP/QNN কাজ হলো operator/model matrix, HMX ও flash attention-এর numerical correctness, load-এর অধীনে lifecycle/cancellation, thermal/resource এবং fallback qualification reference device-এ। QNN tokenizer, CLIP conditioning ও SD1.5 batch-runner test gate পাস না হওয়া পর্যন্ত research evidence হিসেবেই থাকবে।
- Stable Diffusion-এর প্রতিটি দাবি করা model/precision combination-এ actual hardware backend প্রমাণ করতে হবে; output correctness, memory budget, cancellation, দীর্ঘ thermal run ও পুনরাবৃত্ত benchmark যাচাই করতে হবে। শুধু CPU/Vulkan preview সম্পন্ন হওয়া পূর্ণ hardware-acceleration qualification নয়।
- সফল run-এর মতো ব্যর্থ ফল ও unsupported device combination-ও নথিভুক্ত করুন।

[Benchmark](BENCHMARKS.html), [বাস্তবায়নের অবস্থা](project/IMPLEMENTATION-STATUS.html), [পরিচিত সীমাবদ্ধতা](project/KNOWN-LIMITATIONS.html) এবং [প্রকল্পের বর্তমান দিকনির্দেশ](project/PROJECT-ROADMAP.html) দেখুন।
