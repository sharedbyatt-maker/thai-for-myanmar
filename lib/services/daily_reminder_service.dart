import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DailyReminderMessage {
  const DailyReminderMessage({required this.title, required this.body});

  final String title;
  final String body;
}

class DailyReminderService {
  static const _channel = MethodChannel('chang.thai/controls');
  static const _enabledKey = 'thai_for_myanmar.daily_reminder_enabled.v1';
  static const int defaultHour = 20;
  static const int defaultMinute = 0;

  static Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_enabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(
    bool enabled, {
    int streakDays = 0,
    int dueCount = 0,
    DateTime? now,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, enabled);
    } catch (_) {
      // Ignore storage failures and still apply platform state when possible.
    }
    if (enabled) {
      await syncSchedule(streakDays: streakDays, dueCount: dueCount, now: now);
    } else {
      await cancel();
    }
  }

  static Future<void> syncSchedule({
    int streakDays = 0,
    int dueCount = 0,
    DateTime? now,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final enabled = await isEnabled();
    if (!enabled) {
      await cancel();
      return;
    }
    final message = pickMessage(
      dayIndex: (now ?? DateTime.now()).day,
      streakDays: streakDays,
      dueCount: dueCount,
    );
    try {
      await _channel.invokeMethod<void>('scheduleDailyReminder', {
        'hour': defaultHour,
        'minute': defaultMinute,
        'title': message.title,
        'body': message.body,
      });
    } catch (_) {
      // Non-Android or test environments do not register the native channel.
    }
  }

  static Future<void> cancel() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('cancelDailyReminder');
    } catch (_) {
      // Non-Android or test environments do not register the native channel.
    }
  }

  static DailyReminderMessage pickMessage({
    required int dayIndex,
    int streakDays = 0,
    int dueCount = 0,
  }) {
    final slot = dayIndex.abs() % 8;
    if (slot == 5 && streakDays >= 2) {
      return DailyReminderMessage(
        title: '🔥 $streakDays ရက်ဆက်တိုက် လေ့ကျင့်ပြီးပြီ — အရမ်းတော်တယ်!',
        body:
            'ဒီနေ့လည်း ၂ မိနစ်လေးပဲ အချိန်ပေးပြီး မပျက်ကွက်အောင် ဆက်ထိန်းလိုက်ပါ။',
      );
    }
    if (slot == 6 && dueCount > 0) {
      return DailyReminderMessage(
        title: '🐘 သင်ထားတဲ့ စကားလုံး $dueCount ခု မေ့ခါနီးနေပြီနော်!',
        body: 'အခု ၁ မိနစ်လောက် ပြန်နွှေးလိုက်ရင် တစ်သက်လုံး စွဲသွားမယ်!',
      );
    }
    return templates[slot];
  }

  static const List<DailyReminderMessage> templates = [
    DailyReminderMessage(
      title: '🍜 ဆိုင်မှာ ထိုင်းလို မှာတတ်ပြီလား?',
      body:
          '«ไม่เผ็ด» = အစပ်မထည့်ပါနဲ့ — အသံထွက်အမှန်ကို ၁၀ စက္ကန့်ပဲ နားထောင်ကြည့်မယ်!',
    ),
    DailyReminderMessage(
      title: '🤔 ထိုင်းလို «ဘယ်လောက်လဲ» ကို ဘယ်လိုပြောမလဲ?',
      body:
          'မှန်မမှန် စမ်းကြည့်ရအောင်—အဖြေနဲ့ အသံထွက်ကို အခုပဲ ဝင်ကြည့်လိုက်ပါ။',
    ),
    DailyReminderMessage(
      title: '💼 အလုပ်ထဲမှာ ထိုင်းသူဌေးပြောတာ နားလည်ချင်လား?',
      body:
          'အလုပ်ခွင်မှာ နေ့တိုင်းကြားရတဲ့ ထိုင်းစကားလေးတွေ ၂ မိနစ်ပဲ ဝင်လေ့ကျင့်လိုက်ပါ။',
    ),
    DailyReminderMessage(
      title: '💰 ဈေးဝယ်ရင် ထိုင်းလို ဈေးဆစ်တတ်ပြီလား?',
      body:
          '«လျှော့ပေးလို့ရမလား» ထိုင်းလို ဘယ်လိုပြောမလဲ? အသံထွက်နဲ့ ဝင်နားထောင်ကြည့်ပါ။',
    ),
    DailyReminderMessage(
      title: '🏥 ထိုင်းမှာ နေမကောင်းရင် ဆေးခန်းမှာ ပြောတတ်ပြီလား?',
      body:
          'အရေးကြုံရင် တကယ်အသုံးဝင်မယ့် ထိုင်းစကား ၃ ကြောင်းကို ဒီနေ့ မှတ်ထားလိုက်ပါ။',
    ),
    DailyReminderMessage(
      title: '🔥 နေ့စဉ်လေ့ကျင့်မှု မပျက်ကွက်အောင် ထိန်းမယ်!',
      body:
          'ဒီနေ့လည်း ၂ မိနစ်လေးပဲ အချိန်ပေးပြီး ထိုင်းစကား ဆက်လေ့ကျင့်လိုက်ပါ။',
    ),
    DailyReminderMessage(
      title: '🐘 သင်ထားတဲ့ ထိုင်းစကားတွေ မမေ့အောင် ပြန်နွှေးမယ်!',
      body: 'အခု ၁ မိနစ်လောက် ပြန်နွှေးလိုက်ရင် တစ်သက်လုံး စွဲသွားမယ်!',
    ),
    DailyReminderMessage(
      title: '🌙 အလုပ်ပင်ပန်းပြီးပြီလား? ၂ မိနစ်ပဲ အချိန်ပေးမယ်',
      body:
          'အိပ်ရာမဝင်ခင် ထိုင်းစကား ၁ ကြောင်းလောက် နားထောင်လိုက်ရင် မနက်ဖြန် တကယ်သုံးလို့ရပြီ!',
    ),
  ];
}
