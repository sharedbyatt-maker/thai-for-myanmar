import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/services/app_state.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    '2x XP boost is inactive by default and persists for 15 minutes',
    () async {
      final now = DateTime.utc(2026, 12, 22, 10, 0);
      final state = AppState();
      await state.load();
      expect(state.isXpBoostActive(now), false);
      expect(state.xpBoostRemaining(now), Duration.zero);

      await state.activateXpBoost(now: now);
      expect(state.isXpBoostActive(now), true);
      expect(
        state.xpBoostRemaining(now.add(const Duration(minutes: 5))),
        const Duration(minutes: 10),
      );
      expect(
        state.isXpBoostActive(now.add(const Duration(minutes: 16))),
        false,
      );

      final reloaded = AppState();
      await reloaded.load();
      expect(
        reloaded.isXpBoostActive(now.add(const Duration(minutes: 5))),
        true,
      );
    },
  );
}
