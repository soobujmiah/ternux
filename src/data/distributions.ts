export type Localized = { en: string; bn: string };

export type DistroSpec = {
  label: Localized;
  value: Localized;
  note?: Localized;
};

export type DistroDoc = {
  href: string;
  en: string;
  bn: string;
};

export type Distro = {
  slug: "debian" | "ubuntu" | "kali" | "alpine";
  code: string;
  name: string;
  bnName: string;
  status: Localized;
  statusKind: "recommended" | "maintained";
  tagline: Localized;
  lede: Localized;
  bestFor: Localized;
  overview: Localized[];
  specs: DistroSpec[];
  installTitle: Localized;
  installNote: Localized;
  installCommand: string;
  configuration: Localized[];
  graphics: Localized;
  limitations: Localized[];
  docs: DistroDoc[];
};

export const distros: Distro[] = [
  {
    slug: "debian",
    code: "DEB",
    name: "Debian",
    bnName: "ডেবিয়ান",
    status: { en: "Recommended default", bn: "সুপারিশকৃত ডিফল্ট" },
    statusKind: "recommended",
    tagline: {
      en: "The stable foundation with the deepest evidence.",
      bn: "সবচেয়ে গভীর প্রমাণসহ স্থিতিশীল ভিত্তি।",
    },
    lede: {
      en: "Debian is the profile Ternux installs when you do not choose otherwise. It carries the deepest qualification record in the project: clean-guest CI, installed-device checks, and a validated Turnip payload for the Zink graphics route.",
      bn: "আপনি অন্য কিছু না বেছে নিলে Ternux ঠিক Debian-ই ইনস্টল করে। প্রকল্পের সবচেয়ে গভীর যোগ্যতা-নথি এরই সঙ্গে: পরিষ্কার-গেস্ট CI, ইনস্টলড-ডিভাইস পরীক্ষা, এবং Zink গ্রাফিক্স রুটের জন্য যাচাইকৃত Turnip পেলোড।",
    },
    bestFor: {
      en: "First installs, daily desktop work, development, and anyone who wants the longest evidence trail.",
      bn: "প্রথম ইনস্টল, দৈনন্দিন ডেস্কটপ কাজ, ডেভেলপমেন্ট — এবং যারা দীর্ঘতম প্রমাণ-পথ চান।",
    },
    overview: [
      {
        en: "The Debian guest uses APT, the Xfce desktop, and Ternux's Debian-specific desktop recipe: fonts, locale, audio wiring, and the graphics route are configured as one unit. Debian Trixie ships the Turnip payload that Ternux validates for Adreno Zink setups.",
        bn: "Debian গেস্ট APT, Xfce ডেস্কটপ এবং Ternux-এর Debian-নির্দিষ্ট ডেস্কটপ রেসিপি ব্যবহার করে: ফন্ট, লোকেল, অডিও ওয়্যারিং ও গ্রাফিক্স রুট এক ইউনিট হিসেবে কনফিগার হয়। Debian Trixie-তে সেই Turnip পেলোড আসে যা Ternux Adreno Zink সেটআপের জন্য যাচাই করে।",
      },
      {
        en: "Clean-container CI covers Debian alongside Ubuntu and Alpine, and the installed Debian guest on the reference phone has passed repeated desktop, input, and renderer checks. Evidence still comes from specific devices — it is not a certification for every Android phone.",
        bn: "পরিষ্কার-কনটেইনার CI Debian কভার করে Ubuntu ও Alpine-এর সঙ্গে, আর রেফারেন্স ফোনে ইনস্টলড Debian গেস্ট বারবার ডেস্কটপ, ইনপুট ও রেন্ডারার পরীক্ষায় পাস করেছে। তবু প্রমাণ নির্দিষ্ট ডিভাইস থেকেই এসেছে — এটা প্রতিটি অ্যান্ড্রয়েড ফোনের সনদ নয়।",
      },
    ],
    specs: [
      {
        label: { en: "Package manager", bn: "প্যাকেজ ম্যানেজার" },
        value: {
          en: "APT (Debian repositories)",
          bn: "APT (Debian রিপোজিটরি)",
        },
      },
      {
        label: { en: "Desktop", bn: "ডেস্কটপ" },
        value: { en: "Xfce 4", bn: "Xfce 4" },
      },
      {
        label: { en: "Evidence depth", bn: "প্রমাণের গভীরতা" },
        value: {
          en: "Clean CI + installed device",
          bn: "পরিষ্কার CI + ইনস্টলড ডিভাইস",
        },
        note: {
          en: "Deepest qualification record of the four profiles",
          bn: "চার প্রোফাইলের মধ্যে সবচেয়ে গভীর যোগ্যতা-নথি",
        },
      },
      {
        label: { en: "GPU route", bn: "GPU রুট" },
        value: {
          en: "Zink/Turnip validated payload (Trixie), VirGL fallback",
          bn: "Zink/Turnip যাচাইকৃত পেলোড (Trixie), VirGL ফলব্যাক",
        },
      },
      {
        label: { en: "Optional workloads", bn: "ঐচ্ছিক ওয়ার্কলোড" },
        value: {
          en: "Supported (APT guest)",
          bn: "সমর্থিত (APT গেস্ট)",
        },
      },
    ],
    installTitle: {
      en: "Install the Debian profile",
      bn: "Debian প্রোফাইল ইনস্টল করুন",
    },
    installNote: {
      en: "Debian is selected by default — you can omit --distro entirely. To add Debian alongside guests you already run, use tx distro install debian from Termux.",
      bn: "Debian ডিফল্ট হিসেবেই নির্বাচিত — --distro না দিলেও চলবে। যে গেস্টগুলো ইতিমধ্যে চালাচেন সেগুলোর পাশে Debian যোগ করতে Termux থেকে tx distro install debian চালান।",
    },
    installCommand: "bash install.sh --distro debian",
    configuration: [
      {
        en: "On the Zink route, Mesa packages are held with apt-mark hold so a routine upgrade cannot silently revert you to software rendering.",
        bn: "Zink রুটে Mesa প্যাকেজ apt-mark hold দেওয়া থাকে, যাতে সাধারণ আপগ্রেড নীরবে আপনাকে সফটওয়্যার রেন্ডারিংয়ে ফিরিয়ে না দেয়।",
      },
      {
        en: "Bangla locale and input are set up during guest configuration; the desktop ships with the Ternux theme and phone-sized window defaults.",
        bn: "গেস্ট কনফিগারেশনের সময় বাংলা লোকেল ও ইনপুট সেট হয়; ডেস্কটপ Ternux থিম ও ফোন-আকার উইন্ডো ডিফল্টসহ আসে।",
      },
      {
        en: "Debian packages update inside the guest with sudo apt update && sudo apt upgrade — read the graphics-persistence notes before touching Mesa.",
        bn: "গেস্টের ভেতরে sudo apt update && sudo apt upgrade দিয়ে Debian প্যাকেজ আপডেট হয় — Mesa ছোঁয়ার আগে গ্রাফিক্স-পারসিস্ট্যান্স নোট পড়ুন।",
      },
    ],
    graphics: {
      en: "Adreno/KGSL devices prefer Zink with Ternux's validated Turnip payload on Debian Trixie. VirGL remains the compatibility route; verify the live renderer with glxinfo -B inside the desktop.",
      bn: "Adreno/KGSL ডিভাইসে Debian Trixie-তে Ternux-এর যাচাইকৃত Turnip পেলোডসহ Zink প্রাধান্য পায়। VirGL সামঞ্জস্য রুট হিসেবে থাকে; ডেস্কটপের ভেতরে glxinfo -B দিয়ে সক্রিয় রেন্ডারার যাচাই করুন।",
    },
    limitations: [
      {
        en: "PRoot is user space: no systemd, no kernel modules, no privileged mounts inside the guest.",
        bn: "PRoot ইউজার-স্পেস: গেস্টের ভেতরে systemd, কার্নেল মডিউল বা প্রিভিলেজড মাউন্ট নেই।",
      },
      {
        en: "Evidence is device-specific. Results from the Redmi Turbo 4 Pro / Adreno 825 reference phone do not certify other hardware.",
        bn: "প্রমাণ ডিভাইস-নির্দিষ্ট। Redmi Turbo 4 Pro / Adreno 825 রেফারেন্স ফোনের ফল অন্য হার্ডওয়্যারের সনদ নয়।",
      },
    ],
    docs: [
      {
        href: "/docs/QUICK-START.html",
        en: "Quick start",
        bn: "দ্রুত শুরু",
      },
      {
        href: "/docs/GRAPHICS-PERSISTENCE.html",
        en: "Graphics persistence",
        bn: "গ্রাফিক্স স্থায়িত্ব",
      },
      {
        href: "/docs/INSTALLATION.html",
        en: "Installation guide",
        bn: "ইনস্টল নির্দেশিকা",
      },
    ],
  },
  {
    slug: "ubuntu",
    code: "UBU",
    name: "Ubuntu",
    bnName: "উবুন্টু",
    status: { en: "Maintained profile", bn: "পরিচালিত প্রোফাইল" },
    statusKind: "maintained",
    tagline: {
      en: "The Ubuntu userland, same workstation frame.",
      bn: "একই ওয়ার্কস্টেশন ফ্রেমে Ubuntu ইউজারল্যান্ড।",
    },
    lede: {
      en: "Ubuntu runs as an independent PRoot guest with its own APT repositories and desktop packages. It shares the Ternux workstation workflow while keeping Ubuntu's toolchain and library versions intact.",
      bn: "Ubuntu নিজস্ব APT রিপোজিটরি ও ডেস্কটপ প্যাকেজসহ একটি স্বাধীন PRoot গেস্ট হিসেবে চলে। এটি Ternux ওয়ার্কস্টেশন কাজ-পদ্ধতি ভাগ করে নেয়, আর Ubuntu-এর টুলচেইন ও লাইব্রেরি সংস্করণ অক্ষত রাখে।",
    },
    bestFor: {
      en: "Teams and courses standardised on Ubuntu, and anyone matching an existing Ubuntu workflow.",
      bn: "Ubuntu-তে মান নির্ধারিত টিম ও কোর্স, এবং বিদ্যমান Ubuntu কাজ-পদ্ধতির সঙ্গে মিল রাখতে চান এমন সবাই।",
    },
    overview: [
      {
        en: "The Ubuntu profile installs Ubuntu's own userland through the same installer phases as every other managed guest: display, audio, locale, graphics route, and desktop recipe are applied on top of the Ubuntu base.",
        bn: "Ubuntu প্রোফাইল অন্য যেকোনো পরিচালিত গেস্টের মতোই একই ইনস্টলার ফেজে Ubuntu-এর নিজস্ব ইউজারল্যান্ড ইনস্টল করে: ডিসপ্লে, অডিও, লোকেল, গ্রাফিক্স রুট ও ডেস্কটপ রেসিপি ভিত্তি-তলে প্রয়োগ হয়।",
      },
      {
        en: "Clean-container CI covers Ubuntu in the browser qualification matrix, and installed-device checks observed Zink/Turnip rendering with synthetic terminal input on the reference phone.",
        bn: "পরিষ্কার-কনটেইনার CI ব্রাউজার যোগ্যতা ম্যাট্রিক্সে Ubuntu কভার করে, আর ইনস্টলড-ডিভাইস পরীক্ষায় রেফারেন্স ফোনে সিন্থেটিক টার্মিনাল ইনপুটসহ Zink/Turnip রেন্ডারিং পর্যবেক্ষিত হয়েছে।",
      },
    ],
    specs: [
      {
        label: { en: "Package manager", bn: "প্যাকেজ ম্যানেজার" },
        value: {
          en: "APT (Ubuntu repositories)",
          bn: "APT (Ubuntu রিপোজিটরি)",
        },
      },
      {
        label: { en: "Desktop", bn: "ডেস্কটপ" },
        value: { en: "Xfce 4", bn: "Xfce 4" },
      },
      {
        label: { en: "Evidence depth", bn: "প্রমাণের গভীরতা" },
        value: {
          en: "Clean CI + installed device",
          bn: "পরিষ্কার CI + ইনস্টলড ডিভাইস",
        },
      },
      {
        label: { en: "GPU route", bn: "GPU রুট" },
        value: {
          en: "Distro-native Mesa/Freedreno (Zink observed), VirGL route",
          bn: "ডিস্ট্রো-নেটিভ Mesa/Freedreno (Zink পর্যবেক্ষিত), VirGL রুট",
        },
      },
      {
        label: { en: "Optional workloads", bn: "ঐচ্ছিক ওয়ার্কলোড" },
        value: { en: "Supported (APT guest)", bn: "সমর্থিত (APT গেস্ট)" },
      },
    ],
    installTitle: {
      en: "Install the Ubuntu profile",
      bn: "Ubuntu প্রোফাইল ইনস্টল করুন",
    },
    installNote: {
      en: "Select Ubuntu in the installer checklist, add it to an existing setup with tx distro install ubuntu, or install several profiles in one pass with --distros.",
      bn: "ইনস্টলার চেকলিস্টে Ubuntu বেছে নিন, tx distro install ubuntu দিয়ে বিদ্যমান সেটআপে যোগ করুন, অথবা --distros দিয়ে এক ধাপে একাধিক প্রোফাইল ইনস্টল করুন।",
    },
    installCommand: "bash install.sh --distro ubuntu",
    configuration: [
      {
        en: "Ubuntu keeps its own release cadence inside the guest; update with sudo apt update && sudo apt upgrade from the desktop terminal.",
        bn: "গেস্টের ভেতরে Ubuntu নিজস্ব রিলিজ ছন্দ বজায় রাখে; ডেস্কটপ টার্মিনাল থেকে sudo apt update && sudo apt upgrade দিয়ে আপডেট করুন।",
      },
      {
        en: "Mesa packages are held on the Zink route just like Debian — unhold deliberately when you intend to change the graphics stack.",
        bn: "Debian-এর মতোই Zink রুটে Mesa প্যাকেজ hold থাকে — গ্রাফিক্স স্ট্যাক বদলাতে চাইলে ইচ্ছাকৃতভাবে unhold করুন।",
      },
    ],
    graphics: {
      en: "Ubuntu uses its distro-native Mesa/Freedreno packages for the Zink route; Vulkan and Zink GLX were observed on the installed guest. After a failed VirGL preflight the llvmpipe fallback is not verified on this profile.",
      bn: "Zink রুটের জন্য Ubuntu নিজস্ব Mesa/Freedreno প্যাকেজ ব্যবহার করে; ইনস্টলড গেস্টে Vulkan ও Zink GLX পর্যবেক্ষিত হয়েছে। VirGL preflight ব্যর্থ হলে এই প্রোফাইলে llvmpipe ফলব্যাক যাচাই করা নেই।",
    },
    limitations: [
      {
        en: "The software (llvmpipe) fallback after a failed VirGL preflight crashed with SIGILL in live checks — do not rely on it as a safety net.",
        bn: "VirGL preflight ব্যর্থ হওয়ার পর সফটওয়্যার (llvmpipe) ফলব্যাক লাইভ পরীক্ষায় SIGILL দিয়ে ক্র্যাশ করেছে — এটাকে নিরাপত্তা-জাল হিসেবে বিশ্বাস করবেন না।",
      },
      {
        en: "Ubuntu evidence exists, but Debian remains the recommended default for first-time installs.",
        bn: "Ubuntu-এর প্রমাণ আছে, তবু প্রথমবার ইনস্টলের জন্য Debian-ই সুপারিশকৃত ডিফল্ট।",
      },
    ],
    docs: [
      {
        href: "/docs/QUICK-START.html",
        en: "Quick start",
        bn: "দ্রুত শুরু",
      },
      {
        href: "/docs/INSTALLATION.html",
        en: "Installation guide",
        bn: "ইনস্টল নির্দেশিকা",
      },
      {
        href: "/docs/TROUBLESHOOTING.html",
        en: "Troubleshooting",
        bn: "সমস্যা সমাধান",
      },
    ],
  },
  {
    slug: "kali",
    code: "KAL",
    name: "Kali Linux",
    bnName: "কালি লিনাক্স",
    status: { en: "Maintained profile", bn: "পরিচালিত প্রোফাইল" },
    statusKind: "maintained",
    tagline: {
      en: "Security tooling inside a container you can delete.",
      bn: "যে কনটেইনার মুছে ফেলা যায়, তার ভেতরে সিকিউরিটি টুল।",
    },
    lede: {
      en: "The Kali profile brings Kali's rolling security ecosystem into the same workstation frame. Its device evidence is real but narrower than the other three maintained profiles — that difference stays visible here.",
      bn: "Kali প্রোফাইল একই ওয়ার্কস্টেশন ফ্রেমে Kali-এর রোলিং সিকিউরিটি ইকোসিস্টেম নিয়ে আসে। এর ডিভাইস-প্রমাণ বাস্তব কিন্তু অন্য তিনটি পরিচালিত প্রোফাইলের চেয়ে সংকীর্ণ — সেই পার্থক্য এখানে স্পষ্ট থাকে।",
    },
    bestFor: {
      en: "Authorised security practice, auditing labs, and CTF-style work on a phone you can wipe.",
      bn: "অনুমোদিত সিকিউরিটি অনুশীলন, অডিট ল্যাব এবং মুছে ফেলা যায় এমন ফোনে CTF-ধাঁচের কাজ।",
    },
    overview: [
      {
        en: "Kali installs as a managed APT guest with Xfce, just like Debian and Ubuntu. The profile keeps Kali's tool categories intact while Ternux handles display, audio, graphics routing, and the desktop recipe around them.",
        bn: "Debian ও Ubuntu-এর মতোই Kali Xfceসহ একটি পরিচালিত APT গেস্ট হিসেবে ইনস্টল হয়। প্রোফাইল Kali-এর টুল ক্যাটাগরি অক্ষত রাখে, আর Ternux চারপাশে ডিসপ্লে, অডিও, গ্রাফিক্স রুটিং ও ডেস্কটপ রেসিপি সামলায়।",
      },
      {
        en: "Kali has a detailed installed reference-device desktop check, but it is not part of the clean-browser CI matrix that covers Debian, Ubuntu, and Alpine. Read that asymmetry as a coverage limit, not a defect.",
        bn: "Kali-এর একটি বিস্তারিত ইনস্টলড-রেফারেন্স-ডিভাইস ডেস্কটপ পরীক্ষা আছে, কিন্তু Debian, Ubuntu ও Alpine কভার করা পরিষ্কার-ব্রাউজার CI ম্যাট্রিক্সের অংশ নয়। এই অসমতাকে কভারেজ-সীমা হিসেবে পড়ুন, ত্রুটি হিসেবে নয়।",
      },
    ],
    specs: [
      {
        label: { en: "Package manager", bn: "প্যাকেজ ম্যানেজার" },
        value: { en: "APT (Kali rolling)", bn: "APT (Kali rolling)" },
      },
      {
        label: { en: "Desktop", bn: "ডেস্কটপ" },
        value: { en: "Xfce 4", bn: "Xfce 4" },
      },
      {
        label: { en: "Evidence depth", bn: "প্রমাণের গভীরতা" },
        value: {
          en: "Installed device only",
          bn: "কেবল ইনস্টলড ডিভাইস",
        },
        note: {
          en: "Not in the clean-browser CI matrix",
          bn: "পরিষ্কার-ব্রাউজার CI ম্যাট্রিক্সে নেই",
        },
      },
      {
        label: { en: "GPU route", bn: "GPU রুট" },
        value: {
          en: "Pinned Mesa/Turnip assets, VirGL route",
          bn: "পিনড Mesa/Turnip অ্যাসেট, VirGL রুট",
        },
      },
      {
        label: { en: "Optional workloads", bn: "ঐচ্ছিক ওয়ার্কলোড" },
        value: { en: "Supported (APT guest)", bn: "সমর্থিত (APT গেস্ট)" },
      },
    ],
    installTitle: {
      en: "Install the Kali profile",
      bn: "Kali প্রোফাইল ইনস্টল করুন",
    },
    installNote: {
      en: "Choose Kali in the installer checklist or run tx distro install kali. A profile without clean CI coverage prints a warning — treat the first run as your own verification.",
      bn: "ইনস্টলার চেকলিস্টে Kali বেছে নিন অথবা tx distro install kali চালান। পরিষ্কার CI কভারেজ নেই এমন প্রোফাইল সতর্কতা দেয় — প্রথম রানটিকে নিজের যাচাই হিসেবে দেখুন।",
    },
    installCommand: "bash install.sh --distro kali",
    configuration: [
      {
        en: "Run security tooling only against systems you are authorised to test. The --with-network workload (nmap, tmux) is intended for authorised lab use.",
        bn: "কেবল যে সিস্টেম পরীক্ষার অনুমোদন আপনার আছে সেগুলোতেই সিকিউরিটি টুল চালান। --with-network ওয়ার্কলোড (nmap, tmux) অনুমোদিত ল্যাব ব্যবহারের জন্য।",
      },
      {
        en: "Kali rolling moves fast; snapshot your guest with proot-distro backup before large toolchain updates.",
        bn: "Kali rolling দ্রুত এগোয়; বড় টুলচেইন আপডেটের আগে proot-distro backup দিয়ে গেস্টের স্ন্যাপশট নিন।",
      },
    ],
    graphics: {
      en: "Kali has pinned Mesa/Turnip assets for the Zink route on Adreno, and Zink GLX was observed on the installed guest. Like Ubuntu, the llvmpipe fallback after a failed VirGL preflight is not verified.",
      bn: "Adreno-তে Zink রুটের জন্য Kali-এর পিনড Mesa/Turnip অ্যাসেট আছে, আর ইনস্টলড গেস্টে Zink GLX পর্যবেক্ষিত হয়েছে। Ubuntu-এর মতোই VirGL preflight ব্যর্থ হওয়ার পর llvmpipe ফলব্যাক যাচাই করা নেই।",
    },
    limitations: [
      {
        en: "Narrower evidence than Debian, Ubuntu, and Alpine: no clean-install CI row for Kali in the browser matrix.",
        bn: "Debian, Ubuntu ও Alpine-এর চেয়ে সংকীর্ণ প্রমাণ: ব্রাউজার ম্যাট্রিক্সে পরিষ্কার-ইনস্টল CI সারি নেই।",
      },
      {
        en: "Kali's toolset assumes authorised testing. Using it without permission is out of scope for this project.",
        bn: "Kali-এর টুলসেট অনুমোদিত পরীক্ষার ধারণা ধরে চলে। অনুমতি ছাড়া এর ব্যবহার এই প্রকল্পের পরিধির বাইরে।",
      },
    ],
    docs: [
      {
        href: "/docs/INSTALLATION.html",
        en: "Installation guide",
        bn: "ইনস্টল নির্দেশিকা",
      },
      {
        href: "/docs/WORKLOADS.html",
        en: "Network workload",
        bn: "নেটওয়ার্ক ওয়ার্কলোড",
      },
      {
        href: "https://github.com/soobujmiah/ternux/blob/main/docs/audit/DEVICE-VERIFICATION.md",
        en: "Device verification record",
        bn: "ডিভাইস যাচাই নথি",
      },
    ],
  },
  {
    slug: "alpine",
    code: "ALP",
    name: "Alpine Linux",
    bnName: "আল্পাইন লিনাক্স",
    status: { en: "Maintained profile", bn: "পরিচালিত প্রোফাইল" },
    statusKind: "maintained",
    tagline: {
      en: "The compact APK-based profile.",
      bn: "কমপ্যাক্ট APK-ভিত্তিক প্রোফাইল।",
    },
    lede: {
      en: "Alpine brings a small, fast APT-free userland to the workstation — APK packages, a lean Xfce setup, and its own compatibility caveats that this page states up front.",
      bn: "Alpine ওয়ার্কস্টেশনে একটি ছোট, দ্রুত, APT-মুক্ত ইউজারল্যান্ড নিয়ে আসে — APK প্যাকেজ, হালকা Xfce সেটআপ, এবং নিজস্ব সামঞ্জস্য-সতর্কতা, যা এই পাতা আগেভাগেই বলে দেয়।",
    },
    bestFor: {
      en: "Lightweight sessions, low-storage devices, and experimenting with a non-APT package family.",
      bn: "হালকা সেশন, কম-স্টোরেজ ডিভাইস এবং APT-বহির্ভূত প্যাকেজ পরিবার নিয়ে পরীক্ষা।",
    },
    overview: [
      {
        en: "Alpine is one of the four profiles covered by clean-container CI and installed-device checks. It uses APK rather than APT, which changes package commands but not the workstation workflow around them.",
        bn: "Alpine পরিষ্কার-কনটেইনার CI ও ইনস্টলড-ডিভাইস পরীক্ষায় কভার করা চার প্রোফাইলের একটি। এটি APT-এর বদলে APK ব্যবহার করে, ফলে প্যাকেজ কমান্ড বদলায় কিন্তু চারপাশের ওয়ার্কস্টেশন কাজ-পদ্ধতি নয়।",
      },
      {
        en: "One structural caveat is unique to Alpine: Glycin image loaders need Bubblewrap namespaces that PRoot cannot provide, so Ternux installs a narrowly scoped launcher for those loaders. All other Bubblewrap commands still use the system binary.",
        bn: "Alpine-এর জন্য একটি কাঠামোগত সতর্কতা অনন্য: Glycin ইমেজ লোডারে Bubblewrap নেমস্পেস লাগে, যা PRoot দিতে পারে না — তাই Ternux শুধু সেই লোডারগুলোর জন্য সংকীর্ণ-পরিধির একটি লঞ্চার ইনস্টল করে। অন্য সব Bubblewrap কমান্ড এখনো সিস্টেম বাইনারি ব্যবহার করে।",
      },
    ],
    specs: [
      {
        label: { en: "Package manager", bn: "প্যাকেজ ম্যানেজার" },
        value: { en: "APK", bn: "APK" },
      },
      {
        label: { en: "Desktop", bn: "ডেস্কটপ" },
        value: { en: "Xfce 4 (lean setup)", bn: "Xfce 4 (হালকা সেটআপ)" },
      },
      {
        label: { en: "Evidence depth", bn: "প্রমাণের গভীরতা" },
        value: {
          en: "Clean CI + installed device",
          bn: "পরিষ্কার CI + ইনস্টলড ডিভাইস",
        },
        note: {
          en: "Qualified with a Ctrl+Space event caveat",
          bn: "Ctrl+Space ইভেন্ট সতর্কতাসহ যোগ্যতা",
        },
      },
      {
        label: { en: "GPU route", bn: "GPU রুট" },
        value: {
          en: "Pinned Zink assets (3.24/3.25); VirGL has known gaps",
          bn: "পিনড Zink অ্যাসেট (3.24/3.25); VirGL-এ পরিচিত ঘাটতি",
        },
      },
      {
        label: { en: "Optional workloads", bn: "ঐচ্ছিক ওয়ার্কলোড" },
        value: {
          en: "Not supported — workloads require an APT guest",
          bn: "সমর্থিত নয় — ওয়ার্কলোডে APT গেস্ট লাগে",
        },
      },
    ],
    installTitle: {
      en: "Install the Alpine profile",
      bn: "Alpine প্রোফাইল ইনস্টল করুন",
    },
    installNote: {
      en: "Choose Alpine in the installer checklist or run tx distro install alpine. Remember that optional dev/AI/media workloads currently require an APT guest.",
      bn: "ইনস্টলার চেকলিস্টে Alpine বেছে নিন অথবা tx distro install alpine চালান। মনে রাখবেন ঐচ্ছিক ডেভ/AI/মিডিয়া ওয়ার্কলোডে বর্তমানে APT গেস্ট লাগে।",
    },
    installCommand: "bash install.sh --distro alpine",
    configuration: [
      {
        en: "The installer sets up IBus Avro input for Bangla inside the Alpine desktop, matching the profile's lightweight font stack.",
        bn: "ইনস্টলার Alpine ডেস্কটপের ভেতরে বাংলার জন্য IBus Avro ইনপুট সেট করে, প্রোফাইলের হালকা ফন্ট স্ট্যাকের সঙ্গে মিলিয়ে।",
      },
      {
        en: "Treat image files opened in Alpine as input to code running inside that guest — the Glycin loader shim removes Bubblewrap isolation for those loaders by design.",
        bn: "Alpine-এ খোলা ইমেজ ফাইলগুলো গেস্টের ভেতরে চলা কোডের ইনপুট হিসেবে দেখুন — নকশা অনুযায়ী Glycin লোডার শিম সেই লোডারগুলোর জন্য Bubblewrap আইসোলেশন তুলে দেয়।",
      },
    ],
    graphics: {
      en: "Alpine 3.24/3.25 have pinned Zink assets and Zink rendering was observed on the installed guest. Two known gaps: VirGL failed to create a DRI screen on Alpine in live checks, and the Zink install can stop at GPU detection (documented workaround in troubleshooting).",
      bn: "Alpine 3.24/3.25-এ পিনড Zink অ্যাসেট আছে এবং ইনস্টলড গেস্টে Zink রেন্ডারিং পর্যবেক্ষিত হয়েছে। দুটি পরিচিত ঘাটতি: লাইভ পরীক্ষায় VirGL Alpine-এ DRI স্ক্রিন তৈরি করতে ব্যর্থ হয়েছে, আর Zink ইনস্টল GPU ডিটেকশনে থেমে যেতে পারে (সমস্যা-সমাধানে প্রকাশিত সমাধান)।",
    },
    limitations: [
      {
        en: "Optional software workloads (dev toolchains, Blender, llama.cpp) require an APT guest and are not supported on Alpine today.",
        bn: "ঐচ্ছিক সফটওয়্যার ওয়ার্কলোড (ডেভ টুলচেইন, Blender, llama.cpp)-এ APT গেস্ট লাগে এবং আজ Alpine-এ সমর্থিত নয়।",
      },
      {
        en: "A Ctrl+Space keyboard-event caveat remains recorded for the qualified Alpine session.",
        bn: "যোগ্য Alpine সেশনের জন্য Ctrl+Space কীবোর্ড-ইভেন্ট সতর্কতা নথিভুক্ত থেকেছে।",
      },
      {
        en: "The Glycin loader shim narrows isolation for image decoding; keep guest user and shared-storage grants limited to what you trust.",
        bn: "Glycin লোডার শিম ইমেজ ডিকোডিংয়ের আইসোলেশন কমায়; গেস্ট ইউজার ও শেয়ারড-স্টোরেজ অনুমতি বিশ্বস্ত জিনিসের মধ্যেই সীমাবদ্ধ রাখুন।",
      },
    ],
    docs: [
      {
        href: "/docs/TROUBLESHOOTING.html",
        en: "Alpine Zink troubleshooting",
        bn: "Alpine Zink সমস্যা সমাধান",
      },
      {
        href: "/docs/ARCHITECTURE.html",
        en: "Architecture (Alpine shim)",
        bn: "স্থাপত্য (Alpine শিম)",
      },
      {
        href: "/docs/INSTALLATION.html",
        en: "Installation guide",
        bn: "ইনস্টল নির্দেশিকা",
      },
    ],
  },
];
