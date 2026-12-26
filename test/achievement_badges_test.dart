import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/learning/achievement_badges.dart';
import 'package:thai_for_myanmar/learning/learning_progress.dart';
import 'package:thai_for_myanmar/screens/profile_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PhraseRepository repo;

  setUpAll(() async {
    repo = await PhraseRepository.load(rootBundle);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Achievement badges evaluate real progress honestly', () async {
    final state = AppState();
    await state.load();
    final day1 = DateTime(2026, 10, 1);
    final day2 = DateTime(2026, 10, 2);
    final day3 = DateTime(2026, 10, 3);

    final initial = evaluateAchievementBadges(
      repository: repo,
      appState: state,
      now: day3,
    );
    expect(initial.length, 12);
    expect(initial.where((b) => b.unlocked), isEmpty);

    // Practice 10 vowels -> unlocks first_letter, ten_letters, vowels_starter.
    for (final vowel in thaiVowels.take(10)) {
      await state.markLetterPracticed(vowel.glyph);
    }
    // Complete 1 unit's first lesson + 3-day streak.
    final firstUnit = repo.course!.units.first;
    state.learning.course.finish(firstUnit.lessons.first.id, day3);
    state.learning.record('p1', LearningMode.meaning, 3, day1);
    state.learning.record('p1', LearningMode.meaning, 3, day2);
    state.learning.record('p1', LearningMode.meaning, 3, day3);
    // Quizzes, favorites, and shield.
    await state.recordAlphabetQuiz(8);
    await state.recordToneQuiz(6);
    for (final phrase in repo.phrases.take(10)) {
      await state.toggleFavorite(phrase.id);
    }
    await state.grantStreakFreeze();

    final updated = {
      for (final b in evaluateAchievementBadges(
        repository: repo,
        appState: state,
        now: day3,
      ))
        b.id: b,
    };
    expect(updated['first_lesson']!.unlocked, isTrue);
    expect(updated['five_lessons']!.unlocked, isFalse);
    expect(updated['first_unit']!.unlocked, isFalse);
    expect(updated['streak_3']!.unlocked, isTrue);
    expect(updated['streak_7']!.unlocked, isFalse);
    expect(updated['first_letter']!.unlocked, isTrue);
    expect(updated['ten_letters']!.unlocked, isTrue);
    expect(updated['vowels_starter']!.unlocked, isTrue);
    expect(updated['alpha_quiz_pro']!.unlocked, isTrue);
    expect(updated['tone_ear_pro']!.unlocked, isTrue);
    expect(updated['saved_ten']!.unlocked, isTrue);
    expect(updated['shield_keeper']!.unlocked, isTrue);
  });

  testWidgets(
    'ProfileScreen renders achievement badges card and detail sheet',
    (tester) async {
      for (final size in [const Size(320, 760), const Size(1280, 800)]) {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final state = AppState();
        await state.load();
        final playback = ThaiPlaybackService(
          speechService: SpeechService(voiceLookupWindow: Duration.zero),
          catalog: ThaiAudioCatalog.empty(),
        );
        addTearDown(playback.dispose);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(size),
            home: Scaffold(
              body: ProfileScreen(
                repository: repo,
                appState: state,
                playbackService: playback,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final card = find.byKey(const ValueKey('achievement-badges-card'));
        await tester.scrollUntilVisible(
          card,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('အောင်မြင်မှု တံဆိပ်ခန်း'), findsOneWidget);
        expect(find.text('0 / 12'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await state.markLetterPracticed('ก');
        await state.grantStreakFreeze();
        await state.recordAlphabetQuiz(9);
        await tester.pumpAndSettle();
        expect(find.text('3 / 12'), findsOneWidget);

        final tile = find.byKey(const ValueKey('badge-tile-first_lesson'));
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(find.text('သင်ခန်းစာ ၁ ခု ပြီးအောင် လေ့လာပါ'), findsOneWidget);
        await tester.tap(find.text('သိပါပြီ'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );
}
