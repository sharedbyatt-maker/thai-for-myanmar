import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/data/thai_alphabet_guide.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LessonSfx.enabled = false;
  });

  tearDown(() => LessonSfx.enabled = true);

  group('Thai alphabet Myanmar-method guide data', () {
    final thaiChar = RegExp(r'[\u0E00-\u0E7F]');

    test(
      'covers all 44 consonants, 42 active sound groups, and reading strips',
      () {
        for (final c in thaiConsonants) {
          final guide = consonantGuideFor(c);
          expect(guide.initialMy, isNotEmpty, reason: c.glyph);
          expect(guide.finalMy, isNotEmpty, reason: c.glyph);
          expect(guide.tipMy, isNotEmpty, reason: c.glyph);
          expect(guide.readingBaseMy, isNotEmpty, reason: c.glyph);
          expect(guide.samples, isNotEmpty, reason: c.glyph);
          if (!c.obsolete) {
            final strip = consonantReadingStrip(c);
            expect(strip.length, 9, reason: c.glyph);
          }
        }

        final kaStrip = consonantReadingStrip(thaiConsonants.first);
        expect(kaStrip.first, (thai: 'กะ', readingMy: 'က'));
        expect(kaStrip[1], (thai: 'กา', readingMy: 'ကာ'));
        expect(kaStrip[2], (thai: 'กิ', readingMy: 'ကိ'));
        expect(kaStrip[3], (thai: 'กี', readingMy: 'ကီ'));
        expect(kaStrip[4], (thai: 'กุ', readingMy: 'ကု'));
        expect(kaStrip[5], (thai: 'กู', readingMy: 'ကူ'));

        final groupedGlyphs = [
          for (final g in consonantSoundGroups) ...g.glyphs,
        ];
        final activeGlyphs = thaiConsonants
            .where((c) => !c.obsolete)
            .map((c) => c.glyph)
            .toSet();
        expect(groupedGlyphs.toSet(), activeGlyphs);
        expect(groupedGlyphs.length, activeGlyphs.length);
      },
    );

    test('covers all 32 vowels with pure Burmese sound labels and combiner', () {
      for (final v in thaiVowels) {
        final guide = vowelGuideFor(v);
        expect(
          thaiChar.hasMatch(v.soundMy),
          isFalse,
          reason: 'Thai char left inside soundMy for ${v.glyph}: ${v.soundMy}',
        );
        expect(
          thaiChar.hasMatch(guide.soundLabelMy),
          isFalse,
          reason:
              'Thai char left inside soundLabelMy for ${v.glyph}: ${guide.soundLabelMy}',
        );
        expect(guide.carrierDisplay, isNotEmpty);
        expect(guide.dottedPattern, isNotEmpty);
        expect(guide.mouthTipMy, isNotEmpty);
      }

      final pairRows = buildVowelPairRows();
      final pairedGlyphs = <String>{
        for (final row in pairRows) row.shortVowel.glyph,
        for (final row in pairRows) row.longVowel.glyph,
      };
      final specialGlyphs = specialThaiVowels.map((v) => v.glyph).toSet();
      expect(pairedGlyphs.union(specialGlyphs).length, thaiVowels.length);

      final eShort = letterByGlyph('เ-ะ', isVowel: true);
      final ge = combineConsonantWithVowel('ก', 'က', eShort);
      expect(ge.combined, 'เกะ');
      expect(ge.readingMy, 'ကေ့');
      final me = combineConsonantWithVowel('ม', 'မ', eShort);
      expect(me.combined, 'เมะ');
      expect(me.readingMy, 'မေ့');

      final aa = letterByGlyph('-า', isVowel: true);
      final ma = combineConsonantWithVowel('ม', 'မ', aa);
      expect(ma.combined, 'มา');
      expect(ma.readingMy, 'မာ');

      final ii = letterByGlyph('-ี', isVowel: true);
      final di = combineConsonantWithVowel('ด', 'ဒ', ii);
      expect(di.combined, 'ดี');
      expect(di.readingMy, 'ဒီ');
    });

    test('micro-lessons cover all active consonants and vowels cleanly', () {
      final cGlyphs = [for (final l in consonantMicroLessons) ...l.glyphs];
      final activeC = thaiConsonants
          .where((c) => !c.obsolete)
          .map((c) => c.glyph)
          .toSet();
      expect(cGlyphs.toSet(), activeC);

      final vGlyphs = [for (final l in vowelMicroLessons) ...l.glyphs];
      final activeV = thaiVowels
          .where((v) => !v.obsolete)
          .map((v) => v.glyph)
          .toSet();
      expect(vGlyphs.toSet(), activeV);
    });
  });

  group('Myanmar-method Alphabet UI & Guided Micro-Lessons', () {
    testWidgets(
      'vowels tab shows paired อะ/อา rows and stays clean at 320x560 2x scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 560);
        tester.view.devicePixelRatio = 1;
        tester.view.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(
          tester.view.platformDispatcher.clearTextScaleFactorTestValue,
        );

        final state = AppState();
        await state.load();
        final playback = ThaiPlaybackService(
          speechService: SpeechService(voiceLookupWindow: Duration.zero),
          catalog: ThaiAudioCatalog.empty(),
        );
        addTearDown(playback.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: ThaiAlphabetScreen(
              appState: state,
              playbackService: playback,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('alphabet-seg-vowels')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('alphabet-guided-banner')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('อะ'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('อะ'), findsOneWidget);
        expect(find.text('อา'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'consonant sound-group view, blending guide, and interactive vowel combiner work',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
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
            home: ThaiAlphabetScreen(
              appState: state,
              playbackService: playback,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch consonants to sound-group view.
        await tester.tap(find.byKey(const ValueKey('consonant-view-sound')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sound-group-card-ข')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('sound-group-card-ค')),
          findsOneWidget,
        );

        // Open blending guide bottom sheet.
        await tester.tap(find.byKey(const ValueKey('alphabet-blending-guide')));
        await tester.pumpAndSettle();
        expect(
          find.text('ထိုင်းစာ ပေါင်းဖတ်နည်း (မြန်မာဖတ်စာ ပုံစံ)'),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();

        // Switch to vowels and open เ-ะ combiner.
        await tester.tap(find.byKey(const ValueKey('alphabet-seg-vowels')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('alphabet-card-เ-ะ')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const ValueKey('alphabet-card-เ-ะ')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('combiner-result')), findsOneWidget);
        expect(find.text('ကေ့'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('combiner-c-ม')));
        await tester.pumpAndSettle();
        expect(find.text('မေ့'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'guided micro-lesson completes stage 1 vowels and marks them practiced',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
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
            home: ThaiAlphabetScreen(
              appState: state,
              playbackService: playback,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('alphabet-seg-vowels')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('alphabet-start-guided')));
        await tester.pumpAndSettle();

        // Stage 1 has 6 vowels = 6 teach steps + 6 quiz steps = 12 steps.
        final stage = vowelMicroLessons.first;
        for (final glyph in stage.glyphs) {
          final cont = find.byKey(const ValueKey('micro-lesson-continue'));
          await tester.ensureVisible(cont);
          await tester.pumpAndSettle();
          await tester.tap(cont);
          await tester.pumpAndSettle();

          final v = letterByGlyph(glyph, isVowel: true);
          final guide = vowelGuideFor(v);
          final matchSound = find.text(
            '${guide.soundLabelMy} (${v.letterClass.shortLabelMy})',
          );
          final matchGlyph = find.text(guide.carrierDisplay);
          // Tap whichever choice matches the current quiz format.
          var tapped = false;
          for (var i = 0; i < 4; i++) {
            final choice = find.byKey(ValueKey('micro-quiz-choice-$i'));
            final hasSound = find.descendant(of: choice, matching: matchSound);
            final hasGlyph = find.descendant(of: choice, matching: matchGlyph);
            if (hasSound.evaluate().isNotEmpty ||
                hasGlyph.evaluate().isNotEmpty) {
              await tester.ensureVisible(choice);
              await tester.pumpAndSettle();
              await tester.tap(choice);
              await tester.pumpAndSettle();
              if (find
                  .byKey(const ValueKey('micro-quiz-next'))
                  .evaluate()
                  .isNotEmpty) {
                tapped = true;
                break;
              }
            }
          }
          expect(tapped, isTrue, reason: 'Could not solve quiz for $glyph');
          final nextBtn = find.byKey(const ValueKey('micro-quiz-next'));
          await tester.ensureVisible(nextBtn);
          await tester.pumpAndSettle();
          await tester.tap(nextBtn);
          await tester.pumpAndSettle();
        }

        expect(find.text('${stage.titleMy} ပြီးပါပြီ!'), findsOneWidget);
        for (final glyph in stage.glyphs) {
          expect(state.isLetterPracticed(glyph), isTrue, reason: glyph);
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}
