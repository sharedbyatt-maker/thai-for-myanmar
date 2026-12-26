import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/data/thai_tones.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_quiz_screen.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';
import 'package:thai_for_myanmar/widgets/celebration.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LessonSfx.enabled = false;
  });

  tearDown(() => LessonSfx.enabled = true);

  test('Thai tone guide and minimal pair catalog are valid', () {
    expect(thaiTones.length, 5);
    expect(thaiTones.map((t) => t.id).toSet(), ThaiToneId.values.toSet());
    for (final tone in thaiTones) {
      expect(tone.nameThai, isNotEmpty);
      expect(tone.nameMy, isNotEmpty);
      expect(tone.exampleThai, isNotEmpty);
      expect(tone.pitchPoints.length, greaterThanOrEqualTo(2));
    }

    expect(thaiMinimalPairs.length, 8);
    for (final pair in thaiMinimalPairs) {
      expect(pair.words.length, greaterThanOrEqualTo(2));
      expect(pair.words.map((w) => w.thai).toSet().length, pair.words.length);
      for (final word in pair.words) {
        expect(toneInfoFor(word.toneId).id, word.toneId);
      }
    }
  });

  test(
    'AppState persists Alphabet and Tone quiz best scores and counts',
    () async {
      final state = AppState();
      await state.load();
      expect(state.alphabetQuizBest, 0);
      expect(state.alphabetQuizCount, 0);
      expect(state.toneQuizBest, 0);
      expect(state.toneQuizCount, 0);

      await state.recordAlphabetQuiz(8);
      await state.recordAlphabetQuiz(6);
      await state.recordToneQuiz(7);
      await state.recordToneQuiz(5);

      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.alphabetQuizBest, 8);
      expect(reloaded.alphabetQuizCount, 2);
      expect(reloaded.toneQuizBest, 7);
      expect(reloaded.toneQuizCount, 2);
    },
  );

  testWidgets(
    'Alphabet quiz switches scopes, handles retries, and saves score',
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
            home: ThaiAlphabetScreen(
              appState: state,
              playbackService: playback,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('alphabet-open-quiz')));
        await tester.pumpAndSettle();
        expect(find.text('မေးခွန်း 1 / 10'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('alpha-quiz-scope-vowels')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('alpha-quiz-scope-consonants')),
        );
        await tester.pumpAndSettle();

        // Complete all 10 questions by tapping each choice until correct.
        for (var q = 0; q < 10; q++) {
          for (var i = 0; i < 4; i++) {
            final choice = find.byKey(ValueKey('alpha-quiz-choice-$i'));
            await tester.ensureVisible(choice);
            await tester.pumpAndSettle();
            await tester.tap(choice);
            await tester.pumpAndSettle();
            if (find
                .byKey(const ValueKey('alpha-quiz-next'))
                .evaluate()
                .isNotEmpty) {
              break;
            }
          }
          final next = find.byKey(const ValueKey('alpha-quiz-next'));
          await tester.ensureVisible(next);
          await tester.pumpAndSettle();
          await tester.tap(next);
          await tester.pumpAndSettle();
        }

        expect(find.byKey(const ValueKey('alpha-quiz-replay')), findsOneWidget);
        expect(state.alphabetQuizCount, 1);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('Thai 5-Tone Lab shows guide, minimal pairs, and saves quiz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 760);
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
        home: ThaiAlphabetScreen(appState: state, playbackService: playback),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('alphabet-seg-tones')));
    await tester.pumpAndSettle();
    expect(find.text('အသံ ၅ မျိုး ပုံစံ'), findsOneWidget);
    expect(find.textContaining('สามัญ'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('มา · ม้า · หมา'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('มา · ม้า · หมา'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Scroll back up to the quiz action button and open the ear-training quiz directly.
    final quizBtn = find.byKey(const ValueKey('alphabet-open-quiz'));
    await tester.scrollUntilVisible(
      quizBtn,
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(quizBtn);
    await tester.pumpAndSettle();
    expect(find.text('မေးခွန်း 1 / 8'), findsOneWidget);

    for (var q = 0; q < 8; q++) {
      for (var i = 0; i < 4; i++) {
        final choice = find.byKey(ValueKey('tone-quiz-choice-$i'));
        if (choice.evaluate().isEmpty) continue;
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        await tester.tap(choice);
        await tester.pumpAndSettle();
        if (find
            .byKey(const ValueKey('tone-quiz-next'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      final next = find.byKey(const ValueKey('tone-quiz-next'));
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
    }

    expect(find.byKey(const ValueKey('tone-quiz-replay')), findsOneWidget);
    expect(state.toneQuizCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Alphabet quiz renders streak badge and celebration without overflow at '
    '320px',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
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
          home: ThaiAlphabetQuizScreen(
            appState: state,
            playbackService: playback,
            random: Random(7),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var q = 0; q < 10; q++) {
        final target = thaiConsonants.firstWhere(
          (l) =>
              find.text(l.nameMy).evaluate().isNotEmpty &&
              find.text('အသံ: ${l.soundMy}').evaluate().isNotEmpty,
        );
        final choice = find.descendant(
          of: find.byType(InkWell),
          matching: find.text(target.glyph),
        );
        await tester.ensureVisible(choice.first);
        await tester.pumpAndSettle();
        await tester.tap(choice.first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        if (q == 9) {
          expect(find.text('🔥 10'), findsOneWidget);
        }

        final next = find.byKey(const ValueKey('alpha-quiz-next'));
        await tester.ensureVisible(next);
        await tester.pumpAndSettle();
        await tester.tap(next);
        await tester.pumpAndSettle();
      }

      expect(find.byType(Celebration), findsOneWidget);
      expect(find.byKey(const ValueKey('alpha-quiz-replay')), findsOneWidget);
      expect(state.alphabetQuizBest, 10);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Alphabet quiz fills viewport cleanly without top/bottom voids or overflow',
    (tester) async {
      final state = AppState();
      await state.load();
      final playback = ThaiPlaybackService(
        speechService: SpeechService(voiceLookupWindow: Duration.zero),
        catalog: ThaiAudioCatalog.empty(),
      );
      addTearDown(playback.dispose);

      for (final size in [
        const Size(360, 740),
        const Size(412, 915),
        const Size(1280, 800),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey('quiz_vp_$size'),
            home: ThaiAlphabetQuizScreen(
              appState: state,
              playbackService: playback,
              random: Random(3),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scopeTop = tester
            .getTopLeft(
              find.byKey(const ValueKey('alpha-quiz-scope-consonants')),
            )
            .dy;
        expect(scopeTop, lessThan(110), reason: 'top void at $size');

        for (var i = 0; i < 4; i++) {
          final choice = find.byKey(ValueKey('alpha-quiz-choice-$i'));
          expect(choice, findsOneWidget);
          expect(
            tester.getBottomRight(choice).dy,
            lessThanOrEqualTo(size.height),
          );
        }

        final footer = find.text('မှန်ကန်တဲ့ ထိုင်းအက္ခရာကို ရွေးပါ');
        expect(footer, findsOneWidget);
        final footerBottom = tester.getBottomRight(footer).dy;
        expect(footerBottom, lessThanOrEqualTo(size.height));
        expect(
          size.height - footerBottom,
          lessThan(48),
          reason: 'bottom void at $size',
        );
        expect(tester.takeException(), isNull);
      }

      // Tiny phone + 2x text falls back to scrolling safely.
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      tester.view.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('quiz_tiny_2x'),
          home: ThaiAlphabetQuizScreen(
            appState: state,
            playbackService: playback,
            random: Random(3),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
