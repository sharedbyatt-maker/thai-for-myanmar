import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/services/daily_reminder_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('daily reminder is enabled by default and persists toggle', () async {
    expect(await DailyReminderService.isEnabled(), true);
    await DailyReminderService.setEnabled(false);
    expect(await DailyReminderService.isEnabled(), false);
    await DailyReminderService.setEnabled(true);
    expect(await DailyReminderService.isEnabled(), true);
  });

  test('all 8 daily reminder templates are non-empty and rotate', () {
    expect(DailyReminderService.templates.length, 8);
    final titles = <String>{};
    for (var day = 0; day < 8; day++) {
      final msg = DailyReminderService.pickMessage(dayIndex: day);
      expect(msg.title, isNotEmpty);
      expect(msg.body, isNotEmpty);
      titles.add(msg.title);
    }
    expect(titles.length, 8);
  });

  test('dynamic streak and due count messages interpolate cleanly', () {
    final streakMsg = DailyReminderService.pickMessage(
      dayIndex: 5,
      streakDays: 4,
    );
    expect(streakMsg.title, contains('4 ရက်ဆက်တိုက်'));

    final dueMsg = DailyReminderService.pickMessage(dayIndex: 6, dueCount: 7);
    expect(dueMsg.title, contains('7 ခု'));
  });
}
