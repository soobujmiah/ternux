---
title: "ব্লেন্ডার জিপিইউ এমসিপি"
description: "সংযুক্ত কোডিং-এজেন্ট ক্লায়েন্ট থেকে টার্নাক্সের স্থানীয় ব্লেন্ডার জিপিইউ এমসিপি ব্যবহার।"
lang: "bn"
alt_url: "/docs/BLENDER-MCP.html"
---

টার্নাক্সে শুধু মানক লাইব্রেরি-নির্ভর একটি স্থানীয় এমসিপি সার্ভার আছে।
সংযুক্ত এজেন্টকে প্রতিষ্ঠিত পর্দাহীন ব্লেন্ডার জিপিইউ কাজের পথ চালানোর জন্য এটি
তিনটি সরঞ্জাম দেয়। এটি ব্লেন্ডারের ভেতরে প্লাগইন যোগ করে না, মাপা ইভি-ইই
কাজের ধারা বা রেন্ডার-ভিত্তিমাপও বদলায় না।

## Ternux দিয়ে install করুন

একই operation typed command হিসেবে এবং GTK Manager, terminal UI ও browser
Control Center-এর Blender গ্রুপেও পাওয়া যায়, তাই guest shell-এ manual ধাপ
লাগে না:

```bash
tx blender status        # guest-এ Blender, Xvfb, EEVEE helper ও MCP অবস্থা
tx blender eevee-path    # না থাকলে Blender/Xvfb install + ternux-blender-eevee helper
tx blender mcp-install   # এই MCP server guest-এ install + registration snippet
```

`eevee-path` যাচাই করা কমান্ডটি অপরিবর্তিত রাখে (Xvfb `:9`-এ,
`GALLIUM_DRIVER=zink`, `blender -b --factory-startup`) এমন
`/usr/local/bin/ternux-blender-eevee` guest-এ লেখে, যা সরাসরি ব্যবহার করা যায়:
`ternux-blender-eevee -b scene.blend -o out -f`। `mcp-install` server-টি
guest-এ `/usr/local/lib/ternux/blender-gpu-mcp/server.py`-তে কপি করে এবং guest
user-এর জন্য `~/.config/ternux/blender-gpu-mcp.json` registration snippet লেখে।
Agent-কে guest Blender-এ পৌঁছতে *guest-এর ভেতরে* চলতে হবে; নিচের দেখানো
guest path ব্যবহার করে ওই guest-এর client-এ server register করুন
(`~/ternux/...` পথের বদলে)।

## এজেন্টের কাছে সরঞ্জাম দেখা যাচ্ছে কি না দেখুন

এমসিপি-র সুযোগ নির্দিষ্ট ক্লায়েন্ট অধিবেশনের জন্য। নিচের কমান্ডটি বর্তমান
ব্যবহারকারীর ক্লড কোডে সার্ভার নিবন্ধন করে:

```bash
claude mcp add --scope user blender-gpu -- python3 ~/ternux/tools/blender-gpu-mcp/server.py
```

ক্লড কোড ও টার্নাক্সের উৎস-ফোল্ডার আছে এমন পরিবেশে কমান্ডটি একবার চালান। তারপর
ক্লড কোড অধিবেশনে `/mcp` লিখুন অথবা নতুন অধিবেশন শুরু করুন। `blender-gpu`-তে
`gpu_check`, `render_script` এবং `render_blend`—তিনটি সরঞ্জাম দেখা যাচ্ছে কি না
নিশ্চিত করুন।

অন্য কোডিং-এজেন্ট ক্লায়েন্টকে এই স্থানীয় স্ট্যান্ডার্ড-ইনপুট/আউটপুট সার্ভারের
সঙ্গে আলাদাভাবে এমসিপি সংযোগ করতে হবে। ক্লড কোডে নিবন্ধন করলেই সব এজেন্ট
সরঞ্জামগুলো পায় না। রেন্ডার করতে বলার আগে বর্তমান অধিবেশনে সরঞ্জামগুলোর নাম
আছে কি না এজেন্টকে যাচাই করতে হবে। না থাকলে সরঞ্জাম চালানোর দাবি না করে আগে
এমসিপি ক্লায়েন্ট সংযোগ ও বিন্যস্ত করতে হবে।

## কোন সরঞ্জাম কখন ব্যবহার করবেন

| সরঞ্জাম | কাজ | মূল উপাত্ত |
|---|---|---|
| `gpu_check` | ডিসপ্লে ও জিঙ্ক/টার্নিপ রেন্ডারার প্রস্তুত কি না দেখে। শূন্য-ফ্রেম রেন্ডার হলে আগে এটি চালান। | ঐচ্ছিক ডিসপ্লে; প্রাথমিক মান `:9`। |
| `render_script` | ব্লেন্ডারের পাইথন স্ক্রিপ্ট চালায়; চাইলে আগে `.blend` দৃশ্য খোলে। | পূর্ণ স্ক্রিপ্ট-পথ; ঐচ্ছিক পূর্ণ `.blend` পথ, স্ক্রিপ্টের উপাত্ত, ডিসপ্লে ও সময়সীমা। |
| `render_blend` | `.blend` দৃশ্য থেকে একটি ফ্রেম, ফ্রেম-পরিসর বা পুরো দৃশ্য রেন্ডার করে। | পূর্ণ `.blend` পথ ও পূর্ণ ফল-ফাইলের উপসর্গ; ঐচ্ছিক ফ্রেম-সীমা, ডিসপ্লে ও সময়সীমা। |

সংযুক্ত এজেন্টকে সাধারণ ভাষায় বলতে পারেন:

- “রেন্ডারের আগে ব্লেন্ডার জিপিইউ কাজের পথ পরীক্ষা করো।” → `gpu_check`
- “`/absolute/project/render.py`-কে
  `/absolute/project/test.png`-এ রেন্ডার করো।” → `render_script`; ফল-ফাইলের পথটি
  স্ক্রিপ্টের উপাত্ত হিসেবে `--`-এর পরে দিন।
- “`/absolute/project/scene.blend` থেকে ১–১২০ নম্বর ফ্রেম
  `/absolute/project/frames/frame_`-এ রেন্ডার করো।” → `frame_start: 1` ও
  `frame_end: 120` দিয়ে `render_blend`।

সঙ্গে থাকা পরীক্ষামূলক দৃশ্যটি `render_script` দিয়ে চালাতে পূর্ণ পথ দিন:

```text
script:      /absolute/path/ternux/tools/blender-gpu-mcp/examples/smoke_render.py
script_args: ["/absolute/path/to/output/frame.png"]
```

একই রেন্ডারের সরাসরি টার্মিনাল কমান্ড:

```bash
DISPLAY=:9 GALLIUM_DRIVER=zink blender -b --factory-startup \
  --python /absolute/path/ternux/tools/blender-gpu-mcp/examples/smoke_render.py \
  -- /absolute/path/to/output/frame.png
```

`:9` ডিসপ্লে আগে থেকে চালু না থাকলে সার্ভার নিজে এক্স-ভার্চুয়াল-ফ্রেমবাফার
চালায়। পূর্ণ পথ দিতে হয়; এটি ফোল্ডার ঘেঁটে ফাইল খোঁজে না এবং কিছু মুছেও দেয়
না। সরঞ্জামের ফলে লেখা ফ্রেম, রেন্ডার-সময়, ফল-ফাইলের পথ ও ব্যর্থতার কারণ থাকে।

## শূন্য-ফ্রেম ফল বুঝুন

আগে `gpu_check` চালিয়ে তার রোগনির্ণয় দেখুন:

- **`EGL_BAD_MATCH`**: ব্লেন্ডার ব্যবহারযোগ্য এক্স ডিসপ্লে বা জিএল প্রসঙ্গ পায়নি।
  পর্দাহীন কাজের পথে `:9`-এ এক্স-ভার্চুয়াল-ফ্রেমবাফার দরকার।
- **`llvmpipe`-সহ `Illegal instruction` / `SIGILL`**: মেসা সফটওয়্যার রেন্ডারার
  বেছে নিয়েছে। সঠিক অ্যাড্রেনো কাজে জিঙ্কের ওপর টার্নিপ দেখা উচিত; আবার চেষ্টা
  করার আগে `gpu_check`-এর রেন্ডারার দেখুন।

এগুলো ডিসপ্লে বা রেন্ডারার বিন্যাসের সমস্যা বোঝায়; দৃশ্যে ত্রুটি আছে তা প্রমাণ
করে না। প্রতিষ্ঠিত রেডমি কর্মযন্ত্রে সাইকেলস বা সফটওয়্যার রেন্ডারিং বেছে নেবেন
না।

## প্রমাণ

২০২৬-১০-১৪ তারিখে প্রতিষ্ঠিত রেডমি টার্বো ৪ প্রো বিন্যাসে অ্যাড্রেনো ৮২৫-এর
ওপর জিঙ্ক ও মেসা টার্নিপ দেখা গেছে। ৩২০×১৮০ আকারের ইভি-ইই নেক্সট পরীক্ষামূলক
ফ্রেম ব্লেন্ডারের হিসাবে ২.৪৯ সেকেন্ড এবং প্রক্রিয়া শুরু ও শেডার কম্পাইলসহ মোট
৬.৯২ সেকেন্ড নিয়েছে। এটি ওই তারিখের মাপা ফলের সূত্র; নতুন মাপজোখ নয়, অন্য
যন্ত্রের নিশ্চয়তাও নয়।
[এমসিপি বাস্তবায়ন ও যাচাই](https://github.com/soobujmiah/ternux/blob/main/tools/blender-gpu-mcp/README.md)
এবং [রেন্ডার কাজের ধারা](https://github.com/soobujmiah/ternux/blob/main/experiments/cartoon-pipeline/README.md)
দেখুন।
