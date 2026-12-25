import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/app.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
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
      expect(thaiNumerals.length, 10);
      expect(allThaiLetters.length, 54);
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

    expect(find.text('ရေးကျင့်ပြီး 0 / 54'), findsOneWidget);
    expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);

    // Filter to Mid consonants (9).
    await tester.tap(find.text('အလယ် (9)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
    expect(find.byKey(const ValueKey('alphabet-card-ข')), findsNothing);

    // Reset filter to All (44).
    await tester.tap(find.text('အားလုံး (44)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('alphabet-card-ข')), findsOneWidget);

    // Open practice screen for ก.
    await tester.tap(find.byKey(const ValueKey('alphabet-card-ก')));
    await tester.pumpAndSettle();
    expect(find.text('กอ ไก่'), findsOneWidget);

    // Draw a stroke on the canvas, undo, draw again, clear, toggle guide.
    final canvas = find.byKey(const ValueKey('thai-writing-canvas'));
    await tester.ensureVisible(canvas);
    await tester.pumpAndSettle();
    await tester.drag(canvas, const Offset(40, 40));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('alphabet-undo')));
    await tester.pump();
    await tester.drag(canvas, const Offset(40, -30));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('alphabet-clear')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('alphabet-guide-toggle')));
    await tester.pump();

    // Mark ก as practiced and confirm persistence after reload.
    final mark = find.byKey(const ValueKey('alphabet-mark-practiced'));
    await tester.ensureVisible(mark);
    await tester.pumpAndSettle();
    await tester.tap(mark);
    await tester.pumpAndSettle();
    expect(state.isLetterPracticed('ก'), isTrue);
    expect(find.text('ရေးကျင့်ပြီး'), findsOneWidget);

    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.isLetterPracticed('ก'), isTrue);

    // Step to next letter ข.
    await tester.tap(find.byKey(const ValueKey('alphabet-next')));
    await tester.pumpAndSettle();
    expect(find.text('ขอ ไข่'), findsOneWidget);

    // Return to grid and switch to Numerals tab.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('ရေးကျင့်ပြီး 1 / 54'), findsOneWidget);
    await tester.tap(find.text('ဂဏန်း ၁၀ လုံး (๐–๙)'));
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
      expect(find.text('ရေးကျင့်ပြီး 0 / 54'), findsOneWidget);
      expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('learn-subtab-lessons')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Wide web/desktop: 7 sidebar items, no redundant Learn sub-tabs.
      for (final size in [const Size(1280, 800), const Size(1000, 600)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(
          tester
              .widget<NavigationRail>(find.byType(NavigationRail))
              .destinations,
          hasLength(7),
        );
        expect(
          find.byKey(const ValueKey('learn-subtab-alphabet')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);

        await tester.tap(find.byIcon(Icons.draw_outlined));
        await tester.pumpAndSettle();
        expect(find.text('ရေးကျင့်ပြီး 0 / 54'), findsOneWidget);
        expect(find.byKey(const ValueKey('alphabet-card-ก')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.menu_book_outlined));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('course-main-path')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
