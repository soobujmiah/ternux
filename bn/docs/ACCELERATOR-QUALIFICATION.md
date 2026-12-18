---
title: Accelerator capability qualification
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
| Hexagon HTP / QNN | Local research run-এ ৬০০ সেকেন্ডে ৩৭৯ batch-এর গড় ৫০.৫ tokens/s | শুধু research। Public extension package-এ broker/launcher নেই, তাই managed installation বন্ধ। Operator coverage, numerical correctness ও thermal behavior qualified নয়। |

## প্রমাণের অর্থ

Sustained Vulkan ফলটি বর্তমান local-inference benchmark reference। আলাদা cooldown run-এ controlled test-এর baseline throughput-এর ১০২.৮% ফিরে পাওয়া গিয়েছিল। এর অর্থ এই নয় যে প্রতিটি model বা device একই গতি ধরে রাখবে।

HTP ফল স্থানীয়ভাবে তৈরি research tooling থেকে এসেছে। একসঙ্গে অনিয়ন্ত্রিত workload চলার সময় সম্ভাব্য thermal decline দেখা গেছে। নিরাপদ managed lifecycle-এর জন্য দরকারি broker/launcher public package-এ নেই বলে managed extension বন্ধ। এই ফলকে supported NPU acceleration হিসেবে প্রচার করা যাবে না।

Stable Diffusion ফল প্রমাণ করে যে পরীক্ষিত environment-এ একটি নির্দিষ্ট output তৈরি হয়েছে। এটি সব image-generation model-এর compatibility statement নয়।

## Qualification gate

কোনো accelerator path-কে supported বলার আগে প্রযোজ্য gate পাস করতে হবে:

১. **Packaging ও lifecycle:** পুনরুৎপাদনযোগ্য source, immutable dependency pin, নিরাপদ install/uninstall, clean recovery এবং অঘোষিত host-side service না থাকা।

২. **Numerical correctness:** Tokenizer ও input-conditioning test, operator coverage, reference output, numerical drift limit এবং পুনরাবৃত্ত validation।

৩. **দীর্ঘমেয়াদি performance:** দীর্ঘ run, batch count, throughput distribution, memory use, temperature ও cooldown record।

৪. **Concurrency ও thermal safety:** বাস্তব প্রতিদ্বন্দ্বী workload-সহ পরীক্ষা; ছোট run দেখে throttling বা safety অনুমান নয়।

৫. **Device compatibility:** একাধিক SoC, Android build, GPU driver ও guest profile-এ clean test। একটি Adreno ফল অন্য GPU বা HTP implementation-কে qualify করে না।

৬. **Model ও asset governance:** Model provenance, license, ব্যবহারকারীর weight location এবং storage requirement নথিভুক্ত করা। স্পষ্ট license review ছাড়া model weight bundle করা যাবে না।

৭. **ব্যবহারকারীর নিয়ন্ত্রণ:** Accelerator package ঐচ্ছিক, দৃশ্যমান, অপসারণযোগ্য এবং base desktop থেকে পৃথক থাকবে।

## বর্তমান বাস্তবায়ন অগ্রাধিকার

- CPU ও Adreno Vulkan llama.cpp route ঐচ্ছিক রাখুন এবং মাপজোখের পদ্ধতি অক্ষুণ্ণ রাখুন।
- একাধিক model ও দীর্ঘ run যাচাই না হওয়া পর্যন্ত Stable Diffusion-কে সীমিত preview হিসেবে চিহ্নিত রাখুন।
- Missing broker/launcher package-এ যুক্ত করে lifecycle, correctness ও thermal gate পাস না হওয়া পর্যন্ত managed HTP installation চালু করবেন না।
- QNN tokenizer, CLIP conditioning ও SD1.5 batch-runner test-কে research evidence হিসেবে রাখুন; পূর্ণ HTP support-এর প্রমাণ হিসেবে নয়।
- সফল run-এর মতো ব্যর্থ ফল ও unsupported device combination-ও নথিভুক্ত করুন।

[Benchmark](BENCHMARKS.html), [বাস্তবায়নের অবস্থা](project/IMPLEMENTATION-STATUS.html), [পরিচিত সীমাবদ্ধতা](project/KNOWN-LIMITATIONS.html) এবং [প্রকল্পের বর্তমান দিকনির্দেশ](project/PROJECT-ROADMAP.html) দেখুন।
