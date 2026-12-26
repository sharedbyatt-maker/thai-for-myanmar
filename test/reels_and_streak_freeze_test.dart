import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/learning/learning_progress.dart';
import 'package:thai_for_myanmar/screens/everyday_screen.dart';
import 'package:thai_for_myanmar/screens/main_shell.dart';
import 'package:thai_for_myanmar/screens/quests_screen.dart';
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

  test('Streak freeze bridges a missed day without inventing practice', () {
    final p = LearningProgress();
    final mon = DateTime(2026, 10, 5);
    final tue = DateTime(2026, 10, 6);
    final thu = DateTime(2026, 10, 8);

    p.record('p1', LearningMode.meaning, 3, mon);
    p.record('p1', LearningMode.meaning, 3, tue);
    expect(p.streak(tue), 2);
    expect(p.streak(thu), 0);

    // Grant 1 shield and check Thursday after missing Wednesday.
    p.streakFreezes = 1;
    expect(p.applyStreakFreezeIfNeeded(thu), isTrue);
    expect(p.streakFreezes, 0);
    // Streak stays 2 (not 3 — zero fake practice day!).
    expect(p.streak(thu), 2);
    expect(p.isDayFrozen(DateTime(2026, 10, 7)), isTrue);
    expect(p.practiceOn(DateTime(2026, 10, 7)), 0);

    // Practice Thursday -> streak grows honestly to 3.
    p.record('p1', LearningMode.meaning, 3, thu);
    expect(p.streak(thu), 3);

    // Survives JSON round-trip.
    final copy = LearningProgress.fromJson(p.toJson());
    expect(copy.streak(thu), 3);
    expect(copy.frozenDays, p.frozenDays);
  });

  test('AppState grants and caps streak freezes across reload', () async {
    final state = AppState();
    await state.load();
    expect(state.streakFreezes, 0);
    expect(await state.grantStreakFreeze(), isTrue);
    expect(await state.grantStreakFreeze(), isTrue);
    expect(await state.grantStreakFreeze(), isTrue);
    expect(await state.grantStreakFreeze(), isFalse);
    expect(state.streakFreezes, 3);

    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.streakFreezes, 3);
  });

  testWidgets('Phrase Reels opens from Everyday, favorites, and advances', (
    tester,
  ) async {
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
            body: EverydayScreen(
              repository: repo,
              appState: state,
              playbackService: playback,
              onSearch: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final openReels = find.byKey(const ValueKey('everyday-open-reels'));
      await tester.scrollUntilVisible(
        openReels,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(openReels);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('reels-pageview')), findsOneWidget);
      final firstPhrase = repo.phrases.first;
      await tester.tap(find.byKey(ValueKey('reels-fav-${firstPhrase.id}')));
      await tester.pumpAndSettle();
      expect(state.isFavorite(firstPhrase.id), isTrue);

      await tester.tap(find.byKey(const ValueKey('reels-next')));
      await tester.pumpAndSettle();
      expect(find.text('2 / ${repo.phrases.length}'), findsOneWidget);

      await tester.tap(find.text('သိမ်းထားတာ'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Quests screen shows Streak Freeze and 3-pillar mission card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = AppState();
    await state.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestsScreen(
            repository: repo,
            appState: state,
            showAds: false,
            clock: () => DateTime(2026, 10, 10),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final freezeCard = find.byKey(const ValueKey('streak-freeze-card'));
    await tester.scrollUntilVisible(
      freezeCard,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('ရက်ဆက် ကာကွယ်ဒိုင်း (0 / 3)'), findsOneWidget);

    await state.grantStreakFreeze();
    await tester.pumpAndSettle();
    expect(find.text('ရက်ဆက် ကာကွယ်ဒိုင်း (1 / 3)'), findsOneWidget);

    final missionCard = find.byKey(const ValueKey('all-around-mission-card'));
    await tester.scrollUntilVisible(
      missionCard,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('စုံလင်တဲ့ လေ့လာမှု မစ်ရှင်'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Reels sub-tab, polite toggle, 320x560 2x scale, and desktop sidebar work cleanly',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(320, 560);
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

      // Mobile 320x560 at 2x text scale: sub-tab opens Reels cleanly without overflow.
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 560),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: EverydayScreen(
                repository: repo,
                appState: state,
                playbackService: playback,
                onSearch: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('everyday-subtab-reels')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reels-pageview')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 1-tap polite style toggle switches between female and male live.
      await tester.tap(find.byKey(const ValueKey('reels-style-male')));
      await tester.pumpAndSettle();
      expect(state.politeStyle, 'male');
      await tester.tap(find.byKey(const ValueKey('reels-style-female')));
      await tester.pumpAndSettle();
      expect(state.politeStyle, 'female');
      expect(tester.takeException(), isNull);

      // Wide Desktop (1280x800): dedicated sidebar Reels menu item (8 items total).
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: MainShell(
            repository: repo,
            appState: state,
            playbackService: playback,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationRail>(find.byType(NavigationRail)).destinations,
        hasLength(8),
      );
      expect(find.byKey(const ValueKey('everyday-subtab-reels')), findsNothing);
      await tester.tap(find.byIcon(Icons.play_circle_outline_rounded));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reels-pageview')), findsOneWidget);
      expect(find.byKey(const ValueKey('everyday-subtab-reels')), findsNothing);
      expect(find.byKey(const ValueKey('reels-prev')), findsOneWidget);
      expect(find.byKey(const ValueKey('reels-next')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
