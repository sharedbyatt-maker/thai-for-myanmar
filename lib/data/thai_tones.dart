import 'package:flutter/material.dart';

enum ThaiToneId { mid, low, falling, high, rising }

class ThaiToneInfo {
  const ThaiToneInfo({
    required this.id,
    required this.nameThai,
    required this.nameMy,
    required this.shortMy,
    required this.markMy,
    required this.tipMy,
    required this.exampleThai,
    required this.exampleRoman,
    required this.exampleMy,
    required this.color,
    required this.pitchPoints,
  });

  final ThaiToneId id;
  final String nameThai;
  final String nameMy;
  final String shortMy;
  final String markMy;
  final String tipMy;
  final String exampleThai;
  final String exampleRoman;
  final String exampleMy;
  final Color color;
  final List<Offset> pitchPoints;
}

class ThaiMinimalWord {
  const ThaiMinimalWord({
    required this.thai,
    required this.roman,
    required this.myanmar,
    required this.toneId,
  });

  final String thai;
  final String roman;
  final String myanmar;
  final ThaiToneId toneId;
}

class ThaiMinimalPairSet {
  const ThaiMinimalPairSet({
    required this.id,
    required this.titleMy,
    required this.noteMy,
    required this.words,
  });

  final String id;
  final String titleMy;
  final String noteMy;
  final List<ThaiMinimalWord> words;
}

const List<ThaiToneInfo> thaiTones = [
  ThaiToneInfo(
    id: ThaiToneId.mid,
    nameThai: 'สามัญ (Middle)',
    nameMy: 'သာမန်အသံ (ညီညီပြော)',
    shortMy: 'သာမန်',
    markMy: 'အမှတ်အသား မရှိ',
    tipMy: 'အသံကို မမြှင့်မချဘဲ ပုံမှန်အတိုင်း တစ်ဖြောင့်တည်း ထွက်ပါ။',
    exampleThai: 'มา',
    exampleRoman: 'maa',
    exampleMy: 'လာသည်',
    color: Color(0xFF0D9488),
    pitchPoints: [Offset(0.08, 0.50), Offset(0.50, 0.52), Offset(0.92, 0.54)],
  ),
  ThaiToneInfo(
    id: ThaiToneId.low,
    nameThai: 'เอก (Low)',
    nameMy: 'အသံနိမ့် (အောက်ဆင်း)',
    shortMy: 'အသံနိမ့်',
    markMy: '่ (ไม้เอก)',
    tipMy: 'အသံကို အောက်ဘက် နှိမ့်ပြီး တည်တည်ငြိမ်ငြိမ် ဖြည်းဖြည်းဆင်းပါ။',
    exampleThai: 'ข่าว',
    exampleRoman: 'khao',
    exampleMy: 'သတင်း',
    color: Color(0xFF2563EB),
    pitchPoints: [Offset(0.08, 0.60), Offset(0.50, 0.72), Offset(0.92, 0.80)],
  ),
  ThaiToneInfo(
    id: ThaiToneId.falling,
    nameThai: 'โท (Falling)',
    nameMy: 'အသံကျ (မြင့်မှချ)',
    shortMy: 'အသံကျ',
    markMy: '้ (ไม้โท)',
    tipMy: 'အပေါ်နည်းနည်းကနေ စပြီး မြန်မြန်အောက်ကို ပြုတ်ချသလို ထွက်ပါ။',
    exampleThai: 'ข้าว',
    exampleRoman: 'khao',
    exampleMy: 'ထမင်း',
    color: Color(0xFFD97706),
    pitchPoints: [Offset(0.08, 0.30), Offset(0.35, 0.22), Offset(0.92, 0.84)],
  ),
  ThaiToneInfo(
    id: ThaiToneId.high,
    nameThai: 'ตรี (High)',
    nameMy: 'အသံမြင့် (အပေါ်တင်)',
    shortMy: 'အသံမြင့်',
    markMy: '๊ (ไม้ตรี)',
    tipMy: 'အပေါ်ဘက်ကို ချွတ်တက်အောင် အသံမြှင့်ပြီး တိုတိုရှင်းရှင်း ထွက်ပါ။',
    exampleThai: 'ม้า',
    exampleRoman: 'maa',
    exampleMy: 'မြင်း',
    color: Color(0xFFDB2777),
    pitchPoints: [Offset(0.08, 0.36), Offset(0.55, 0.26), Offset(0.92, 0.16)],
  ),
  ThaiToneInfo(
    id: ThaiToneId.rising,
    nameThai: 'จัตวา (Rising)',
    nameMy: 'အသံတက် (နိမ့်မှတက်)',
    shortMy: 'အသံတက်',
    markMy: '๋ (ไม้จัตวา)',
    tipMy: 'အောက်နိမ့်ကနေ စပြီး မေးခွန်းမေးသလို အပေါ်ကို ပြန်ဆွဲတင်ပါ။',
    exampleThai: 'หมา',
    exampleRoman: 'maa',
    exampleMy: 'ခွေး',
    color: Color(0xFF7C3AED),
    pitchPoints: [Offset(0.08, 0.62), Offset(0.42, 0.80), Offset(0.92, 0.20)],
  ),
];

ThaiToneInfo toneInfoFor(ThaiToneId id) =>
    thaiTones.firstWhere((t) => t.id == id);

const List<ThaiMinimalPairSet> thaiMinimalPairs = [
  ThaiMinimalPairSet(
    id: 'maa',
    titleMy: 'มา · ม้า · หมา',
    noteMy: 'အသံပြောင်းတာနဲ့ လာ / မြင်း / ခွေး လုံးဝပြောင်းသွားပါတယ်။',
    words: [
      ThaiMinimalWord(
        thai: 'มา',
        roman: 'maa',
        myanmar: 'လာသည်',
        toneId: ThaiToneId.mid,
      ),
      ThaiMinimalWord(
        thai: 'ม้า',
        roman: 'maa',
        myanmar: 'မြင်း',
        toneId: ThaiToneId.high,
      ),
      ThaiMinimalWord(
        thai: 'หมา',
        roman: 'maa',
        myanmar: 'ခွေး',
        toneId: ThaiToneId.rising,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'khao',
    titleMy: 'ข้าว · ขาว · ข่าว',
    noteMy: 'ထမင်းဆိုင်နဲ့ နေ့စဉ်စကားမှာ အများဆုံးမှားတတ်တဲ့ အတွဲပါ။',
    words: [
      ThaiMinimalWord(
        thai: 'ข้าว',
        roman: 'khao',
        myanmar: 'ထမင်း',
        toneId: ThaiToneId.falling,
      ),
      ThaiMinimalWord(
        thai: 'ขาว',
        roman: 'khao',
        myanmar: 'အဖြူရောင်',
        toneId: ThaiToneId.rising,
      ),
      ThaiMinimalWord(
        thai: 'ข่าว',
        roman: 'khao',
        myanmar: 'သတင်း',
        toneId: ThaiToneId.low,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'klai',
    titleMy: 'ใกล้ · ไกล',
    noteMy: 'လမ်းမေးတဲ့အခါ နီးတယ် / ဝေးတယ် ခွဲနားထောင်ပါ။',
    words: [
      ThaiMinimalWord(
        thai: 'ใกล้',
        roman: 'klai',
        myanmar: 'နီးတယ်',
        toneId: ThaiToneId.falling,
      ),
      ThaiMinimalWord(
        thai: 'ไกล',
        roman: 'klai',
        myanmar: 'ဝေးတယ်',
        toneId: ThaiToneId.mid,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'mai',
    titleMy: 'ใหม่ · ไหม · ไม้ · ไม่',
    noteMy: '«mai» တစ်လုံးတည်းနဲ့ အဓိပ္ပာယ် ၄ မျိုး ရှိပါတယ်။',
    words: [
      ThaiMinimalWord(
        thai: 'ใหม่',
        roman: 'mai',
        myanmar: 'အသစ်',
        toneId: ThaiToneId.low,
      ),
      ThaiMinimalWord(
        thai: 'ไหม',
        roman: 'mai',
        myanmar: 'လား (မေးခွန်း)',
        toneId: ThaiToneId.rising,
      ),
      ThaiMinimalWord(
        thai: 'ไม้',
        roman: 'mai',
        myanmar: 'သစ်သား',
        toneId: ThaiToneId.high,
      ),
      ThaiMinimalWord(
        thai: 'ไม่',
        roman: 'mai',
        myanmar: 'မ…ဘူး (ငြင်း)',
        toneId: ThaiToneId.falling,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'suea',
    titleMy: 'เสือ · เสื้อ · เสื่อ',
    noteMy: 'ကျား / အင်္ကျီ / ဖျာ — အသံတက်၊ အသံကျ၊ အသံနိမ့် ယှဉ်နားထောင်ပါ။',
    words: [
      ThaiMinimalWord(
        thai: 'เสือ',
        roman: 'suea',
        myanmar: 'ကျား',
        toneId: ThaiToneId.rising,
      ),
      ThaiMinimalWord(
        thai: 'เสื้อ',
        roman: 'suea',
        myanmar: 'အင်္ကျီ',
        toneId: ThaiToneId.falling,
      ),
      ThaiMinimalWord(
        thai: 'เสื่อ',
        roman: 'suea',
        myanmar: 'ဖျာ',
        toneId: ThaiToneId.low,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'paa',
    titleMy: 'ปา · ป่า · ป้า',
    noteMy: 'အလယ်ဗျည်း `ป` နဲ့ တိုက်ရိုက် ၃ သံ နှိုင်းယှဉ်ချက်။',
    words: [
      ThaiMinimalWord(
        thai: 'ปา',
        roman: 'paa',
        myanmar: 'ပစ်သည်',
        toneId: ThaiToneId.mid,
      ),
      ThaiMinimalWord(
        thai: 'ป่า',
        roman: 'paa',
        myanmar: 'တောအုပ်',
        toneId: ThaiToneId.low,
      ),
      ThaiMinimalWord(
        thai: 'ป้า',
        roman: 'paa',
        myanmar: 'အဒေါ်',
        toneId: ThaiToneId.falling,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'suay',
    titleMy: 'สวย · ซวย',
    noteMy: 'မြင့်တက်သံ (สวย) နဲ့ သာမန်သံ (ซวย) လုံးဝမမှားစေနဲ့။',
    words: [
      ThaiMinimalWord(
        thai: 'สวย',
        roman: 'suay',
        myanmar: 'လှတယ်',
        toneId: ThaiToneId.rising,
      ),
      ThaiMinimalWord(
        thai: 'ซวย',
        roman: 'suay',
        myanmar: 'ကံဆိုးတယ်',
        toneId: ThaiToneId.mid,
      ),
    ],
  ),
  ThaiMinimalPairSet(
    id: 'khai',
    titleMy: 'ขาย · คาย · ค่าย',
    noteMy: 'ဈေးဝယ်ချိန် အသုံးများတဲ့ ရောင်းတယ် (ขาย) ကို ခွဲမှတ်ပါ။',
    words: [
      ThaiMinimalWord(
        thai: 'ขาย',
        roman: 'khai',
        myanmar: 'ရောင်းတယ်',
        toneId: ThaiToneId.rising,
      ),
      ThaiMinimalWord(
        thai: 'คาย',
        roman: 'khai',
        myanmar: 'ထွေးထုတ်တယ်',
        toneId: ThaiToneId.mid,
      ),
      ThaiMinimalWord(
        thai: 'ค่าย',
        roman: 'khai',
        myanmar: 'စခန်း',
        toneId: ThaiToneId.falling,
      ),
    ],
  ),
];
