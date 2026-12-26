import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/app.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/data/thai_letter_strokes.dart';
import 'package:thai_for_myanmar/learning/thai_tracing_engine.dart';
import 'package:thai_for_myanmar/screens/thai_alphabet_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PhraseRepository repo;

  setUpAll(() async {
    repo = await PhraseRepository.load(rootBundle);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LessonSfx.enabled = false;
  });

  tearDown(() => LessonSfx.enabled = true);

  test(
    'Thai alphabet catalog has exact counts, classes, and unique glyphs',
    () {
      expect(thaiConsonants.length, 44);
      expect(thaiVowels.length, 32);
      expect(thaiNumerals.length, 10);
      expect(allThaiLetters.length, 86);
      expect(
        thaiVowels
            .where((l) => l.letterClass == ThaiLetterClass.vowelShort)
            .length,
        14,
      );
      expect(
        thaiVowels
            .where((l) => l.letterClass == ThaiLetterClass.vowelLong)
            .length,
        14,
      );
      expect(
        thaiVowels
            .where((l) => l.letterClass == ThaiLetterClass.vowelSpecial)
            .length,
        4,
      );
      expect(
        allThaiLetters.map((l) => l.glyph).toSet().length,
        allThaiLetters.length,
      );
      expect(
        thaiConsonants
            .where((l) => l.letterClass == ThaiLetterClass.mid)
            .length,
        9,
      );
      expect(
        thaiConsonants
            .where((l) => l.letterClass == ThaiLetterClass.high)
            .length,
        11,
      );
      expect(
        thaiConsonants
            .where((l) => l.letterClass == ThaiLetterClass.low)
            .length,
        24,
      );
      for (final letter in allThaiLetters) {
        expect(letter.nameThai, isNotEmpty);
        expect(letter.nameMy, isNotEmpty);
        expect(letter.roman, isNotEmpty);
        expect(letter.soundMy, isNotEmpty);
      }
      expect(
        thaiConsonants.where((l) => l.obsolete).map((l) => l.glyph).toSet(),
        {'ฃ', 'ฅ'},
      );
    },
  );

  test(
    'All 86 Thai glyphs have valid stroke paths and tracing engine checks',
    () {
      for (final letter in allThaiLetters) {
        final paths = strokesForThaiLetter(letter.glyph);
        expect(
          paths,
          isNotEmpty,
          reason: 'missing strokes for ${letter.glyph}',
        );
        final engine = ThaiTracingEngine(paths);
        expect(engine.strokes, isNotEmpty, reason: 'empty ${letter.glyph}');
        for (final stroke in engine.strokes) {
          expect(stroke.length, greaterThan(4), reason: letter.glyph);
          for (final pt in stroke) {
            expect(pt.dx, inInclusiveRange(-10, 410), reason: letter.glyph);
            expect(pt.dy, inInclusiveRange(-10, 370), reason: letter.glyph);
          }
        }
      }

      // Off-track start sets correction and increments misses.
      final engine = ThaiTracingEngine(strokesForThaiLetter('ก'));
      expect(engine.progressPercent, 0);
      expect(engine.start(const Offset(10, 10)), isFalse);
      expect(engine.correction, TracingCorrection.start);
      expect(engine.misses, 1);

      // Tracing along exact sampled points completes with 100%.
      engine.clear();
      for (final stroke in engine.strokes) {
        expect(engine.start(stroke.first), isTrue);
        for (var i = 1; i < stroke.length; i += 2) {
          if (engine.done) break;
          engine.move(stroke[i]);
        }
        if (!engine.done) {
          engine.move(stroke.last);
        }
      }
      expect(engine.done, isTrue);
      expect(engine.progressPercent, 100);
      expect(engine.stars, 3);

      // Shape check passes identical model and rejects mismatched line.
      final model = engine.strokes;
      expect(checkShape(model, model).passed, isTrue);
      expect(checkShape(model, model).score, greaterThanOrEqualTo(90));
      expect(
        checkShape(model, [
          [const Offset(20, 20), const Offset(200, 20)],
        ]).passed,
        isFalse,
      );
    },
  );

  testWidgets('alphabet screen filters, traces, persists, and steps letters', (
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

    expect(find.text('ရေးကျင့်ပြီး 0 / 86'), findsOneWidget);
    expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);

    // All 4 consonant filter chips stay on a single horizontal row.
    final allTop = tester
        .getTopLeft(find.byKey(const ValueKey('filter-consonant-all')))
        .dy;
    for (final name in ['mid', 'high', 'low']) {
      expect(
        tester.getTopLeft(find.byKey(ValueKey('filter-consonant-$name'))).dy,
        allTop,
      );
    }

    // Filter to Mid consonants (9).
    await tester.tap(find.byKey(const ValueKey('filter-consonant-mid')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
    expect(find.byKey(const ValueKey('alphabet-card-ข')), findsNothing);

    // Reset filter to All (44).
    await tester.tap(find.byKey(const ValueKey('filter-consonant-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-ข')), findsOneWidget);

    // Open practice screen for ก — starts in Learn mode, then switches to Write.
    await tester.tap(find.byKey(const ValueKey('alphabet-card-ก')));
    await tester.pumpAndSettle();
    expect(find.textContaining('กอ ไก่'), findsWidgets);
    expect(find.text('ရှေ့သံ'), findsOneWidget);
    expect(find.text('အသတ်'), findsOneWidget);
    final goWrite = find.byKey(const ValueKey('letter-go-write'));
    await tester.ensureVisible(goWrite);
    await tester.pumpAndSettle();
    await tester.tap(goWrite);
    await tester.pumpAndSettle();
    expect(find.text('กอ ไก่'), findsOneWidget);
    expect(find.text('မျဉ်းကြောင်း 1 / 1'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.byKey(const ValueKey('alphabet-demo')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('alphabet-skill-beginner')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('alphabet-skill-intermediate')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('alphabet-skill-advanced')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('alphabet-skill-master')), findsOneWidget);

    // Start and stop the animated demo safely.
    final demoBtn = find.byKey(const ValueKey('alphabet-demo'));
    await tester.ensureVisible(demoBtn);
    await tester.pumpAndSettle();
    await tester.tap(demoBtn);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(demoBtn);
    await tester.pumpAndSettle();

    // Switch through intermediate, advanced, and master modes.
    await tester.tap(find.byKey(const ValueKey('alphabet-skill-intermediate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('alphabet-skill-advanced')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('alphabet-skill-master')));
    await tester.pumpAndSettle();

    // Draw freehand on the master canvas, check shape, undo, and clear.
    final canvas = find.byKey(const ValueKey('thai-writing-canvas'));
    await tester.ensureVisible(canvas);
    await tester.pumpAndSettle();
    await tester.drag(canvas, const Offset(60, 60));
    await tester.pump();
    final checkBtn = find.byKey(const ValueKey('alphabet-check'));
    await tester.ensureVisible(checkBtn);
    await tester.pumpAndSettle();
    await tester.tap(checkBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('alphabet-undo')));
    await tester.pump();
    await tester.drag(canvas, const Offset(40, -30));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('alphabet-clear')));
    await tester.pump();

    // Switch back to beginner and mark ก as practiced (3 stars persisted).
    final beginner = find.byKey(const ValueKey('alphabet-skill-beginner'));
    await tester.ensureVisible(beginner);
    await tester.pumpAndSettle();
    await tester.tap(beginner);
    await tester.pumpAndSettle();
    final mark = find.byKey(const ValueKey('alphabet-mark-practiced'));
    await tester.ensureVisible(mark);
    await tester.pumpAndSettle();
    await tester.tap(mark);
    await tester.pumpAndSettle();
    expect(state.isLetterPracticed('ก'), isTrue);
    expect(state.letterStars('ก'), 3);
    expect(find.text('ရေးကျင့်ပြီး'), findsOneWidget);

    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.isLetterPracticed('ก'), isTrue);
    expect(reloaded.letterStars('ก'), 3);

    // Step to next letter ข.
    await tester.tap(find.byKey(const ValueKey('alphabet-next')));
    await tester.pumpAndSettle();
    expect(find.text('ขอ ไข่'), findsOneWidget);

    // Return to grid, check Vowels tab filter & detail, then Numerals tab.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('ရေးကျင့်ပြီး 1 / 86'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('alphabet-seg-vowels')));
    await tester.pumpAndSettle();
    final specialFilter = find.byKey(const ValueKey('filter-vowel-special'));
    await tester.ensureVisible(specialFilter);
    await tester.pumpAndSettle();
    await tester.tap(specialFilter);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-ไ-')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('alphabet-card-ไ-')));
    await tester.pumpAndSettle();
    expect(find.text('နေရာ: ဗျည်းရှေ့'), findsOneWidget);
    expect(find.textContaining('ဥပမာ: ไป'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('alphabet-seg-numerals')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-๐')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Alphabet uses mobile Learn sub-tabs and desktop sidebar navigation',
    (tester) async {
      final state = AppState();
      await state.load();
      final playback = ThaiPlaybackService(
        speechService: SpeechService(voiceLookupWindow: Duration.zero),
        catalog: ThaiAudioCatalog.empty(),
      );
      addTearDown(playback.dispose);

      // Mobile: 6 bottom tabs + Learn sub-tabs.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ThaiForMyanmarApp(
          repository: repo,
          appState: state,
          playbackService: playback,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('home-alphabet')), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
        hasLength(6),
      );
      expect(
        find.byKey(const ValueKey('learn-subtab-lessons')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('learn-subtab-alphabet')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('learn-subtab-alphabet')));
      await tester.pumpAndSettle();
      expect(find.text('ရေးကျင့်ပြီး 0 / 86'), findsOneWidget);
      expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('learn-subtab-lessons')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Wide web/desktop: 8 sidebar items, no redundant Learn sub-tabs.
      for (final size in [const Size(1280, 800), const Size(1000, 600)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .destinations,
          hasLength(8),
        );
        expect(
          find.byKey(const ValueKey('learn-subtab-alphabet')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);

        await tester.tap(find.byIcon(Icons.draw_outlined));
        await tester.pumpAndSettle();
        expect(find.text('ရေးကျင့်ပြီး 0 / 86'), findsOneWidget);
        expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.menu_book_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'practice screen fits on one viewport without scrolling on mobile and '
    'desktop',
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
        const Size(1280, 700),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: ThaiLetterPracticeScreen(
              letters: thaiConsonants,
              initialIndex: 0,
              initialMode: LetterPracticeMode.write,
              appState: state,
              playbackService: playback,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final required = [
          find.text('กอ ไก่'),
          find.byKey(const ValueKey('alphabet-demo')),
          find.byKey(const ValueKey('alphabet-skill-beginner')),
          find.byKey(const ValueKey('alphabet-skill-intermediate')),
          find.byKey(const ValueKey('alphabet-skill-advanced')),
          find.byKey(const ValueKey('alphabet-skill-master')),
          find.byKey(const ValueKey('thai-writing-canvas')),
          find.text('0%'),
          find.byKey(const ValueKey('alphabet-undo')),
          find.byKey(const ValueKey('alphabet-clear')),
          find.byKey(const ValueKey('alphabet-mark-practiced')),
          find.byKey(const ValueKey('alphabet-prev')),
          find.byKey(const ValueKey('alphabet-next')),
        ];
        for (final finder in required) {
          expect(finder, findsOneWidget);
          expect(
            tester.getBottomRight(finder).dy,
            lessThanOrEqualTo(size.height),
            reason: '$finder clipped vertically at $size',
          );
        }

        // All 4 skill pills stay on 1 single horizontal row.
        final skillTop = tester
            .getTopLeft(find.byKey(const ValueKey('alphabet-skill-beginner')))
            .dy;
        for (final name in ['intermediate', 'advanced', 'master']) {
          expect(
            tester.getTopLeft(find.byKey(ValueKey('alphabet-skill-$name'))).dy,
            skillTop,
          );
        }

        if (size.width >= 1000) {
          expect(
            tester
                .getTopLeft(find.byKey(const ValueKey('thai-writing-canvas')))
                .dx,
            greaterThan(tester.getTopLeft(find.text('กอ ไก่')).dx),
          );
        } else {
          // Top info card anchored closely below AppBar + Learn/Write switch (no top void).
          expect(tester.getTopLeft(find.text('กอ ไก่')).dy, lessThan(175));
          // Action buttons sit right above the bottom nav bar (no bottom void).
          final gapAboveNav =
              tester
                  .getTopLeft(find.byKey(const ValueKey('alphabet-prev')))
                  .dy -
              tester
                  .getBottomRight(find.byKey(const ValueKey('alphabet-undo')))
                  .dy;
          expect(gapAboveNav, lessThan(40));
          if (size.height >= 900) {
            expect(
              tester
                  .getSize(find.byKey(const ValueKey('thai-writing-canvas')))
                  .height,
              greaterThanOrEqualTo(340),
            );
          }
        }
        expect(tester.takeException(), isNull);
      }

      // Tiny phone + 2x text falls back to scrolling safely without overflow.
      tester.view.physicalSize = const Size(320, 560);
      tester.view.devicePixelRatio = 1;
      tester.view.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: ThaiLetterPracticeScreen(
            letters: thaiConsonants,
            initialIndex: 0,
            initialMode: LetterPracticeMode.write,
            appState: state,
            playbackService: playback,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
