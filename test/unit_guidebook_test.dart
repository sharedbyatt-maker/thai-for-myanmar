import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/learning/course_catalog.dart';
import 'package:thai_for_myanmar/screens/learn_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';
import 'package:thai_for_myanmar/widgets/course_learning_path.dart';
import 'package:thai_for_myanmar/widgets/thai_playback_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PhraseRepository repo;
  late CourseCatalog course;
  late ThaiAudioCatalog audio;

  setUpAll(() async {
    repo = await PhraseRepository.load(rootBundle);
    course = repo.course!;
    audio = await ThaiAudioCatalog.load(rootBundle);
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<AppState> mountUnit(
    WidgetTester tester, {
    required String unitId,
    required String style,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = AppState();
    await state.load();
    await state.setPoliteStyle(style);
    final playback = ThaiPlaybackService(
      speechService: SpeechService(voiceLookupWindow: Duration.zero),
      catalog: audio,
    );
    addTearDown(playback.dispose);
    final unit = course.units.firstWhere((u) => u.id == unitId);
    await tester.pumpWidget(
      MaterialApp(
        home: CourseUnitScreen(
          course: course,
          unit: unit,
          appState: state,
          playbackService: playback,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  for (final style in ['female', 'male']) {
    testWidgets('guidebook sheet lists all model lines in $style style', (
      tester,
    ) async {
      final unit = course.units.firstWhere((u) => u.id == 'u06');
      await mountUnit(tester, unitId: 'u06', style: style);

      // Circular path nodes remain intact and ExpansionTile starts collapsed.
      expect(find.byType(CoursePathNode), findsWidgets);
      expect(find.byKey(const ValueKey('course-lesson-u06-1')), findsOneWidget);
      expect(find.text(unit.tips), findsNothing);

      final button = find.byKey(const ValueKey('unit-guidebook-button'));
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text(unit.tips), findsOneWidget);
      expect(
        find.text('အဓိက ဝါကျများ (${unit.models.length} ကြောင်း)'),
        findsOneWidget,
      );
      for (final id in unit.models) {
        final line = course.lines[id]!;
        expect(find.text(line.thai(style)), findsOneWidget);
        expect(find.text(line.myFor(style)), findsOneWidget);
        final roman = line.romanized(style);
        if (roman.isNotEmpty) {
          expect(find.text(roman), findsOneWidget);
        }
      }
      expect(
        find.byType(ThaiPlaybackButton),
        findsNWidgets(unit.models.length),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('inline guide expands cleanly on narrow 320px screen', (
    tester,
  ) async {
    final unit = course.units.firstWhere((u) => u.id == 'u21');
    await mountUnit(
      tester,
      unitId: 'u21',
      style: 'female',
      size: const Size(320, 720),
    );

    await tester.tap(find.text('ဒီ unit အတွက် လမ်းညွှန်'));
    await tester.pumpAndSettle();

    expect(find.text(unit.tips), findsOneWidget);
    final first = course.lines[unit.models.first]!;
    expect(find.text(first.thai('female')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
