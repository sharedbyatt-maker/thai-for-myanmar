import 'thai_alphabet.dart';

class WordSample {
  const WordSample({
    required this.thai,
    required this.readingMy,
    required this.meaningMy,
  });

  final String thai;
  final String readingMy;
  final String meaningMy;
}

class ConsonantGuide {
  const ConsonantGuide({
    required this.initialMy,
    required this.finalMy,
    required this.tipMy,
    required this.readingBaseMy,
    required this.samples,
  });

  final String initialMy;
  final String finalMy;
  final String tipMy;
  final String readingBaseMy;
  final List<WordSample> samples;
}

class ConsonantSoundGroup {
  const ConsonantSoundGroup({
    required this.soundMy,
    required this.glyphs,
    required this.noteMy,
  });

  final String soundMy;
  final List<String> glyphs;
  final String noteMy;
}

class VowelGuide {
  const VowelGuide({
    required this.carrierDisplay,
    required this.dottedPattern,
    required this.soundLabelMy,
    required this.mouthTipMy,
    required this.exampleBreakdownMy,
    required this.canCombine,
    required this.combineSuffixMy,
  });

  final String carrierDisplay;
  final String dottedPattern;
  final String soundLabelMy;
  final String mouthTipMy;
  final String exampleBreakdownMy;
  final bool canCombine;

  /// Burmese vowel attachment applied after a consonant base (e.g. `ာ`, `ိ`, `ေ့`).
  final String combineSuffixMy;
}

class VowelPairRow {
  const VowelPairRow({
    required this.shortVowel,
    required this.longVowel,
    required this.placementMy,
    required this.codeBadge,
  });

  final ThaiLetter shortVowel;
  final ThaiLetter longVowel;
  final String placementMy;
  final String codeBadge;
}

class WordBlendExample {
  const WordBlendExample({
    required this.thai,
    required this.partsFormula,
    required this.readingMy,
    required this.meaningMy,
  });

  final String thai;
  final String partsFormula;
  final String readingMy;
  final String meaningMy;
}

class AlphabetMicroLesson {
  const AlphabetMicroLesson({
    required this.id,
    required this.titleMy,
    required this.subtitleMy,
    required this.glyphs,
    required this.isVowel,
  });

  final String id;
  final String titleMy;
  final String subtitleMy;
  final List<String> glyphs;
  final bool isVowel;
}

const Map<String, ConsonantGuide> _consonantGuides = {
  'ก': ConsonantGuide(
    initialMy: 'က',
    finalMy: '-က် (-k)',
    tipMy:
        'မြန်မာ “က” သံ (လေမထွက်) — အလယ်ဗျည်းဖြစ်လို့ အသံ ၅ မျိုးလုံး ထွက်နိုင်ပါတယ်။',
    readingBaseMy: 'က',
    samples: [
      WordSample(thai: 'ไก่', readingMy: 'ကိုင်', meaningMy: 'ကြက်'),
      WordSample(thai: 'กิน', readingMy: 'ကင်', meaningMy: 'စားသည်'),
      WordSample(thai: 'กา', readingMy: 'ကာ', meaningMy: 'ကျီးကန်း'),
    ],
  ),
  'ข': ConsonantGuide(
    initialMy: 'ခ',
    finalMy: '-က် (-k)',
    tipMy:
        'မြန်မာ “ခ” သံ (လေထွက်) — အမြင့်ဗျည်းဖြစ်လို့ မူလအသံက မြင့်တက်သံ ထွက်ပါတယ်။',
    readingBaseMy: 'ခ',
    samples: [
      WordSample(thai: 'ไข่', readingMy: 'ခိုင်', meaningMy: 'ကြက်ဥ'),
      WordSample(thai: 'ขอ', readingMy: 'ခေါ်', meaningMy: 'တောင်းသည်'),
      WordSample(thai: 'ขาว', readingMy: 'ခါဝ်', meaningMy: 'အဖြူ'),
    ],
  ),
  'ฃ': ConsonantGuide(
    initialMy: 'ခ',
    finalMy: '-က် (-k)',
    tipMy:
        'ယခုခေတ် မသုံးတော့ပါ။ စာဟောင်းများတွင်သာ တွေ့ရပြီး အခု “ข” ကို အစားထိုးသုံးပါတယ်။',
    readingBaseMy: 'ခ',
    samples: [
      WordSample(
        thai: 'ขวด',
        readingMy: 'ခွပ်',
        meaningMy: 'ပုလင်း (ယခုသုံးပုံစံ)',
      ),
    ],
  ),
  'ค': ConsonantGuide(
    initialMy: 'ခ',
    finalMy: '-က် (-k)',
    tipMy:
        '“ข” နဲ့ ခ-သံချင်းတူပေမယ့် အနိမ့်ဗျည်းဖြစ်လို့ အသံအမှတ်တွဲပုံ မတူပါ။ နေ့စဉ်စကားလုံးမှာ အသုံးအများဆုံးပါ။',
    readingBaseMy: 'ခ',
    samples: [
      WordSample(thai: 'ควาย', readingMy: 'ခွိုင်း', meaningMy: 'ကျွဲ'),
      WordSample(thai: 'คน', readingMy: 'ခွန်', meaningMy: 'လူ'),
      WordSample(thai: 'ครับ', readingMy: 'ခရပ်', meaningMy: 'ဟုတ်ကဲ့ (ကျား)'),
    ],
  ),
  'ฅ': ConsonantGuide(
    initialMy: 'ခ',
    finalMy: '-က် (-k)',
    tipMy: 'ယခုခေတ် မသုံးတော့ပါ။ အခု “ค” ကို အစားထိုးသုံးပါတယ်။',
    readingBaseMy: 'ခ',
    samples: [
      WordSample(thai: 'คน', readingMy: 'ခွန်', meaningMy: 'လူ (ယခုသုံးပုံစံ)'),
    ],
  ),
  'ฆ': ConsonantGuide(
    initialMy: 'ခ',
    finalMy: '-က် (-k)',
    tipMy:
        '“ค” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ ပါဠိ/သင်္သကရိုက် စကားလုံးတွေမှာ အဓိကတွေ့ရပါတယ်။',
    readingBaseMy: 'ခ',
    samples: [
      WordSample(thai: 'ระฆัง', readingMy: 'ရခန်း', meaningMy: 'ခေါင်းလောင်း'),
      WordSample(thai: 'เมฆ', readingMy: 'မေ့', meaningMy: 'တိမ်'),
    ],
  ),
  'ง': ConsonantGuide(
    initialMy: 'င',
    finalMy: '-င် (-ng)',
    tipMy: 'မြန်မာ “င” သံနဲ့ အတူတူပါ။ အဆုံးအသတ်မှာ မြန်မာ “-င်” သံထွက်ပါတယ်။',
    readingBaseMy: 'င',
    samples: [
      WordSample(thai: 'งู', readingMy: 'ငူ', meaningMy: 'မြွေ'),
      WordSample(thai: 'งาน', readingMy: 'ငါန်', meaningMy: 'အလုပ်'),
      WordSample(thai: 'เงิน', readingMy: 'ငိန်', meaningMy: 'ငွေ'),
    ],
  ),
  'จ': ConsonantGuide(
    initialMy: 'ကျ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ကျ” သံ (လေမထွက်) — အလယ်ဗျည်းပါ။ အသတ်နေရာမှာ “-တ်” သံထွက်ပါတယ်။',
    readingBaseMy: 'ကျ',
    samples: [
      WordSample(thai: 'จาน', readingMy: 'ကျာန်', meaningMy: 'ပန်းကန်'),
      WordSample(thai: 'ใจ', readingMy: 'ကျိုင်', meaningMy: 'စိတ်'),
      WordSample(thai: 'ดีใจ', readingMy: 'ဒီးကျိုင်', meaningMy: 'ဝမ်းသာသည်'),
    ],
  ),
  'ฉ': ConsonantGuide(
    initialMy: 'ချ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'မြန်မာ “ချ” သံ (လေထွက်) — အမြင့်ဗျည်းပါ။ ခေါင်းအဝိုင်းလေးကနေ စရေးပါ။',
    readingBaseMy: 'ချ',
    samples: [
      WordSample(thai: 'ฉิ่ง', readingMy: 'ချင့်', meaningMy: 'လင်းကွင်း'),
      WordSample(thai: 'ฉัน', readingMy: 'ချန်', meaningMy: 'ကျွန်မ'),
    ],
  ),
  'ช': ConsonantGuide(
    initialMy: 'ချ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ချ” သံ (လေထွက်) — အနိမ့်ဗျည်းဖြစ်ပြီး နေ့စဉ်စကားလုံးမှာ အသုံးများပါတယ်။',
    readingBaseMy: 'ချ',
    samples: [
      WordSample(thai: 'ช้าง', readingMy: 'ချန်း', meaningMy: 'ဆင်'),
      WordSample(thai: 'ชอบ', readingMy: 'ချော့ပ်', meaningMy: 'ကြိုက်သည်'),
      WordSample(thai: 'ชา', readingMy: 'ချာ', meaningMy: 'လက်ဖက်ရည်'),
    ],
  ),
  'ซ': ConsonantGuide(
    initialMy: 'ဆ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ဆ” သံ — အနိမ့်ဗျည်းပါ။ “ช” နဲ့ဆင်ပေမယ့် ထိပ်မှာ အချိုင့်လေး ပါပါတယ်။',
    readingBaseMy: 'ဆ',
    samples: [
      WordSample(thai: 'โซ่', readingMy: 'ဆို့', meaningMy: 'သံကြိုး'),
      WordSample(thai: 'ซื้อ', readingMy: 'ဆူး', meaningMy: 'ဝယ်သည်'),
      WordSample(thai: 'ซ้าย', readingMy: 'ဆိုင်း', meaningMy: 'ဘယ်ဘက်'),
    ],
  ),
  'ฌ': ConsonantGuide(
    initialMy: 'ချ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        '“ช” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ ရှားပါးစကားလုံးအနည်းငယ်မှာသာ တွေ့ရပါတယ်။',
    readingBaseMy: 'ချ',
    samples: [WordSample(thai: 'เฌอ', readingMy: 'ချော', meaningMy: 'သစ်ပင်')],
  ),
  'ญ': ConsonantGuide(
    initialMy: 'ယ',
    finalMy: '-န် (-n)',
    tipMy:
        'မြန်မာ “ယ” သံ — အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာတော့ “-န် (-n)” သံပြောင်းထွက်ပါတယ်။',
    readingBaseMy: 'ယ',
    samples: [
      WordSample(thai: 'หญิง', readingMy: 'ယင်း', meaningMy: 'မိန်းကလေး'),
      WordSample(thai: 'ใหญ่', readingMy: 'ယိုင်', meaningMy: 'ကြီးသည်'),
    ],
  ),
  'ฎ': ConsonantGuide(
    initialMy: 'ဒ',
    finalMy: '-တ် (-t)',
    tipMy:
        '“ด” နဲ့ အသံတူ အလယ်ဗျည်းပါ။ အောက်ခြေမှာ အကွေ့ ၁ ခုပဲ ပါပါတယ် (ฏ မှာ ၂ ခု)။',
    readingBaseMy: 'ဒ',
    samples: [
      WordSample(thai: 'ชฎา', readingMy: 'ချဒါ', meaningMy: 'မကိုဋ်'),
      WordSample(thai: 'กฎ', readingMy: 'ကွတ်', meaningMy: 'စည်းမျဉ်း'),
    ],
  ),
  'ฏ': ConsonantGuide(
    initialMy: 'တ',
    finalMy: '-တ် (-t)',
    tipMy:
        '“ต” နဲ့ အသံတူ အလယ်ဗျည်းပါ။ အောက်ခြေမှာ အကွေ့ ၂ ခု ပါတာနဲ့ “ฎ” ကနေ ခွဲမှတ်ပါ။',
    readingBaseMy: 'တ',
    samples: [WordSample(thai: 'ปฏัก', readingMy: 'ပတက်', meaningMy: 'လှံတံ')],
  ),
  'ฐ': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy: 'မြန်မာ “ထ” သံ (အင်္ဂလိပ် th မဟုတ်) — အမြင့်ဗျည်းပါ။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(thai: 'ฐาน', readingMy: 'ထာန်', meaningMy: 'အခြေခံ/စင်မြင့်'),
    ],
  ),
  'ฑ': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy:
        'အများအားဖြင့် မြန်မာ “ထ” သံ (တစ်ခါတစ်ရံ “ဒ” သံ) ထွက်တဲ့ အနိမ့်ဗျည်းပါ။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(thai: 'มณโฑ', readingMy: 'မွန်ထို', meaningMy: 'မဏ္ဍိုဒရီ'),
    ],
  ),
  'ฒ': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy:
        '“ท/ธ” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ အသုံးနည်းပြီး အသတ်မှာ “-တ်” ထွက်ပါတယ်။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(
        thai: 'ผู้เฒ่า',
        readingMy: 'ဖူးထောင့်',
        meaningMy: 'သက်ကြီးရွယ်အို',
      ),
    ],
  ),
  'ณ': ConsonantGuide(
    initialMy: 'န',
    finalMy: '-န် (-n)',
    tipMy: '“น” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာ “-န် (-n)” သံထွက်ပါတယ်။',
    readingBaseMy: 'န',
    samples: [
      WordSample(thai: 'เณร', readingMy: 'နေန်', meaningMy: 'ကိုရင်'),
      WordSample(thai: 'คุณ', readingMy: 'ခွန်', meaningMy: 'သင်/ခင်ဗျား/ရှင်'),
    ],
  ),
  'ด': ConsonantGuide(
    initialMy: 'ဒ',
    finalMy: '-တ် (-t)',
    tipMy: 'မြန်မာ “ဒ” သံ — အလယ်ဗျည်းပါ။ ခေါင်းအဝိုင်းက အတွင်းဘက်မှာ ရှိပါတယ်။',
    readingBaseMy: 'ဒ',
    samples: [
      WordSample(thai: 'เด็ก', readingMy: 'ဒက်', meaningMy: 'ကလေး'),
      WordSample(thai: 'ดี', readingMy: 'ဒီ', meaningMy: 'ကောင်းသည်'),
      WordSample(thai: 'ดู', readingMy: 'ဒူ', meaningMy: 'ကြည့်သည်'),
    ],
  ),
  'ต': ConsonantGuide(
    initialMy: 'တ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “တ” သံ (လေမထွက်) — “ด” နဲ့ဆင်ပေမယ့် ထိပ်မှာ အချိုင့် ၁ ခု ပါပါတယ်။',
    readingBaseMy: 'တ',
    samples: [
      WordSample(thai: 'เต่า', readingMy: 'တောက်', meaningMy: 'လိပ်'),
      WordSample(thai: 'ตา', readingMy: 'တာ', meaningMy: 'မျက်စိ'),
      WordSample(thai: 'โต', readingMy: 'တို', meaningMy: 'ကြီးသည်'),
    ],
  ),
  'ถ': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ထ” သံ (လေထွက်) — အမြင့်ဗျည်းပါ။ ခေါင်းအဝိုင်းက အတွင်းဘက်မှာ ရှိပါတယ်။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(thai: 'ถุง', readingMy: 'ထုန်', meaningMy: 'အိတ်'),
      WordSample(thai: 'ถูก', readingMy: 'ထူး', meaningMy: 'မှန်/ဈေးပေါသည်'),
    ],
  ),
  'ท': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ထ” သံ (အင်္ဂလိပ် th မဟုတ်) — အနိမ့်ဗျည်းဖြစ်ပြီး နေ့စဉ်သုံး အလွန်များပါတယ်။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(thai: 'ทำ', readingMy: 'ထမ်', meaningMy: 'လုပ်သည်'),
      WordSample(thai: 'ไทย', readingMy: 'ထိုင်း', meaningMy: 'ထိုင်း'),
      WordSample(thai: 'ที', readingMy: 'ထီ', meaningMy: 'အကြိမ်'),
    ],
  ),
  'ธ': ConsonantGuide(
    initialMy: 'ထ',
    finalMy: '-တ် (-t)',
    tipMy:
        '“ท” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ ခေါင်းအဝိုင်း မပါဘဲ ရိုးရိုးလေးဆွဲရပါတယ်။',
    readingBaseMy: 'ထ',
    samples: [
      WordSample(thai: 'ธง', readingMy: 'ထုန်', meaningMy: 'အလံ'),
      WordSample(thai: 'เธอ', readingMy: 'ထော', meaningMy: 'သူ/မင်း'),
    ],
  ),
  'น': ConsonantGuide(
    initialMy: 'န',
    finalMy: '-န် (-n)',
    tipMy:
        'မြန်မာ “န” သံ — အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာလည်း “-န် (-n)” သံအတိအကျထွက်ပါတယ်။',
    readingBaseMy: 'န',
    samples: [
      WordSample(thai: 'น้ำ', readingMy: 'နမ်း', meaningMy: 'ရေ'),
      WordSample(thai: 'นี้', readingMy: 'နီး', meaningMy: 'ဒါ/ဒီ'),
      WordSample(thai: 'นอน', readingMy: 'နောန်', meaningMy: 'အိပ်သည်'),
    ],
  ),
  'บ': ConsonantGuide(
    initialMy: 'ဘ',
    finalMy: '-ပ် (-p)',
    tipMy: 'မြန်မာ “ဘ” သံ — အလယ်ဗျည်းပါ။ အသတ်နေရာမှာ “-ပ် (-p)” သံထွက်ပါတယ်။',
    readingBaseMy: 'ဘ',
    samples: [
      WordSample(thai: 'บ้าน', readingMy: 'ဘာန်', meaningMy: 'အိမ်'),
      WordSample(thai: 'บาท', readingMy: 'ဘတ်', meaningMy: 'ဘတ်'),
      WordSample(thai: 'บน', readingMy: 'ဘွန်', meaningMy: 'အပေါ်'),
    ],
  ),
  'ป': ConsonantGuide(
    initialMy: 'ပ',
    finalMy: '-ပ် (-p)',
    tipMy:
        'မြန်မာ “ပ” သံ (လေမထွက်) — “บ” လိုပဲ ညာဘက်အတံကို အပေါ်ရှည်ရှည် ဆွဲရပါတယ်။',
    readingBaseMy: 'ပ',
    samples: [
      WordSample(thai: 'ปลา', readingMy: 'ပလာ', meaningMy: 'ငါး'),
      WordSample(thai: 'ไป', readingMy: 'ပိုင်', meaningMy: 'သွားသည်'),
      WordSample(thai: 'ปี', readingMy: 'ပီ', meaningMy: 'နှစ်'),
    ],
  ),
  'ผ': ConsonantGuide(
    initialMy: 'ဖ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'မြန်မာ “ဖ” သံ (လေထွက်) — အမြင့်ဗျည်းပါ။ ခေါင်းအဝိုင်းက အတွင်းဘက်မှာ ရှိပါတယ်။',
    readingBaseMy: 'ဖ',
    samples: [
      WordSample(thai: 'ผึ้ง', readingMy: 'ဖုန်', meaningMy: 'ပျား'),
      WordSample(thai: 'ผม', readingMy: 'ဖွန်', meaningMy: 'ကျွန်တော်/ဆံပင်'),
    ],
  ),
  'ฝ': ConsonantGuide(
    initialMy: 'f (ဖ)',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'အင်္ဂလိပ် “f” သံ (fun ထဲက f) — အောက်နှုတ်ခမ်းကို အပေါ်သွားနဲ့ ထိပြီး လေမှုတ်ထုတ်ပါ (အမြင့်ဗျည်း)။',
    readingBaseMy: 'ဖ',
    samples: [
      WordSample(thai: 'ฝน', readingMy: 'ဖွန်', meaningMy: 'မိုး'),
      WordSample(thai: 'ฝาก', readingMy: 'ဖာက်', meaningMy: 'အပ်နှံသည်'),
    ],
  ),
  'พ': ConsonantGuide(
    initialMy: 'ဖ',
    finalMy: '-ပ် (-p)',
    tipMy:
        'မြန်မာ “ဖ” သံ (လေထွက်) — အနိမ့်ဗျည်းပါ။ နေ့စဉ်စကားလုံးမှာ အသုံးများပါတယ်။',
    readingBaseMy: 'ဖ',
    samples: [
      WordSample(thai: 'พ่อ', readingMy: 'ဖော့', meaningMy: 'အဖေ'),
      WordSample(thai: 'พูด', readingMy: 'ဖူးတ်', meaningMy: 'ပြောသည်'),
      WordSample(thai: 'พอ', readingMy: 'ဖော', meaningMy: 'လုံလောက်ပြီ'),
    ],
  ),
  'ฟ': ConsonantGuide(
    initialMy: 'f (ဖ)',
    finalMy: '-ပ် (-p)',
    tipMy:
        'အင်္ဂလိပ် “f” သံ — “พ” လိုပဲ ညာဘက်အတံကို အပေါ်ရှည်ရှည် ဆွဲရပါတယ် (အနိမ့်ဗျည်း)။',
    readingBaseMy: 'ဖ',
    samples: [
      WordSample(thai: 'ฟัน', readingMy: 'ဖန်', meaningMy: 'သွား'),
      WordSample(thai: 'ฟัง', readingMy: 'ဖန်', meaningMy: 'နားထောင်သည်'),
    ],
  ),
  'ภ': ConsonantGuide(
    initialMy: 'ဖ',
    finalMy: '-ပ် (-p)',
    tipMy:
        '“พ” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ “ก” လိုပုံစံမှာ ဘယ်ဘက်ခေါင်းအဝိုင်းလေး ပါပါတယ်။',
    readingBaseMy: 'ဖ',
    samples: [
      WordSample(thai: 'ภาษา', readingMy: 'ဖာဆာ', meaningMy: 'ဘာသာစကား'),
      WordSample(thai: 'ภาพ', readingMy: 'ဖာပ်', meaningMy: 'ရုပ်ပုံ'),
    ],
  ),
  'ม': ConsonantGuide(
    initialMy: 'မ',
    finalMy: '-မ် (-m)',
    tipMy: 'မြန်မာ “မ” သံနဲ့ အတူတူပါ။ အသတ်နေရာမှာ “-မ် (-m)” သံထွက်ပါတယ်။',
    readingBaseMy: 'မ',
    samples: [
      WordSample(thai: 'มา', readingMy: 'မာ', meaningMy: 'လာသည်'),
      WordSample(thai: 'แม่', readingMy: 'မဲ', meaningMy: 'အမေ'),
      WordSample(thai: 'มี', readingMy: 'မီ', meaningMy: 'ရှိသည်'),
    ],
  ),
  'ย': ConsonantGuide(
    initialMy: 'ယ',
    finalMy: '-ယ် (-y)',
    tipMy:
        'မြန်မာ “ယ” သံ — အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာ “-ယ် / -ိုင်” သံပေါင်းထွက်ပါတယ်။',
    readingBaseMy: 'ယ',
    samples: [
      WordSample(thai: 'ยา', readingMy: 'ယာ', meaningMy: 'ဆေး'),
      WordSample(thai: 'เย็น', readingMy: 'ယင်', meaningMy: 'အေးသည်'),
      WordSample(thai: 'ยาก', readingMy: 'ယာက်', meaningMy: 'ခက်သည်'),
    ],
  ),
  'ร': ConsonantGuide(
    initialMy: 'ရ',
    finalMy: '-န် (-n)',
    tipMy:
        'မြန်မာ “ရ” သံ (လျှာလိပ်/နေ့စဉ်မှာ လ-သံဆန်) — အသတ်နေရာမှာ “-န် (-n)” ထွက်ပါတယ်။',
    readingBaseMy: 'ရ',
    samples: [
      WordSample(thai: 'เรือ', readingMy: 'ရူအ', meaningMy: 'လှေ'),
      WordSample(thai: 'รู้', readingMy: 'ရူး', meaningMy: 'သိသည်'),
      WordSample(thai: 'ร้อน', readingMy: 'ရောန်', meaningMy: 'ပူသည်'),
    ],
  ),
  'ล': ConsonantGuide(
    initialMy: 'လ',
    finalMy: '-န် (-n)',
    tipMy:
        'မြန်မာ “လ” သံ — အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာ “-န် (-n)” သံပြောင်းထွက်ပါတယ်။',
    readingBaseMy: 'လ',
    samples: [
      WordSample(thai: 'ลิง', readingMy: 'လင်', meaningMy: 'မျောက်'),
      WordSample(thai: 'ลง', readingMy: 'လုန်', meaningMy: 'ဆင်းသည်'),
      WordSample(thai: 'ลด', readingMy: 'လွတ်', meaningMy: 'လျှော့သည်'),
    ],
  ),
  'ว': ConsonantGuide(
    initialMy: 'ဝ',
    finalMy: '-ဝ် (-w)',
    tipMy:
        'မြန်မာ “ဝ” သံ — အနိမ့်ဗျည်းပါ။ အသတ်နေရာမှာ “-ဝ် (-w)” အသံဆွဲထွက်ပါတယ်။',
    readingBaseMy: 'ဝ',
    samples: [
      WordSample(thai: 'วัน', readingMy: 'ဝန်', meaningMy: 'နေ့ရက်'),
      WordSample(thai: 'เวลา', readingMy: 'ဝေလာ', meaningMy: 'အချိန်'),
      WordSample(thai: 'ข้าว', readingMy: 'ခါဝ်', meaningMy: 'ထမင်း'),
    ],
  ),
  'ศ': ConsonantGuide(
    initialMy: 'ဆ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ဆ” သံ — အမြင့်ဗျည်းပါ။ ပါဠိ/သင်္သကရိုက် စကားလုံးများတွင် တွေ့ရပါတယ်။',
    readingBaseMy: 'ဆ',
    samples: [
      WordSample(thai: 'ศุกร์', readingMy: 'ဆုတ်', meaningMy: 'သောကြာနေ့'),
    ],
  ),
  'ษ': ConsonantGuide(
    initialMy: 'ဆ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ဆ” သံ — အမြင့်ဗျည်းပါ။ “บ” ပုံစံမှာ ညာဘက်အလယ် အကွေ့လေး ပါပါတယ်။',
    readingBaseMy: 'ဆ',
    samples: [
      WordSample(thai: 'ภาษา', readingMy: 'ဖာဆာ', meaningMy: 'ဘာသာစကား'),
    ],
  ),
  'ส': ConsonantGuide(
    initialMy: 'ဆ',
    finalMy: '-တ် (-t)',
    tipMy:
        'မြန်မာ “ဆ” သံ — အမြင့်ဗျည်းဖြစ်ပြီး နေ့စဉ်သုံးမှာ အသုံးအများဆုံး ဆ-သံဗျည်းပါ။',
    readingBaseMy: 'ဆ',
    samples: [
      WordSample(thai: 'สวัสดี', readingMy: 'စဝတ်ဒီ', meaningMy: 'မင်္ဂလာပါ'),
      WordSample(thai: 'สาม', readingMy: 'ဆာမ်', meaningMy: 'သုံး (၃)'),
      WordSample(thai: 'ซื้อ', readingMy: 'ဆူး', meaningMy: 'ဝယ်သည်'),
    ],
  ),
  'ห': ConsonantGuide(
    initialMy: 'ဟ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'မြန်မာ “ဟ” သံ — အမြင့်ဗျည်းပါ။ တစ်ခါတစ်ရံ အနိမ့်ဗျည်းရှေ့ကနေ အသံမြင့်ပေးဖို့ တွဲသုံးပါတယ်။',
    readingBaseMy: 'ဟ',
    samples: [
      WordSample(thai: 'ห้า', readingMy: 'ဟာ', meaningMy: 'ငါး (၅)'),
      WordSample(thai: 'หิว', readingMy: 'ဟိဝ်', meaningMy: 'ဗိုက်ဆာသည်'),
      WordSample(thai: 'ห้อง', readingMy: 'ဟောန်', meaningMy: 'အခန်း'),
    ],
  ),
  'ฬ': ConsonantGuide(
    initialMy: 'လ',
    finalMy: '-န် (-n)',
    tipMy:
        '“ล” နဲ့ အသံတူ အနိမ့်ဗျည်းပါ။ နေ့စဉ်သုံး စကားလုံးအနည်းငယ်မှာပဲ တွေ့ရပါတယ်။',
    readingBaseMy: 'လ',
    samples: [
      WordSample(thai: 'กีฬา', readingMy: 'ကီလာ', meaningMy: 'အားကစား'),
    ],
  ),
  'อ': ConsonantGuide(
    initialMy: 'အ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'မြန်မာ “အ” နဲ့ အတူတူပါ! သရတွေနဲ့ တွဲရင် အ၊ အာ၊ အိ၊ အီ၊ အု၊ အူ ဆိုပြီး ဖြစ်လာပါတယ်။',
    readingBaseMy: 'အ',
    samples: [
      WordSample(thai: 'อาหาร', readingMy: 'အာဟာန်', meaningMy: 'အစားအစာ'),
      WordSample(thai: 'อร่อย', readingMy: 'အရွယ်', meaningMy: 'အရသာရှိသည်'),
      WordSample(thai: 'เอา', readingMy: 'အောင်', meaningMy: 'ယူသည်'),
    ],
  ),
  'ฮ': ConsonantGuide(
    initialMy: 'ဟ',
    finalMy: 'အသတ်မရှိ',
    tipMy:
        'မြန်မာ “ဟ” သံ — အနိမ့်ဗျည်းပါ။ နောက်ဆုံး ၄၄ လုံးမြောက် ဗျည်းဖြစ်ပါတယ်။',
    readingBaseMy: 'ဟ',
    samples: [
      WordSample(thai: 'ฮัลโหล', readingMy: 'ဟယ်လို', meaningMy: 'ဟယ်လို'),
    ],
  ),
};

ConsonantGuide consonantGuideFor(ThaiLetter letter) {
  return _consonantGuides[letter.glyph] ??
      ConsonantGuide(
        initialMy: letter.soundMy,
        finalMy: 'အသတ်မရှိ',
        tipMy: letter.letterClass.toneNoteMy,
        readingBaseMy: 'က',
        samples: const [],
      );
}

const List<({String template, String mySuffix})> _readingStripTemplates = [
  (template: '-ะ', mySuffix: ''),
  (template: '-า', mySuffix: 'ာ'),
  (template: '-ิ', mySuffix: 'ိ'),
  (template: '-ี', mySuffix: 'ီ'),
  (template: '-ุ', mySuffix: 'ု'),
  (template: '-ู', mySuffix: 'ူ'),
  (template: 'เ-', mySuffix: 'ေ'),
  (template: 'แ-', mySuffix: 'ဲ'),
  (template: 'โ-', mySuffix: 'ို'),
];

/// Returns the 9 iconic Myanmar-school reading syllables for a consonant
/// (e.g. `ก` -> `กะ က`, `กา ကာ`, `กิ ကိ`, `กี ကီ`, `กุ ကု`, `กู ကူ`, `เก ကေ`, `แก ကဲ`, `โก ကို`).
List<({String thai, String readingMy})> consonantReadingStrip(
  ThaiLetter consonant,
) {
  final base = consonantGuideFor(consonant).readingBaseMy;
  return _readingStripTemplates
      .map(
        (item) => (
          thai: item.template.replaceAll('-', consonant.glyph),
          readingMy: _applyBurmeseVowel(base, item.mySuffix),
        ),
      )
      .toList(growable: false);
}

String _applyBurmeseVowel(String base, String suffix) {
  if (suffix.isEmpty) return base;
  return '$base$suffix';
}

/// 21 Burmese sound groups covering all 42 active consonants.
const List<ConsonantSoundGroup> consonantSoundGroups = [
  ConsonantSoundGroup(
    soundMy: 'က',
    glyphs: ['ก'],
    noteMy: 'လေမထွက် က-သံ (အလယ်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ခ',
    glyphs: ['ข', 'ค', 'ฆ'],
    noteMy: 'ข = အမြင့် · ค ฆ = အနိမ့် (ခ-သံချင်းတူ)',
  ),
  ConsonantSoundGroup(
    soundMy: 'င',
    glyphs: ['ง'],
    noteMy: 'မြန်မာ င-သံ (အနိမ့်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ကျ',
    glyphs: ['จ'],
    noteMy: 'လေမထွက် ကျ-သံ (အလယ်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ချ',
    glyphs: ['ฉ', 'ช', 'ฌ'],
    noteMy: 'ฉ = အမြင့် · ช ฌ = အနိမ့်',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဆ',
    glyphs: ['ศ', 'ษ', 'ส', 'ซ'],
    noteMy: 'ศ ษ ส = အမြင့် · ซ = အနိမ့်',
  ),
  ConsonantSoundGroup(
    soundMy: 'ယ',
    glyphs: ['ญ', 'ย'],
    noteMy: 'မြန်မာ ယ-သံ (အနိမ့်ဗျည်း ၂ လုံး)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဒ',
    glyphs: ['ฎ', 'ด'],
    noteMy: 'မြန်မာ ဒ-သံ (အလယ်ဗျည်း ၂ လုံး)',
  ),
  ConsonantSoundGroup(
    soundMy: 'တ',
    glyphs: ['ฏ', 'ต'],
    noteMy: 'လေမထွက် တ-သံ (အလယ်ဗျည်း ၂ လုံး)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ထ',
    glyphs: ['ฐ', 'ถ', 'ฑ', 'ฒ', 'ท', 'ธ'],
    noteMy: 'ฐ ถ = အမြင့် · ကျန် ၄ လုံး = အနိမ့် (အင်္ဂလိပ် th မဟုတ်)',
  ),
  ConsonantSoundGroup(
    soundMy: 'န',
    glyphs: ['ณ', 'น'],
    noteMy: 'မြန်မာ န-သံ (အနိမ့်ဗျည်း ၂ လုံး)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဘ',
    glyphs: ['บ'],
    noteMy: 'မြန်မာ ဘ-သံ (အလယ်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ပ',
    glyphs: ['ป'],
    noteMy: 'လေမထွက် ပ-သံ (အလယ်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဖ',
    glyphs: ['ผ', 'พ', 'ภ'],
    noteMy: 'ผ = အမြင့် · พ ภ = အနိမ့်',
  ),
  ConsonantSoundGroup(
    soundMy: 'f (ဖ)',
    glyphs: ['ฝ', 'ฟ'],
    noteMy: 'အောက်နှုတ်ခမ်းကို အပေါ်သွားထိထွက် (ฝ အမြင့် · ฟ အနိမ့်)',
  ),
  ConsonantSoundGroup(
    soundMy: 'မ',
    glyphs: ['ม'],
    noteMy: 'မြန်မာ မ-သံ (အနိမ့်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ရ',
    glyphs: ['ร'],
    noteMy: 'မြန်မာ ရ-သံ · အသတ်မှာ -န် ထွက်',
  ),
  ConsonantSoundGroup(
    soundMy: 'လ',
    glyphs: ['ล', 'ฬ'],
    noteMy: 'မြန်မာ လ-သံ · အသတ်မှာ -န် ထွက်',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဝ',
    glyphs: ['ว'],
    noteMy: 'မြန်မာ ဝ-သံ (အနိမ့်ဗျည်း)',
  ),
  ConsonantSoundGroup(
    soundMy: 'ဟ',
    glyphs: ['ห', 'ฮ'],
    noteMy: 'ห = အမြင့် · ฮ = အနိမ့်',
  ),
  ConsonantSoundGroup(
    soundMy: 'အ',
    glyphs: ['อ'],
    noteMy: 'မြန်မာ အ-သံ (သရများနဲ့ တွဲသုံး)',
  ),
];

const Map<String, VowelGuide> _vowelGuides = {
  '-ะ': VowelGuide(
    carrierDisplay: 'อะ',
    dottedPattern: '◌ะ',
    soundLabelMy: 'အ',
    mouthTipMy:
        'ပါးစပ်ဖွင့်ပြီး “အ” ကို တိုတိုပြတ်ပြတ် ထွက်ပါ။ ဗျည်းရဲ့ နောက်မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ก (က) + ◌ะ (အ) → กะ (က)',
    canCombine: true,
    combineSuffixMy: '',
  ),
  '-า': VowelGuide(
    carrierDisplay: 'อา',
    dottedPattern: '◌า',
    soundLabelMy: 'အာ',
    mouthTipMy:
        'ပါးစပ်ဖွင့်ပြီး “အာ” ကို ရှည်ရှည်ဆွဲထွက်ပါ။ ဗျည်းရဲ့ နောက်မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ม (မ) + ◌า (အာ) → มา (မာ)',
    canCombine: true,
    combineSuffixMy: 'ာ',
  ),
  '-ิ': VowelGuide(
    carrierDisplay: 'อิ',
    dottedPattern: '◌ิ',
    soundLabelMy: 'အိ',
    mouthTipMy: 'မြန်မာ “အိ” လို တိုတိုထွက်ပါ။ ဗျည်းရဲ့ အပေါ်မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ก (က) + ◌ิ (အိ) + น (-န်) → กิน (ကင်)',
    canCombine: true,
    combineSuffixMy: 'ိ',
  ),
  '-ี': VowelGuide(
    carrierDisplay: 'อี',
    dottedPattern: '◌ี',
    soundLabelMy: 'အီ',
    mouthTipMy:
        'မြန်မာ “အီ” လို ရှည်ရှည်ဆွဲထွက်ပါ။ “◌ิ” ထက် အပေါ်မှာ အတံတိုလေး ၁ ခု ပိုပါတယ်။',
    exampleBreakdownMy: 'ด (ဒ) + ◌ี (အီ) → ดี (ဒီ)',
    canCombine: true,
    combineSuffixMy: 'ီ',
  ),
  '-ึ': VowelGuide(
    carrierDisplay: 'อึ',
    dottedPattern: '◌ึ',
    soundLabelMy: 'အု (ပြန့်)',
    mouthTipMy:
        'နှုတ်ခမ်းကို မစုဘဲ ပြန့်ထားပြီး “အု” ကို တိုတိုထွက်ပါ (မြန်မာမှာ မရှိတဲ့အသံ)။',
    exampleBreakdownMy: 'ต (တ) + ◌ึ (အု·ပြန့်) + ก (-က်) → ตึก (တက်)',
    canCombine: true,
    combineSuffixMy: 'ု',
  ),
  '-ือ': VowelGuide(
    carrierDisplay: 'อือ',
    dottedPattern: '◌ือ',
    soundLabelMy: 'အူ (ပြန့်)',
    mouthTipMy:
        'နှုတ်ခမ်းကို မစုဘဲ ပြန့်ထားပြီး “အူ” ကို ရှည်ရှည်ဆွဲထွက်ပါ။ အသတ်မပါရင် อ ထပ်တွဲရပါတယ်။',
    exampleBreakdownMy: 'ม (မ) + ◌ือ (အူ·ပြန့်) → มือ (မူ)',
    canCombine: true,
    combineSuffixMy: 'ူ',
  ),
  '-ุ': VowelGuide(
    carrierDisplay: 'อุ',
    dottedPattern: '◌ุ',
    soundLabelMy: 'အု',
    mouthTipMy:
        'နှုတ်ခမ်းစုပြီး မြန်မာ “အု” လို တိုတိုထွက်ပါ။ ဗျည်းအောက်မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ค (ခ) + ◌ุ (အု) + ณ (-န်) → คุณ (ခွန်)',
    canCombine: true,
    combineSuffixMy: 'ု',
  ),
  '-ู': VowelGuide(
    carrierDisplay: 'อู',
    dottedPattern: '◌ู',
    soundLabelMy: 'အူ',
    mouthTipMy:
        'နှုတ်ခမ်းစုပြီး မြန်မာ “အူ” လို ရှည်ရှည်ဆွဲထွက်ပါ။ ဗျည်းအောက်မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ด (ဒ) + ◌ู (အူ) → ดู (ဒူ)',
    canCombine: true,
    combineSuffixMy: 'ူ',
  ),
  'เ-ะ': VowelGuide(
    carrierDisplay: 'เอะ',
    dottedPattern: 'เ◌ะ',
    soundLabelMy: 'အေ့',
    mouthTipMy:
        '“အေ့” လို တိုတိုပြတ်ပြတ်ထွက်ပါ။ “เ” ကို ဗျည်းရှေ့၊ “ะ” ကို ဗျည်းနောက်မှာ ဝိုင်းရေးပါတယ်။',
    exampleBreakdownMy: 'ต (တ) + เ◌ะ (အေ့) → เตะ (တေ့)',
    canCombine: true,
    combineSuffixMy: 'ေ့',
  ),
  'เ-': VowelGuide(
    carrierDisplay: 'เอ',
    dottedPattern: 'เ◌',
    soundLabelMy: 'အေ',
    mouthTipMy:
        'မြန်မာ “အေ” လို ရှည်ရှည်ထွက်ပါ။ “เ” ကို ဗျည်းရှေ့မှာ ရေးပေမယ့် ဗျည်းနောက်မှာ ဖတ်ပါတယ်။',
    exampleBreakdownMy: 'ท (ထ) + เ◌ (အေ) → เท (ထေ)',
    canCombine: true,
    combineSuffixMy: 'ေ',
  ),
  'แ-ะ': VowelGuide(
    carrierDisplay: 'แอะ',
    dottedPattern: 'แ◌ะ',
    soundLabelMy: 'အဲ့',
    mouthTipMy:
        'ပါးစပ်ကျယ်ကျယ်ဟပြီး “အဲ့” လို တိုတိုထွက်ပါ။ “เ” နှစ်ခုတွဲထားတဲ့ ပုံစံပါ။',
    exampleBreakdownMy: 'ล (လ) + แ◌ะ (အဲ့) → และ (လဲ့)',
    canCombine: true,
    combineSuffixMy: 'ဲ့',
  ),
  'แ-': VowelGuide(
    carrierDisplay: 'แอ',
    dottedPattern: 'แ◌',
    soundLabelMy: 'အဲ',
    mouthTipMy:
        'ပါးစပ်ကျယ်ကျယ်ဟပြီး မြန်မာ “အဲ” လို ရှည်ရှည်ထွက်ပါ။ ဗျည်းရှေ့မှာ ရေးပါတယ်။',
    exampleBreakdownMy: 'ม (မ) + แ◌ (အဲ) + ่ → แม่ (မဲ)',
    canCombine: true,
    combineSuffixMy: 'ဲ',
  ),
  'โ-ะ': VowelGuide(
    carrierDisplay: 'โอะ',
    dottedPattern: 'โ◌ะ',
    soundLabelMy: 'အို့',
    mouthTipMy:
        'နှုတ်ခမ်းဝိုင်းပြီး “အို့” လို တိုတိုထွက်ပါ။ အသတ်ပါရင် သရဖျောက်ပြီး ဖတ်ရတတ်ပါတယ်။',
    exampleBreakdownMy: 'ต (တ) + โ◌ะ (အို့) + ๊ → โต๊ะ (တို)',
    canCombine: true,
    combineSuffixMy: 'ို့',
  ),
  'โ-': VowelGuide(
    carrierDisplay: 'โอ',
    dottedPattern: 'โ◌',
    soundLabelMy: 'အို',
    mouthTipMy:
        'မြန်မာ “အို” လို ရှည်ရှည်ထွက်ပါ။ ဗျည်းရှေ့မှာ ရေးပြီး ဗျည်းနောက်မှာ ဖတ်ပါတယ်။',
    exampleBreakdownMy: 'ต (တ) + โ◌ (အို) → โต (တို)',
    canCombine: true,
    combineSuffixMy: 'ို',
  ),
  'เ-าะ': VowelGuide(
    carrierDisplay: 'เอาะ',
    dottedPattern: 'เ◌าะ',
    soundLabelMy: 'အော့',
    mouthTipMy:
        'မြန်မာ “အော့” လို တိုတိုပြတ်ပြတ် ထွက်ပါ။ ဗျည်းကို ရှေ့နောက် ဝိုင်းရေးပါတယ်။',
    exampleBreakdownMy: 'ก (က) + เ◌าะ (အော့) → เกาะ (ကော့)',
    canCombine: true,
    combineSuffixMy: 'ော့',
  ),
  '-อ': VowelGuide(
    carrierDisplay: 'ออ',
    dottedPattern: '◌อ',
    soundLabelMy: 'အော်',
    mouthTipMy:
        'မြန်မာ “အော်” လို ရှည်ရှည်ထွက်ပါ။ “อ” ကို ဗျည်းနောက်မှာ ထားရင် သရဖြစ်ပါတယ်။',
    exampleBreakdownMy: 'ข (ခ) + ◌อ (အော်) → ขอ (ခေါ်)',
    canCombine: true,
    combineSuffixMy: 'ော်',
  ),
  'เ-อะ': VowelGuide(
    carrierDisplay: 'เออะ',
    dottedPattern: 'เ◌อะ',
    soundLabelMy: 'အော့်',
    mouthTipMy:
        '“အော့်” လို တိုတိုထွက်ပါ။ အလယ်အထွက် နှုတ်ခမ်းအနည်းငယ် ပြန့်ထားပါ။',
    exampleBreakdownMy: 'ย (ယ) + เ◌อะ (အော့်) → เยอะ (ယော့်)',
    canCombine: true,
    combineSuffixMy: 'ော့်',
  ),
  'เ-อ': VowelGuide(
    carrierDisplay: 'เออ',
    dottedPattern: 'เ◌อ',
    soundLabelMy: 'အော',
    mouthTipMy:
        '“အော” လို ရှည်ရှည်ထွက်ပါ။ နေ့စဉ်စကားလုံး (เช่น เจอ တွေ့) မှာ အသုံးများပါတယ်။',
    exampleBreakdownMy: 'จ (ကျ) + เ◌อ (အော) → เจอ (ကျော)',
    canCombine: true,
    combineSuffixMy: 'ော',
  ),
  'เ-ียะ': VowelGuide(
    carrierDisplay: 'เอียะ',
    dottedPattern: 'เ◌ียะ',
    soundLabelMy: 'အီယ',
    mouthTipMy: '“အီ” ကနေ “ယ” ကို အမြန်ပြောင်းပြီး တိုတိုထွက်ပါ။',
    exampleBreakdownMy: 'ก (က) + เ◌ียะ (အီယ) → เกียะ (ကီယ)',
    canCombine: true,
    combineSuffixMy: 'ီယ',
  ),
  'เ-ีย': VowelGuide(
    carrierDisplay: 'เอีย',
    dottedPattern: 'เ◌ีย',
    soundLabelMy: 'အီယာ',
    mouthTipMy: '“အီ” ကနေ “ယာ” ကို ရှည်ရှည်ဆက်ထွက်ပါ (เช่น เมีย = မီယာ/ဇနီး)။',
    exampleBreakdownMy: 'ม (မ) + เ◌ีย (အီယာ) → เมีย (မီယာ)',
    canCombine: true,
    combineSuffixMy: 'ီယာ',
  ),
  'เ-ือะ': VowelGuide(
    carrierDisplay: 'เอือะ',
    dottedPattern: 'เ◌ือะ',
    soundLabelMy: 'အုအ',
    mouthTipMy:
        'နှုတ်ခမ်းပြန့်ထားပြီး “အု” ကနေ “အ” ကို အမြန်ဆက်ထွက်ပါ (အသုံးနည်း)။',
    exampleBreakdownMy: 'อ (အ) + เ◌ือะ → เอือะ (အုအ)',
    canCombine: true,
    combineSuffixMy: 'ုအ',
  ),
  'เ-ือ': VowelGuide(
    carrierDisplay: 'เอือ',
    dottedPattern: 'เ◌ือ',
    soundLabelMy: 'အူအ',
    mouthTipMy:
        'နှုတ်ခမ်းပြန့်ထားပြီး “အူ” ကနေ “အ” ကို ရှည်ရှည်ဆက်ထွက်ပါ (เช่น เรือ = လှေ)။',
    exampleBreakdownMy: 'ร (ရ) + เ◌ือ (အူအ) → เรือ (ရူအ)',
    canCombine: true,
    combineSuffixMy: 'ူအ',
  ),
  '-ัวะ': VowelGuide(
    carrierDisplay: 'อัวะ',
    dottedPattern: '◌ัวะ',
    soundLabelMy: 'အွ',
    mouthTipMy: 'နှုတ်ခမ်းစုပြီး “အွ” လို တိုတိုပြတ်ပြတ် ထွက်ပါ။',
    exampleBreakdownMy: 'ผ (ဖ) + ◌ัวะ (အွ) → ผัวะ (ဖွ)',
    canCombine: true,
    combineSuffixMy: 'ွ',
  ),
  '-ัว': VowelGuide(
    carrierDisplay: 'อัว',
    dottedPattern: '◌ัว',
    soundLabelMy: 'အွာ',
    mouthTipMy: '“အု” ကနေ “အာ” ကို ဆက်ပြီး “အွာ” လို ရှည်ရှည်ထွက်ပါ။',
    exampleBreakdownMy: 'ต (တ) + ◌ัว (အွာ) → ตัว (တွာ)',
    canCombine: true,
    combineSuffixMy: 'ွာ',
  ),
  '-ำ': VowelGuide(
    carrierDisplay: 'อำ',
    dottedPattern: '◌ำ',
    soundLabelMy: 'အမ်',
    mouthTipMy:
        'အထူးသရ — “အ” + “မ်” ပေါင်းထားပြီး မြန်မာ “အမ်” လို တိုတိုထွက်ပါတယ်။',
    exampleBreakdownMy: 'ท (ထ) + ◌ำ (အမ်) → ทำ (ထမ်)',
    canCombine: true,
    combineSuffixMy: 'မ်',
  ),
  'ใ-': VowelGuide(
    carrierDisplay: 'ใอ',
    dottedPattern: 'ใ◌',
    soundLabelMy: 'အိုင်',
    mouthTipMy:
        'အထူးသရ — “ไอ” နဲ့ အသံတူပါတယ်။ ထိုင်းစာမှာ ဒီပုံစံနဲ့ စကားလုံး ၂၀ လုံးပဲ ရှိပါတယ်။',
    exampleBreakdownMy: 'จ (ကျ) + ใ◌ (အိုင်) → ใจ (ကျိုင်)',
    canCombine: true,
    combineSuffixMy: 'ိုင်',
  ),
  'ไ-': VowelGuide(
    carrierDisplay: 'ไอ',
    dottedPattern: 'ไ◌',
    soundLabelMy: 'အိုင်',
    mouthTipMy:
        'အထူးသရ — “မြန်မာ အိုင်” လို ထွက်ပြီး “ไป” (သွား) လို အသုံးအများဆုံး စကားလုံးတွေမှာ ပါပါတယ်။',
    exampleBreakdownMy: 'ป (ပ) + ไ◌ (အိုင်) → ไป (ပိုင်)',
    canCombine: true,
    combineSuffixMy: 'ိုင်',
  ),
  'เ-า': VowelGuide(
    carrierDisplay: 'เอา',
    dottedPattern: 'เ◌า',
    soundLabelMy: 'အောင်',
    mouthTipMy: 'အထူးသရ — “เ” နဲ့ “า” ဝိုင်းပြီး “အောင် / အောဝ်” သံထွက်ပါတယ်။',
    exampleBreakdownMy: 'อ (အ) + เ◌า (အောင်) → เอา (အောင်)',
    canCombine: true,
    combineSuffixMy: 'ောင်',
  ),
  'ฤ': VowelGuide(
    carrierDisplay: 'ฤ',
    dottedPattern: 'ฤ',
    soundLabelMy: 'ရု',
    mouthTipMy:
        'သီးခြားအက္ခရာသရ — အများအားဖြင့် “ရု” (เช่น ฤดู ရာသီ) လို့ ဖတ်ပါတယ်။',
    exampleBreakdownMy: 'ฤ (ရု) + ดู (ဒူ) → ฤดู (ရာသီ)',
    canCombine: false,
    combineSuffixMy: '',
  ),
  'ฤๅ': VowelGuide(
    carrierDisplay: 'ฤๅ',
    dottedPattern: 'ฤๅ',
    soundLabelMy: 'ရူး',
    mouthTipMy:
        'သီးခြားအက္ခရာသရ — “ရူး” လို ရှည်ရှည်ဖတ်ပါတယ်။ စာပေ/ရာဇဝင် စကားလုံးတွေမှာ တွေ့ရပါတယ်။',
    exampleBreakdownMy: 'ฤๅ (ရူး) + ษี (ဆီး) → ฤๅษี (ရသေ့)',
    canCombine: false,
    combineSuffixMy: '',
  ),
  'ฦ': VowelGuide(
    carrierDisplay: 'ฦ',
    dottedPattern: 'ฦ',
    soundLabelMy: 'လု',
    mouthTipMy: 'ယခုခေတ် မသုံးတော့သော သရဟောင်း ဖြစ်ပါတယ်။',
    exampleBreakdownMy: 'ယခုခေတ် မသုံးသလောက်ပါ',
    canCombine: false,
    combineSuffixMy: '',
  ),
  'ฦๅ': VowelGuide(
    carrierDisplay: 'ฦๅ',
    dottedPattern: 'ฦๅ',
    soundLabelMy: 'လူး',
    mouthTipMy: 'ယခုခေတ် မသုံးတော့သော သရဟောင်း ဖြစ်ပါတယ်။',
    exampleBreakdownMy: 'ယခုခေတ် မသုံးသလောက်ပါ',
    canCombine: false,
    combineSuffixMy: '',
  ),
};

VowelGuide vowelGuideFor(ThaiLetter vowel) {
  return _vowelGuides[vowel.glyph] ??
      VowelGuide(
        carrierDisplay: vowel.glyph.replaceAll('-', 'อ'),
        dottedPattern: vowel.glyph.replaceAll('-', '◌'),
        soundLabelMy: vowel.soundMy,
        mouthTipMy: vowel.letterClass.toneNoteMy,
        exampleBreakdownMy: vowel.exampleThai == null
            ? ''
            : '${vowel.exampleThai} · ${vowel.exampleMy ?? ''}',
        canCombine: vowel.glyph.contains('-'),
        combineSuffixMy: '',
      );
}

const List<({String glyph, String baseMy, String labelMy})> combinerConsonants =
    [
      (glyph: 'ก', baseMy: 'က', labelMy: 'က'),
      (glyph: 'ม', baseMy: 'မ', labelMy: 'မ'),
      (glyph: 'ด', baseMy: 'ဒ', labelMy: 'ဒ'),
      (glyph: 'ต', baseMy: 'တ', labelMy: 'တ'),
      (glyph: 'น', baseMy: 'န', labelMy: 'န'),
    ];

({
  String prefix,
  String consonant,
  String suffix,
  String combined,
  String readingMy,
})
combineConsonantWithVowel(
  String consonantGlyph,
  String consonantBaseMy,
  ThaiLetter vowel,
) {
  final guide = vowelGuideFor(vowel);
  if (!vowel.glyph.contains('-')) {
    return (
      prefix: '',
      consonant: vowel.glyph,
      suffix: '',
      combined: vowel.glyph,
      readingMy: guide.soundLabelMy,
    );
  }
  final parts = vowel.glyph.split('-');
  final prefix = parts.first;
  final suffix = parts.length > 1 ? parts[1] : '';
  return (
    prefix: prefix,
    consonant: consonantGlyph,
    suffix: suffix,
    combined: '$prefix$consonantGlyph$suffix',
    readingMy: _applyBurmeseVowel(consonantBaseMy, guide.combineSuffixMy),
  );
}

ThaiLetter _vowelByGlyph(String glyph) =>
    thaiVowels.firstWhere((v) => v.glyph == glyph);

List<VowelPairRow> buildVowelPairRows() {
  const specs = [
    ('-ะ', '-า', 'ဗျည်းနောက်', '◌ะ / ◌า'),
    ('-ิ', '-ี', 'ဗျည်းအပေါ်', '◌ิ / ◌ี'),
    ('-ุ', '-ู', 'ဗျည်းအောက်', '◌ุ / ◌ู'),
    ('เ-ะ', 'เ-', 'ရှေ့ / ဝိုင်း', 'เ◌ะ / เ◌'),
    ('แ-ะ', 'แ-', 'ရှေ့ / ဝိုင်း', 'แ◌ะ / แ◌'),
    ('โ-ะ', 'โ-', 'ရှေ့ / ဝိုင်း', 'โ◌ะ / โ◌'),
    ('เ-าะ', '-อ', 'နောက် / ဝိုင်း', 'เ◌าะ / ◌อ'),
    ('-ึ', '-ือ', 'ဗျည်းအပေါ်', '◌ึ / ◌ือ'),
    ('เ-อะ', 'เ-อ', 'ဗျည်းကို ဝိုင်း', 'เ◌อะ / เ◌อ'),
    ('เ-ียะ', 'เ-ีย', 'ဗျည်းကို ဝိုင်း', 'เ◌ียะ / เ◌ีย'),
    ('-ัวะ', '-ัว', 'အပေါ် + နောက်', '◌ัวะ / ◌ัว'),
    ('เ-ือะ', 'เ-ือ', 'ဗျည်းကို ဝိုင်း', 'เ◌ือะ / เ◌ือ'),
    ('ฤ', 'ฤๅ', 'သီးခြားသရ', 'ฤ / ฤๅ'),
    ('ฦ', 'ฦๅ', 'မသုံးသလောက်', 'ฦ / ฦๅ'),
  ];
  return [
    for (final (shortG, longG, place, badge) in specs)
      VowelPairRow(
        shortVowel: _vowelByGlyph(shortG),
        longVowel: _vowelByGlyph(longG),
        placementMy: place,
        codeBadge: badge,
      ),
  ];
}

List<ThaiLetter> get specialThaiVowels => thaiVowels
    .where((v) => v.letterClass == ThaiLetterClass.vowelSpecial)
    .toList(growable: false);

const List<WordBlendExample> wordBlendExamples = [
  WordBlendExample(
    thai: 'มา',
    partsFormula: 'ม (မ) + ◌า (အာ)',
    readingMy: 'မာ',
    meaningMy: 'လာသည်',
  ),
  WordBlendExample(
    thai: 'ดี',
    partsFormula: 'ด (ဒ) + ◌ี (အီ)',
    readingMy: 'ဒီ',
    meaningMy: 'ကောင်းသည်',
  ),
  WordBlendExample(
    thai: 'ดู',
    partsFormula: 'ด (ဒ) + ◌ู (အူ)',
    readingMy: 'ဒူ',
    meaningMy: 'ကြည့်သည်',
  ),
  WordBlendExample(
    thai: 'กิน',
    partsFormula: 'ก (က) + ◌ิ (အိ) + น (-န်)',
    readingMy: 'ကင်',
    meaningMy: 'စားသည်',
  ),
  WordBlendExample(
    thai: 'แม่',
    partsFormula: 'ม (မ) + แ◌ (အဲ) + ่',
    readingMy: 'မဲ',
    meaningMy: 'အမေ',
  ),
  WordBlendExample(
    thai: 'โต',
    partsFormula: 'ต (တ) + โ◌ (အို)',
    readingMy: 'တို',
    meaningMy: 'ကြီးသည်',
  ),
  WordBlendExample(
    thai: 'ไป',
    partsFormula: 'ป (ပ) + ไ◌ (အိုင်)',
    readingMy: 'ပိုင်',
    meaningMy: 'သွားသည်',
  ),
  WordBlendExample(
    thai: 'ใจ',
    partsFormula: 'จ (ကျ) + ใ◌ (အိုင်)',
    readingMy: 'ကျိုင်',
    meaningMy: 'စိတ်',
  ),
  WordBlendExample(
    thai: 'ทำ',
    partsFormula: 'ท (ထ) + ◌ำ (အမ်)',
    readingMy: 'ထမ်',
    meaningMy: 'လုပ်သည်',
  ),
  WordBlendExample(
    thai: 'เอา',
    partsFormula: 'อ (အ) + เ◌า (အောင်)',
    readingMy: 'အောင်',
    meaningMy: 'ယူသည်',
  ),
  WordBlendExample(
    thai: 'เตะ',
    partsFormula: 'ต (တ) + เ◌ะ (အေ့)',
    readingMy: 'တေ့',
    meaningMy: 'ကန်သည်',
  ),
  WordBlendExample(
    thai: 'ขอ',
    partsFormula: 'ข (ခ) + ◌อ (အော်)',
    readingMy: 'ခေါ်',
    meaningMy: 'တောင်းသည်',
  ),
  WordBlendExample(
    thai: 'เจอ',
    partsFormula: 'จ (ကျ) + เ◌อ (အော)',
    readingMy: 'ကျော',
    meaningMy: 'တွေ့သည်',
  ),
  WordBlendExample(
    thai: 'บ้าน',
    partsFormula: 'บ (ဘ) + ◌า (အာ) + ้ + น (-န်)',
    readingMy: 'ဘာန်',
    meaningMy: 'အိမ်',
  ),
  WordBlendExample(
    thai: 'น้ำ',
    partsFormula: 'น (န) + ้ + ◌ำ (အမ်)',
    readingMy: 'နမ်း',
    meaningMy: 'ရေ',
  ),
  WordBlendExample(
    thai: 'ข้าว',
    partsFormula: 'ข (ခ) + ◌า (အာ) + ้ + ว (-ဝ်)',
    readingMy: 'ခါဝ်',
    meaningMy: 'ထမင်း',
  ),
  WordBlendExample(
    thai: 'ไทย',
    partsFormula: 'ท (ထ) + ไ◌ (အိုင်) + ย',
    readingMy: 'ထိုင်း',
    meaningMy: 'ထိုင်း',
  ),
  WordBlendExample(
    thai: 'คน',
    partsFormula: 'ค (ခ) + [အို့ ပျောက်] + น (-န်)',
    readingMy: 'ခွန်',
    meaningMy: 'လူ',
  ),
];

/// 8 progressive stages covering all 42 active consonants (4–6 letters each).
const List<AlphabetMicroLesson> consonantMicroLessons = [
  AlphabetMicroLesson(
    id: 'c_stage_1',
    titleMy: 'အဆင့် ၁ · အလယ်ဗျည်း (အစ)',
    subtitleMy: 'ก จ ด ต บ (၅ လုံး · ၃ မိနစ်)',
    glyphs: ['ก', 'จ', 'ด', 'ต', 'บ'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_2',
    titleMy: 'အဆင့် ၂ · အလယ်ဗျည်း (အဆုံး)',
    subtitleMy: 'ป อ ฎ ฏ (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['ป', 'อ', 'ฎ', 'ฏ'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_3',
    titleMy: 'အဆင့် ၃ · နေ့စဉ်သုံး အနိမ့်ဗျည်း (၁)',
    subtitleMy: 'ม น ง ว ย ล (၆ လုံး · ၃ မိနစ်)',
    glyphs: ['ม', 'น', 'ง', 'ว', 'ย', 'ล'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_4',
    titleMy: 'အဆင့် ၄ · နေ့စဉ်သုံး အနိမ့်ဗျည်း (၂)',
    subtitleMy: 'ค ช ซ ท พ ร (၆ လုံး · ၃ မိနစ်)',
    glyphs: ['ค', 'ช', 'ซ', 'ท', 'พ', 'ร'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_5',
    titleMy: 'အဆင့် ၅ · အမြင့်ဗျည်း (၁)',
    subtitleMy: 'ข ฉ ถ ผ ฝ ห (၆ လုံး · ၃ မိနစ်)',
    glyphs: ['ข', 'ฉ', 'ถ', 'ผ', 'ฝ', 'ห'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_6',
    titleMy: 'အဆင့် ၆ · အမြင့်ဗျည်း (၂)',
    subtitleMy: 'ส ศ ษ ฐ (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['ส', 'ศ', 'ษ', 'ฐ'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_7',
    titleMy: 'အဆင့် ၇ · အသံတူ အနိမ့်ဗျည်း (၁)',
    subtitleMy: 'ฟ ภ ธ ฆ ฌ ฮ (၆ လုံး · ၃ မိနစ်)',
    glyphs: ['ฟ', 'ภ', 'ธ', 'ฆ', 'ฌ', 'ฮ'],
    isVowel: false,
  ),
  AlphabetMicroLesson(
    id: 'c_stage_8',
    titleMy: 'အဆင့် ၈ · အသံတူ အနိမ့်ဗျည်း (၂)',
    subtitleMy: 'ญ ณ ฑ ฒ ฬ (၅ လုံး · ၃ မိနစ်)',
    glyphs: ['ญ', 'ณ', 'ฑ', 'ฒ', 'ฬ'],
    isVowel: false,
  ),
];

/// 6 progressive stages covering all 30 active vowels (4–6 vowels each).
const List<AlphabetMicroLesson> vowelMicroLessons = [
  AlphabetMicroLesson(
    id: 'v_stage_1',
    titleMy: 'အဆင့် ၁ · အ၊ အာ၊ အိ၊ အီ၊ အု၊ အူ',
    subtitleMy: 'อะ อา อิ อี อุ อู (၆ လုံး · ၃ မိနစ်)',
    glyphs: ['-ะ', '-า', '-ิ', '-ี', '-ุ', '-ู'],
    isVowel: true,
  ),
  AlphabetMicroLesson(
    id: 'v_stage_2',
    titleMy: 'အဆင့် ၂ · အေ့၊ အေ၊ အဲ့၊ အဲ',
    subtitleMy: 'เอะ เอ แอะ แอ (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['เ-ะ', 'เ-', 'แ-ะ', 'แ-'],
    isVowel: true,
  ),
  AlphabetMicroLesson(
    id: 'v_stage_3',
    titleMy: 'အဆင့် ၃ · အို့၊ အို၊ အော့၊ အော်',
    subtitleMy: 'โอะ โอ เอาะ ออ (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['โ-ะ', 'โ-', 'เ-าะ', '-อ'],
    isVowel: true,
  ),
  AlphabetMicroLesson(
    id: 'v_stage_4',
    titleMy: 'အဆင့် ၄ · အထူးသရ ၄ မျိုး',
    subtitleMy: 'อำ ใอ ไอ เอา (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['-ำ', 'ใ-', 'ไ-', 'เ-า'],
    isVowel: true,
  ),
  AlphabetMicroLesson(
    id: 'v_stage_5',
    titleMy: 'အဆင့် ၅ · နှုတ်ခမ်းပြန့် & အော',
    subtitleMy: 'อึ อือ เออะ เออ (၄ လုံး · ၂ မိနစ်)',
    glyphs: ['-ึ', '-ือ', 'เ-อะ', 'เ-อ'],
    isVowel: true,
  ),
  AlphabetMicroLesson(
    id: 'v_stage_6',
    titleMy: 'အဆင့် ၆ · တွဲသရ & သီးခြားသရ',
    subtitleMy: 'เอียะ เอีย อัวะ อัว เอือะ เอือ ฤ ฤๅ',
    glyphs: ['เ-ียะ', 'เ-ีย', '-ัวะ', '-ัว', 'เ-ือะ', 'เ-ือ', 'ฤ', 'ฤๅ'],
    isVowel: true,
  ),
];

ThaiLetter letterByGlyph(String glyph, {required bool isVowel}) {
  final pool = isVowel ? thaiVowels : thaiConsonants;
  return pool.firstWhere((l) => l.glyph == glyph);
}
