---
title: "বেঞ্চমার্ক ও ডিভাইস প্রমাণ"
description: "Ternux graphics ও accelerator workload-এর পরিমাপ করা সংক্ষিপ্ত ফল এবং স্পষ্ট evidence boundary।"
lang: "bn"
alt_url: "/docs/BENCHMARKS.html"
evidence_through: "2026-12-15"
---

এই পৃষ্ঠায় একটি configured Redmi Turbo 4 Pro / SM8735 / Adreno 825 device-এর
মাপা workload ও তার সীমা সংক্ষেপে দেওয়া হয়েছে। অন্য device-এর compatibility
বা performance guarantee এটি নয়।

## Evidence class

| Class        | অর্থ                                                        |
| ------------ | ----------------------------------------------------------- |
| **Measured** | সম্পন্ন workload থেকে সংখ্যাসহ ফল পাওয়া গেছে।              |
| **Observed** | build, launch, বা renderer/backend শনাক্তকরণ রেকর্ড হয়েছে। |
| **Verified** | সীমাবদ্ধ functional check প্রত্যাশিত ফল দিয়েছে।            |
| **Untested** | যোগ্য workload চালিয়ে দেখা হয়নি।                          |

## স্থানীয় AI পরীক্ষার প্রতিবেদন

মডেল, গণনাপথ, ফল ও qualification সীমা সহজে তুলনা করতে সব AI ফল একই summary format-এ সাজানো। বিস্তারিত command ও পুরোনো record নিচে আছে।

<div class="ai-report-grid">
  <article class="ai-report-card" data-status="measured">
    <div class="ai-report-card__top"><span>২০২৬-১২-১৫ · LLAMA.CPP</span><span class="ai-report-card__status">মাপা</span></div>
    <h3>১০-মিনিট sustained Vulkan inference ও thermal</h3>
    <div class="ai-report-card__meta"><span>Redmi Turbo 4 Pro · Qwen2.5 0.5B Q4_0</span><span>২৭৬ batch · ৬০০ সেকেন্ড</span></div>
    <strong class="ai-report-card__result">গড় ৩৫.১ tok/s · baseline ৩৫.৭ · recovery ৩৬.৭ (১০২.৮%)</strong>
    <p>পুরো সময় Adreno 825 Vulkan-এ ২৫/২৫ layer চলেছে। GPU thermal zone প্রায় ১৮°C বেড়েছে (৪৬→৬৪.৫°C peak), তবু measurable throttling পাওয়া যায়নি: শেষ ৫ মিনিটের গড় প্রথম ৫ মিনিটের চেয়ে বেশি, এবং cooldown-এর পর performance পুরোপুরি recover করেছে। root ছাড়া GPU frequency ও Android thermal-severity API পাওয়া যায়নি। বিস্তারিত <a href="https://github.com/soobujmiah/ternux/blob/main/experiments/sustained-vulkan-inference/README.md">পূর্ণ রিপোর্ট</a>।</p>
  </article>
  <article class="ai-report-card" data-status="experimental">
    <div class="ai-report-card__top"><span>২০২৬-১২-১৫ · LLAMA.CPP</span><span class="ai-report-card__status">Experimental HTP</span></div>
    <h3>Hexagon HTP baseline, ১০-মিনিট sustained ও recovery</h3>
    <div class="ai-report-card__meta"><span>Redmi Turbo 4 Pro · Qwen2.5 0.5B-named Q4_0</span><span>৩৭৯ batch · ৬০০s + ৩-রান baseline/recovery</span></div>
    <strong class="ai-report-card__result">Baseline ৫১.৩ tok/s · sustained গড় ৫০.৫ (শেষ ৫-মিনিট ৪৮.৯) · recovered ৫১.৪ (১০০.২%)</strong>
    <p>Managed <code>llama-htp-experimental</code> install বন্ধ আছে (public release-এ broker/launcher নেই); এই repo-র নিজের <code>tools/llama-htp/</code> source থেকে package স্থানীয়ভাবে তৈরি করা হয়েছে, root ছাড়াই Android-এর উন্মুক্ত DSP Binder service ব্যবহার করে। Vulkan test-এর থেকে ভিন্ন, এখানে Hexagon HVX/HMX zone ৬৫-৭৩°C পর্যন্ত পৌঁছানোর সাথে সাথে একটি real step-wise decline দেখা গেছে, যা <strong>probable thermal throttling</strong> হিসেবে classify করা হয়েছে — কিন্তু confirmed নয়, কারণ পুরো সময় Android native YouTube, Chrome, ও একটি floating Termux:X11 window একসাথে ব্যবহার হচ্ছিল (operator-reported, uncontrolled confound) এবং কোনো HTP0 frequency telemetry পাওয়া যায়নি। বিস্তারিত <a href="https://github.com/soobujmiah/ternux/blob/main/experiments/htp-qwen0.5b-baseline-2026-12-15/README.md">পূর্ণ রিপোর্ট</a>।</p>
  </article>
  <article class="ai-report-card" data-status="measured">
    <div class="ai-report-card__top"><span>২০২৬-১১-১০ · LLAMA.CPP</span><span class="ai-report-card__status">মাপা</span></div>
    <h3>CPU ও Adreno Vulkan · চারটি GGUF মডেল</h3>
    <div class="ai-report-card__meta"><span>Redmi Turbo 4 Pro · SM8735</span><span>প্রতি পথে ৩ রান</span></div>
    <strong class="ai-report-card__result">Generation: CPU ৫.১৫–১৫.৩৭ · Vulkan ১০.৬৮–৩৪.৫৫ tok/s</strong>
    <p>এটি শুধু throughput। তিন Qwen model একটি synthetic retrieval target মিস করেছে; Llama 3.2 3B নির্দিষ্ট marker পেয়েছে। সাধারণ মানের নিশ্চয়তা নয়।</p>
  </article>
  <article class="ai-report-card" data-status="experimental">
    <div class="ai-report-card__top"><span>২০২৬-১১-০৭ · LLAMA.CPP</span><span class="ai-report-card__status">পরীক্ষামূলক HTP</span></div>
    <h3>একই ছোট মডেলে CPU / Vulkan / HTP</h3>
    <div class="ai-report-card__meta"><span>Qwen2.5 0.5B-named Q4_0</span><span>SM8735 · প্রতি পথে ৩ রান</span></div>
    <strong class="ai-report-card__result">Median generation: ৮.০ · ২৪.৮ · ৪৬.২ tok/s</strong>
    <p>ফাইলের নাম ও model metadata এক নয়; HTP operator ও numerical correctness gate বাকি। এটি Ternux-এর supported accelerator path নয়।</p>
  </article>
  <article class="ai-report-card" data-status="verified">
    <div class="ai-report-card__top"><span>একটি সম্পন্ন run · STABLE-DIFFUSION.CPP</span><span class="ai-report-card__status">Output যাচাই</span></div>
    <h3>Vulkan-এ ছবি তৈরি</h3>
    <div class="ai-report-card__meta"><span>৫১২ × ৫১২ · ১০ ধাপ</span><span>Adreno 825 Vulkan</span></div>
    <strong class="ai-report-card__result">সঠিক ছবি · ৯২.৯১ সেকেন্ড</strong>
    <p>একটি user-provided SD1.5 model ও একটি device। পরিষ্কার guest-এ দ্বিতীয় run-এর output hash মিলে গেছে; অন্য model বা ছবির মান qualified নয়।</p>
  </article>
  <article class="ai-report-card" data-status="experimental">
    <div class="ai-report-card__top"><span>২০২৬-১০-১৪ · আলাদা QNN runner</span><span class="ai-report-card__status">গবেষণামূলক</span></div>
    <h3>SD1.5 ছবি তৈরির batch</h3>
    <div class="ai-report-card__meta"><span>৫১২ × ৫১২ · ২০ ধাপ</span><span>২৫ ছবি · SM8735</span></div>
    <strong class="ai-report-card__result">প্রতি ছবিতে median ২৯.৭৬ সেকেন্ড</strong>
    <p>CLIP CPU-তে, UNet ও VAE QNN HTP-তে চলেছে। এটি managed Stable Diffusion extension নয়, একই model-এর GPU তুলনাও নয়; stage correctness যাচাই বাকি।</p>
  </article>
  <article class="ai-report-card" data-status="experimental">
    <div class="ai-report-card__top"><span>২০২৬-১১-০৭ · QNN setup reuse</span><span class="ai-report-card__status">পরীক্ষামূলক</span></div>
    <h3>আলাদা single run বনাম দুই-ছবির batch</h3>
    <div class="ai-report-card__meta"><span>SD1.5 · ৫১২ × ৫১২</span><span>৩ জোড়া run</span></div>
    <strong class="ai-report-card__result">Batch ৪৬.৯০ · single ৫৯.২০ সেকেন্ড</strong>
    <p>একই seed-এর output hash মিলে গেছে। ছোট, দৈবচয়িত নয় এমন নমুনা performance guarantee নয়; ৩–৫ সেকেন্ডের লক্ষ্য পূরণ হয়নি।</p>
  </article>
</div>

## বর্তমান ফলাফল

| Workload                      | Evidence                                                                                                                                                                                                                                                                                                                          | সীমা                                                                                                                                                                                                      |
| ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `glmark2` OpenGL              | **Measured:** score 140।                                                                                                                                                                                                                                                                                                          | একটি 800×600 configured session; desktop বা game FPS নয়।                                                                                                                                                 |
| `glmark2-es2 --off-screen`    | **Measured:** score 364, caveat-সহ।                                                                                                                                                                                                                                                                                               | Off-screen command হলেও DRI3 warning ও windowed header এসেছিল।                                                                                                                                            |
| Blender EEVEE Next            | **Measured:** ৬০০ frame, গড়ে 1.49 s/frame; ৬৪৮-frame short, 1.126 s/frame; ১,৪৪০-frame গল্প, 1.944 s/frame।                                                                                                                                                                                                                      | Zink/Turnip দিয়ে Adreno GPU offload, headless Xvfb-সহ। সীমাবদ্ধ render; বহু ঘণ্টার thermal claim নয়।                                                                                                    |
| MPFB2 human-character build   | **Measured:** `create_human` 0.4 s; পুরো rigged rebuild 3.9 s; 540×960 frame 3.8 s; ১২০-frame, ৫ s shot প্রায় ৭.৫ min।                                                                                                                                                                                                           | Adreno 825-তে Zink দিয়ে EEVEE Next; MPFB2 2.0.18 / Blender 4.3.2। একটি device run; sustained thermal claim নয়।                                                                                          |
| Blender viewport              | **Observed:** Adreno 825-তে Zink/Turnip।                                                                                                                                                                                                                                                                                          | Renderer শনাক্তকরণ EEVEE render time থেকে আলাদা। Cycles GPU **প্রমাণিত নয়**।                                                                                                                             |
| llama.cpp CPU + Vulkan        | **Verified:** দুটো backend-ই সীমাবদ্ধ known-answer prompt-এ `4` দিয়েছে; Vulkan Adreno 825-এ 29/29 layer assign করেছে। **Measured:** নিচে clean-idle long run।                                                                                                                                                                    | একটি device ও workload-এ Qwen2.5 1.5B Q4_0।                                                                                                                                                               |
| llama.cpp Hexagon HTP         | **Experimental:** Qwen2.5 0.5B নামে থাকা Q4_0 GGUF-এ তিন-run matched test-এ HTP median 46.2 tok/s, Vulkan 24.8 এবং চার-thread CPU 8.0 tok/s; llama.cpp metadata-তে model type Qwen2 1B, 630.17M parameter। Qwen2.5 1.5B Q4_K_M-এর তিন interleaved round-এ median ছিল CPU 7.6, Vulkan 18.2 ও HTP 18.9 tok/s; সব route-এ `4` এসেছে। | এক device-এর স্বল্পমেয়াদি পরীক্ষা; quality, energy বা sustained-use claim নয়। HTP operator failure ও বিস্তৃত qualification বাকি; HTP supported route নয়। HMX ও attention correctness এখনো unqualified। |
| `stable-diffusion.cpp` Vulkan | **Verified:** managed extension tiled Vulkan VAE দিয়ে 10-step 512×512 image 92.91 s-এ তৈরি করেছে; একই output hash clean guest-এ আবার মিলেছে।                                                                                                                                                                                     | Redmi Turbo 4 Pro / SM8735 / Adreno 825, user-provided SD1.5 Q8_0 model, seed 42। একটি model/device/workload; CPU image quality unqualified।                                                              |
| আলাদা QNN SD1.5 runner        | **Measured:** পরপর ২৫টি ২০-step 512×512 image; প্রতি image-এর median 29.76 s, mean 31.12 s। HTP UNet-এর ২০ denoise step-এর median 15.96 s।                                                                                                                                                                                        | CLIP CPU-তে; UNet ও VAE decoder HTP-তে চলে। একটি SM8735 device; একই model-এ CPU/GPU তুলনা নয়। `stable-diffusion.cpp` নয়; independent stage-tensor correctness এখনো যাচাই হয়নি।                         |

### বর্তমান llama.cpp multi-model ফল (2026-11-10)

একটি Redmi Turbo 4 Pro / SM8735 device-এ চারটি local GGUF file CPU ও Adreno
825 Vulkan-এ benchmark করা হয়েছে। প্রতিটি মান তিন run-এর mean ± standard
deviation; চার thread, 512-token prompt, 128 generated token, batch/ubatch 64,
flash attention বন্ধ।

| Model                                          |          CPU prompt / generation |         Vulkan prompt / generation |
| ---------------------------------------------- | -------------------------------: | ---------------------------------: |
| Qwen 0.5B-named Q4_0 (runtime: 630M parameter) |  65.0 ± 3.2 / 15.37 ± 0.08 tok/s |   319.8 ± 0.7 / 34.55 ± 0.09 tok/s |
| Qwen 1.5B Q4_0                                 | 17.38 ± 0.92 / 7.47 ± 0.24 tok/s | 101.93 ± 0.44 / 19.83 ± 0.04 tok/s |
| Qwen 1.5B Q4_K_M                               | 19.07 ± 0.08 / 7.92 ± 0.18 tok/s |  96.73 ± 0.28 / 17.57 ± 0.04 tok/s |
| Llama 3.2 3B Q4_K_M                            |  8.93 ± 0.23 / 5.15 ± 0.18 tok/s |  46.26 ± 0.01 / 10.68 ± 0.23 tok/s |

এগুলো throughput result, model quality score নয়। একটি synthetic structured
retrieval sample-এ তিন Qwen variant ভুল record দিয়েছে; আলাদা 180-record,
4096-token context input থেকে Llama 3.2 3B exact marker দিয়েছে। তাই ছোট
model-গুলোর long-context reliability এখনো প্রতিষ্ঠিত নয়।

### Memory-pressure retrieval ও recovery (2026-11-10)

Native memory-তে 768 MiB reserve করে প্রতিটি page touch করার সময় Llama 3.2
3B Q4_K_M, 30-record support queue থেকে সঠিক record ও recovery token CPU এবং
Adreno 825 Vulkan—দুই পথেই বের করেছে। CPU-তে 42.1 সেকেন্ড, Vulkan-এ 30.5
সেকেন্ড লেগেছে। Reservation ছাড়ার পর Ternux status, verify ও quick doctor
pass করেছে; desktop PID 16987, X11 ও PulseAudio চালু ছিল, `llama-cli` process
অবশিষ্ট ছিল না। এই bounded check ওই model/device-এর memory-pressure recovery
যাচাই করে; দীর্ঘ thermal soak বা অন্য model/device-এর প্রমাণ নয়। একই pressure
পর্বের আলাদা invoice task-এ CPU 39.50-এর বদলে 24.75 দিয়েছে—এটি correctness
failure। তিন Qwen model-এর retrieval miss-ও failure হিসেবেই আছে; P1-06 এখনো
partial।

SM7635 target-এর local Gemma 4 QNN model এই SM8735 device-এ চালানো হয়নি;
compatible managed text-QNN runner নেই। AbsoluteReality 8gen2 QNN image
archive GGUF text model নয়, এবং আলাদা আগের 25-image QNN run-এর প্রমাণ উপরে
আছে। এই দুই asset CPU/Vulkan LLM table-এর বাইরে। পূর্ণ log ও পুনরুৎপাদন ধাপ
linked device benchmark record-এ আছে।

### Clean-idle llama.cpp throughput

Configured device-এ পরপর চালানো একটি Qwen2.5 1.5B Q4_0 run-এর prompt
processing ও generation rate:

| Backend                                | Prompt processing |  Generation | মোট সময় |
| -------------------------------------- | ----------------: | ----------: | -------: |
| CPU                                    |       59.04 tok/s |  2.38 tok/s | 264.39 s |
| Adreno 825 Vulkan                      |       92.19 tok/s | 13.27 tok/s |  71.30 s |
| Hexagon HTP, HVX / flash attention off |       34.20 tok/s | 12.02 tok/s | 129.46 s |

এটি একটি device-এর সীমিত তুলনা। HTP-তে known-answer pass-করা conservative
configuration ব্যবহার হয়েছে; সেটি Vulkan-এর চেয়ে ধীর ছিল। এটি sustained
performance, power use, বা একাধিক device-এর ফল প্রমাণ করে না।

### HTP speculative decoding probe (2026-11-06)

একটি exploratory llama.cpp `draft-simple` run-এ Qwen2.5 1.5B Q4_0 main model
HTP0-তে এবং একই family-র Qwen2.5 0.5B Q4_0 draft model Adreno 825 Vulkan0-তে
চালানো হয়েছে। একই short prompt, seed, context এবং 128-token output limit ছিল।
Speculation ছাড়া generation 19.5 tok/s; দুই-token draft window-এ 9.1 tok/s,
চার-token window-এ 7.1 tok/s হয়েছে। তিনটি brokered run-ই exit করেছে এবং HTP
session clean close হয়েছে। Mixed-backend route ধীর হওয়ায় এটি গ্রহণ করা হয়নি।
এটি ছোট exploratory ফল; sustained benchmark বা QNN-compiled text model test নয়।

### একই prompt-এ HTP quantization probe (2026-11-07)

একই device-এ Qwen2.5 1.5B Q4_0 model, একই prompt, seed, context এবং 64-token
output cap দিয়ে ছোট run হয়েছে। Launcher-এর default power mode-এ HTP 19.6
generated tok/s, `burst` mode-এ 19.0 tok/s এবং Adreno Vulkan 17.6 tok/s
মেপেছে। একই settings-এ HTP-তে Q4_K_M model 15.9 tok/s দিয়েছে। প্রতিটি HTP
session clean close হয়েছে। প্রতিটি setting-এ একবারের ছোট run; sustained বা
পরিসংখ্যানগতভাবে নিয়ন্ত্রিত তুলনা নয় এবং NPU-তে বড় speed advantage দেখায় না।

### আগের ছোট model HTP/Vulkan throughput repeat (2026-11-07)

Qwen2.5 0.5B Instruct Q4_0 একই 64-token prompt, seed, context এবং batch setting-এ
প্রতি backend-এ তিনবার চালানো হয়েছে। HTP generation rate ছিল 42.8, 40.1 ও
40.8 tok/s (median 40.8); Vulkan-এ 27.9, 28.1 ও 27.9 tok/s (median 27.9)।
আলাদা verbose HTP known-answer run `4` দিয়েছে এবং 24/24 transformer layer
HTP0-তে assign করেছে; throughput-এর তিনটি HTP session-ই clean close হয়েছে।
এই আলাদা আগের run-টি নিচের CPU-সহ matched test-এর সঙ্গে সরাসরি তুলনীয় নয়। এই
সীমিত test-এ ছোট model-টির generation throughput প্রায় 46% বেশি। বড় model,
model quality বা দীর্ঘ সময় চালানোর ক্ষেত্রেও একই ফল হবে—এটি প্রমাণ করে না.

### ছোট model-এ CPU/Vulkan/HTP matched throughput (2026-11-07)

একই Qwen2.5 0.5B Instruct Q4_0 model, prompt, 64-token generation limit,
2048 context, 128 batch/ubatch, seed 42, temperature 0 এবং চার-thread setting
প্রতি backend-এ তিনবার চালানো হয়েছে; প্রতিটি round-এ CPU → Vulkan → HTP ক্রম
রাখা হয়েছে। Generation rate: CPU 7.2/8.0/8.1 tok/s (median 8.0), Vulkan
24.1/24.8/26.3 tok/s (median 24.8), HTP 46.9/46.2/43.9 tok/s (median 46.2)।
এই সীমিত run-এ HTP generation throughput Vulkan-এর প্রায় 1.86× এবং CPU-র
5.78× ছিল। HTP-র তিনটি broker session cleanly close হয়েছে। আলাদা known-answer
run `4` দিয়েছে এবং 24/24 layer HTP0-তে assign হয়েছে। এটি এক device ও ছোট
model-এর throughput comparison; response quality, energy efficiency, thermal
stability বা sustained performance প্রমাণ করে না এবং HTP operator correctness-এর
বাকি gate বন্ধ করে না।

### Matched Qwen2.5 1.5B CPU/Vulkan/HTP generation

বিদ্যমান Qwen2.5 1.5B Q4_K_M model-এ চার thread, একই arithmetic prompt, 64-token output, context 2048, batch/ubatch 128, temperature 0 ও seed 42 দিয়ে CPU → Vulkan → HTP ক্রমে তিনটি interleaved round চালানো হয়েছে। নয়টি run-এই উত্তর `4` এসেছে। Median generation ছিল CPU 7.6, Vulkan 18.2 ও HTP 18.9 tok/s। HTP build CPU/Vulkan binary থেকে আলাদা। এক device-এর এই সীমিত পরীক্ষায় HTP Vulkan-এর সামান্য এগিয়ে; এতে sustained speed বা HTP correctness প্রমাণিত হয় না। [সম্পূর্ণ device record](https://github.com/soobujmiah/ternux/blob/main/guides/device-benchmark-evidence.md#2026-11-07-matched-qwen25-15b-cpuvulkanhtp-generation)।

### QNN SD1.5 image generation soak

2026-10-14-এ আলাদা QNN runner বিদ্যমান
`/sdcard/Llms/AbsoluteReality_qnn2.28_8gen2.zip` থেকে পরপর ২৫টি 512×512 image
তৈরি করেছে; প্রতিটিতে DPM++-এর ২০টি step ছিল। সব ২৫টি সম্পন্ন হয়েছে। Runner-এর
মাপা image time median 29.76 s, mean 31.12 s (28.23–55.80 s); HTP UNet-এর ২০টি
step median 15.96 s, mean 17.03 s (15.87–41.59 s)। একটি generation-এ UNet-এর
একটি step 26.24 s লেগেছে। CLIP prompt encoding CPU-তে; UNet denoising ও VAE
decoding Qualcomm QNN HTP-তে হয়েছে। ১৭ মিনিট ৩৬ সেকেন্ডের মোট batch সময়ে
monitoring/poll interval ও process transition আছে; image throughput বোঝার জন্য
উপরের per-run মাপ ব্যবহার করুন।

HTP ব্যবহারের প্রমাণ runner-এর QNN HTP backend/device এবং graph-execution
record। PRoot নিজে accelerator দেয় না; এই পথ existing FastRPC/Binder bridge
দিয়ে Android QNN runtime-এ পৌঁছায়। GPU-লেবেলযুক্ত thermal reading শুধু sensor
measurement, এই workload GPU-তে চলেছে তার প্রমাণ নয়। একই model-এ GPU comparison
করা হয়নি।
প্রসঙ্গ হিসেবে, একই device-এর আলাদা Local Dream NPU route-এ 512×512 image
২০ step-এ 5.7 s-এ তৈরি হয়েছে। Ternux runner-এর 29.76 s median একই device,
resolution ও step count-এ প্রায় 5.2× বেশি। Model ও runtime আলাদা, তাই এটি বড়
optimization gap—নিয়ন্ত্রিত A/B comparison নয় এবং QNN DSP execution record-এর
বিরোধী প্রমাণও নয়। ড্রিম ডিভাইসের ব্যক্তিগত SKB প্রমাণ (সর্বসাধারণের জন্য উন্মুক্ত নয়)।
Ternux run-এ UNet timing-এর বাইরের per-image median 13.85 s; এতে CLIP, helper ও
context startup, VAE decode এবং PNG output অন্তর্ভুক্ত। Runner প্রতি step-এ
আলাদা unconditional ও conditional UNet graph call করে (২০ step-এ ৪০টি call),
তাই context reuse ও CFG execution পরের profiling target।

Battery temperature সর্বোচ্চ 41.9°C, `quiet_therm` 47.9°C, sampled GPU zone
64.2°C ছিল; NPU-নির্দিষ্ট thermal sensor শনাক্ত হয়নি। ২৫টি image-ই visual
screen করা হয়েছে: image 01 full resolution-এ, আর image 02–25 দুইটি contact
sheet-এ দেখা হয়েছে। সবগুলো coherent landscape variation; image 01-এর পানিতে
ছোট cyan/black দাগ আছে। Contact-sheet size-এ অন্য ২৪টিতে একই রকম স্পষ্ট defect
চোখে পড়েনি। এটি visual screen, প্রতিটি image-এর বিস্তারিত full-resolution
artifact review নয়। এটি এক device-এর experimental mixed CPU/HTP image
pipeline—একই model-এ CPU/GPU তুলনা নয়, HTP-only end-to-end measurement নয়,
independent QNN tensor correctness বা supported compatibility-র প্রমাণও নয়। ২৫টি image এবং
machine-readable run/thermal summary device-এর `/sdcard/sdgen/`-এ আছে।
Implementation ও বিস্তারিত evidence: [QNN runner record](https://github.com/soobujmiah/ternux/blob/main/experiments/qnn-native/README.md)
এবং [device benchmark log](https://github.com/soobujmiah/ternux/blob/main/bn/guides/device-benchmark-evidence.md)।

### QNN batch setup-reuse check (2026-11-07)

একই দিনের তিনটি ২০-step paired batch 47.825, 46.946 ও 45.931 s (mean 46.901;
প্রতি image 22.97–23.91 s) নিয়েছে। একই seed-এর single control-এর যোগফল ছিল
60.429, 57.145 ও 60.012 s (mean 59.195)। এই তিনটি ছোট sample-এ batch-এর mean
wall time 20.8% কম; order ছিল দুবার single→batch→single এবং একবার
batch→single→single। ছয়টি batch/control PNG hash মিলেছে। এটি randomized বা
statistically powered নয় এবং performance guarantee নয়। Existing archive ব্যবহার
হয়েছে; model member disk-এ লেখা হয়নি। Independent CLIP/UNet/VAE stage-tensor
correctness এখনো যাচাই হয়নি; QNN runner managed extension নয় এবং owner-এর
3–5 second target পূরণ হয়নি। [প্রতি-run device record](https://github.com/soobujmiah/ternux/blob/main/guides/device-benchmark-evidence.md#2026-11-07-qnn-batch-setup-reuse-repeat)।

## বিস্তারিত রেকর্ড

- [১০-মিনিট sustained Vulkan inference ও thermal রিপোর্ট, raw data, chart](https://github.com/soobujmiah/ternux/blob/main/experiments/sustained-vulkan-inference/README.md) — শুধু repository-তে।
- [Experimental Hexagon HTP baseline বনাম একই দিনের Vulkan](https://github.com/soobujmiah/ternux/blob/main/experiments/htp-qwen0.5b-baseline-2026-12-15/README.md) — শুধু repository-তে।

- [সম্পূর্ণ device benchmark evidence, পুনরুৎপাদন ধাপ ও dated measurement](https://github.com/soobujmiah/ternux/blob/main/bn/guides/device-benchmark-evidence.md) — শুধু repository-তে।
- [EEVEE GPU-offload render পদ্ধতি](https://github.com/soobujmiah/ternux/blob/main/experiments/cartoon-pipeline/README.md) — repository workflow ও পরীক্ষিত headless command।
- [MPFB2 character-build measurement](https://github.com/soobujmiah/ternux/blob/main/guides/device-benchmark-evidence.md#mpfb2-human-character-build) — একটি device-side character build ও render run।
- [CPU/Vulkan package install ও qualification](https://github.com/soobujmiah/ternux/blob/main/bn/guides/llama-vulkan-extension.md#device-qualification-record) — শুধু repository-তে।
- [পরীক্ষামূলক HTP extension install ও সীমা](https://github.com/soobujmiah/ternux/blob/main/bn/guides/llama-htp-experimental.md) — শুধু repository-তে।
- [বর্তমান accelerator gate](ACCELERATOR-QUALIFICATION.html)।
- [আলাদা QNN SD1.5 implementation ও evidence](https://github.com/soobujmiah/ternux/blob/main/experiments/qnn-native/README.md) — শুধু repository-তে; `stable-diffusion.cpp` থেকে পৃথক।
