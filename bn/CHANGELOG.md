---
title: "পরিবর্তনলগ"
description: "ternux-এর সংস্করণ ইতিহাস — এক-কমান্ড ইনস্টলার, পাবলিক ডকুমেন্টেশন সেট ও সাইট।"
lang: "bn"
alt_url: "/CHANGELOG.html"

---

ternux-এর উল্লেখযোগ্য পরিবর্তনগুলো। তারিখ ISO 8601 ফরম্যাটে।

---

## অপ্রকাশিত

## [৩.৬.৯] — ২০২৬-১২-২৮

- নেটিভ `IBus` অধিবেশন init-এর হ্যাং দূর করা। ৩.৬.৮ ডিভাইস যাচাইয়ে (নতুন ইনস্টল, `tx gui` পরিষ্কার) দেখা গেছে ডেমন লগ ফাইল কখনো তৈরি হয়নি — init তার ডেমন-স্পন লাইনে পৌঁছায়নি — অথচ র‍্যাপার লগ খালি: স্পনের আগের হ্যাং, যেখানে আটকে থাকা পূর্বসূরি ডেমনের বিরুদ্ধে অনির্দিষ্ট `ibus list-engine` প্রশ্নই প্রধান সন্দেহ। শেয়ার্ড init-এর প্রতিটি `IBus` প্রশ্ন এখন `timeout`-এর অধীনে চলে, আর init ধাপ ধরে ধাপে অগ্রগতি চিহ্ন (শুরু, পুরনো ডেমন পরিষ্কার, সেটিংস প্রয়োগ, সেটিংস প্রয়োগ শেষ, প্রস্তুত) অধিবেশন লগে লেখে, তাই পরের ব্যর্থতা খালি ফাইলের বদলে ঠিক ধাপের নাম বলবে। গেস্ট ডেস্কটপ শুধু টাইমআউট আর চিহ্ন পায়।

- `About` ডায়ালগের `tx info` `GPU` বিকল্প দীর্ঘ বাজেট (৪৫ সেকেন্ড) পায় এবং মানুষ-পাঠযোগ্য `Renderer:` ক্ষেত্রও পার্স করে, তাই ধীর অতিথি পরীক্ষা বা জেসন-বহির্ভূত উত্তর আর নাম হারায় না।

## [৩.৬.৮] — ২০২৬-১২-২৮

- নেটিভ ডেস্কটপের `IBus` ডেমন পুরো অধিবেশন বাঁচিয়ে রাখা হয়। ৩.৬.৭ ডিভাইস যাচাই ব্যর্থতা এক লিংকে নামিয়ে এনেছে (`tx doctor`: প্যাকেজ, ইঞ্জিন ফাইল ও সহায়ক সব আছে; শুধু "ডেমন `Avro` নিয়ে উত্তর দিচ্ছে না", র‍্যাপার-স্তরের লগ খালি)। `XFCE` অটোস্টার্ট এন্ট্রি এখন লঞ্চার র‍্যাপারের পাশে একটি ছোট ওয়াচডগ (`ternux-ibus-session-watch`) চালায়: `XFCE` অধিবেশন যতদিন বাঁচে, ডেমন `Avro` লোড হয়ে উত্তর দেওয়া বন্ধ করলেই এটি অধিবেশন-সীমিত init আবার চালায় — অ্যান্ড্রয়েডের প্রসেস কিলার অধিবেশনের মাঝে অলস ডেমন নিলে ডেস্কটপ আর ট্রে আইকন বা `Ctrl+Space` ছাড়া আটকে থাকে না। init আরও `XDG_DATA_DIRS` দিয়ে এই প্রিফিক্সের `IBus` কম্পোনেন্ট ডিরেক্টরি স্ক্যান করে এবং ডেমন লগে সাফল্য লাইনসহ লোড হওয়া ইঞ্জিন তালিকা রাখে, তাই খালি লগ আর সফল ভাবা চালুকে লুকাতে পারে না।

- নেটিভ `About` ডায়ালগ এখন সব হোস্ট পরীক্ষা ব্যর্থ হলেও `tx info`-এর যাচাইকৃত রেন্ডারার দিয়ে `GPU` নাম বলতে পারে — যেসব ডিভাইসে হোস্ট `Turnip` বিল্ড চিপ বাদ দেয় (৩.৬.৭ যাচাই-ডিভাইস), সেখানে `tx info --json`-এর পেছনের অতিথি পরীক্ষা অতিথির নতুন `Mesa` ব্যবহার করে `Adreno (TM) 825` উত্তর দেয়, যেখানে হোস্ট `glxinfo`/`vulkaninfo` কিছুই ফেরায় না।

## [৩.৬.৭] — ২০২৬-১২-২৮

- `tx doctor` এখন নেটিভ বাংলা টাইপিং লিংক ধরে ধরে নির্ণয় করে, কারণ ৩.৬.৬ ডিভাইস যাচাইয়েও ডেমন/ট্রে আইকন না পাওয়ার কোন অংশটা নেই তা বলা হয়নি: পরীক্ষাটি অনুপস্থিত প্যাকেজ (`ibus`, `cjs`, `dbus`), অনুপস্থিত `Avro` ইঞ্জিন ফাইল, অনুপস্থিত অধিবেশন সহায়ক, অথবা — ডেস্কটপ চললে — `Avro` লোড হয়ে উত্তর না দেওয়া ডেমনের নাম ধরে, প্রতিটির প্রতিকারসহ; ডেমন নিচে থাকলে অধিবেশন লগের পথ বলে দেয়।

- নেটিভ `About` ডায়ালগের `GPU` পরীক্ষা এখন `Mesa`-র সফটওয়্যার বিকল্পকে `GPU` হিসেবে নাম দেওয়ার ঝুঁকি নেয় না: আসল ড্রাইভার কোনো চিপ বাদ দিলে (৩.৬.৬ ডিভাইস যাচাইয়ে স্টক `Turnip` `chip_id 44030000 is unsupported` উত্তর দেয়, তাই `glxinfo`/`vulkaninfo` খালি ফেরে), `llvmpipe`-জাতীয় রেন্ডারার বাদ দিয়ে বাকি পরীক্ষাগুলোতে পড়ে, আর "Unknown" ফলে প্রতিটি পরীক্ষার উত্তর `~/.cache/ternux/ternux-about-error.log`-এ লেখা হয় পরের রিপোর্টের জন্য।

## [৩.৬.৬] — ২০২৬-১২-২৮

- নেটিভ `IBus` চালু অধিবেশন-নেটিভ করা হয়েছে, কারণ ৩.৬.৫ ডিভাইস যাচাইয়েও `tx gui`-তে ডেমন, প্যানেল ট্রে আইকন বা বদল কোনোটাই পাওয়া যায়নি (`IBus Preferences`-এ পরবর্তী ইনপুট পদ্ধতির ক্ষেত্র খালি ছিল)। লঞ্চার র‍্যাপারের পাশে এখন একটি `XFCE` অটোস্টার্ট এন্ট্রি নিবন্ধিত হয়, তাই ডেস্কটপ যেভাবেই চালু হোক, ডেমন — আর গেস্ট ডেস্কটপগুলোতে দেখা ট্রে আইকন — লগইনেই ওঠে; চালুটি আইডেমপোটেন্ট এবং এই অধিবেশনের ডেমন ইতিমধ্যে উত্তর দিলে তাড়াতাড়ি বেরিয়ে যায়। এটি আরও `XDG_RUNTIME_DIR` বিকল্প দেয় (`Termux`-এ সিস্টেমডি রানটাইম ডির নেই), ইঞ্জিন লোডের জন্য মাঝ-লোডে ডেমন পুনরায় চালুর বদলে ৩০ সেকেন্ড পর্যন্ত অপেক্ষা করে, `gsettings` ব্যর্থতা ফেলে না দিয়ে `~/.cache/ternux/ibus-session-init.log`-এ লিখে, আর ট্রে আইকন স্পষ্টভাবে চায়। ডেমনের দরকারি সেশন বাস যাতে সবসময় থাকে, সেজন্য `dbus` নেটিভ-`GUI` প্যাকেজ প্রস্তাবে যোগ হয়েছে।

- ৩.৬.৫-এর পর নেটিভ `About` ডায়ালগ ডিভাইসে খুলেছিল, কিন্তু এর `GPU` পরীক্ষা তখনো "Unknown" উত্তর দিত: ঠান্ডা `Mesa`/`Zink` পরীক্ষা পুরনো ৬ সেকেন্ড বাজেট ছাড়িয়ে যায়। ওয়ার্কার থ্রেড এখন ২০ সেকেন্ড বাজেটে পরীক্ষা করে এবং `KGSL` `gpu_model` সিসএফএস নাম ও নিরপেক্ষ-পথ `getprop`-এ পড়ে; `Distributor` সারি এখন `$PREFIX/etc/os-release`-ও পড়ে।

## [৩.৬.৫] — ২০২৬-১২-২৮

- নেটিভ ডেস্কটপে `tx gui` টাইমআউট এবং সেখানে বাংলা টাইপিং শুরু না হওয়া ঠিক করা হয়েছে (৩.৬.৪ ডিভাইস যাচাইয়ে ধরা): অধিবেশন-দীর্ঘ `IBus` চালুটি `startxfce4`-এর সামনে চলত, আর এর দুই সকেট অপেক্ষা ডেস্কটপকে চালু-টাইমআউটের ওপারে ঠেলে দিতে পারত; আরও খারাপ, হোস্টে `IBus` সকেটের ডিরেক্টরি ছিল না, তাই ডেমন তা বাঁধতেই পারত না আর এর লগ পুনর্নির্দেশও ব্যর্থ হতো — ডেমন নেই, প্যানেল নির্দেশক নেই, বদলও নেই। চালুটি এখন নিজের সকেট ও লগ ডিরেক্টরি নিজে বানায়, ডেস্কটপ চালুর সামনে নয় পাশাপাশি চলে (আউটপুট `~/.cache/ternux/ibus-session-init.log`-এ), আর ডেস্কটপ অপেক্ষার বাজেট দ্বিগুণ হয়েছে। গেস্ট ডেস্কটপ অপরিবর্তিত।

- নেটিভ ডেস্কটপের `Terminal` এন্ট্রিটি এখন `xfce4-terminal` চালায় — গেস্ট ডেস্কটপগুলো যে টার্মিনাল ব্যবহার করে সেটিই — যখন তা ইনস্টল থাকে, আর না থাকলে বদলে `xterm` চালায় (`aterm` প্রদান করে)। পছন্দ বদলালে এন্ট্রিটি নিজে থেকে নতুন করে লেখা হয়, আর `xfce4-terminal` নেটিভ-`GUI` প্যাকেজ প্রস্তাবে যোগ হয়েছে।

- ৩.৬.৪ ডিভাইস যাচাইয়ে `About` ক্লিক সেখানেও কিছু না খোলা পাওয়ার পর নেটিভ `About` ডায়ালগ শৃঙ্খল শক্ত করা হয়েছে: র‍্যাপার এখন পাইথনের স্ট্যান্ডার্ড এরর `~/.cache/ternux/ternux-about-error.log`-এ রাখে, ডায়ালগ স্ক্রিপ্টে পৌঁছানো না গেলে মৃত ক্লিকের বদলে আপস্ট্রিম `xfce4-about.real` চালায়, প্রথম রিলিজের র‍্যাপার জায়গায় জায়গায় নবায়ন করে, আর অনুপস্থিত ডায়ালগ স্ক্রিপ্ট ইনস্টলের সময় নাম ধরে জানানো হয় ও আপস্ট্রিম বাইনারি চালু থাকে। পাইথন বিকল্পও একইভাবে এর আপস্ট্রিম নির্বাহ সুরক্ষিত করে ও ছাপা সারি লগ করে।

## [৩.৬.৪] — ২০২৬-১২-২৮

- নেটিভ ডেস্কটপে (`tx gui`) এখন বাংলা টাইপিং হয়, শুধু অতিথিদের উপর নয়: `Ctrl+Space` ইংরেজি ও `Avro` ধ্বনিগত পদ্ধতির মধ্যে বদলায়, আর ল্যাটিন হরফে বাংলা শব্দ লিখলে অভিধান-শুদ্ধ হয়ে বাংলা আসে। `Termux`-এ `ibus` থাকলেও `Avro` ইঞ্জিনের প্যাকেজ নেই, তাই নেটিভ-`GUI` প্রস্তাব এখন `ibus` ও `cjs` (ইঞ্জিন যে জাভাস্ক্রিপ্ট ইন্টারপ্রিটারে চলে) বসায়, আর ইনস্টলার রক্ষণাবেক্ষণকৃত `sarim/ibus-avro` ইঞ্জিনের চেকসাম-পিন-করা স্ন্যাপশট এই ডিভাইসের আসল `$PREFIX` দিয়ে ফাইল-কপি করে বসায় — অতিথি ডেস্কটপগুলোর একই অধিবেশন-দীর্ঘ `IBus` চালু ও `XFCE`-তে `Ctrl+Space` শর্টকাট সহ। প্রস্তাব বাদ দিলে ডেস্কটপ ইংরেজিতেই চালু হয়, আর `tx gui` চালুর সময় সেটি জানিয়ে দেয়।

- নেটিভ ডেস্কটপের `About` ডায়ালগ না-খোলা ঠিক করা হয়েছে: এর সিস্টেম সারিতে ক্ষেত্র-নামের টাইপো (`platform.uname`-এ `sysname` নেই) উইন্ডো দেখানোর আগেই ব্যতিক্রম তুলত, যা মৃত ক্লিক থেকে আলাদা করা যেত না। ডায়ালগ এখন সারিগুলো ঠিকমতো বানায়, উইন্ডো তৎক্ষণাৎ দেখায় — `glxinfo`/`vulkaninfo` দিয়ে `GPU` পরীক্ষা প্রথম প্রদর্শনের পর `System` পাতায় ভরে, কয়েক সেকেন্ড দেরি করে নয় — আর `GTK` গঠন কখনো ব্যর্থ হলে ট্রেসব্যাক `~/.cache/ternux/ternux-about-error.log`-এ লিখে তবু `About` উইন্ডো দেখায় (আপস্ট্রিম `xfce4-about.real`, বা লেখা সারিগুলো), খালি হাত নয়।

- নেটিভ ডেস্কটপের প্রোগ্রাম তালিকা `Termux` রিপোজিটরির বিপরীতে আবার যাচাই করা হয়েছে: প্রস্তাবিত ৪১টি প্যাকেজের সবই আছে এবং কোনোটিই `aarch64`-এ বাদ নয় (`Chromium` ও `Code-OSS` শুধু `i686` বাদ দেয়)। টার্মিনাল এন্ট্রির `xterm` পূরণ করে `aterm`, যা `xterm` প্রদান করে এবং ডেস্কটপ মেনুর ব্যবহারের `$PREFIX/bin/xterm` লঞ্চার বসায়।

## [৩.৬.৩] — ২০২৬-১২-২৮

- হোস্ট `glxinfo` প্যাকেজ `mesa-demos`, `mesa-utils` নয়: `Termux` `mesa-utils` প্রকাশ করে না (ওটি `Debian` গেস্টের নাম), তাই প্রতিটি মিরর সেই নাম একইভাবে ব্যর্থ করত, মিরর-বদলের পুনঃচেষ্টা তাতে সময় নষ্ট করত, আর তার আশেপাশের লেনদেন বাতিল হতো — নেটিভ `GUI` ধাপ ব্যর্থ হতো এবং `tx gui` চালুর সময় তার প্যাকেজ আবার চাইত। হোস্ট প্যাকেজ ইনস্টল এখন প্রথমে ইনডেক্সে আছে কি না দেখে (ভার্চুয়াল `Provides` সহ) এবং পাওয়া-যায়-না এমন নাম নাম ধরে বাদ দেয়; নেটিভ `GUI` ইনস্টল একটা একটা করে বিকল্পে পড়ে, আর তার ধাপ বিচার করে সেশনের জন্য প্রয়োজনীয় বাইনারি দিয়ে।

- একটি প্যাকেজ আনা না গেলেই পুরো মূল ইনস্টল আর ডুবে না: বাল্ক `Termux` লেনদেন বাতিল হলে ইনস্টলার এখন একটা একটা করে প্যাকেজ বসায় (অপরিহার্য প্রথমে, ব্যর্থগুলো মিরর বদলে আবার চেষ্টা, বসতে-না-পারা ঐচ্ছিকের নাম ধরে সতর্কতা), আর প্যাকেজ ধাপের শেষ যাচাই ব্যর্থ হওয়ার আগে ঠিক অনুপস্থিত অপরিহার্য টুলগুলো (`proot-distro`, `pulseaudio`, `termux-x11`, `setsid`) বসায়। `tx info`-এর রেন্ডারার এখন কোনো `X` সার্ভার জীবিত না থাকলে হোস্ট `vulkaninfo` ডিভাইসের নামও দেখায়, তাই জিপিইউ রিপোর্ট আর শুধু `glxinfo`-এর উপর নির্ভর করে না।

- যে `Termux` মিরর গতিপরীক্ষায় উত্তর দেয় কিন্তু আসল নবায়নে সীমিত করে (এইচটিটিপি ৪২৯, "repository is not signed"), তা আর ইনস্টলেশন থামায় না: প্যাকেজ ধাপ এখন রানের মধ্যে ব্যর্থ প্রতিটি মিরর মনে রাখে, পরের মাপা মিররে সরে যায়, অল্প বিরতি নেয় এবং আবার চেষ্টা করে — রিপোজিটরি রিফ্রেশ, আপগ্রেড, `X11` রিপোজিটরি, `apt-get` মেরামত পথ ও মূল প্যাকেজ বিকল্প সব ক্ষেত্রে। ভিপিএন বা হাতে `termux-change-repo` লাগে না; সমস্যা-সমাধান পাতায় বিস্তারিত দেখুন।

- নেটিভ ডেস্কটপের `About` ডায়ালগ এখন আসল `GPU`-র নাম দেখায়। আপস্ট্রিম `xfce4-about` `Termux:X11`-এ রেন্ডারার চিনতে পারে না বলে "GPU: Unknown" দেখাত, অথচ `tx info` `Zink` রুটের কথা বলত; এখন `tx gui` সেই বাইনারি ছায়া দিয়ে `Ternux` ডায়ালগ (`lib/ternux-about.py`) বসায় যা একই ক্ষেত্রগুলো চলমান সিস্টেম থেকে পড়ে, `GPU` সহ — `glxinfo`/`vulkaninfo` থেকে। আপস্ট্রিম বাইনারি `xfce4-about.real` হিসেবে থাকে (`TERNUX_XFCE_ABOUT_REAL=1` ছায়া এড়ায়) এবং হোস্ট-সিএলআই আনইনস্টল তা ফিরিয়ে আনে।
- `tx info`/`tx doctor`-এর রেন্ডারার উত্তর আর কোনো চলমান অতিথির ওপর নির্ভর করে না: অতিথি পরীক্ষা রেন্ডারার চিনতে না পারলেও নেটিভ `Termux:X11` ডেস্কটপ চললে হোস্ট নিজের `glxinfo` দিয়ে একই রুটে জিজ্ঞেস করে। হোস্টের `glxinfo` যাতে থাকে, সেজন্য হোস্ট মূল প্যাকেজ সেট ও নেটিভ-`GUI` প্যাকেজ প্রস্তাবে `mesa-utils` যোগ হয়েছে।

- প্যাকেজ ধাপ আর নীরবে ব্যর্থ হয় না, সেরে-ওঠা ধাপের অবস্থা দেখেও ব্যর্থ হয় না: `X11` ও `TUR` রিপোজিটরি আলাদাভাবে বসে (`tur-repo` ঐচ্ছিক, শুধু সতর্ক করে), মূল প্যাকেজ আবার চেষ্টার আগে অর্ধেক-গোছানো `dpkg` গোছানো শেষ হয়, আর ধাপটি বিচার হয় তার শেষ যাচাইয়ে — সব প্রয়োজনীয় বাইনারি আছে কি না ও ডাউনলোড সরঞ্জাম চলে কি না। তবু ব্যর্থ ধাপ থাকলে তার নাম সতর্কবার্তা বা ব্যর্থতায় লেখা থাকে, খালি অবস্থা-সংখ্যা নয়।
- ইনস্টলেশনের সময় ক্যামেরা/মাইক্রোফোন অনুমতির জন্য আর চুপচাপ `Enter`-এর অপেক্ষা হয় না: ইনস্টলার স্পষ্ট লিখে দেয় যে অ্যান্ড্রয়েডের ডায়ালগ এসেছে, আর সেখানে `Allow`-এ ট্যাপ করলেই ইনস্টল নিজে থেকে এগিয়ে যায় (অনুমতি অপেক্ষার সীমা পর্যন্ত বারবার যাচাই হয়)। টার্মিনালে `Enter` চাপলেও তৎক্ষণাৎ আবার যাচাই হয়। অ্যান্ড্রয়েড পাশ কাটানো যায় না — কোনো অ্যাপ নিজে রানটাইম অনুমতি দিতে পারে না — তাই ট্যাপটা মানুষেরই থাকে, তবে আর কিছুই লাগে না।

- Adreno ফোনে `tx gui` এখনো VirGL সেট হওয়ার সমস্যা ঠিক করা হয়েছে: সংরক্ষিত backend state হলো guest launcher-এর সর্বশেষ সিদ্ধান্ত, আর guest-এর VirGL সিদ্ধান্ত native desktop-কেও VirGL-এ ফেলত ও host Freedreno ICD-এর offer বন্ধ করে দিত। এখন KGSL device-এ native desktop সবসময় Zink নেয় (mfac-mesa আগের মতোই সুযোগমতো), probe downgrade শুধু non-Adreno device-এর জন্য রইল।
- Native XFCE ডেস্কটপ থেকে লগ আউট করলে Ternux Manager উইন্ডো ও native Termux:X11 display এখন সেশনের সঙ্গেই বন্ধ হয়, তাকে ধারণ করা ডেস্কটপ শেষ হওয়ার পরও `:0`-তে Manager খোলা থাকত না। `tx gui stop`-এ কোনো বদল নেই।

- পাসওয়ার্ড-ছাড়া ইনস্টল Debian-এ guest root-password ধাপে থেমে যাওয়ার সমস্যা ঠিক করা হয়েছে: `pam_unix` root-এর খালি পাসওয়ার্ড নেয় না ("No password has been supplied"), তাই এখন PAM অস্বীকার করলে account lock (`usermod -L`) fallback ব্যবহার হয়। `tx password off`-ও একই per-account clearing ব্যবহার করে।

- ইনস্টল এখন প্রথমে জিজ্ঞেস করে আদৌ পাসওয়ার্ড ব্যবহার করবেন কিনা। "না" বললে — অথবা `--no-password` / `--password-mode none` দিলে — স্টার্টআপ পাসওয়ার্ড ছাড়া ও গেস্টের `sudo` পাসওয়ার্ডলেসভাবে ইনস্টল হয়; বাছাইটি সংরক্ষিত হয় এবং পরের ইনস্টলগুলো তা রাখে। ইনস্টলের পর পুরো ডিভাইসের মোড বদলাতে বা জানাতে `tx password on`, `off` ও `status`; `tx password sudo` তার গেস্টের জন্য পাসওয়ার্ড আবার চালু করে, আর `tx guest install` (উইন্ডো, `tx tui` ও `tx web`)-এও একই `--no-password` বাছাই আছে।
- Adreno device-এ নেটিভ ডেস্কটপ (`tx gui`) VirGL-এ পড়ে যাওয়ার সমস্যা ঠিক করা হয়েছে: হোস্টের Freedreno Vulkan ICD (`mesa-vulkan-icd-freedreno` ও `vulkan-tools`) এখন অনুপস্থিত হলে ইনস্টল হয় বা নাম বলা হয়, প্যাকেজ ধাপ এমন device-এ প্রতিটি non-VirGL রুটের জন্য তা ইনস্টল করে, আর Vulkan probe Termux-এর রিপোর্ট করা Freedreno/Turnip ড্রাইভারের নাম চিনতে পারে।
- `docs/next/schemas`-এর পুরোনো ডুপ্লিকেট manager স্কিমা ও ডুপ্লিকেট ছোট APT feasibility নোট অবসর দেওয়া হয়েছে; টেস্ট এখন `docs/next/architecture/schemas`-এর ক্যানোনিকাল স্কিমা (`public/schemas`-এ প্রকাশিত) ব্যবহার করে, যা manager আসলে যা পাঠায় তার সঙ্গে মিলিয়ে দেওয়া হয়েছে (`features`, `clients`, `argument_kind`)।

## [৩.৬.০] — ২০২৬-১২-২৩

- ইনস্টলেশন যা জানার সব শুরুতেই জিজ্ঞেস করে, শুরু হওয়ার পরে আর কিছু চায় না। মাইক্রোফোন ও ক্যামেরার অনুমতি আগে শেষ দিকে চাওয়া হতো এবং উত্তরের জন্য থেমে থাকত; এখন "Plan ready"-এর ঠিক পরেই চাওয়া হয়, প্রতিটির জন্য সর্বোচ্চ দুই মিনিট অপেক্ষা করে এবং ইনস্টলেশন কখনো আটকায় না। `--yes` বা টার্মিনাল ছাড়া চালালে জিজ্ঞেস করা হয় না।
- `tx mic` ও `tx cam` এখন টার্মাক্স:এপিআই-এর কাছে শুধু অবস্থা জানতে চায়: কোনো শব্দ রেকর্ড হয় না, ছবিও তোলা হয় না। অনুমতি না দিলেও আগে "দেওয়া হয়েছে" দেখাত, সেটাও ঠিক হয়েছে।
- ঐচ্ছিক সফটওয়্যার আর গেস্টের sudo পাসওয়ার্ডের জন্য থামে না। সেলেস্টিয়া ও স্টেবল ডিফিউশনের লাইব্রেরি গেস্টের root হিসেবে বসে, ওপেনক্ল ও হার্মিসের দরকারি প্যাকেজ আগেই বসানো হয়, আর বাইরের ইনস্টলারগুলো প্রশ্ন করার মতো কোনো টার্মিনাল পায় না। টার্মাক্সের কোনো প্যাকেজের কনফিগারেশন ফাইল বদলানো থাকলে প্রশ্ন না করে আগেরটাই রাখা হয়।
- প্রতিটি অপারেশন এখন সরাসরি `tx COMMAND`, মাঝখানে `manager` নেই: `tx guests`, `tx backup create`, `tx schedule list`, `tx app list`। নেটিভ উইন্ডো, টার্মিনাল `UI` ও ব্রাউজার একই কমান্ড চালায় ও দেখায়। `tx start`, `tx stop` ও `tx status` আগের মতোই ডেস্কটপের জন্য; ঐচ্ছিক ব্যাকগ্রাউন্ড পরিষেবা এখন `tx service`। পুরোনো স্ক্রিপ্ট, `crontab` ও `boot` ফাইলের জন্য `tx manager COMMAND` এখনো চলে।
- `tx tui` নতুন করে বানানো হলো। এটি সঙ্গে সঙ্গে খোলে, শুধু খোলা ট্যাবের তথ্য পেছনে পড়ে এবং কমান্ড চলার সময়ও সাড়া দেয়। ডেস্কটপ, প্রোগ্রাম, ব্যাকআপ, `job`, পরিষেবা, সেটআপ ও পরীক্ষার সাতটি ট্যাব, অষ্টমটিতে সব অপারেশন ও খোঁজা, আর প্রতিটি সারির পেছনের `tx` কমান্ড দেখা যায়।
- `tx info` দ্রুত হলো: পরীক্ষাগুলো পাশাপাশি চলে, আর দুটি গ্রাফিক্স পরীক্ষার উত্তর এক দিন মনে রাখা হয়, যদি না সংশ্লিষ্ট কিছু বদলায় (`--refresh` আবার চালায়)।
- অ্যান্ড্রয়েড উত্তর না দিলে `tx info` ও `tx doctor` `Termux:API`, `Termux:Boot` ও `Termux:Styling`-কে ইনস্টল নেই বলত, তা ঠিক করা হলো। এখন ডেটা ডিরেক্টরি দিয়েও খোঁজা হয়, আর যাচাই করা না গেলে সেটাই জানানো হয়।
- নেটিভ টার্মাক্স ডেস্কটপ ইনস্টল করলে একটি ওয়েব ব্রাউজার ও সিন্যাপটিক প্যাকেজ ম্যানেজারও বসে, এবং টার্মাক্সের নিজস্ব ভান্ডারের দরকারি প্রোগ্রামের তালিকা আসে। `--native-apps` ও `--no-native-gui` দিয়ে আগেই উত্তর দেওয়া যায়, আর একাধিক গেস্টেও একবারই জিজ্ঞেস করা হয়।
- ওই ৪১টি প্রোগ্রামের জন্য `tx app list`, `install` ও `remove` যোগ হলো, প্রতিটি ক্লায়েন্টে। এখন মোট ৮৯টি অপারেশন।
- টার্মাক্স ডেস্কটপের কোনো প্রোগ্রাম বা প্যাকেজ ইনস্টল না হলে গেস্টের ইনস্টল আর থামে না।
- `tx -h` কাজ অনুযায়ী সাজানো, প্রতিটি কমান্ডের নিজস্ব `-h` আছে, `tx guides`-এ প্রতিদিনের ব্যবস্থাপনা যোগ হলো, আর `tab` চাপলে সব কমান্ড পাওয়া যায়।
- নেটিভ উইন্ডো, `tx tui`, `tx web` ও স্ক্রিপ্ট থেকে নিজের বাছাই করা সফটওয়্যার ও পাসওয়ার্ড দিয়ে গেস্ট ইনস্টল করা যায়। `tx guest install` এখন `--workloads` ও `--passwords-stdin` নেয়, `tx workload list` বাছাইগুলো দেখায়, আর পাসওয়ার্ড না থাকলে কিছু ইনস্টল হওয়ার আগেই তা জানানো হয়। পাসওয়ার্ড কখনো আর্গুমেন্ট হিসেবে পাঠানো হয় না।
- `tx job cancel` যোগ হলো; এটি ব্যাকগ্রাউন্ড জব ও তার চালু করা প্রসেস শেষ করে। তিনটি ক্লায়েন্ট থেকেই বেশিরভাগ চলমান অপারেশন থামানো যায়। যে জবের প্রসেস মেরে ফেলা হয়েছে তা আর চিরকাল চলমান দেখায় না, `INTERRUPTED` দেখায়।
- নির্ধারিত `job` এখন আপনার নিজের স্ক্রিপ্ট চালাতে পারে (SCHED-001)। `tx schedule scripts` সেগুলো দেখায় ও অনুমোদন করে; বদলানো স্ক্রিপ্ট আবার অনুমোদন না করা পর্যন্ত চলে না। `schedule cancel` ও `schedule preview` যোগ হলো, একসাথে সর্বোচ্চ দুটি `job` চলে, আর চলমান `job` মোছা যায় না।
- `tx guest install` "tnx_install: command not found" দিয়ে ব্যর্থ হওয়া ঠিক করা হলো; এতে ইনস্টল উইজার্ডও কাজ করত না।
- `tx install --yes` ডিভাইসের আগের স্টার্টআপ পাসওয়ার্ড বদলে দিত, তা ঠিক করা হলো।
- ইনস্টলের মোট ধাপের সংখ্যা ঠিক করা হলো, এবং আবার শুরু করা ইনস্টল এখন `--workloads` ও `--with-native-gui` মানে। ব্যবস্থাপক দিয়ে ইনস্টলে শুধু ঐচ্ছিক সফটওয়্যার ব্যর্থ হলে গেস্ট প্রস্তুত বলে সতর্কবার্তাসহ জানানো হয়।
- `schedule list` বা `schedule history` চালানোর মুহূর্তে শুরু হওয়া `job` বাদ পড়া, `cron enable`/`disable`-এ বদলানো নাম বা সময় হারিয়ে যাওয়া, এবং `cron` না মানলেও `5/10` গ্রহণ করা ঠিক করা হলো।
- ব্যাকআপ মাঝপথে থেমে গেলে অসম্পূর্ণ ফোল্ডার থেকে যাওয়া ঠিক করা হলো।
- প্রতিটি অপারেশন এখন নেটিভ উইন্ডো, টার্মিনাল `UI` ও ব্রাউজার থেকে চালানো যায় (GUI-005)। `tx gui`-তে `Operations` পাতা, `tx tui`-তে `ALL OPERATIONS` তালিকা এবং `tx web`-এ `Operations` অংশ আছে। তিনটিই একটি টেবিল ব্যবহার করে, `lib/manager_actions.py`, যা পরীক্ষায় `CLI`-র নিজের তালিকা ও `parser`-এর সাথে মেলানো হয়। প্রতিটি পরিবর্তনের আগে সম্মতি চায় এবং উত্তর দেখায়। ব্রাউজার থেকে ব্যবস্থাপক পরিষেবা চালু বা বন্ধ করা যায় না।
- আরও ১৬টি অপারেশন যোগ হলো, এখন মোট ৭৯টি: `manager.backend.detect`/`.update`, `manager.distro.list`/`.search`/`.image_install`, `manager.extension.install`/`.remove`/`.repair`, `manager.logs.show`, `manager.profile.compare`, `manager.schedule.run`/`.history`, `manager.storage.policy`, `manager.update.run` এবং `manager.wallpaper.current`/`.refresh`। `tx distro list --json` ও `tx profile compare --json` এখন সত্যিকারের তথ্য দেয়।
- `tx schedule run` ও `schedule history` যোগ হলো। প্রতিটি রান রেকর্ড হয়, আগের রান চলতে থাকলে নতুনটি বাদ যায়, আর `Termux` বন্ধ হয়ে মাঝপথে থেমে যাওয়া রান `INTERRUPTED` হিসেবে চিহ্নিত হয়। নির্ধারিত `job` এখন হেলথ চেক বা আপডেট চেকও চালাতে পারে।
- কোনো ক্লায়েন্টের জন্য তালিকায় নেই এমন অপারেশন এখন শুধু লুকানো নয়, প্রত্যাখ্যান করা হয়।
- নতুন ইনস্টলে `tx gui`, `tx tui`, `tx web` ও `tx service serve`-এর দরকারি ফাইল না থাকা ঠিক করা হলো: ইনস্টলার শুধু শেল মডিউল কপি করত, আর APT প্যাকেজের তালিকায় উইন্ডো, টার্মিনাল `UI` ও পুনরায় চেষ্টা নিরাপদ রাখার মডিউল ছিল না।
- পরিষ্কার `Termux`-এ `tx gui` চালু না হওয়া ঠিক করা হলো: `xfdesktop`, প্যানেল ও সেটিংস ডেমন কখনো ইনস্টল হতো না, আগে `x11-repo` চালু করা হতো না, এবং প্যাকেজ ইনস্টলের প্রস্তাবে রাজি হলেও কিছু ঘটত না।
- `tx -h` এখন প্রতিটি কমান্ড ও প্রতিটি ব্যবস্থাপক অপারেশন দেখায়, এবং একটি পরীক্ষা তা নিশ্চিত রাখে।
- `Management API`-তে আরও নয়টি অপারেশন যোগ হলো (GUI-005): `manager.extension.list`, `manager.update.check`, `manager.repair`, `manager.logs.clear`, `manager.storage.grant`/`.revoke` এবং `manager.profile.list`/`.load`/`.save`। কোনো কাজ শুরুর আগেই `storage` পাথ ও প্রোফাইলের নাম যাচাই হয়, আর পরিবর্তনকারী অপারেশনগুলো `--idempotency-key` নেয়। `tx extension list`, `tx logs clear`, `tx update check` ও `tx storage`-এর পরিবর্তনগুলো এখন সত্যিকারের JSON দেয়।
- ব্রাউজার Control Center-এর অবস্থা লোড না হওয়া ঠিক করা হলো: `manager.info` ও `manager.state` তার `snapshot`-এর তালিকায় ছিল, কিন্তু তাদের উত্তরের ধরন `snapshot` গ্রহণ করে না।
- `--json` দিয়ে চালানো কমান্ড ব্যর্থ হলে `stdout` খালি থাকা ঠিক করা হলো। এখন প্রতিটি ব্যর্থতা কারণসহ একটি JSON ডকুমেন্ট দেয়: `tx ...`-এর জন্য `manager.error`, অন্যগুলোর জন্য `error`। `tx logs show --json` আর লেখা দুবার `escape` করে না।
- GTK ইনস্টল উইজার্ড ইনস্টল শুরু হতেই অগ্রগতির জানালা বন্ধ করে দিত এবং শেষ হওয়া `job` চিনতে পারত না; দুটোই ঠিক করা হলো। এখন এটি GTK থ্রেডের বাইরে অবস্থা পড়ে, এবং ইনস্টল চলতে থাকলেও জানালা বন্ধ করা যায়।
- `--`-এর পরের `--json`, `-h`, `-y` ইত্যাদি `flag` গেস্ট কমান্ডের বদলে Ternux নিয়ে নিত, যেমন `tx distro exec debian -- node --version`; এটি ঠিক করা হলো।
- `crontab` না থাকলে বা পরিবর্তন না নিলেও নির্ধারিত `job` চালু হিসেবে রেকর্ড হতো, এবং মান ছাড়া `schedule create --id` আটকে যেত; দুটোই ঠিক করা হলো। ডিভাইসের থেকে আলাদা `--timezone` `cron` প্রয়োগ করে না; কমান্ডগুলো এখন তা জানায়।
- ম্যানেজার আবার ঠিক হওয়ার পরও `tx tui`-তে "Could not read manager state" বার্তা থেকে যাওয়া, `manager.backend.set`-এর `llvmpipe` গ্রহণ করা (যা এটি সেট করতে পারে না), এবং `tx extension install`-এর ইনস্টল-পরবর্তী নোট না দেখানো ঠিক করা হলো।
- সাইট `build`-এর জন্য `domutils` সংস্করণ 4.1.2-এ আনা হলো, ফলে `svgo`-র মাধ্যমে `npm audit` যে চারটি গুরুতর সতর্কতা দেখাত তা আর নেই। ফোনের `CLI`-তে কোনো `npm` নির্ভরতা নেই, তাই সেটি কখনো আক্রান্ত ছিল না। `CI` এখন বিন্যাস যাচাইয়ের আগে সাইটের সোর্স নিজে ঠিক করে নেয় না, তাই অবিন্যস্ত পাতা থাকলে যাচাই ব্যর্থ হয়।

- বাকি `CLI`-only কমান্ডগুলোকে একটিই `typed` `Management API`-র অধীনে আনা শুরু হলো (`GUI-005`), যাতে `GTK`, টার্মিনাল ও ব্রাউজার `client` সেগুলোতে পৌঁছাতে পারে, প্রতিটি আলাদা top-level কমান্ডে `shell out` না করে। এই ব্যাচে নয়টি read-only অপারেশন যোগ হলো -- `manager.info`, `manager.state`, `manager.benchmark`, `manager.backend.show`, `manager.gpu.show`, `manager.theme.show`, `manager.wallpaper.list`, `manager.profile.show` ও `manager.logs.list` -- প্রতিটি ঠিক সেই function-এ delegate করে যা তার `tx <command>` রূপ আগে থেকেই চালায়, ফলে প্রতি কমান্ডে একটিই implementation ও একটিই `JSON` আকার থাকে। `tx storage status`, `tx extension list` ও `tx update check` ইচ্ছাকৃতভাবে বাদ রাখা হলো: এগুলো আজ কোনো `JSON`-ই দেয় না, তাই registry-তে আনলে `client` অপাঠযোগ্য টেক্সট পেত; registry-তে আসার আগে এদের `JSON` output দরকার। এছাড়া `tx storage status`/`tx storage list`-এ `JSON` output যোগ করা হলো (যার আগে কোনোটিই ছিল না) এবং `manager.storage.status`/`manager.storage.list` হিসেবে register করা হলো; মানুষের-পাঠযোগ্য টেক্সট output অপরিবর্তিত আছে। দ্বিতীয় ব্যাচে `manager.verify`, `manager.theme.list`/`.set`, `manager.backend.set` ও `manager.wallpaper.set` যোগ হলো, প্রতিটির সত্যিকারের `argument-kind` চুক্তি সহ (`backend` নাম সমর্থিত তালিকার সাথে যাচাই হয়; `theme` ও `wallpaper` নাম ছোট identifier হতে হয়), ফলে ভুল মান কোনো handler চালু হওয়ার আগেই প্রত্যাখ্যাত হয়।
- `tx tui` যোগ করা হলো -- `CLI`, নেটিভ GTK উইন্ডো ও ব্রাউজার Control Center যে একই typed Management API ব্যবহার করে, এটি তারই টার্মিনাল client। পাইথনের `stdlib` `curses`-এর উপর তৈরি, তাই কোনো নতুন dependency লাগে না এবং সাধারণ `SSH` সেশনেও চলে যেখানে কোনো `X11` client চলে না। এটি গেস্ট, manager service ও `Termux:Boot` অটোস্টার্ট, `SSH`, ব্যাকআপ, নির্ধারিত `job` ও diagnostics পরিচালনা করে, ইনস্টলারের নিজস্ব `TERNUX` wordmark দেখায়, এবং manager যেসব অপারেশন এই client-কে দেয় না সেগুলো লুকিয়ে না রেখে ম্লান করে দেখায়। `tests/tui_cli.sh` এটিকে সত্যিকারের `PTY`-তে চালায়, যাচাই করে যে এটি গেস্ট state-এ কেবল `tx ...` দিয়েই পৌঁছায় (কখনো `proot-distro` বা state ডিরেক্টরি দিয়ে নয়), এবং যাচাই করে যে এর wordmark ইনস্টলারের থেকে আলাদা হয়ে যায়নি।
- ব্রাউজার Control Center-এর প্রধান কমান্ড-নাম হিসেবে `tx web` যোগ করা হলো, এবং `tx gui`-কে নিজস্ব `tx -h` tree row ও `tx gui -h` help text দেওয়া হলো। `tx gui` একটি সত্যিকারের, কর্মক্ষম কমান্ড হয়েও `tx -h`-এ কোথাও ছিল না এবং `tx gui -h` বলত "No help available", আর `tx control`-এর এক-লাইনের entry কখনোই বলত না যে এটি একটি web UI খোলে -- ফলে দুটি client-এর কোনোটিই help output থেকে খুঁজে পাওয়া যেত না। `tx control` পুরোনো প্রকাশিত নাম হিসেবে কাজ করতে থাকবে।
- নেটিভ GTK Manager-এর "Install guest…" ও "New job…" বোতাম কাজ না করা ঠিক করা হলো: দুটোই এমন একটি `Gtk.Dialog` subclass খোলে যা `self.window` assign করত, যা `GtkDialog`-এর নিজস্ব read-only `window` struct field-এর (তার parent `GtkWindow`) সাথে সংঘর্ষ করে ও `RuntimeError: field is not writable` ছোঁড়ে। GTK signal handler-এর ভিতরে ছোঁড়া হওয়ায় PyGObject সেটি print করে চলতে থাকত, তাই বোতামগুলো শুধু মরা দেখাত। `Gtk.Box`-ভিত্তিক section গুলো অক্ষত ছিল, তাই কেবল এই দুটি dialog-ই ভেঙেছিল।
- নেটিভ GUI-র stderr আর ফেলে দেওয়া হয় না। `tx gui` উইন্ডোটি `>/dev/null 2>&1` দিয়ে চালু করত, ফলে উপরের exception-এর কোনো প্রমাণ কোথাও থাকত না; এখন output যায় `$TERNUX_LOG_DIR/gui.log`-এ।
- নেটিভ GTK Manager-এর মারাত্মক unresponsive হয়ে যাওয়া ঠিক করা হলো: প্রতিটি section-এর periodic `refresh()` তার `tx ...` subprocess call গুলো GTK main thread-এ synchronously চালাচ্ছিল, ফলে যথেষ্ট section জমে যাওয়ার পর (status, displays, boot, ssh, schedule, backup) একটি মাত্র ৫-সেকেন্ডের refresh tick কয়েক সেকেন্ডের জন্য UI block করে দিত। সব refresh এখন worker thread-এ চলে ও `GLib.idle_add` দিয়ে result apply করে, এবং `tests/gui_cli.sh`-এ একটি `AST`-ভিত্তিক regression guard যোগ হলো যা কোনো section-এর `refresh()` thread ছাড়া CLI helper call করলে fail করবে।
- `tx backup remove BACKUP_ID` (`manager.backup.remove`) যোগ করা হলো -- `backup create`/`restore`-এর অনুপস্থিত সঙ্গী; আগে কোনো ব্যাকআপ `archive` মোছার কোনো সমর্থিত উপায়ই ছিল না। এটি `ID`-র গঠন যাচাই করে (path traversal reject করে), `backup create`-এর মতোই একই `flock` নেয়, অন্য কোনো ব্যাকআপ কখনো স্পর্শ করে না, এবং GTK Manager-এ প্রতি ব্যাকআপের পাশে একটি Remove বোতাম (confirmation dialog সহ) হিসেবে এসেছে।
- নেটিভ GTK Manager-এ একটি Backup section যোগ হলো (inventory, Create backup, Recover, এবং প্রতি ব্যাকআপে Restore/Remove), এবং `manager.backup`/`.create`/`.recover`/`.restore`-কে `gtk` client-এর জন্য tag করা হলো যাতে সেগুলো ওখানে পৌঁছানো যায়।
- GTK Manager-কে একটি Services/System sidebar ও scrolled content area-র পিছনে পুনর্বিন্যাস করা হলো, আগের মতো একটিই লম্বা always-visible column-এর বদলে -- Backup ও Schedule যোগ হওয়ার পর সেটি অনেক ফোনের স্ক্রিনের চেয়েও লম্বা হয়ে যাচ্ছিল।
- GTK Manager-এ guest row গুলো এখন assigned display number অনুযায়ী সাজানো হয় (debian :1, ubuntu :2, kali :3, alpine :4), `CLI`-র alphabetical ordering-এর বদলে, যা display কলামটিকে ভুল-নম্বরযুক্ত দেখাচ্ছিল।
- `WINDOWFIT-001`: reference device-এ সরাসরি dynamic resize/constrain behavior verify করা হলো, `xdotool`/`xwininfo`/ImageMagick `import` দিয়ে একটি live desktop session-এর উপর driven -- একটি real terminal window ইচ্ছাকৃতভাবে off-bounds ও oversized করে দেখা হলো, daemon-এর নিজস্ব log দিয়ে confirm করা হলো যে এটি reactively live work area-র মধ্যে আবার reclamp হয়েছে, এবং screenshot দিয়ে confirm করা হলো Green-themed border/title bar সঠিকভাবে render হচ্ছে। Physical device rotation আলাদাভাবে test করা হয়নি (daemon-এর code path দুটোর জন্যই identical), তাই এটিই এখনো খোলা থাকা একমাত্র nuance।
- `SECURITY-006`: `docs/project/KDF-MIGRATION-ADR.md`-র §৭-এ উল্লেখ করা তিনটি reference-device evidence gap-এর দুটি বন্ধ করা হলো -- একটি clean idle-baseline latency pass এবং একটি repeated-login stability pass (৫০/৫০ সঠিক, ১০/১০ ভুল-পাসওয়ার্ড reject) real production `_tnx_argon2_hash`/`_tnx_argon2_verify` function দিয়ে, প্লাস একটি sustained higher-duty-cycle thermal check (৭১৭ run/১২০ সেকেন্ড, +১.৪°C, throttle-warning threshold-এর অনেক নিচে)। একটি explicit memory-pressure run-ই এখন একমাত্র বাকি evidence item।
- Manager উইন্ডোতে নতুন নেটিভ GTK Scheduled Jobs প্যানেল (SCHED-001) যোগ হলো: `manager.schedule.list` যা রিপোর্ট করে সেই প্রতিটি job-এর তালিকা, `manager.schedule.create` wrap করা একটি "New job…" ডায়ালগ, এবং প্রতি job-এর enable/disable/remove (remove একটি modal ডায়ালগে নিশ্চিত করতে হয়) -- বিদ্যমান SSH প্যানেলের CLI-wrapping প্যাটার্নকে অনুসরণ করে।
- `tx boot enable`-এর তৈরি করা Termux:Boot স্ক্রিপ্ট এখন রিবুটের পর `cronie`-র `crond`-ও চালু করে দেয় যদি সেটি আগে থেকে ইনস্টল করা থাকে, manager service চালু হওয়ার আগেই -- ফলে `cron enable`/`schedule enable` দিয়ে চালু করা কোনো job রিবুটের পরও চলতে থাকে; এটি কখনো `cronie` ইনস্টল করে না।
- Termux:API-র companion-app detection (`cmd`/`pm package path`, `list packages` fallback শোহ) `lib/detect.sh`-এ একটি শেয়ার করা `tnx_detect_android_app_installed()` helper-এ সাধারণীকৃত হলো, এবং এর উপর ভিত্তি করে Termux:Boot ও Termux:Styling companion-app detection যোগ হলো। `tx info` এখন একটি Companions অংশ দেখায় যা এই তিনটি app প্লাস `termux-api` ও `termux-x11` package রিপোর্ট করে।
- নতুন টাইপড, mutating `manager.guest.uninstall` অপারেশন যোগ করা হলো (start/stop/restart-এর মতোই guest-name-plan/idempotency-key/`PLAN_STALE` চুক্তি মেনে), যা `tx distro uninstall NAME --yes` wrap করে; `lib/ternux-gui.py`-র নেটিভ Manager উইন্ডোতে প্রতিটি গেস্টের জন্য uninstall বোতাম যোগ হলো, রান হওয়ার আগে একটি ডায়ালগে নিশ্চিত করতে হয় (GUI-002 Phase D স্লাইস ১)।
- Crimson theme সম্পূর্ণভাবে সরানো হলো; এখন থেকে Green-ই একমাত্র theme (THEME-002, Crimson-removal অংশ)।
- Termux:API companion-app শনাক্তকরণ শক্তিশালী করা হলো — `pm`/`cmd list packages` fallback ও দীর্ঘ timeout যোগ হলো, যেসব ডিভাইসে `path` subcommand-এর binder call fail/timeout হচ্ছিল তাদের জন্য।
- `tx info`-এর CPU core সংখ্যা ঠিক করা হলো — `nproc`/`/proc/cpuinfo`-এর online-only count-এর বদলে `/sys/devices/system/cpu/possible` (kernel-এর জানা প্রতিটি core) পড়া হয়, যা power-gated big.LITTLE cluster-যুক্ত ডিভাইসে কম সংখ্যা দেখাচ্ছিল।
- ৩০টা wallpaper (১৫ concept × Green/Crimson) গ্যালারি বদলে ৫টা নতুন Green-only concept যোগ হলো (WALLPAPER-002): Infinite Computing, Cosmic Perspective, Digital Nature, Workstation in Your Pocket, Connected World।
- Green theme-এর চারটা CSS file ও দুটো native GTK app-এর inline stylesheet-এ consistent keyboard-focus outline যোগ হলো (THEME-002 polish pass) — ইতিমধ্যে thorough theme-এ পাওয়া একমাত্র real gap।
- `tx -h`/`tx manager -h`-এ ৩১টা registered `tx manager` operation-ই document করা হলো (HELP-001) — আগে ১৩টা missing ছিল (`boot`, `doctor`, `guest start/stop/restart/uninstall`, `job status`, `schedule list`, `start/stop/restart` daemon trio), যদিও সবগুলো কাজ করত। `tests/manager_help.sh` এখন `lib/manager.sh`-এ registered প্রতিটি operation help text-এর বিরুদ্ধে regression-guard করে।
- Default fresh install-এ `tx gui` fail করার সমস্যা ঠিক করা হলো (GUI-003): এখন শুধু `pkg install` hint দেখিয়ে exit করার বদলে একটা confirm (default yes) দিয়ে missing native-GUI dependency সাথে সাথে install করার option দেয়। Base install phase ঐচ্ছিক-ই থাকে, তাই যারা কখনো `tx gui` চালায় না তাদের install size অপরিবর্তিত থাকে।
- Native Manager window-এ একটি GTK SSH management panel যোগ হলো (GUI-004): status (installed/running/port/enrolled-key count), Start/Stop, এবং নতুন public key enroll করার জন্য একটা entry field — বিদ্যমান `tx ssh`/`.enroll`/`.start`/`.stop` CLI operation-ই wrap করে, যেগুলো এখন GTK-এর জন্যও tagged।
- Native GTK Welcome Center পরিমার্জন করা হলো (WELCOME-001): এর subtitle এখন hardcoded line-এর বদলে real live backend/renderer ও installed-guest-count তথ্য দেখায়, এবং section separator visual layout আরও পরিষ্কার করে।
- Camera/mic permission UX পরিমার্জন (PERM-001): Ternux Camera-র permission-error message-এর সাথে এখন শুধু static instruction-এর বদলে একটা one-click "Retry after granting permission" button আসে; Ternux Sound Recorder-এর বিদ্যমান retry path (main action button) এখন নিজের hint text-এ explicit ভাবে বলা আছে।
- GUI-002 Phase D-র বাকি অংশ, গেস্ট install wizard, সম্পূর্ণ করা হলো: নতুন typed `manager.guest.install` operation (কোনো `plan_id` লাগে না, যেহেতু গেস্ট তো এখনো তৈরিই হয়নি) `tx install --distro NAME --resume --yes` wrap করে, start/stop/restart-এর `--background`-এ ব্যবহৃত একই durable-job যন্ত্রপাতির মধ্য দিয়ে threaded, `tnx_install`-এর নিজস্ব resumable phase loop চলার সাথে সাথে প্রতিটি real install phase রিপোর্ট করে। Native GTK Manager-এ একটা "Install guest…" button ও wizard dialog যোগ হলো (v1: ৪টা maintained profile, workload picker এখনো নেই)।
- SCHED-001-এর দ্বিতীয় স্লাইস: সাধারণ multi-job `tx schedule create|update|enable|disable|remove`, একই স্থায়ী রেকর্ড ও crontab-marker ধারার উপর ভিত্তি করে যা একক `backup-create` job আগে থেকেই ব্যবহার করত, ফলে যেকোনো CLI পথ যেকোনো job-এর উপর কাজ করতে পারে। একটি real পাঁচ-ফিল্ড cron grammar validator (প্রতিটি ফিল্ডের numeric range check, `*`/list/range/step syntax) এবং zoneinfo database থাকলে তার বিপরীতে timezone validation যোগ হলো। Job-গুলো এখনো schedulable operation-এর একটি স্পষ্ট allowlist-এ সীমাবদ্ধ (আজ কেবল `manager.backup.create`) — কখনোই কোনো arbitrary command নয়। Concurrency/missed-run policy, run-now/cancel, run history ও script-job provider এখনও বাকি; দেখুন `docs/project/REQUIREMENTS-TRACKER.md`-এ SCHED-001।

## [৩.৫.০] — ২০২৬-১২-২১

- ternuxx-কে ternux-এ একীভূত করা হলো: নেটিভ `tx manager adb/backup/ssh/cron` ডায়াগনস্টিকস (read-only প্রথমে), পরে ব্যাকআপ create/restore ও SSH/cron enable-disable-এর মতো mutating ফিচার — উৎস ব্রাঞ্চে owner review-এ পাওয়া নিরাপত্তা ত্রুটিগুলো ঠিক করার পর (PR #397)।
- পরীক্ষামূলক Hexagon HTP ও sustained Vulkan inference বেঞ্চমার্ক রিপোর্ট যোগ করা হলো, যার মধ্যে ১০-মিনিটের sustained-load থার্মাল/থ্রটলিং টেস্ট এবং background-app confound সংক্রান্ত সতর্কতা অন্তর্ভুক্ত (PR #412-#415)।
- Ternux ওয়েবসাইট তথ্য-স্থাপত্য থেকে পুনর্নির্মাণ করে rack-and-rule Linux workstation কনসোল UI-তে পুনর্ডিজাইন, তারপর প্রোডাক্ট Green কালারওয়ে-তে রিব্র্যান্ড করা হলো (PR #407-#411)।
- Ternux-এর নিজস্ব সোর্স কোড Apache License 2.0 থেকে GPL-3.0-or-later-এ পুনঃলাইসেন্স করা হলো, মূল সফটওয়্যার মুক্ত ও ওপেন সোর্স রেখেই। এই পরিবর্তনের আগে প্রকাশিত সংস্করণগুলো Apache-2.0-এর অধীনেই থাকবে; এই পরিবর্তন এখন থেকে প্রযোজ্য। সিদ্ধান্তের বিস্তারিত `docs/project/REQUIREMENTS-TRACKER.md`-এ, এবং এটি যে প্রস্তাব (PR #35) প্রতিস্থাপন করছে তা বন্ধ করা হয়েছে।
- ইনস্টলার শব্দচিহ্ন স্থির রেখে দ্রুত মসৃণ রঙ পরিবর্তন; ইনস্টল শেষে পুরো নাম মাঝখানে।
- গেস্ট X11 পরীক্ষার অপেক্ষা সীমিত এবং কালো পর্দার প্রমাণ সংগ্রহের নির্দেশনা; চালু-দেখানো কালো পর্দার কারণ এখনো যাচাইাধীন।


- অতিরিক্ত লোগো-বক্স সরিয়ে বিদ্যমান ফ্রেমে FIGlet শব্দচিহ্ন ধীরে সরানো ও পরবর্তী ধাপের কমান্ড আলাদা রঙে দেখানো।


- অস্থায়ী ব্যাজের বদলে রঙ বদলানো বর্ডারে পূর্ণ ঢালু FIGlet-ধাঁচের TERNUX শব্দচিহ্ন।
- ঐচ্ছিক সফটওয়্যার ও গেস্ট-প্রোফাইল পিকার সরু পর্দায় দীর্ঘ লেখা পরের লাইনে দেখায়; নির্বাচিত প্রোফাইলের সারাংশ ও নিয়ন্ত্রণ-নির্দেশনা সম্পূর্ণ থাকে, আর খুব ছোট টার্মিনালে স্ক্রল করা তালিকা ব্যবহৃত হয়।
- ইনস্টলার ব্র্যান্ডিং স্পষ্ট করা হয়েছে: টার্মিনাল ব্যানারটি গ্রেডিয়েন্ট ASCII ব্লক-লেটার শব্দচিহ্ন; গ্রাফিতি/বাবল-লেটার মনোগ্রাম ও স্প্রে-স্টেনসিল হলো ব্র্যান্ড অ্যাসেট, টার্মিনাল রেন্ডারার নয়।


- ইনস্টলারের শব্দচিহ্নের বদলে বর্ডারযুক্ত ASCII মনোগ্রাম ও ধীর রঙ পরিবর্তন; ছোট টার্মিনালে সংক্ষিপ্ত শিরোনাম।
- দুই ভাষার নথির তালিকা হালনাগাদ ও tracked path যাচাই যোগ করা হয়েছে।


- ড্যাশবোর্ড বন্ধ হওয়ার পরে সম্পূর্ণ ইনস্টল সারাংশ দেখায়; একক বা একাধিক
  গেস্টের নির্দেশনা একবার আসে এবং গেস্ট অনুযায়ী user/root shortcut দেখায়।
- অক্ষরের রঙে সংযত গতিশীলতা যোগ হয়েছে; no-anim দিলে তা স্থির থাকে। ধাপের
  রেখা কেবল সম্পন্ন ধাপ গোনে, চলমান শেষ ধাপকে সম্পন্ন দেখায় না।
- `tx guides`-এ শেল shortcut ব্যাখ্যা এবং দ্বিভাষিক সাইটে GPU নাম ও
  roadmap লিংক মিলিয়ে দেওয়া হয়েছে।


- বড় installer dashboard-এর wordmark নতুন করা হয়েছে। Locale/font গেস্ট
  APT থেকে সংকেত পাওয়া গেলে multi-architecture প্যাকেজের অগ্রগতিও দেখায়;
  অন্য কাজের অগ্রগতি নাও দেখা যেতে পারে।
- নেটিভ Terfetch এখন সবসময় Android লোগো দেখায়; গেস্টের লোগো অপরিবর্তিত।
- Locale/font APT প্রচেষ্টার সময় ও exit status লগ হয়। Retry-র পরে প্যাকেজ
  unpacked থাকলে ফল জানানোর আগে সীমিত সময়ে dpkg recovery ও dependency
  check চলে। ডিভাইসভেদে ধীর libc লেনদেনের কারণ এখনো যাচাই বাকি।

## [3.0.0] — ২০২৬-১১-৩০

পরবর্তী-প্রজন্মের প্ল্যাটফর্ম রিলিজ: লাইভ ডেস্কটপ থিমিং, একটি ওয়ালপেপার গ্যালারি,
ইনস্টলারে বাস্তব ডাউনলোড অগ্রগতি, একটি উন্নত লগ ভিউয়ার, একটি নেটিভ
Welcome Center, পুনর্নির্মিত ব্র্যান্ড পরিচয়, এবং একটি CLI ডিজাইন-টোকেন
ভিত্তি। Debian, Ubuntu, Kali Linux ও Alpine-ই এখনও চারটি যাচাইকৃত ডেস্কটপ
প্রোফাইল; এই রিলিজে নতুন কোনো ডিস্ট্রো সমর্থন যোগ হয়নি।

- লাইভ-সুইচেবল Green ও Crimson ডেস্কটপ থিম যোগ হয়েছে
  (`ternux theme show|list|set <Green|Crimson> [DISTRO]`), প্রতিটির
  সাথে মিলিত GTK2/3/4 ও xfwm4 অ্যাসেট সেট, প্রতি-গেস্ট নির্বাচন, এবং
  managed-section মার্কার—যাতে থিম বদলালে ব্যবহারকারীর নিজের GTK CSS
  এডিট নষ্ট না হয়।
- Wallpaper Generator, Apply Manager ও Gallery যোগ হয়েছে
  (`ternux wallpaper list|current|set|refresh [DISTRO]`): দুই
  রঙবিন্যাসে (Green ও Crimson) ১৫টি নামযুক্ত ধারণা (মোট ৩০টি ওয়ালপেপার),
  বিদ্যমান versioned-migration প্যাটার্ন পুনর্ব্যবহার করে—যাতে পুনরায়
  চালালে ব্যবহারকারীর বেছে নেওয়া ওয়ালপেপার মুছে না যায়।
- একটি progress-event bus যোগ হয়েছে এবং আসল APT ডাউনলোড/ইনস্টল
  অগ্রগতি (`-o APT::Status-Fd` দিয়ে byte/percent/package) ইনস্টলার
  ড্যাশবোর্ডের phase task row-তে যুক্ত হয়েছে—আগের সাদামাটা
  started/done/failed অবস্থার বদলে এখন লাইভ
  `<phase> - <package> <percent>%` দেখা যায়।
- Advanced Log Viewer যোগ হয়েছে (`ternux logs view [FILE]`):
  live-follow, `/` দিয়ে খোঁজ ও `n`/`N` দিয়ে পরের/আগের মিল, scrollback
  পেজিং, এবং এক্সপোর্ট (খোঁজের মিল বা পুরো বাফার), বিদ্যমান
  geometry/SIGWINCH কাঠামোর উপর তৈরি।
- প্রথম সফল GUI চালুর সময় খোলা একটি নেটিভ GTK Welcome Center যোগ
  হয়েছে, যা লাইভ Green/Crimson থিম পড়ে নিজেকে সাজায় এবং নতুন
  wallpaper/theme/log-viewer কমান্ডসহ বর্তমান কমান্ড তালিকা দেখায়; GTK
  অ্যাপটি ভুলভাবে website/zenity fallback-এর পেছনে ছিল (যা কখনো আসলে
  ট্রিগার হতে পারত না)—তা ঠিক করা হয়েছে।
- গেস্ট সেটআপে থিম অ্যাসেট প্রস্তুতি আগে সরিয়ে প্রথম-বুটের XFCE
  থিম/ওয়ালপেপার ফ্লিকার ঠিক করা হয়েছে, এবং X11-ready/XFWM4-ready/
  panel-ready/desktop-ready সীমানায় টাইমিং instrumentation যোগ হয়েছে।
- নেটিভ Terfetch-এর Workstation প্রতীক নতুন করে সাজানো হয়েছে এবং তার
  পরিচালিত-ডিস্ট্রো-লোগো ঘূর্ণনের বদলে আটটি নতুন প্রযুক্তি/বিজ্ঞান-বিষয়ক
  প্রতীক (atom, circuit, DNA, rocket, satellite, telescope, radar,
  flask) যোগ হয়েছে, সাথে Sobuj-র ব্যক্তিগত মনোগ্রামের একটি নতুন
  dense-filled-art সংস্করণ; প্রুট গেস্টে কোনো প্রভাব নেই, তারা এখনও
  নিজের ডিস্ট্রো-লোগো দেখায়। অতি সরু টার্মিনালে (যেখানে ছোট
  ব্র্যাকেট-ট্যাগও ধরে না) একটি সুরক্ষিত মনোগ্রাম-অঞ্চলসহ তিন-লাইনের
  সংক্ষিপ্ত সাজ যোগ হয়েছে।
- একটি গ্রাফিতি-ধাঁচের ব্র্যান্ড পরিচয় যোগ হয়েছে: স্প্রে-স্টেনসিল
  টেক্সচারসহ একটি বাবল-লেটার "T" মনোগ্রাম এবং পূর্ণ "TERNUX" ওয়ার্ডমার্ক।
  ওয়েবসাইটের ফেভিকন সেটে (SVG, ICO, মানসম্মত আকারের PNG) আগের জেনেরিক
  আইকনের বদলে মনোগ্রামটি, README/bn README-এর হেডারে ওয়ার্ডমার্কটি,
  এবং সফল ইনস্টল-শেষের celebration ব্যানারে মনোগ্রামের একটি ASCII
  সংস্করণ যুক্ত হয়েছে।
- থিম ও ওয়ালপেপার জেনারেটর এবং হাতে-রাখা CSS/themerc/terminalrc
  ফাইলগুলোর জন্য একটি একক প্রামাণিক Green/Crimson color-token table
  (`tools/ternux_palette.py`) বের করা হয়েছে, সাথে drift-detection
  test—যাতে ভবিষ্যতে রঙ বদলালে তিন জায়গার মধ্যে অসামঞ্জস্য নিঃশব্দে
  ঘটতে না পারে।
- CLI আউটপুটে একটি status-tag spacing অসামঞ্জস্য ঠিক করা হয়েছে, এবং
  নতুন `ternux wallpaper`, `ternux theme`, `ternux logs view` কমান্ড
  নথিভুক্ত করতে `ternux guides` নতুন করে লেখা হয়েছে।
- বিদ্যমান adaptive terminal UI (SIGWINCH/resize হ্যান্ডলিং,
  kernel-measured geometry) এবং desktop/window management (Window Fit)
  বাস্তব ডিভাইসের পরিস্থিতিতে হার্ডেন-টেস্ট করা হয়েছে; দুটোই আগে থেকেই
  ঠিক কাজ করছিল, তাই নতুন করে লেখার দরকার হয়নি।
- সম্পন্ন release gate এবং বর্তমান পরবর্তী-সংস্করণের সীমা অনুযায়ী English/Bengali project status ও document-scope inventory মিলিয়ে নেওয়া হয়েছে।
- Stale update-lock recovery-তে exit status সঠিকভাবে ফেরত দেওয়ার bug fix এবং journal-সহ/ছাড়া stale lock-এর regression test যোগ হয়েছে। Production shell source-এর জন্য ShellCheck error-level CI baseline যোগ হয়েছে।
- স্ট্যান্ডঅ্যালোন ইনস্টলারে একটি ব্র্যান্ডেড ওয়ার্ডমার্ক ব্যানার যোগ হয়েছে:
  সায়ান-থেকে-ম্যাজেন্টা গ্রেডিয়েন্ট বাবল-লেটার "TERNUX" চিহ্ন ও একটি
  ট্যাগলাইনসহ, Install Plan সারাংশের আগে একবার দেখানো হয়; পূর্ণ চিহ্নের
  জন্য খুব সরু টার্মিনালে প্লেইন-টেক্সট বিকল্প থাকে।
- ফিক্সড-রো ইনস্টলার ড্যাশবোর্ডের নিজস্ব হেডারেও একই গ্রেডিয়েন্ট ওয়ার্ডমার্ক
  এখন পুরো ইনস্টলেশন জুড়ে দেখা যায় (যথেষ্ট চওড়া টার্মিনালে), আগের মতো
  শুধু ইনস্টলের আগে একবার ঝলক দেখানোর বদলে; ওয়ার্ডমার্ক দেখানো হলে
  ড্যাশবোর্ডের পুনরাবৃত্ত প্লেইন শিরোনামের বদলে ট্যাগলাইন দেখায়।
- `tx -h`/`tx --help`-কে `tx guides`-এর মতো একই ওয়ার্ডমার্ক/ট্যাগলাইন/
  বিবরণ দিয়ে শুরু না করে একটি আলাদা “Command Reference” শিরোনাম দেওয়া
  হয়েছে, যাতে দুটো পর্দা আর সহজে গুলিয়ে না যায়।

## [Historical source tag] — ২০২৬-১১-১৯

### Android নির্ণয়

- Native Termux ADB, Shizuku `rish` ও computer ADB দিয়ে phantom-process control ব্যবহারের দ্বিভাষিক নির্দেশিকা যোগ হয়েছে। এতে shell পরিচয়, DeviceConfig sync-এর প্রভাব, যাচাই, rollback এবং বর্তমান Android 16 device observation আছে।

### ডেস্কটপ নির্ভরযোগ্যতা

- প্রকাশিত source release-এ window resize করলে ব্যবহারকারীর সরানো অবস্থান বজায় থাকে; কেবল X11 work area-এর বাইরে চলে যাওয়ার ঝুঁকি থাকলে window সরানো হয়। Geometry regression test যোগ হয়েছে এবং Debian/XFCE-এর live session-এ আচরণটি যাচাই হয়েছে।
- Ctrl zoom shortcut সঙ্গে সঙ্গে focused X11 application-এ পৌঁছায়; XFCE Terminal preference I/O-র আগেই Ternux key replay করে। Synchronous passive keyboard grab নিরাপদে event replay করতে দেয়; live Debian session-এ Ctrl+Shift+= ও Ctrl+- যাচাই এবং zoom-in/zoom-out-এর visual তুলনা হয়েছে।

### ইনস্টলার

- প্রতিটি package-manager launcher নিজস্ব নামে থাকে: Synaptic Package Manager, APK, Pacman, DNF, Zypper অথবা XBPS। Non-APT entry নিজস্ব distro tool দিয়ে refresh, upgrade, search, install, remove ও package list করে; Synaptic-এর duplicate entry লুকানো হয়।
- Guest-এ IPv6 default route আছে কি না দেখে APT চালু হয়; route না থাকলে IPv4 বেছে নেয়, আর APT operation ব্যর্থ হলে অন্য IP family দিয়ে একবার retry করে। Base bootstrap ও optional package install—দুই পথেই এটি প্রযোজ্য। Ubuntu-তে `godot` নির্বাচন এখন উপলভ্য `godot3` package-এ যায়।
- Resume এখন অনুরোধ করা optional workload set-কে সফল `extras` phase-এর পরে সংরক্ষিত set-এর সঙ্গে মিলিয়ে দেখে; তাই আগে install হওয়া guest-এ Blender বা ADT যোগ করলে phase আবার চলে। Noninteractive multi-distro install-এ দেওয়া shared startup password আর মুছে যায় না; password না দিলে আগেই স্পষ্ট error দেয়।
- ADT নির্বাচন করলে guest user-এর profile, Bash ও Zsh startup file-এ SDK, command-line tools, platform-tools এবং install করা build-tools-এর path যুক্ত হয়। `doctor` এখন `auto` GPU route-কে recommended route-এর সঙ্গে তুলনার আগে resolve করে; দুটিই Zink বেছে নিলে ভুল mismatch warning দেয় না।
- Interactive numeric multi-selection ঠিক করা হয়েছে, যাতে `Blender` + Ternux-এর `ADT Build Tools` একসঙ্গে যায় এবং পাশের workload ভুল করে toggle না হয়। Guest root হিসেবে ADT prerequisite আগে install হয়। `xvfb-run`, NumPy ও `py3-requests`-সহ `Alpine` APK Blender support যোগ হয়েছে; APT guest-এ Blender-এর bundled asset add-on-এর জন্য `python3-cattr` ও `python3-requests` যোগ হয়; musl/PRoot runtime integrated glibc ADT tool চালাতে পারে না, তাই সেখানে selector ADT reject করে। `Debian`, `Ubuntu` ও `Kali`-তে live Blender/ADT check pass; Alpine Blender pass।
- codeload URL-এ এখন সম্পূর্ণ immutable commit SHA ব্যবহৃত হয়, যাতে archive root ও যাচাই করা SHA-256 pinned source snapshot-এর সঙ্গে মেলে। Android-এর `cmd package path` query installed companion নিশ্চিত করতে না পারলে Termux:API detector এখন Termux `pm path` fallback করে; regression test false-negative পরিস্থিতি যাচাই করে।
- এক-কমান্ড ইনস্টলারে `curl` চালু না হলে বা ফাইল নামাতে ব্যর্থ হলে `wget` দিয়ে আবার চেষ্টা হয়। Standalone bootstrap ও CLI fallback একই checksum-verified source snapshot ব্যবহার করে; regression test downloader fallback এবং snapshot-এর বর্তমান code-এর সঙ্গে মিল যাচাই করে।
- বড় desktop setup script এখন Linux-এর per-argument সীমা অতিক্রম না করে stdin দিয়ে গেস্টে যায়। ইনস্টলেশন থেমে গেলে বর্তমান এক-কমান্ড installer আবার চালিয়ে অসম্পূর্ণ গেস্ট চালু করার নির্দেশনাও যোগ হয়েছে।

### টারফেচ

- স্বয়ংক্রিয় প্রারম্ভ-নিয়ন্ত্রণচিহ্ন এখন শিশু ইন্টারঅ্যাক্টিভ শেল ও টার্মিনাল সংযোগে রপ্তানি হয়, তাই প্রারম্ভিক টারফেচ আবার দেখা যায় না; চাইলে `terfetch` কমান্ডে যেকোনো সময় দেখানো যায়।
- নেটিভ টার্মাক্সে এখন অ্যান্ড্রয়েড, ছোট টার্নাক্স ওয়ার্কল্যাব চিহ্ন, পরিচালিত ১৫টি ডিস্ট্রোর লোগো অথবা বড় SOBUJ মনোগ্রাম দৈবভাবে দেখা যায়। প্রতিটি গেস্টে তার নিজস্ব স্থির ডিস্ট্রো-লোগো থাকে। টার্মিনাল সরু হলে টারফেচ লোগো ও সিস্টেমের তথ্য আলাদা সারিতে দেখায়, ফলে দুটো একে অন্যের ওপর পড়ে না। পরিবেশ, স্থাপত্য, প্যাকেজ-ব্যবস্থাপক, ভাষা-পরিবেশ, সূচনাপ্রক্রিয়া, অধিকার-স্তর ও ব্যবহারকারীর তথ্য যোগ হয়েছে; মানগুলো টার্মিনালের প্রস্থে ধরে। CLI help-এ এখন মাঝখানে টার্নাক্সের নাম, “Workstation In Your Pocket” পরিচিতি, বর্ণনা ও সংস্করণ থাকে; রঙে চিহ্নিত কমান্ড তালিকা, alias, বিকল্প ও উদাহরণ গুচ্ছ করে সাজানো হয়েছে। দ্রুত নির্দেশিকা ও সিস্টেম তথ্যে একই রঙের বিভাগ ও সারিবদ্ধ ঘর ব্যবহার হয়েছে; ডিস্ট্রো নির্দেশিকায় সাধারণ ও প্রশাসক শেলের সংক্ষিপ্ত কমান্ড দেখানো হয়েছে। Locale generation ও font-cache refresh-এ hard deadline যোগ হয়েছে, যাতে APT শেষ হওয়ার পর font ধাপে ইনস্টল অনির্দিষ্টকাল আটকে না থাকে।

### Control Center

- Installed Ternux desktop guest-এর জন্য loopback-only, confirmation-bound start/stop action যোগ হয়েছে। এতে idempotent durable job record, restart reconciliation, terminal job-এর ৩০ দিনের retention এবং display migration safety guard আছে। আংশিক implementation শুধু source-এ; প্রত্যাহার করা আগের package-এ নেই। Device browser-এ rendered UI এখনো verify হয়নি।

## [প্রত্যাহৃত source-tag release] - 2026-11-13

### Guest profile ও installer

- APT, APK, pacman, DNF, Zypper ও XBPS family-তে named guest profile, আলাদা launcher/settings, ধারাবাহিক multi-guest install এবং নাম-নির্দিষ্ট `start/stop/restart DISTRO` যোগ হয়েছে। Installer profile picker এখন optional workload-এর একই keyboard checklist ব্যবহার করে (arrow বা `j`/`k`, Space/number toggle, Enter confirm) এবং device evidence জানায়। Standalone bootstrap-এ repeatable multi-guest install-এর জন্য `--distros LIST` যোগ হয়েছে এবং help-এ তা দেখায়। দুই homepage-এর copy button-এ exact এক-লাইন installer command কপি হয়। এই release-এ Debian, Ubuntu ও Alpine-ই reference device-এ qualified desktop profile। Ubuntu snapd-safe Mozilla ESR route ও নিজস্ব distro-matched graphics stack ব্যবহার করে; অন্য recipe তৎকালীন support promise-এর বাইরে।

### Release operation

- Production Pages deploy এখন explicit `workflow_dispatch` চায়; routine source বা documentation merge live site-এ automatic deployment করবে না।

### Storage privacy

- Setup-এ Android shared storage default-এ mount বা permission request হয় না। `ternux storage grant /sdcard/Folder` দিয়ে শুধু নির্বাচিত বিদ্যমান folder নতুন guest session-এ প্রকাশ করুন; list ও revoke command-ও আছে। Generated desktop ও shell alias একই private allowlist যাচাই করে।

### ডেস্কটপ অভিজ্ঞতা

- ARM64-এর optional workload হিসেবে Celestia astronomy simulator যোগ হয়েছে। Install-এর আগে publisher-signed package metadata ও package hash যাচাই হয়; astronomy data opt-in, তাই default desktop হালকা থাকে।
- Ternux Camera এখন EXIF rotation ঠিক করে এবং phone-sized compact দুই-row layout-এ capture action দেখায়। Minimize/maximize/close-এর জন্য original বড় touch target এবং hard-coded icon path থাকা audited base app-গুলোর branded icon mapping যোগ হয়েছে। Selector-এ ১৫টি original portrait-first wallpaper থাকে।
- Base desktop ও panel-এ on-demand low-resource GTK Sound Recorder যোগ হয়েছে। Start না চাপা পর্যন্ত mic capture শুরু হয় না; AAC/M4A অথবা local FFmpeg encode করা MP3 Debian-এর `~/Music/Ternux`-এ সেভ হয়।


### AI artifact delivery

- Managed checksum-verified llama.cpp CPU/Vulkan ও Stable Diffusion CPU/Vulkan extension, এবং device-specific experimental HTP artifact যোগ হয়েছে। Fresh install-এ উপযুক্ত workload opt-in করা যায়; model weight ব্যবহারকারী নিজে রাখেন। এগুলো preview/experimental, production-qualified AI product নয়; বর্তমান সীমা release plan-এ আছে।


### CLI reliability

- State-এ সংরক্ষিত URL ও path update-এর bug ঠিক হয়েছে; `sed` replacement error ছাড়াই GPU updater আবার চালানো যায়। Focused regression check যোগ হয়েছে।
- Standalone host-CLI fallback-কে installer bootstrap-এর একই reviewed source commit ও SHA-256-এ pin করা হয়েছে; hash না মিললে extraction বা installation-এর আগেই থেমে যায়। Interactive profile checklist যুক্ত হওয়ার পর দুই pin-ই refresh করা হয়েছে, যাতে one-command `curl | bash` পথ পুরোনো Debian/Ubuntu-only prompt না চালিয়ে বর্তমান installer আনে।

### Desktop reliability

- GTK 4 theme-এর ভুল built-in stylesheet resource path ঠিক হয়েছে। Debian Trixie GTK 4-এ আগের Adwaita resource ছিল না, তাই theme parser error হতো; এখন GTK-এর bundled dark stylesheet import হয়। Live pavucontrol launch-এ আর ওই parser error আসেনি এবং OpenSL ES Output controls দেখা গেছে। Release audit-এ Xfce menu entry দিয়ে চালালে readable Playback ও OpenSL input controls নিশ্চিত হয়েছে; repeated launch behavior আগের release qualification claim-এর অংশ নয়।
- Xfce desktop entry দিয়ে চালানো PulseAudio Volume Control connected phone-এ verify: একই dark theme-এ Playback controls ও OpenSL input readable; app বন্ধ করলে microphone source idle হয়।
- `GALLIUM_DRIVER=zink` সব desktop app-এ export না করে GPU workload-এ সীমিত করায় PulseAudio Volume Control-এর intermittent black window ঠিক হয়েছে; accelerated desktop Zink `MESA_LOADER_DRIVER_OVERRIDE=zink` দিয়ে selected থাকে।


### Performance

- Termux package-এ exact Mesa source-tag-এর license overview ও সব license text যোগ হয়েছে; `ternux gpu update` এখন hash যাচাই করে pinned Turnip driver-এর পাশে notice install করে। Live Debian update-এ notice verification pass করেছে। সম্পূর্ণ binary-to-source mapping ও transitive-license review follow-up কাজ; এগুলো তৎকালীন release gate ছিল না।

- Checksum-verified staged archive দিয়ে Mesa 27.0.0 Turnip pin update; Adreno 825-এ Vulkan enumeration ও Zink GLX pass করেছে। ছোট interleaved model test-এ staged driver-এর median 27.2 tok/s, আগের driver-এ 26.6 tok/s।
- Bundled JetBrainsMono Nerd Font v3.5.1 pin করা হয়েছে; extract-এর আগে SHA-256 যাচাই হয় এবং 100+ MB ZIP-এর বদলে 7.3 MB xz archive ব্যবহৃত হয়।

- Zink desktop launcher থেকে Turnip-এর forced `sysmem` debug mode বাদ, যাতে driver workload অনুযায়ী system-memory বা tile-memory rendering বেছে নিতে পারে। আলাদা cool-device performance comparison তৎকালীন release evidence-এর অংশ ছিল না।

### ডেস্কটপ welcome ও media

- Xfce panel-এ এক-ক্লিক Ternux Camera ও Photos launcher এবং default image viewer Ristretto যোগ হয়েছে। Camera capture JPEG যাচাই করে আগে Termux app storage-এ রাখে, পরে Debian-এর `~/Pictures/Ternux`-এ সেভ করে; capture-এর পর app-এ photo preview আসে। Termux:API continuous live preview stream দেয় না। Selector-এ এখন আলাদা artwork-এর ১৫টি portrait-first branded wallpaper আছে।

- Firefox ESR থাকুক বা না থাকুক, প্রথম GUI run-এর welcome flow এখন guest user-পিছু একবার চলে। প্রথমবার Firefox project website খোলে, অথবা browser না থাকলে welcome guide দেখায়; পরের boot-এ আর redirect হয় না।
- Fresh install ও upgrade-এ browser-হীন welcome dialog পাওয়ার জন্য Debian desktop base-এ Zenity যোগ হয়েছে; নতুন font, IBus, theme ও window-fit helper ধরতে base install estimate প্রায় ৪ GB করা হয়েছে।
- Noto Bengali font ও Avro IBus phonetic keyboard default-এ যোগ হয়েছে (English আগে, Ctrl+Space-এ বদল); সঙ্গে Xfce Task Manager ও Mousepad। Graphite-and-emerald Ternux theme GTK app, menu, panel ও window frame জুড়ে থাকে; app, folder, Thunar action ও panel-এর branded icon আছে। Unmapped app-এ Adwaita neutral fallback। Event-driven Devilspie2 বড় window live X11 screen-এর মধ্যে রাখে। First-run guide display অনুযায়ী layout বদলায়। VLC-তে XCB output ও compact mobile layout default। PRoot startup error কমাতে system D-Bus ও সঠিক ICE socket যোগ হয়েছে।

### Termux APT package ও installation

- `ternux gpu update` (এবং সমতুল্য `ternux backend update`) যোগ হয়েছে; Zink device-এ pinned, SHA-256-যাচাইকৃত Debian Turnip userspace driver refresh করে। Android vendor driver OS-এর নিয়ন্ত্রণেই থাকে।
- Optional Firefox-এ website welcome এখন guest user-পিছু প্রথম GUI run-এ একবার চলে; পরের boot-এ redirect হয় না। PulseAudio Volume Control এখন per-app launcher override ছাড়া Debian-এর stock menu entry ব্যবহার করে। Detached session bus-এর বদলে supervised `dbus-run-session` এবং IBus helper cleanup আছে, যাতে restart-এর পর orphan desktop process জমে না থাকে।

- Installer-এর বড় duplicate wordmark ও patterned frame বাদ দিয়ে compact mobile header এবং পরিষ্কার separator করা হয়েছে; portrait screen-এ log-এর জায়গা বাড়ানো হয়েছে, routine APT chatter full log-এ রাখা হয়েছে এবং renderer assertion যোগ হয়েছে।
- Termux:X11-এর black screen-এর জন্য documented legacy drawing mode চালু হয়েছে; managed XFCE launcher session bus ready হলে shared Ternux GTK ও icon theme apply করে।
- PulseAudio bridge port collision ঠিক করা হয়েছে: desktop launcher এখন 4713–4722 loopback port চেষ্টা করে, পাওয়া port Debian-এ পাঠায়; ভুল listener-এ নীরবে যুক্ত হয় না।
- Termux `ternux` package manifest ও পুনরুৎপাদনযোগ্য local APT repository builder যোগ হয়েছে। এটি package পরিচয় ও SHA-256 মেলায়, নির্দিষ্ট primary-key fingerprint দিয়ে sign যাচাই করে, শুধু public key export করে, symlink করা artifact root ও stale package প্রত্যাখ্যান করে এবং unsigned rebuild-এ পুরোনো signature সরায়। CI unsigned review artifact বানায়; manual release workflow package metadata ও source version মিলে গেলেই প্রকাশ করে। `pkg install ternux` host CLI install করে; desktop setup আলাদা করে `ternux install` চালালে শুরু হয়।
- Package-manager call এখন এমন wrapper দিয়ে চলে যা inherited `LD_LIBRARY_PATH` খালি করে। ফলে বাইরের CLI bundle-এর C++ library Termux APT-কে আর ভাঙতে পারে না।
- Installer এখন private unique temporary file-এ সীমিত microphone permission probe চালায়, শুধু নিজের path-এর recording বন্ধ করে এবং চলমান user recording অক্ষত রাখে। Termux:API এখনও file-এ record করে; live desktop input আলাদা on-demand PulseAudio OpenSL source ব্যবহার করে।
- ternux doctor এখন চালু Termux:X11 display-কে Debian guest-এ পাঠায়, ফলে Xfce-এর বাইরে command চালালেই renderer unknown হওয়ার সমস্যা ঠিক হয়।
- Bash 5.3-এ lazy-loaded `doctor`-এর associative-array scope সমস্যা ঠিক হয়েছে।
- Lock করা transitive `undici` dependency 8.12.4-এ তোলা হয়েছে; `npm audit`-এ পরিচিত vulnerability নেই।

### Installer dependency recovery

- Experimental HTP extension বাছাই করলে Debian Backports থেকে runtime library
  package বসে।
- SDK component-এর আগে ADT command-line tools চলে, যাতে version যাচাইয়ের জন্য
  `sdkmanager` আগে থেকেই থাকে।
- Claude Code বাছাই করলে দরকারে user-local Node.js 22 বসে; সাময়িক network
  failure-এ Hermes installer সীমিতবার retry করে।

### উন্নত doctor

- `ternux doctor` category আনুসরে সাজানো check-এ (`system`, `host`, `guest`, `graphics`, `extensions`) রূপান্তরিত হযেছে, সাথে `--quick`, `--strict` ও category filter আছে। JSON-এ `schema_version`, `summary` ও `checks[]` যোগ হযেছে, মূল key-গুলো থাকায় পুরনো consumer ভাঙে না। এবার install করা extension-গুলো-কে-ও পরীক্ষা করে, package, version, runtime library ও launcher file সমেত।

### Website ও CLI নির্ভরযোগ্যতা

- English hero-তে `LINUX`, বাংলা hero-তে `লিনাক্স` রাখা হয়েছে; দুই homepage-এ
  “Workstation In Your Pocket” লাইনটি নিজ ভাষায় লেখা হয়েছে।
  Background-এর পড়তে থাকা glyph-গুলো random character-এর বদলে `TERNUX`
  পুনরাবৃত্তি করে।
- Title-এর অক্ষর স্পষ্ট রেখে ভেতরে `TERNUX` animation যোগ হয়েছে;
  পৃষ্ঠার দুই পাশে background effect কিছুটা বাড়ানো হয়েছে। System map-এর
  vertical list এখন ছয়টি খোলা, হালকা animated node।
- দুই homepage-এর ধাপ এখন host device → system map → first boot → Android
  development → compute path → যাচাইকৃত 3D output; render timeline-এ চলমান
  wireframe mesh দেখানো হয়েছে।
- ছোট পর্দায় `LINUX` title কেটে যাওয়া ও canvas glyph সরে যাওয়া ঠিক করা হয়েছে;
  ফোনের ছবির caption আলাদা রাখা হয়েছে। Site-এর নিজস্ব font ব্যবহার করায়
  Android-এর system font typography বদলাতে পারবে না।
- JavaScript বন্ধ থাকলেও homepage-এর section দৃশ্যমান থাকে; ছোট পর্দায় চওড়া
  documentation table এখন article-এর ভেতরে scroll করে।
- সফল quiet `logs clear` এখন success status দেয়; smoke test-এর log workstation-এর
  নিজস্ব log directory থেকে আলাদা রাখা হয়েছে।

### Installer নির্বাচন ও terminal interface

- Install screen-কে adaptive, animated terminal interface করা হয়েছে; এতে পাঁচ
  সারির TERNUX wordmark, device/resource তথ্য এবং আরও পরিষ্কার progress ও task
  status আছে। Optional program এবং Ternux-এর উপলভ্য prerelease extension আলাদা
  করে বাছাই করা যায়; Android SDK ও ADB setup ADT-এর নিজস্ব installer-এ পাঠায়।

### Rendering from an agent

- `tools/blender-gpu-mcp/` যোগ হয়েছে — পরীক্ষিত headless পথের
  (`DISPLAY=:9 GALLIUM_DRIVER=zink blender -b --factory-startup`) উপর একটি MCP
  server, তিনটি tool সহ: `gpu_check`, `render_script` ও `render_blend`। কেবল
  Python standard library, কেবল local stdio, আর `--factory-startup` রাখা হয়েছে
  যাতে মাপা baseline বদলে না যায়। GPU পথের দুটো ব্যর্থতা এটি নাম ধরে জানায় —
  display না থাকলে `EGL_BAD_MATCH`, llvmpipe বেছে নেওয়া হলে
  `Illegal instruction` — scene-এর দোষ বলে ভুল বোঝার সুযোগ না রেখে। মাপা হয়েছে
  ২০২৬-১০-১৪: renderer `zink Vulkan 1.4(Adreno (TM) 825 (MESA_TURNIP))`, একটি
  ৩২০×১৮০ EEVEE Next frame ২.৪৯ সেকেন্ডে।

### Accelerator qualification update

- Pinned llama.cpp b11582 package-এ Qwen2.5 1.5B Q4_0 arithmetic known-answer prompt
  CPU ও Adreno 825 Vulkan—দুটোতেই `4` দিয়েছে।
- Blender-এর একটি process-এ 1280x720, ১৬ sample-এ ৬০০টি EEVEE frame render হয়েছে।
  সব frame সম্পন্ন; median 1.49 সেকেন্ড, Android thermal status 0 এবং skin
  temperature সর্বোচ্চ 44.5 C। এটি প্রায় ১৫ মিনিটের run, multi-hour qualification নয়।
- Pinned Linux ARM64 llama.cpp CPU + Vulkan build ও checksum-যাচাইকৃত
  `ternux extension list/install llama-vulkan` পথ যোগ হয়েছে। b11582 artifact
  prerelease হিসেবে প্রকাশিত; command নির্বাচিত Debian guest-এ install করে এবং
  model file ছোঁয় না। Installed build SM8735-এ CPU ও Adreno Vulkan known-answer
  check pass করেছে।
- Debian, Ubuntu ও Alpine reference device-এ আগের release desktop profile হিসেবে qualify করেছে;
  এই ফল ওই device ও নথিভুক্ত test-এর মধ্যেই সীমিত।
- Turnip source download upstream release `mesa-26.3.0-devel-20260824`-এ pin করা;
  release manifest-এর SHA-256 না মিললে archive প্রত্যাখ্যান হয়। বিস্তৃত clean-device
  coverage ও সম্পূর্ণ ABI/license review follow-up কাজ হিসেবে রয়ে গেছে।

### শুধু desktop নয়, একটি workstation

- প্রকল্পটি যা হয়ে উঠেছে সেই অনুযায়ী নাম-পরিচয় বদলানো হলো: একটি ARM64 ফোনেই
  সত্যিকারের Linux workstation, মাঝে কোনো PC নেই। Evidence-নির্ভর দৃষ্টিভঙ্গি অপরিবর্তিত।

### Package update-এর পরেও GPU driver ধরে রাখা

- নতুন গাইড, [গ্রাফিক্স স্থায়িত্ব](docs/GRAPHICS-PERSISTENCE.md): নতুন Adreno
  hardware-এ Debian-এর দেওয়া Vulkan driver GPU-কে একেবারেই শনাক্ত করতে না-ও পারে,
  তাই নতুন Turnip কোনো optimisation নয় — Zink route কাজ করার কারণই সেটি। Adreno 825-এ
  মাপা: Debian-এর `mesa-vulkan-drivers 25.0.7-2+deb13u1` কোনো Adreno device পায়নি,
  শুধু `llvmpipe`।
- গাইডে আছে dpkg-এর আওতার বাইরে `/usr/local`-এ একটি apt-নিরাপদ layout, এবং GPU দুইবার
  enumerate হওয়া আটকাতে একটি `dpkg-divert` ধাপ। নতুন layout বসানোর পর
  `mesa-vulkan-drivers` রি-ইনস্টল করে যাচাই করা হয়েছে: driver টিকে ছিল এবং `dpkg -V`
  চুপ থেকেছে।
- আগের hold-নির্ভর সুরক্ষার একটি সীমা লিপিবদ্ধ হলো:
  `apt install --reinstall mesa-vulkan-drivers` ওই package-এর selection `install`-এ
  রিসেট করে, অর্থাৎ হোল্ড কিছু না জানিয়েই চলে যায়।
- `ternux verify` এখন `turnip:present` (apt-নিরাপদ layout) ও `turnip:fragile`
  (dpkg-মালিকানার path-এ driver, যা upgrade ফিরিয়ে দেবে) আলাদা করে — আগে কেবল
  উপস্থিতি বা অনুপস্থিতি জানাত।
- `ternux guides` ও installer-এর next-steps summary নতুন গাইডটির link দেয়।
- GPU phase এখন driver `/usr/local`-এ বসায় এবং সেখানেই তার ICD manifest তৈরি করে,
  archive-এর নিজের `api_version` নিয়ে, তারপর Debian-এর manifest divert করে। এতদিন
  installer নিজেই dpkg-মালিকানার path-এ লিখত, অর্থাৎ গাইড যে layout নিয়ে সতর্ক করে
  installer সেটিই বানাত।
- `ternux repair`, install verification, renderer detection ও Vulkan benchmark
  দুই layout-ই মানে, তাই এর আগে করা install ভাঙা মনে না হয়ে যাচাই হতেই থাকে।
- `tests/focused.sh`-এ চারটি test layout contract ধরে রাখে, যার মধ্যে আছে generated
  ICD বৈধ JSON এবং archive-এর `api_version` বহন করে কি না।

### Test suite এখন তার target hardware-এই চলে

- `tests/focused.sh` CI-তে পাস করেও সত্যিকারের Adreno ডিভাইসে পাঁচটি failure জানাত।
  চারটি test নির্ভর করত host-এ `/dev/kgsl-3d0` **না** থাকার উপর, আর একটি hard-coded
  path দিয়ে installed host CLI-তে পৌঁছে যেত। এখন ডিভাইসেই সাতচল্লিশটি পাস করে।
- GPU, Vulkan ও backend detection `TERNUX_KGSL_DEVICE` পড়ে; `uninstall.sh` পড়ে
  `TERNUX_HOST_PREFIX`। দুটোরই default আগের path, তাই production behaviour
  অপরিবর্তিত, আর test গুলো আসল device node-এর উপর guard না দিয়ে এগুলোই সেট করে।
  নথিভুক্ত [কনফিগারেশন](docs/CONFIGURATION.md)-এ।
- ওই test-গুলোর একটি আগে ডিভাইসে চললে ব্যবহারকারীর নিজের installed CLI-তে `exec`
  করত এবং তার মধ্য দিয়ে `uninstall state --yes` চালাত। কেবল test-এর redirect করা
  `HOME` সেটিকে প্রকৃত installation থেকে দূরে রেখেছিল।

### Installer এখন কোন guest জিজ্ঞেস করে, আর চওড়া glyph ঠিকভাবে মাপে

- Interactive install user name ও shell চাইত, কিন্তু guest distribution কখনো চাইত না —
  `--distro` কেবল flag হিসেবেই পৌঁছানো যেত। এখন অন্য দুটোর পাশেই guest বাছাইয়ের prompt দেখায় এবং profile-এর support status জানায়। Unattended run অপরিবর্তিত।
- Renderer-এর নিজের প্রথম invariant যে width-measurement bug বর্ণনা করে, সেটি সংশোধন
  করা হলো: middle dot, bullet ও braille অনেক Android ফন্টে দুই cell চওড়া render হয়, আর
  তিনটিই CJK পরিসরের **নিচে** — তাই একমাত্র "U+2E7F-এর উপরে চওড়া" threshold সেগুলোকে এক
  cell গুনত এবং ডান border বাইরে ঠেলে দিত। এখন একটি সঠিক table arrow, mathematical
  operator, enclosed alphanumeric, box drawing, shape, dingbat ও braille ধরে, সন্দেহ
  হলে দুই cell ধরে: বেশি ধরলে log line এক cell আগে clip হয় — যা কেবল দেখার বিষয় — আর কম
  ধরলে frame ছিন্নভিন্ন হয়। ternux-এর নিজের frame পুরোটা ASCII, তাই table-এর কিছুই সেটি
  সরু করতে পারে না — এটি কেবল apt, dpkg ও curl-এর লেখায় প্রযোজ্য।

### Installer frame আর স্ক্রিনের কিনারায় চেপে থাকে না

- Frame ডান দিকে একটি কলাম খালি রাখত আর বাম দিকে কিছুই না, ফলে দুই কিনারায় চেপে
  বসত — ফোনে ঠাসা দেখায়, আর অসম। এখন দুই দিকেই এক কলাম gutter থাকে, আর drawing
  origin বারোটি call site-এ hard-coded কলাম ১-এর বদলে `_TNX_FRAME_X`-এ।
- `tests/ui_render.py` তিনটি geometry-তেই দুই দিকের gutter assert করে। তার frame
  detection আর ধরে নেয় না যে rule কলাম ০ থেকে শুরু — সেটিই আগে encode করা ছিল।

### প্রতিটি workload নথিভুক্ত — স্বয়ংক্রিয়ভাবে ও হাতে

- নতুন গাইড, [ওয়ার্কলোড](docs/WORKLOADS.md): প্রতিটি `--with-*` flag ঠিক কোন package সেট বসায় — installer থেকেই পড়া — এবং প্রত্যেকটির manual সমতুল্য।
- `--resume` workload নির্বাচন ফিরিয়ে আনে; workload-এর ব্যর্থতা base install-কে ইচ্ছাকৃতভাবে ব্যর্থ করে না।
- `--with-llm` llama.cpp source থেকে build করে। Checksum-যাচাইকৃত CPU/Vulkan extension preview workflow-তে পাওয়া যায়; model weight ব্যবহারকারী নিজে রাখেন এবং কোনো workload সেগুলো install বা copy করে না।
- Installer option, `ternux guides` ও documentation navigation থেকে link করা হয়েছে।

### Named guest profile ও পরিবারভিত্তিক setup

- `--distro NAME` দিয়ে named PRoot profile বেছে নেওয়া যায়। Debian, Ubuntu ও Alpine তখন qualified desktop guest; অন্য recipe তৎকালীন support promise-এর অংশ নয়।
- Package manager ও graphics setup guest family অনুযায়ী চলে। Ubuntu snapd-safe browser route এবং নিজস্ব distro-matched Mesa/Freedreno stack ব্যবহার করে।
- Debian, Ubuntu ও Alpine আলাদা `:0`, `:1`, `:2` display, user/root shell shortcut এবং guest-specific `start`, `stop`, `restart`, `verify` command ব্যবহার করে।
- Generic OCI image-এ Ternux desktop recipe না থাকলে shell guest হিসেবেই থাকে।

### Termux শেল এখন একটি পছন্দ, আর zsh থিম নিয়েই আসে

- Interactive install এখন bash না zsh জিজ্ঞেস করে, যখন কোনো flag বা লিপিবদ্ধ state
  বেছে দেয়নি — username prompt-এর মতোই deadline ও default আচরণ নিয়ে। Unattended
  run-এ কোনো পরিবর্তন নেই।
- `--shell bash|zsh` দিয়ে প্রশ্ন ছাড়াই বাছা যায়; `--zsh` আগের মতোই চলে।
- zsh বাছলে **powerlevel10k** বসে, যা আগে কখনোই করা হয়নি: zsh বসত আর কোনো থিম
  ছাড়াই পড়ে থাকত। Configuration wizard বন্ধ রাখা, যাতে unattended install কোনো
  prompt-এ থেমে না যায় — restyle করতে চাইলে `p10k configure` চালান। `--no-theme`
  বা `TERNUX_THEME=none` দিলে বাদ যায়।
- `git` না থাকলে, network না থাকলে বা clone অসম্পূর্ণ হলে এখন warn করে এবং zsh
  থিম ছাড়া কাজ করতে থাকে — phase fail করে না, alias-ও হারায় না।
- `chsh` stdin বন্ধ করে চালানো হয়, যাতে password চাওয়া কোনো `chsh` install আটকে
  দিতে না পারে।

### দ্বিতীয় guest distribution-এর ভিত্তি

- Guest container এখন `tnx_distro` দিয়ে নির্ধারিত হয় এবং `tnx_guest_login` দিয়ে
  ব্যবহৃত হয়, `proot-distro login debian`-এর ৩৫টি কপির বদলে। তাই একটি distribution
  যোগ করা মানে তার profile লেখা, প্রতিটি call site আবার ঘেঁটে দেখা নয়। নির্ধারণের ক্রম:
  `TERNUX_DISTRO`, তারপর লিপিবদ্ধ state, তারপর `debian`।
- `TERNUX_DISTRO_VERIFIED` Debian, Ubuntu ও Alpine-কে আগের release-এর তিনটি device-qualified
  profile হিসেবে রাখে। Alpine-এর synthetic Ctrl+Space event-এর অমিল release report-এ
  স্পষ্ট আছে; এটিকে সফল input test বলা হয়নি।
- Launcher ও shell alias standalone file, ternux-এর library কখনো source করে না, তাই
  সেগুলোতে তৈরির সময়েই নির্ধারিত literal `proot-distro login <distro>` থাকে। একটি test
  দুটোই generate করে পড়ে দেখে — ঠিক ওই জায়গার একটি regression এভাবেই ধরা পড়েছে।

### সাইট

- Landing page, তার social metadata ও site description workstation দৃষ্টিভঙ্গি বহন
  করে, এবং graphics-persistence গাইডের link দেয়।
- সংশোধন: বাংলা landing page-এর প্রতিটি documentation button ইংরেজি page-এ নির্দেশ
  করত। নয়টিই এখন `/bn/`-এ যায়, আর কোনো বাংলা landing link আবার বাংলা tree ছেড়ে
  গেলে `tests/docs_check.py` fail করবে।

### সংশোধন

- Install সম্পন্ন হওয়ার summary থেকে "Install tool help" লাইনটি বাদ পড়ত এবং সফল
  install-এর শেষে `command not found` ছাপা হতো — framed ও plain, দুই output path-এই:
  next-steps argument তালিকায় একটি line continuation অনুপস্থিত ছিল।

---

## [1.4.0] — 2026-08-17 · রিলিজটি 2026-09-19-এ v1.4.0 ট্যাগ করা হয়েছে

### অ্যানিমেটেড installer dashboard

- এক-কমান্ড installer frame এখন স্থায়ী dashboard: live device panel (model,
  Android, GPU, backend, memory), fixed step progress bar, framed scrolling log
  এবং spinner-সহ animated copyright footer।
- Border এখন terminal-এ auto-fit হয় এবং resize-এ আবার আঁকা হয় — font/zoom
  পরিবর্তন ও on-screen keyboard সহ — তাই log line কখনো frame-এর বাইরে যায় না।
- পাতলা single-line frame-এর বদলে thick double-line border ও color-coded, clipped
  log line; narrow viewport-এ identity, progress ও footer টেক্সট overflow-এর
  বদলে ellipsized হয়।


### ইনস্টলার রেন্ডারার নতুন করে তৈরি — স্থিতিশীল ফ্রেম, পড়ার যোগ্য লগ

ইনস্টলেশন ড্যাশবোর্ড এখন নতুন ইঞ্জিনে আঁকা হয়। বাস্তব ডিভাইসে আগেরটি লগ লাইনকে
নিজের বর্ডারের ভিতর দিয়ে মুড়িয়ে দিত, সেকেন্ডে কয়েকবার পুরো স্ক্রিন নতুন করে আঁকত,
এবং package-manager প্রগ্রেসকে হাজার হাজার স্ক্রলিং লাইনে পরিণত করত।

**সংশোধিত**

- **ফ্রেমের অখণ্ডতা।** ফ্রেম আর টার্মিনালের শেষ কলামে লেখে না, ফলে pending-wrap
  অবস্থা কখনো চালু হয় না এবং একটি লগ লাইন তার পরের সব সারিকে সরিয়ে দিতে পারে না।
- **বারবার রি-পেইন্ট।** স্ক্রিন কেবল তিন সময়ে পরিষ্কার হয়: খোলার সময়, টার্মিনাল
  সত্যিই মাপ বদলালে, এবং বন্ধ করার সময়। Resize পরীক্ষা clamp করা মাপের বদলে আগের
  raw মাপের সঙ্গে নতুন raw মাপ মেলায়, সেকেন্ডে সর্বোচ্চ একবার চলে, আর `SIGWINCH`
  এলে সঙ্গে সঙ্গে।
- **মাপ শনাক্তকরণ।** উইন্ডোর মাপ `stty`/`tput` দিয়ে কার্নেল থেকে পড়া হয়, descriptor
  fallback সহ — ফলে pipeline-এ চলা ফেজও মাপ জানতে পারে। মাপ পাওয়া না গেলে ফ্রেম
  স্থির থাকে।
- **প্রগ্রেসের বন্যা।** apt, dpkg, proot-distro ও curl-এর carriage-return আউটপুট
  একটি সারিতেই হালনাগাদ হয়, লগ উইন্ডো ভাসিয়ে নিয়ে যায় না।
- **ভাঙা লাইন।** আংশিক read বাফার করা হয়, তাই ধীরে তৈরি হওয়া লাইন টুকরো না হয়ে
  জোড়া লাগে।
- **লগ উইন্ডোর বিষয়বস্তু।** উইন্ডোটি একটি আলাদা stream log থেকে আঁকা হয়, তাই
  timestamp দেওয়া diagnostic লাইন আর package লাইনের মাঝে আসে না।
- **টার্মিনালের অবস্থা।** `SIGINT` ও `SIGTERM` সহ প্রতিটি প্রস্থান পথে scroll region
  ও cursor ফিরিয়ে দেওয়া হয়।

**পরিবর্তিত**

- আউটপুটের ঝড় পড়ার যোগ্য হারে সংক্ষেপ করা হয় এবং বাকিটা `... +N more lines`
  হিসেবে জানানো হয়। Error, warning ও phase চিহ্ন কখনো সংক্ষেপ হয় না, আর পুরো
  স্ট্রিম সবসময় লগ ফাইলে লেখা হয়।
- বন্ধ করার সময় কয়েকটি সারি রাখা হয় সংক্ষিপ্ত সারসংক্ষেপের জন্য — ফলাফল, ফেজ ও লগ
  পাথ — সাধারণ scrollback টেক্সট হিসেবে।
- টার্মিনাল খুব ছোট হয়ে গেলে ভাঙা ফ্রেম না এঁকে পরিষ্কারভাবে সাধারণ স্ক্রলিং
  আউটপুটে নেমে আসে।
- প্রতি-লাইন রেন্ডার পথে আর কোনো subprocess fork হয় না; clip, pad, রঙ ও অ্যানিমেটেড
  স্বাক্ষর কেবল shell builtin দিয়েই হয়।

**যোগ হয়েছে**

- `--ui auto|dashboard|plain|off`, `--plain` এবং `TERNUX_UI` এনভায়রনমেন্ট
  ভেরিয়েবল। `--no-anim` এখন কেবল অ্যানিমেশন থামায়, লেআউট বদলায় না; আর
  `TERNUX_COLS`/`TERNUX_ROWS` দিয়ে পুনরুৎপাদনযোগ্য transcript-এর জন্য geometry ঠিক
  করা যায়।
- `tests/ui_render.py`, CI-তে চলে: ইনস্টলারকে সত্যিকারের pseudo-terminal-এ চালিয়ে
  VT100 এমুলেটরে replay করা হয়, যা বর্ডারের অখণ্ডতা, সীমিত রি-পেইন্ট, প্রগ্রেস সংকোচন
  ও resize-এর পরে সঠিক re-fit যাচাই করে।
- ইনস্টলার স্ক্রিন, তার রেন্ডারার mode ও লগ নিয়ে নথি — ইনস্টলেশন গাইড, CLI রেফারেন্স,
  কনফিগারেশন রেফারেন্স ও ট্রাবলশুটিংয়ে, দুই ভাষাতেই।

### Professional bilingual documentation experience

- Refined terminal design-এ দুই landing page পুনর্গঠন: পরিষ্কার hierarchy,
  responsive layout, local font, উন্নত accessibility, সংক্ষিপ্ত installation choice,
  evidence boundary এবং upstream repository-তে যাওয়া workload card।
- Flat documentation chip shell-এর বদলে grouped sidebar navigation, filterable page
  index, breadcrumb, generated local table of contents, previous/next navigation,
  edit/feedback path, mobile drawer, print style ও consistent project footer যোগ।
- Mirrored English/বাংলা documentation hub ও সম্পূর্ণ বাংলা benchmark/evidence
  archive যোগ; captured 66 scene value ও caveat-সহ।
- `_data/docs.yml`-এ bilingual information architecture কেন্দ্রীভূত; repository
  authoring map, reciprocal language metadata, complete sitemap, corrected canonical
  URL config ও professional contribution guidance যোগ।
- দুই ভাষা ও redesigned surface-এ measured, observed, reported-build এবং untested
  পার্থক্য সংরক্ষিত।

### বাস্তব-device evidence archive ও installer hardening

- README-কে archival, evidence-led guide হিসেবে পুনর্গঠন করা হয়েছে: exact
  renderer, measured glmark2 score/FPS range, architecture/backend ব্যাখ্যা,
  verification ও reproduction command, workload, FAQ, thermal guidance এবং
  measured/observed/build-only/untested দাবির স্পষ্ট পার্থক্য।
- `docs/BENCHMARKS.md`-এ captured OpenGL ও OpenGL ES-এর সব ৬৬টি scene result,
  test condition, anomaly, evidence matrix ও reproduction protocol সংরক্ষিত।
- One-command, সব executable component review-করা automatic route এবং English/
  Bengali manual procedure যোগ/সংশোধন করা হয়েছে।
- Backend detection/normalization, Turnip archive validation ও staged extraction,
  launcher env/argument/cleanup, loopback PulseAudio config, persisted user/locale,
  repair, verification, resume এবং scoped uninstall documentation harden করা হয়েছে।
- যেসব reporting command-এর schema documented শুধু সেগুলোর JSON standardized;
  interactive/lifecycle command human-oriented—এই সীমা এখন স্পষ্ট।
- English/Bengali troubleshooting, configuration, architecture ও CLI reference
  বিস্তৃত; workload card সরাসরি Blender, llama.cpp ও stable-diffusion.cpp upstream
  repository-তে যায়।

## [1.3.1] — 2026-08-17

### বাস্তব ডিভাইসের installer recovery

- মানুষের জন্য সাজানো output-এর fragile matching বাদ দিয়ে একটি shared Debian
  container probe যোগ করা হয়েছে। এটি PRoot-Distro 5-এর `list --quiet`, current ও
  legacy rootfs layout এবং পুরোনো Alias/Status output বোঝে; তাই আগে থেকে থাকা
  Debian container-কে আবার `proot-distro install`-এ পাঠায় না, reuse করে।
- Standalone bootstrap ও fallback host-CLI download-এ অনেক independent raw file
  request-এর বদলে bounded retry-সহ একটি validated source archive ব্যবহার করা
  হয়েছে। One-click route bootstrap, host CLI ও Debian guest companion-এর জন্য
  একই extracted snapshot reuse করে।
- Persistent installation frame-এর ভেতর থেকে full-screen `termux-change-repo`
  dialog সরানো হয়েছে। Package setup ব্যবহারকারীর বর্তমান apt source রাখে এবং
  সাময়িকভাবে `pkg`-এর all-mirror sweep বন্ধ করে; source unreachable হলে স্বাভাবিক
  failure দেখায়, তারপর mirror নিজে বদলে `--resume` চালানো যায়।
- Failed dashboard closure এখন error-কে `FAILED [11/11]` বানিয়ে না দিয়ে আসল
  failed phase ও title ধরে রাখে; শুধু success-এই counter total-এ যায়।
- Line-streamed log, required-phase failure propagation, resumability, host/guest
  CLI verification, base ৩–৪ GB ও complete ১০–১২ GB estimate এবং দৃশ্যমান
  Sobuj Miah installer identity অক্ষুণ্ণ রাখা হয়েছে।
- Current/legacy PRoot-Distro layout, existing Debian reuse, noninteractive
  repository handling এবং প্রথমবার ব্যর্থ হলেও retry-তে সফল standalone source
  bundle download-এর regression coverage যোগ করা হয়েছে।

---

## [1.3.0] — 2026-08-15

### ternux CLI v1.3.0 — নথিভুক্ত JSON output-সহ production modular CLI

**সম্পূর্ণ CLI পুনর্গঠন।** CLI-টি শুরু থেকে নতুন করে তৈরি করা হয়েছে: ছোট
dispatcher, স্বয়ংসম্পূর্ণ command module, যথাযথ help system এবং consistent UX।
যেসব reporting command-এর schema নথিভুক্ত, সেগুলো machine-readable JSON দেয়;
interactive ও lifecycle command human-oriented থাকে।

**নতুন architecture:**
- `bin/ternux` এখন **thin dispatcher** (~৮০ লাইন): `tnx_cmd_*` function naming
  convention দিয়ে command খুঁজে পায়, library lazy-load করে এবং global flag
  সঠিকভাবে পরিচালনা করে।
- প্রতিটি command function নিজস্ব library file-এ (`lib/<name>.sh`) থাকে।
- নতুন `lib/help.sh` — per-command help function-সহ কেন্দ্রীয় help system।
- নতুন `lib/info.sh` — system information command-এর dedicated module।
- Command dispatch **extensible**: নতুন command যোগ করতে নতুন `lib/<name>.sh`
  file-এ একটি `tnx_cmd_<name>()` function যোগ করলেই হয়।

**UX bug সমাধান:**
- `ternux doctor --help` এখন doctor-specific help দেখায় (আগে main help দেখাত)।
- `ternux profile --help` এখন profile subcommand সঠিকভাবে দেখায়।
- যেকোনো command-এর পর `--help` সঠিক `tnx_help_<command>` function-এ dispatch হয়।
- অজানা command এখন সঠিক exit code-সহ পরিষ্কার error message দেয়।

**Standardized subcommand pattern:**
- Subcommand নেওয়া প্রতিটি command তা validate করে এবং error হলে usage দেখায়।
- প্রতিটি স্তরে consistent `--help` handling।
- সব command সঠিক exit code দেয় (০=success, ১=error)।

**JSON output উন্নতি:**
- Item escaping-সহ `tnx_json_add_array()`।
- সব JSON output-এ consistent field naming (`snake_case`)।
- Error JSON object-এ `command`, `status: "error"`, ও `reason` field।
- JSON schema `share/templates/json-schema.md`-এ নথিভুক্ত।

**নতুন feature:**
- `ternux backend detect` — সঠিক GPU backend স্বয়ংক্রিয়ভাবে শনাক্ত।
- `ternux update check` — install না করে update পরীক্ষা।
- প্রতিটি command path-এ যথাযথ `--version` flag।
- `TERNUX_QUIET` সর্বত্র non-critical message বন্ধ করে।
- `TERNUX_VERBOSE` consistentভাবে debug output চালু করে।

**Refactored library:**
| Library | লাইন | অবস্থা |
|---------|------:|--------|
| `bin/ternux` | ~৮০ | Thin dispatcher (আগে ৫৩২) |
| `lib/core.sh` | ২৩৯ | Shared foundation |
| `lib/help.sh` | ১৩০ | **নতুন** — centralized help |
| `lib/desktop.sh` | ১৬৮ | Self-contained lifecycle |
| `lib/doctor.sh` | ২৫০ | Clean diagnostics + verify |
| `lib/backend.sh` | ৯৫ | Backend management |
| `lib/benchmark.sh` | ১৬৪ | GPU benchmark |
| `lib/info.sh` | ৮৬ | **নতুন** — system info |
| `lib/profile.sh` | ১৮০ | Profile management |
| `lib/repair.sh` | ১৮৪ | Auto-fix engine |
| `lib/logs.sh` | ৯৭ | Log management |
| `lib/update.sh` | ১৫০ | Self-update |
| `lib/state.sh` | ৮৬ | State query |
| `lib/phases.sh` | ৭০৪ | Installation phase |

**Extensibility (plugin readiness):**
- নতুন command: `tnx_cmd_mycommand()`-সহ `lib/mycommand.sh` তৈরি করুন।
- Help যোগ: `lib/help.sh`-এ `tnx_help_mycommand()` তৈরি করুন।
- Command function `declare -F` দিয়ে স্বয়ংক্রিয়ভাবে খুঁজে পাওয়া যায়।

**নতুন documentation:**
- `docs/CLI.md` — প্রতিটি command, flag ও JSON schema-সহ সম্পূর্ণ CLI reference।
- `share/ternux-completion.bash` — সব command-এর Bash tab completion।

**নতুন CI/CD pipeline:**
- `.github/workflows/ci.yml` — ShellCheck, syntax check, ৪৩টি smoke test ও doc link check।
- `.github/workflows/release.yml` — `v*` tag-এ স্বয়ংক্রিয় GitHub Release।
- `.github/dependabot.yml` — সাপ্তাহিক GitHub Actions dependency update।

**নতুন contributor tooling:**
- `.github/stale.yml` — ৯০ দিন পর stale issue স্বয়ংক্রিয় ব্যবস্থাপনা।
- `.github/FUNDING.yml` — GitHub Sponsors support।
- Repository-তে ১৪টি discoverable topic সেট করা হয়েছে।

**Repository metadata:**
- GitHub topic: `termux`, `android`, `linux-desktop`, `gpu-acceleration`, `vulkan`,
  `zink`, `turnip`, `adreno`, `proot`, `xfce4`, `debian`, `no-root`, `cli`,
  `shell-script`।
- README badge update: CI status, release version ও GitHub star।
- সঠিক line-ending rule-সহ `.gitattributes`।

---

## [1.0.10] — 2026-08-15

### ইনস্টলার v1.2.2 — নিখুঁতভাবে সারিবদ্ধ লাইভ ড্যাশবোর্ড, পূর্ণ বিবরণসহ

**জ্যামিতি ইঞ্জিন (বক্স এখন প্রতিটি টার্মিনালে সোজা):**
- নতুন `padline()` ANSI-রঙিন লাইন মাপে তার দৃশ্যমান প্রস্থে — বাইটে মাপলে
  প্রতিটি বক্স-সারি বর্ডারের চেয়ে ছোট হতো আর এস্কেপ কোড মাঝপথে কেটে আবর্জনা
  গ্লিফ ফাঁস হতো।
- CSI স্ট্রিপিং glob থেকে sed-এ সরানো হয়েছে: bash glob `[0-9;]*m` মানে
  "একটি সংখ্যা/সেমিকোলন তারপর যেকোনো কিছু তারপর m" (`*` ফ্রি ওয়াইল্ডকার্ড,
  কোয়ান্টিফায়ার নয়) — পুরো লাইন গিলে ফেলছিল; sed-এর regex ঠিকঠাক করে।
- শুরুতে UTF-8 লোকেল বসানো হয় যাতে '✓' সব জায়গায় এক কলাম গোনা হয়;
  `_vtrunc()` লোকেল-নিরপেক্ষ অক্ষর-ট্রাঙ্কেশন করে (কিছু সিস্টেমে cut -c
  লোকেল মানে না)।
- বক্সে ডান বর্ডার ও ২-কলাম নিরাপদ মার্জিন — টার্মিনালের অটো-র্যাপ কিনারায়
  আর কিছুই লাগে না।

**ড্যাশবোর্ডে আরও বিবরণ:**
- ডিভাইস সারি: Android ভার্সন, আর্কিটেকচার, মডেল ও RAM — প্রিফ্লাইটে ধরা হয়।
- ফেজ ঘড়ি: প্রগ্রেস সারিতে বর্তমান ফেজ ও মোট সময় (চওড়া টার্মিনালে), প্রতি
  ফেজের সময় রেকর্ড হয়ে শেষের সারাংশে ✓/· সহ দেখায়।
- লাইভ লগ-টেইল স্যানিটাইজড (ক্যারেজ-রিটার্ন/কন্ট্রোল কোড বাদ) — প্যানেলের
  ভেতরে apt/curl-এর প্রগ্রেস আর কার্সর লাফাতে পারে না।
- জমে থাকা শেষ ফ্রেম এখন লাইভ ফ্রেমের সমান উচ্চতার (পুরনো বর্ডারের অবশেষ
  নেই) এবং পূর্ণ চেকলিস্ট, ডিভাইস ও সই দেখায়।

**যাচাই:** কাঁচা PTY আউটপুট একটি আসল টার্মিনাল এমুলেটর দিয়ে রেন্ডার করে
দেখা হয়েছে — প্রতিটি বক্সের প্রতিটি সারি তার বর্ডারের সমান প্রস্থ, শূন্য
এস্কেপ ফাঁস, শূন্য স্প্যাম; সম্পূর্ণ মক ইনস্টল সবুজ; সরু-টার্মিনাল ফলব্যাক,
পাইপ পরিচ্ছন্নতা ও রিগ্রেশন A–D সব পাস।

---

## [1.0.9] — 2026-08-15

### ইনস্টলার v1.2.1 — পুরো ইনস্টল জুড়ে লেখকের নাম

- **বয়ে চলা রংধনু সই।** নতুন sig ইঞ্জিন "Sobuj Miah" নামটি অক্ষরে অক্ষরে
  রেন্ডার করে — প্রতিটি অক্ষর ছয়টি থিম রঙের মধ্যে দিয়ে প্রতি-টিক ফেজ
  অফসেটসহ ঘোরে, ফলে রংগুলো নামের ভেতর দিয়ে ক্রমাগত বয়ে চলে।
- সইটি ইনস্টলের **প্রতিটি ধাপে** থাকে: ব্যানার বাইলাইন আসার সময় ঝিলমিল করে,
  HUD প্যানেলের প্রতিটি ফ্রেমে "✦ ternux by Sobuj Miah" সারি থাকে, জমে থাকা
  শেষ ফ্রেমেও থাকে, চওড়া টার্মিনালে কমপ্যাক্ট স্ট্যাটাস লাইনে রং-বদলানো
  নাম জোড়া হয়, সমাপ্তি উদযাপনে "built with ♥ by Sobuj Miah" অ্যানিমেটেড
  সাজসজ্জা হিসেবে প্রিন্ট হয়, আর শেষের সারাংশ বক্সটি সই দিয়ে শেষ হয়।
- পাইপ করা বা NO_COLOR-এ সব সই সাধারণ টেক্সটে নেমে আসে; সরু টার্মিনালে
  কমপ্যাক্ট ভিউ সইটি বাদ দেয়।

---

## [1.0.8] — 2026-08-15

### ইনস্টলার v1.2.0 — HUD ড্যাশবোর্ড, গ্লিচ ব্যানার, সারাংশ প্যানেল

- **গ্লিচ-ইন ব্যানার:** ASCII ওয়ার্ডমার্ক এখন তিনটি অ্যানিমেটেড পাসে এলোমেলো
  চিহ্ন থেকে জেগে ওঠে (ম্যাট্রিক্স-ধাঁচে), প্রতিটি সারি সবুজ→সায়ান গ্রেডিয়েন্টে;
  পাইপ করা হলে সাধারণ ব্যানার।
- **প্রতিটি কাজে লাইভ HUD ড্যাশবোর্ড:** জায়গামতো নতুন করে আঁকা বর্ডারযুক্ত
  প্যানেল — স্পিনার, `[3/9]` কাউন্টার, কাজের নাম ও অতিবাহিত সময়, শিমার-লিডসহ
  ইজড ফেজ বার, স্লাইডিং অ্যাক্টিভিটি ট্র্যাক, নয়-ধাপের চেকলিস্ট
  (`✓` শেষ / `⟳` চলছে / `·` বাকি) এবং ইনস্টল লগের সর্বশেষ লাইন। শেষ হওয়া কাজ
  প্যানেলটিকে `✓`/`✗` ফ্রেমে জমিয়ে রাখে।
- **শেষে বক্স করা সারাংশ প্যানেল:** ব্যাকএন্ড, ইউজার, অতিবাহিত সময়, লঞ্চার,
  শুরু করার কমান্ড ও লগ পাথ — সরু টার্মিনালে সাধারণ টেক্সট।
- **সরু-টার্মিনাল ফলব্যাক:** ৪৬ কলামের নিচে (সাধারণ ফোনের প্রস্থ) সবকিছু
  স্বয়ংক্রিয়ভাবে কমপ্যাক্ট এক-লাইন ভিউতে নেমে আসে।
- কার্সর হাইড/শো এখন স্টেটফুল (পাইপ করা আউটপুটে আর ভুল এস্কেপ কোড নেই);
  পাইপে ব্যানার গ্রেডিয়েন্ট বন্ধ; নতুন ইনস্টলে ইজড শতাংশ রিসেট হয়।
- আসল PTY-তে পরীক্ষিত: বক্সড HUD ফ্রেম, জমে থাকা শেষ বক্স, সারাংশ প্যানেল,
  সম্পূর্ণ মক ইনস্টল, সরু ফলব্যাক, পাইপ পরিচ্ছন্নতা এবং আগের সব রিগ্রেশন
  (conffile ক্যাসকেড, sleep-ভাঙা আপগ্রেড, ভাঙা dpkg)।

---

## [1.0.7] — 2026-08-15

### ইনস্টলার v1.1.4 — শুধু curl নয়, পুরো টুলচেইন

- বাস্তব ডিভাইস ফলো-আপ: curl আপগ্রেড হয়েছিল (8.12.1 → 8.21.0) তবুও লিংক
  ব্যর্থ — হারানো সিম্বল আসে **openssl** থেকে, তাই শুধু curl মেরামত করে কখনোই
  সমাধান হবে না। repair_curl এখন পুরো চেইন আপগ্রেড করে
  (`curl openssl openssl-tool libngtcp2 libnghttp3`) এবং তবু লিংক ব্যর্থ হলে
  সম্পূর্ণ `pkg upgrade -y` চালাতে বলে।
- সমস্যা সমাধানে (EN + BN) "curl আপগ্রেড করেও STILL ব্যর্থ" কেসটি ও তার নিশ্চিত
  সমাধান লেখা হয়েছে।

---

## [1.0.6] — 2026-08-15

### ইনস্টলার v1.1.3 + সাইট: কপি-নিরাপদ কমান্ড ও curl-সহনশীলতা

- **কপিতে আর `$` প্রম্পট ঢুকতে পারে না।** ল্যান্ডিং পেজে প্রম্পট ও জ্বলজ্বলে
  কার্সর এখন CSS pseudo-element দিয়ে আঁকা — সিলেক্ট বা কপি করলে হুবহু
  কমান্ডটিই আসে। গাইড ব্লকের কপি বাটনও প্রতিটি লাইন থেকে দেখানোর `$ `
  প্রিফিক্স বাদ দেয়। রিপোর্ট করা `No command $ found` সমস্যার সমাধান।
- **ভাঙা curl আর কিছুই আটকায় না।** আংশিক আপগ্রেডের পর curl লিংকই হতে পারে না
  (`SSL_set_quic_tls_transport_params`)। ইনস্টলার এখন প্রিফ্লাইটে এটি শনাক্ত
  করে মেরামত করে (`pkg install curl openssl`), নেটওয়ার্ক চেক wget
  ফলব্যাকসহ চলে, আর Turnip ড্রাইভার নামায় `download()` হেল্পার দিয়ে যা
  wget-এ নেমে আসে। সাইট ও প্রতিটি ডক (README, দ্রুত শুরু, ইনস্টলেশন, ম্যানুয়াল
  — EN + BN) এখন curl-মুক্ত পথ হিসেবে `wget -qO- … | bash` ওয়ান-লাইনার দেখায়।
- সমস্যা সমাধানে দুটি নতুন সেকশন: পেস্ট করা কমান্ডে `$` এবং curl
  CANNOT LINK (EN + BN), টেবিল এন্ট্রিসহ।

---

## [1.0.5] — 2026-08-15

### ইনস্টলার v1.1.2 — পুরো ইনস্টল জুড়ে অ্যানিমেশন

- **প্রতিটি কাজে লাইভ স্ট্যাটাস লাইন:** একটি স্থির অ্যানিমেটেড লাইন —
  ব্রেইল স্পিনার, সামগ্রিক ফেজ বার `[2/9] ██░░…`, স্লাইডিং অ্যাক্টিভিটি
  ট্র্যাক ও অতিবাহিত সময় — প্রতিটি টিক-এ নতুন করে আঁকা হয়, সব wrapped
  কাজের জন্য।
- **প্রতিটি দীর্ঘ কাজ এখন অ্যানিমেটেড:** Debian প্যাকেজ ইনস্টল, ইউজার
  তৈরি, Turnip ড্রাইভার স্টেজিং, লোকেল/ফন্ট সেটআপ এবং সব ঐচ্ছিক ওয়ার্কলোড
  (dev, llama.cpp, network, media, Blender) আগে প্লেইন টেক্সটে চলত; এখন
  স্পিনারের মাধ্যমে চলে, আউটপুট লগে যায়।
- **অ্যানিমেটেড ফেজ হেডার:** নয়টি ধাপের প্রতিটি শুরু হয় দুটি ছুটে যাওয়া
  রেখা ও `[N/9]` শিরোনামে — স্থির `==>` নয়।
- **বাড়তে থাকা প্রগ্রেস বার:** ফেজ-বার এখন আগের ফেজ থেকে পরের ফেজ পর্যন্ত
  নিজের ফিল অ্যানিমেট করে (▓ শিমার লিড, শতাংশ, কাউন্ট ও অতিবাহিত সময়) —
  একবার প্রিন্ট করার বদলে।
- **টাইপ করা পরবর্তী ধাপ** ও দুই লাইনের সমাপ্তি উদযাপন।
- সব টাইমিং bsleep() দিয়ে; `--no-anim`, `NO_COLOR=1` ও পাইপ করা রান
  প্লেইন টেক্সটেই থাকে। ফুল-ফ্লো রিগ্রেশন: আসল PTY-তে মক এন্ড-টু-এন্ড
  ইনস্টল সফল — উদযাপন, লঞ্চার ও অ্যালায়াস লেখা হয়েছে; আগের ব্যর্থতার
  দৃশ্যপটগুলোও (conffile ক্যাসকেড, sleep-ভাঙা আপগ্রেড, ভাঙা dpkg) পাস করে।

---

## [1.0.4] — 2026-08-15

### ইনস্টলার v1.1.1 — প্রিফিক্স বদলের সময়ও টিকে থাকা স্পিনার

- **আপগ্রেড-সময়ের এরর স্প্যাম ও হ্যাং ঝুঁকি সমাধান।** `pkg upgrade`
  Termux প্রিফিক্স বদলানোর সময় স্পিনারের `sleep` মাঝপথে ব্যর্থ হতে পারত
  (`CANNOT LINK EXECUTABLE "sleep": library "libpcre2-8.so" not found`,
  `/usr/bin/sleep: No such file or directory`) — টার্মিনালে স্প্যাম আর বিজি
  লুপের ঝুঁকি। এখন ইনস্টলার `bsleep()` ব্যবহার করে: সত্যিকারের `sleep` (stderr
  নীরব), ব্যর্থ হলে নিজের FIFO-তে বিশুদ্ধ-bash `read -t` টাইমআউট — স্পিনারের
  এমন কোনো বাইনারি দরকার নেই যা আপগ্রেড মুছে ফেলতে পারে।
- FIFO প্রিফিক্স-বদলের ধাপের আগে একবার তৈরি হয়, প্রস্থানে মুছে যায়;
  ইনস্টলারের প্রতিটি sleep এখন `bsleep` দিয়ে চলে।
- হুবহু ব্যর্থতা রিপ্লে করে রিগ্রেশন-টেস্ট (আসল PTY-তে মক sleep আপগ্রেডের
  মাঝে CANNOT-LINK তারপর হারিয়ে যাওয়া): স্পিনার ঘুরতে থেকেছে, শূন্য এরর
  স্প্যাম, ইনস্টল সবুজ। `sleep` স্থায়ীভাবে ভাঙা রেখে ফলব্যাক পেসিং যাচাই
  (১.৫ সেকেন্ড ±০.১)।

---

## [1.0.3] — 2026-08-15

### ইনস্টলার v1.1.0 — সমাধান ও সত্যিকারের টার্মিনাল থিম

- **openssl/conffile ক্যাসকেড সমাধান।** `pkg upgrade`-এ dpkg conffile প্রম্পটে
  পড়ে বন্ধ stdin-এ এরর হয়ে প্যাকেজ সিস্টেম ভেঙে যেত, ফলে পরের প্রতিটি
  ইনস্টল ব্যর্থ হতো। এখন সব apt অপারেশন নন-ইন্টারঅ্যাক্টিভভাবে
  force-confold/force-confdef সহ চলে, আপগ্রেডের আগে-পরে ভাঙা dpkg স্টেট মেরামত
  হয়, আর Debian কন্টেইনারের ভেতরের প্রতিটি apt ধাপেও একই সুরক্ষা।
- **run()-এর এক্সিট-কোড রিপোর্টিং সমাধান।** আগে ব্যর্থতায় `rc=0` দেখাত;
  এখন সত্যিকারের এক্সিট কোড ধরা ও দেখানো হয়।
- **Termux-X11 ফলব্যাক।** কোনো মিররে `termux-x11-nightly` না থাকলে ইনস্টলার
  ব্যর্থ না হয়ে স্থিতিশীল `termux-x11`-এ নেমে আসে।
- **টার্মিনাল থিম:** গ্রেডিয়েন্ট ব্যানার, অ্যানিমেটেড টাইপ করা ইন্ট্রো,
  দীর্ঘ কাজে ব্রেইল স্পিনার, শতাংশ ও ধাপ-কাউন্টারসহ কাস্টম `█▓░` প্রগ্রেস বার,
  সফলতার উদযাপন, আর থিমড আনইনস্টলার ব্যানার। `--no-anim` /
  `TERNUX_NO_ANIM=1` দিয়ে বন্ধ; `NO_COLOR=1`-এ প্লেইন আউটপুট।
- রিপোর্ট করা ব্যর্থতাটির হুবহু রিপ্লে করে রিগ্রেশন-টেস্ট (মক pkg/dpkg):
  আপগ্রেড ক্র্যাশ, মেরামত, নাইটলি-অনুপস্থিত ফলব্যাক, পরিষ্কার রান,
  আগে থেকে ভাঙা অবস্থা।

---

## [1.0.2] — 2026-08-15

### সবখানে কপি-টু-ক্লিপবোর্ড

- সাইটের প্রতিটি কোড ব্লকে এখন টার্মিনাল-ধাঁচের হেডার বার ও কপি বাটন —
  ডকুমেন্টেশন পেজ এবং ল্যান্ডিং পেজের কমান্ড ব্লক, দুই জায়গাতেই।
- ইনলাইন `code`-এ এখন ক্লিক করলেই কপি হয়, ফ্ল্যাশ কনফার্মেশনসহ।
- নতুন শেয়ার্ড `assets/js/codecopy.js` (ক্লিপবোর্ড API + পুরনো ওয়েবভিউয়ের
  জন্য ফলব্যাক); কোনো ডিপেন্ডেন্সি ছাড়াই সব পেজে চলে।

### ইনস্টলার স্পটলাইট

- এক-কমান্ড ইনস্টল বক্স এখন অ্যানিমেটেড কেন্দ্রবিন্দু: ঘূর্ণায়মান গ্রেডিয়েন্ট
  রিং, শ্বাস-প্রশ্বাসের মতো গ্লো, শাইন সুইপ, লাইভ পালস ডট, ভার্সন ট্যাগ ও
  জ্বলজ্বলে কার্সর — `prefers-reduced-motion`-এ সব বন্ধ থাকে।
- শুধু বাটন নয়, পুরো কমান্ড লাইনেই ক্লিক করলে কপি হয়।

### গাইড ক্রস-লিংক

- ল্যান্ডিং গাইডের ব্যানার ও হিরো CTA এখন ম্যানুয়াল ইনস্টলেশন পাতায় নিয়ে
  যায়; ইনস্টলেশন ও দ্রুত-শুরু পাতায় এটি "Method 3 / পদ্ধতি ৩" হিসেবে যুক্ত।

---

## [1.0.1] — 2026-08-15

### নতুন: ম্যানুয়াল ইনস্টলেশন পেজ (EN + BN)

- **ম্যানুয়াল ইনস্টলেশন** যুক্ত — প্রতিটি ধাপ হাতে-কলমে, কমান্ডে কমান্ডে:
  অ্যাপ, বেস প্যাকেজ, Debian, ইউজার ও sudo, GPU ড্রাইভার (Zink/VirGL),
  অডিও/লোকেল/ফন্ট, সম্পূর্ণ লঞ্চার ফাইল (দুটি পথই), শর্টকাট, ফ্যান্টম-কিলার,
  যাচাইকরণ ও আনইনস্টল।
- ইনস্টলেশন ও দ্রুত-শুরু পেজ থেকে লিংক; ডক-নেভ, সাইটম্যাপ ও ল্যান্ডিং কার্ডে যুক্ত।

### রেসপনসিভনেস ওভারহল (সব পেজ)

- **ইনলাইন কমান্ড এখন ভাঙতে পারে** — লম্বা ইনলাইন কমান্ড আর মোবাইলে পেজ
  ফুলিয়ে দেয় না (আগে ৩৬০px স্ক্রিনে পেজ ১১০০+ px চওড়া হতো)।
- **টেবিল ডেস্কটপে স্বাভাবিকভাবে র্যাপ করে**, মোবাইলে দরকার হলেই স্ক্রল-বক্স।
- **স্টিকি নেভ এক সারিতে** — মোবাইলে ২–৩ সারিতে ভাঙে না, পাশে স্ক্রল করে।
- **ল্যান্ডিং গাইড কার্ড ঠিক করা হয়েছে** — লম্বা কমান্ড আর কার্ড ৬৪০px
  চওড়া করে না; হিরো, বাটন, ধাপ-কার্ড ও সুইচের জন্য মোবাইল টিউনিং।
- Playwright দিয়ে ৩৬০/৭৬৮/১২৮০/১৯২০px-এ সব পেজ পরীক্ষিত: ০ অনুভূমিক ওভারফ্লো।

---

## [1.0.0] — 2026-08-15

### প্রথম পাবলিক রিলিজ — ফ্রি ও ওপেন

- **এক-কমান্ড ইনস্টলার প্রকাশ।** `install.sh` এখন পাবলিক, MIT-লাইসেন্সকৃত,
  একক-ফাইল ইনস্টলার: প্রিফ্লাইট → বেস প্যাকেজ → Debian + Xfce4 → GPU ড্রাইভার
  (Zink/Turnip বা VirGL) → অডিও/লোকেল/ফন্ট → লঞ্চার → শর্টকাট → ঐচ্ছিক
  ওয়ার্কলোড → ফ্যান্টম-কিলার পরামর্শ → যাচাইকরণ।
- **ইনস্টলার টুলিং:** `--yes`, `--user`, `--locale`, `--backend`, `--zsh`,
  ওয়ার্কলোড ফ্ল্যাগ (`--with-dev`, `--with-llm`, `--with-network`,
  `--with-media`, `--with-blender`, `--all`), `--doctor [--fix]`, `--resume`,
  `--status`, `--uninstall`, `--version`, `--help`।
- **নিরাপত্তা শক্তিশালীকরণ:** ড্রাইভার আর্কাইভ যাচাই (লিংক নেই, পাথ-ট্রাভার্সাল
  নেই, শুধু অনুমোদিত এক্সট্র্যাকশন), ইনস্টল স্টেটে SHA-256 রেকর্ড,
  `visudo`-যাচাইকৃত sudoers ড্রপ-ইন, আইডেমপোটেন্ট ধাপ, যাচাইকৃত বাইনারি।
- **আলাদা `uninstall.sh`** — সেশন থামানো, লঞ্চার/শর্টকাট অপসারণ ও কন্টেইনার
  ডিলিটসহ।
- **ডকুমেন্টেশন গোড়া থেকে নতুন, EN + BN:** দ্রুত শুরু, ইনস্টলেশন (প্রতিটি
  ধাপের "কেন" সহ), ব্যবহার, কনফিগারেশন, সমস্যা সমাধান (লক্ষণ → কারণ →
  সমাধান), আর্কিটেকচার ও সাধারণ প্রশ্ন। এই পরিবর্তনলগসহ প্রতিটি পাতার বাংলা
  মিরর।
- **সাইট পুনর্নির্মিত:** কপি-যোগ্য এক-কমান্ড ইনস্টল বক্স, GPU পথ সুইচ, ধাপ ও
  ডিজাইন-সিদ্ধান্ত সেকশনসহ ল্যান্ডিং পেজ; "Pro শীঘ্রই আসছে" ভাষা ও
  প্রাইভেট-ইনস্টলার কথাবার্তা সরানো হয়েছে — ternux এখন ফ্রি সফটওয়্যার।
- **অপসারিত:** Pro পেজ ও পাবলিক/প্রাইভেট ডকুমেন্টেশন সীমানা।

---

## [0.x] — 2026-08-13 ও তার আগে

প্রি-রিলিজ যুগ: প্রাইভেট ইনস্টলার বর্ণনাকারী শুধু-ডকুমেন্টেশন সাইট।
1.0.0-এ বাতিল — ইনস্টলার নিজেই এখন MIT-তে পাবলিক।

---

*ternux — Copyright (c) 2026 Sobuj Miah ([@soobujmiah](https://github.com/soobujmiah)) · Apache-2.0*
