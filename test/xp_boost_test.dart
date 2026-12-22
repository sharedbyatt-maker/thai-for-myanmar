import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/learning/course_progress.dart';
import 'package:thai_for_myanmar/learning/learner_rank.dart';
import 'package:thai_for_myanmar/services/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('boosted lesson completion awards 2x XP and persists in JSON', () async {
    final repo = await PhraseRepository.load(rootBundle);
    final lessonId = repo.course!.units.first.lessons.first.id;
    final now = DateTime.utc(2026, 12, 22, 10, 0);
    final state = AppState();
    await state.load();
    state.learning.course.finish(lessonId, now, boosted: true);
    await state.saveCourse();

    final rank = LearnerRank(repo, state.learning);
    expect(rank.xp, CourseProgress.lessonXp * 2);
    expect(rank.xpOn(now.toLocal()), CourseProgress.lessonXp * 2);

    final reloaded = AppState();
    await reloaded.load();
    final reloadedRank = LearnerRank(repo, reloaded.learning);
    expect(reloadedRank.xp, CourseProgress.lessonXp * 2);
  });
}
