import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/screens/settings_screen.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_quiz_screen.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_screen.dart';
import 'package:thai_for_myanmar/services/app_haptics.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';
import 'package:thai_for_myanmar/widgets/speaker_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PhraseRepository repo;
  late List<AppHapticKind> fired;

  setUpAll(() async {
    repo = await PhraseRepository.load(rootBundle);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LessonSfx.enabled = false;
    fired = [];
    AppHaptics.resetForTest();
    AppHaptics.testDispatcher = fired.add;
  });

  tearDown(() {
    LessonSfx.enabled = true;
    AppHaptics.resetForTest();
  });

  ThaiPlaybackService buildPlayback() => ThaiPlaybackService(
    speechService: SpeechService(),
    catalog: ThaiAudioCatalog.empty(),
  );

  group('AppHaptics unit tests', () {
    test('emits each kind when enabled and suppresses when disabled', () {
      AppHaptics.selection();
      AppHaptics.light();
      AppHaptics.success();
      AppHaptics.celebrate();
      AppHaptics.error();

      expect(fired, [
        AppHapticKind.selection,
        AppHapticKind.light,
        AppHapticKind.success,
        AppHapticKind.celebrate,
        AppHapticKind.error,
      ]);

      fired.clear();
      AppHaptics.enabled = false;
      AppHaptics.selection();
      AppHaptics.light();
      AppHaptics.success();
      AppHaptics.celebrate();
      AppHaptics.error();

      expect(fired, isEmpty);
    });

    test('throttles consecutive error haptics within errorThrottle', () {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      AppHaptics.clock = () => now;

      AppHaptics.error();
      now = now.add(const Duration(milliseconds: 60));
      AppHaptics.error();
      now = now.add(const Duration(milliseconds: 59));
      AppHaptics.error();
      now = now.add(const Duration(milliseconds: 1));
      AppHaptics.error();

      expect(fired, [AppHapticKind.error, AppHapticKind.error]);
    });
  });

  group('AppState haptics persistence', () {
    test(
      'defaults ON, persists OFF, and reloads synced with AppHaptics',
      () async {
        final state = AppState();
        await state.load();
        expect(state.hapticsEnabled, isTrue);
        expect(AppHaptics.enabled, isTrue);

        await state.setHapticsEnabled(false);
        expect(state.hapticsEnabled, isFalse);
        expect(AppHaptics.enabled, isFalse);

        final reloaded = AppState();
        await reloaded.load();
        expect(reloaded.hapticsEnabled, isFalse);
        expect(AppHaptics.enabled, isFalse);

        await reloaded.setHapticsEnabled(true);
        expect(reloaded.hapticsEnabled, isTrue);
        expect(AppHaptics.enabled, isTrue);
      },
    );
  });

  group('Widget haptic integrations', () {
    testWidgets('SettingsScreen toggle switches haptics OFF and ON', (
      tester,
    ) async {
      final state = AppState();
      await state.load();
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(
            appState: state,
            repository: repo,
            playbackService: buildPlayback(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggle = find.byKey(const ValueKey('settings-haptics-toggle'));
      await tester.scrollUntilVisible(toggle, 200);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(state.hapticsEnabled, isFalse);
      expect(AppHaptics.enabled, isFalse);
      expect(fired, isEmpty);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(state.hapticsEnabled, isTrue);
      expect(AppHaptics.enabled, isTrue);
      expect(fired, [AppHapticKind.selection]);
    });

    testWidgets('Vowel combiner emits selection only when enabled', (
      tester,
    ) async {
      final state = AppState();
      await state.load();
      final vowelIndex = thaiVowels.indexWhere((v) => v.glyph == '-า');
      expect(vowelIndex, greaterThanOrEqualTo(0));

      await tester.pumpWidget(
        MaterialApp(
          home: ThaiLetterPracticeScreen(
            letters: thaiVowels,
            initialIndex: vowelIndex,
            initialMode: LetterPracticeMode.learn,
            appState: state,
            playbackService: buildPlayback(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pill = find.byKey(const ValueKey('combiner-c-ม'));
      await tester.ensureVisible(pill);
      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(fired, [AppHapticKind.selection]);

      fired.clear();
      await state.setHapticsEnabled(false);
      final pillD = find.byKey(const ValueKey('combiner-c-ด'));
      await tester.ensureVisible(pillD);
      await tester.tap(pillD);
      await tester.pumpAndSettle();
      expect(fired, isEmpty);
    });

    testWidgets(
      'ThaiAlphabetQuizScreen emits error on wrong and success on correct',
      (tester) async {
        final state = AppState();
        await state.load();
        await tester.pumpWidget(
          MaterialApp(
            home: ThaiAlphabetQuizScreen(
              appState: state,
              playbackService: buildPlayback(),
              initialScope: AlphabetQuizScope.consonants,
              random: Random(42),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Determine the target name shown in the hero card so we can pick both a
        // wrong choice and the correct choice reliably.
        final targetLetter = thaiConsonants.firstWhere(
          (c) => find.text(c.nameMy).evaluate().isNotEmpty,
        );

        Finder? wrongFinder;
        Finder? correctFinder;
        for (var i = 0; i < 4; i++) {
          final choiceFinder = find.byKey(ValueKey('alpha-quiz-choice-$i'));
          final hasTargetGlyph = find
              .descendant(
                of: choiceFinder,
                matching: find.text(targetLetter.glyph),
              )
              .evaluate()
              .isNotEmpty;
          if (hasTargetGlyph) {
            correctFinder = choiceFinder;
          } else {
            wrongFinder ??= choiceFinder;
          }
        }
        expect(wrongFinder, isNotNull);
        expect(correctFinder, isNotNull);

        await tester.tap(wrongFinder!);
        await tester.pumpAndSettle();
        expect(fired, [AppHapticKind.error]);

        await tester.tap(correctFinder!);
        await tester.pumpAndSettle();
        expect(fired, [AppHapticKind.error, AppHapticKind.success]);
      },
    );

    testWidgets('SpeakerDialog A+ emits selection only when enabled', (
      tester,
    ) async {
      final state = AppState();
      await state.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpeakerDialog(
              phrase: repo.phrases.first,
              appState: state,
              playbackService: buildPlayback(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fontUp = find.byKey(const ValueKey('speaker-font-up'));
      await tester.tap(fontUp);
      await tester.pumpAndSettle();
      expect(fired, [AppHapticKind.selection]);

      fired.clear();
      await state.setHapticsEnabled(false);
      await tester.tap(fontUp);
      await tester.pumpAndSettle();
      expect(fired, isEmpty);
    });
  });
}
