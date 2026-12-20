import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/learning/course_catalog.dart';
import 'package:thai_for_myanmar/learning/course_progress.dart';
import 'package:thai_for_myanmar/learning/learner_rank.dart';
import 'package:thai_for_myanmar/learning/review_card.dart';
import 'package:thai_for_myanmar/widgets/learn_support.dart';
import 'package:thai_for_myanmar/app.dart';
import 'package:thai_for_myanmar/widgets/daily_goal_card.dart';
import 'package:thai_for_myanmar/learning/learning_progress.dart';
import 'package:thai_for_myanmar/screens/learn_screen.dart';
import 'package:thai_for_myanmar/widgets/course_learning_path.dart';
import 'package:thai_for_myanmar/screens/course_lesson_screen.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/theme/app_theme.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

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
  test(
    'Units 1–5 models, words and spoken parts resolve to bundled MP3s in both styles',
    () async {
      final ids = <String>{};
      for (final unit in course.units.take(5)) {
        ids.addAll(unit.models);
        ids.addAll(List<String>.from(unit.data['words'] as List));
        for (final lesson in unit.lessons) {
          for (final step in lesson.steps) {
            if (step['line'] is String) {
              ids.add(step['line'] as String);
            }
            ids.addAll(List<String>.from(step['lines'] as List? ?? []));
          }
        }
      }
      final pending = ids.toList();
      while (pending.isNotEmpty) {
        final line = course.lines[pending.removeLast()]!;
        for (final style in ['male', 'female']) {
          for (final part in line.parts(style)) {
            if (ids.add(part)) {
              pending.add(part);
            }
          }
        }
      }
      for (final id in ids) {
        for (final style in ['male', 'female']) {
          final entry = audio.match(course.lines[id]!.phrase(style), style);
          expect(entry, isNotNull, reason: '$id/$style');
          final bytes = await rootBundle.load('assets/${entry!.assetPath}');
          expect(bytes.lengthInBytes, greaterThan(100), reason: '$id/$style');
        }
      }
    },
  );

  test('unit probes respect day and week boundaries and survive reload', () {
    final progress = CourseProgress();
    final start = DateTime.utc(2026, 10, 1);
    progress.finish(course.units.first.lessons.last.id, start);
    expect(
      course.dueUnitProbe(
        progress,
        start.add(const Duration(hours: 23, minutes: 59)),
      ),
      isNull,
    );
    expect(
      course.dueUnitProbe(
        progress,
        start.add(const Duration(days: 1)),
      )?['probeStage'],
      1,
    );
    expect(
      course.dueUnitProbe(
        progress,
        start.add(const Duration(days: 1)),
      )?['line'],
      course.units.first.models.first,
    );
    progress.probeStages['u01'] = 1;
    final restored = CourseProgress.fromJson(
      jsonDecode(jsonEncode(progress.toJson())),
    );
    expect(
      course.dueUnitProbe(restored, start.add(const Duration(days: 6))),
      isNull,
    );
    expect(
      course.dueUnitProbe(
        restored,
        start.add(const Duration(days: 7)),
      )?['probeStage'],
      2,
    );
    expect(
      course.dueUnitProbe(
        restored,
        start.add(const Duration(days: 7)),
      )?['line'],
      course.units.first.models.last,
    );
    restored.probeStages['u01'] = 2;
    expect(
      course.dueUnitProbe(restored, start.add(const Duration(days: 30))),
      isNull,
    );
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        f,
        140,
        maxScrolls: 40,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await Scrollable.ensureVisible(t.element(f), alignment: .6);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> primary(WidgetTester t) =>
      tap(t, find.byKey(const ValueKey('course-primary')));
  Future<AppState> show(
    WidgetTester t, {
    int lesson = 0,
    int unitIndex = 0,
    String style = 'female',
    ThaiAudioCatalog? catalog,
    _Player? player,
    SpeechService? fallback,
    double textScale = 1,
  }) async {
    final state = AppState();
    await state.load();
    await state.setPoliteStyle(style);
    final service = ThaiPlaybackService(
      speechService: fallback ?? SpeechService(engine: _Silent()),
      catalog: catalog ?? ThaiAudioCatalog.empty(),
      assetPlayer: player ?? _Player(),
    );
    addTearDown(service.dispose);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: CourseLessonScreen(
          course: course,
          unit: course.units[unitIndex],
          lesson: course.units[unitIndex].lessons[lesson],
          appState: state,
          playbackService: service,
        ),
      ),
    );
    await t.pumpAndSettle();
    return state;
  }

  test(
    'all 26 authored units have sequential prerequisites and playable steps',
    () {
      expect(course.units.length, 26);
      expect(course.units.fold(0, (n, u) => n + u.lessons.length), 178);
      final seen = <String>{};
      for (final u in course.units) {
        expect(seen.contains(u.id), false);
        expect(seen.containsAll(u.prerequisites), true);
        seen.add(u.id);
        expect(u.lessons.last.steps.last['kind'], 'reflect');
      }
      final intro = course.lines['c2_u01_03']!;
      expect(intro.thai('male'), 'ผมชื่อเอกครับ');
      expect(audio.match(intro.phrase('male'), 'male'), isNotNull);
      expect(
        audio.match(course.lines['c2_u01_01']!.phrase('female'), 'female'),
        isNotNull,
      );
    },
  );

  testWidgets('Unit 1 Myanmar meaning appears above centered audio controls', (
    t,
  ) async {
    final state = await show(t, catalog: audio);
    final line = course.lines['c2_u01_01']!;
    final normal = find.byKey(const ValueKey('course-audio-c2_u01_01'));
    final slow = find.byKey(const ValueKey('course-audio-slow-c2_u01_01'));
    final thai = find.text(line.thai(state.politeStyle));
    final meaning = find.text(line.myFor(state.politeStyle));

    expect(find.text('ပုံမှန်'), findsOneWidget);
    expect(find.text('ဖြည်းဖြည်း'), findsOneWidget);
    expect(find.textContaining('1.0x'), findsNothing);
    expect(find.textContaining('0.8x'), findsNothing);
    expect(normal, findsOneWidget);
    expect(slow, findsOneWidget);
    expect(t.getTopLeft(normal).dy, greaterThan(t.getTopLeft(thai).dy));
    expect(t.getTopLeft(slow).dy, greaterThan(t.getTopLeft(thai).dy));
    expect(t.getTopLeft(meaning).dy, lessThan(t.getTopLeft(normal).dy));
    expect(t.getTopLeft(meaning).dy, lessThan(t.getTopLeft(slow).dy));
    final romanization = find.text(line.romanized(state.politeStyle));
    expect(romanization, findsOneWidget);
    expect(t.widget<Text>(romanization).style?.fontSize, 14);
    expect(t.takeException(), isNull);
  });

  testWidgets('Unit 1 female polite ending shows ရှင့်', (t) async {
    await show(t, catalog: audio, style: 'female');
    await tap(t, find.text('စကားလုံးခွဲပြီး လေ့လာရန်'));
    expect(find.text('ရှင့် ( ယဉ်ကျေးအဆုံးသတ် )'), findsOneWidget);
    expect(find.text('ခင်ဗျာ ( ယဉ်ကျေးအဆုံးသတ် )'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Unit 1 word breakdown has normal audio only', (t) async {
    await show(t, catalog: audio, style: 'female');
    await tap(t, find.text('စကားလုံးခွဲပြီး လေ့လာရန်'));

    expect(find.byTooltip('ပုံမှန်'), findsNWidgets(2));
    expect(find.byTooltip('ဖြည်းဖြည်း'), findsNothing);
    expect(
      find.byKey(const ValueKey('course-audio-slow-c2_u01_01')),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'expanded pronunciation parts align Thai reading and audio controls',
    (t) async {
      final state = await show(t, catalog: audio, style: 'female');
      final line = course.lines['c2_u01_01']!;
      await tap(t, find.text('စကားလုံးခွဲပြီး လေ့လာရန်'));

      final part = course.lines[line.parts(state.politeStyle).first]!;
      final thai = find.text(part.thai(state.politeStyle));
      final romanization = find.text(part.romanized(state.politeStyle));
      final audioControl = find.byKey(
        ValueKey('course-part-audio-normal-${part.id}'),
      );

      expect(thai, findsOneWidget);
      expect(romanization, findsOneWidget);
      expect(audioControl, findsOneWidget);
      expect(
        (t.getTopLeft(thai).dx - t.getTopLeft(romanization).dx).abs(),
        lessThan(1),
      );
      expect(
        t.getCenter(audioControl).dx,
        greaterThan(t.getCenter(thai).dx),
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Unit 1 male polite ending shows ခင်ဗျာ', (t) async {
    await show(t, catalog: audio, style: 'male');
    await tap(t, find.text('စကားလုံးခွဲပြီး လေ့လာရန်'));
    expect(find.text('ခင်ဗျာ ( ယဉ်ကျေးအဆုံးသတ် )'), findsOneWidget);
    expect(find.text('ရှင့် ( ယဉ်ကျေးအဆုံးသတ် )'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final (unitIndex, lesson, style) in [
    (1, 2, 'female'),
    (5, 3, 'male'),
    (25, 2, 'female'),
  ]) {
    testWidgets('Unit ${unitIndex + 1} uses the shared lesson design', (
      t,
    ) async {
      final player = _Player();
      final unit = course.units[unitIndex];
      final line = course.lines[unit.models.first]!;
      await show(
        t,
        catalog: audio,
        player: player,
        unitIndex: unitIndex,
        lesson: lesson,
        style: style,
      );

      final normal = find.byKey(ValueKey('course-audio-${line.id}'));
      final slow = find.byKey(ValueKey('course-audio-slow-${line.id}'));
      final thai = find.text(line.thai(style));
      final romanization = find.text(line.romanized(style));
      final meaning = find.text(line.myFor(style));
      expect(t.widget<Text>(romanization).style?.fontSize, 14);
      expect(t.getTopLeft(thai).dy, lessThan(t.getTopLeft(romanization).dy));
      expect(t.getTopLeft(romanization).dy, lessThan(t.getTopLeft(meaning).dy));
      expect(t.getTopLeft(meaning).dy, lessThan(t.getTopLeft(normal).dy));
      expect(t.getTopLeft(meaning).dy, lessThan(t.getTopLeft(slow).dy));

      await tap(t, normal);
      await tap(t, slow);
      final fullClip = audio.match(line.phrase(style), style)!.assetPath;
      expect(player.played, [fullClip, fullClip]);
      expect(player.rates, [1.0, 0.8]);

      final parts = line.parts(style);
      final endingLabel = style == 'male' ? 'ခင်ဗျာ' : 'ရှင့်';
      final partAudio = find.byKey(
        ValueKey('course-part-audio-normal-${parts.last}'),
      );
      expect(partAudio, findsNothing);
      await tap(t, find.text('စကားလုံးခွဲပြီး လေ့လာရန်'));
      expect(find.text('$endingLabel ( ယဉ်ကျေးအဆုံးသတ် )'), findsOneWidget);
      expect(find.byTooltip('ပုံမှန်'), findsNWidgets(parts.length));
      expect(find.byTooltip('ဖြည်းဖြည်း'), findsNothing);

      await tap(t, partAudio);
      final ending = course.lines[parts.last]!;
      expect(
        player.played.last,
        audio.match(ending.phrase(style), style)!.assetPath,
      );
      expect(player.rates, [1.0, 0.8, 1.0]);
      expect(t.takeException(), isNull);
    });
  }

  test(
    'course corruption does not destroy legacy history and bounded evidence reloads',
    () {
      final p = LearningProgress();
      p.record('greet_hello', LearningMode.flashcard, 4, DateTime.utc(2026));
      p.finishSession(lessonId: 'legacy');
      final json = p.toJson();
      json['courseV2'] = {'version': 99};
      final restored = LearningProgress.fromJson(
        Map<String, dynamic>.from(json),
      );
      expect(restored.completedLessons, contains('legacy'));
      expect(restored.totalReviews, 1);
      expect(restored.course.completed, isEmpty);
      final c = CourseProgress();
      for (var i = 0; i < 650; i++) {
        c.event({
          'lesson': 'l',
          'line': 'x',
          'kind': 'choice',
          'at': DateTime.utc(2026).toIso8601String(),
          'correct': false,
        });
      }
      c.finish('course-v2.1:u01-l01', DateTime.utc(2026));
      final copy = CourseProgress.fromJson(jsonDecode(jsonEncode(c.toJson())));
      expect(copy.events.length, 600);
      expect(copy.completed.length, 1);
    },
  );

  testWidgets(
    'main path replaces side pilot and locks lessons by prerequisites',
    (t) async {
      t.view.physicalSize = const Size(320, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final state = AppState();
      await state.load();
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: LearnScreen(
                repository: repo,
                appState: state,
                playbackService: service,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('practical-intro-entry')), findsNothing);
      expect(find.byType(CoursePathNode), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('course-main-path')),
          matching: find.byType(ListTile),
        ),
        findsNothing,
      );
      await tap(t, find.byKey(const ValueKey('course-lesson-u01-2')));
      expect(find.text('အခြေခံ lesson ကို အရင်လေ့ကျင့်ပါ။'), findsOneWidget);
      expect(find.byType(CourseLessonScreen), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'winding nodes open a dismissible preview before starting; no preview credit',
    (t) async {
      t.view.physicalSize = const Size(390, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final state = AppState();
      await state.load();
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: LearnScreen(
              repository: repo,
              appState: state,
              playbackService: service,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final first = find.byKey(const ValueKey('course-lesson-u01-1'));
      final second = find.byKey(const ValueKey('course-lesson-u01-2'));
      expect(
        (t.getCenter(first).dx - t.getCenter(second).dx).abs(),
        greaterThan(20),
      );
      expect(find.byType(CoursePathNode), findsWidgets);
      await tap(t, first);
      expect(
        find.byKey(const ValueKey('course-lesson-preview')),
        findsOneWidget,
      );
      expect(find.byType(CourseLessonScreen), findsNothing);
      expect(state.learning.course.completed, isEmpty);
      await tap(t, find.byTooltip('ပိတ်မယ်'));
      expect(find.byKey(const ValueKey('course-lesson-preview')), findsNothing);
      expect(state.learning.course.events, isEmpty);
      t.view.physicalSize = const Size(320, 760);
      t.view.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpAndSettle();
      await tap(t, first);
      expect(t.takeException(), isNull);
      await tap(t, find.byKey(const ValueKey('course-preview-start')));
      expect(find.byType(CourseLessonScreen), findsOneWidget);
      expect(state.learning.course.completed, isEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'course path button scrolls to the top and back to the current lesson',
    (t) async {
      final state = AppState();
      await state.load();
      for (final unit in course.units.take(10)) {
        for (final lesson in unit.lessons) {
          state.learning.course.finish(lesson.id, DateTime.now());
        }
      }
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LearnScreen(
              repository: repo,
              appState: state,
              playbackService: service,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('course-lesson-u11-1')).hitTestable(),
        findsOneWidget,
      );
      await tap(t, find.byTooltip('ယူနစ် ရွေးမယ်'));
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('course-jump-u26')),
        400,
        maxScrolls: 20,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(t, find.byKey(const ValueKey('course-jump-u26')));
      expect(find.byKey(const ValueKey('course-unit-u26')), findsOneWidget);
      await tap(t, find.byKey(const ValueKey('course-continue')));
      expect(find.byKey(const ValueKey('course-unit-u01')), findsOneWidget);
      await tap(t, find.byKey(const ValueKey('course-continue')));
      expect(
        find.byKey(const ValueKey('course-lesson-u11-1')).hitTestable(),
        findsOneWidget,
      );
      expect(find.byType(CourseLessonScreen), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'text completion preserves first wrong evidence without listening or legacy credit',
    (t) async {
      final state = await show(t);
      await primary(t);
      await primary(t);
      expect(
        t
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('course-option-c2_u01_01')),
            )
            .onPressed,
        isNull,
      );
      await tap(t, find.byKey(const ValueKey('course-text-mode')));
      await tap(t, find.byKey(const ValueKey('course-option-c2_u01_02')));
      await primary(t);
      await primary(t);
      await tap(t, find.byKey(const ValueKey('course-option-c2_u01_01')));
      await primary(t);
      await primary(t);
      await tap(t, find.byKey(const ValueKey('course-text-mode')));
      await tap(t, find.byKey(const ValueKey('course-option-c2_u01_02')));
      await primary(t);
      await primary(t);
      expect(find.byKey(const ValueKey('course-done')), findsOneWidget);
      expect(state.learning.course.completed.length, 1);
      expect(LearnerRank(repo, state.learning).xp, 20);
      expect(find.text('+20 XP'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('course-completion-details')),
        findsOneWidget,
      );
      expect(find.text('ယူနစ် 1 / 6 ပြီး'), findsOneWidget);
      expect(find.byKey(const ValueKey('course-unit-complete')), findsNothing);
      expect(state.learning.practiceOn(DateTime.now()), 2);
      expect(state.learning.completedLessons, isEmpty);
      expect(state.learning.totalReviews, 0);
      expect(state.learning.reviewXp, 0);
      expect(state.learning.course.memory, isEmpty);
      expect(state.learning.course.events.first['correct'], false);
      expect(state.learning.course.events.first['firstAttempt'], true);
      expect(state.learning.course.events[1]['firstAttempt'], false);
      await state.saveCourse();
      final restored = AppState();
      await restored.load();
      expect(restored.learning.course.completed.length, 1);
      expect(restored.learning.course.events.length, 3);
    },
  );

  testWidgets(
    'unit checkpoint celebrates only the first complete unit and retains +0 replay',
    (t) async {
      t.view.physicalSize = const Size(320, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final state = AppState();
      await state.load();
      for (final l in course.units.first.lessons.take(
        course.units.first.lessons.length - 1,
      )) {
        state.learning.course.finish(l.id, DateTime.now());
      }
      final last = course.units.first.lessons.last;
      state.learning.course.cursors[last.id] = last.steps.length - 1;
      await state.saveCourse();
      await show(
        t,
        lesson: course.units.first.lessons.length - 1,
        textScale: 2,
      );
      await primary(t);
      expect(
        find.byKey(const ValueKey('course-done')).hitTestable(),
        findsOneWidget,
      );
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('course-unit-complete')),
        160,
      );
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('course-unit-complete')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      final restored = AppState();
      await restored.load();
      restored.learning.course.cursors[last.id] = last.steps.length - 1;
      await restored.saveCourse();
      await show(
        t,
        lesson: course.units.first.lessons.length - 1,
        textScale: 2,
      );
      await primary(t);
      expect(find.byKey(const ValueKey('course-unit-complete')), findsNothing);
      await t.scrollUntilVisible(find.text('+0 XP'), 120);
      expect(find.text('+0 XP'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'course replay shows zero new XP and summary continues through the next preview',
    (t) async {
      for (var pass = 0; pass < 2; pass++) {
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
        final state = await show(t);
        state.learning.dailyGoal = 1;
        await primary(t);
        await primary(t);
        for (final id in ['c2_u01_01', 'c2_u01_02']) {
          await tap(t, find.byKey(const ValueKey('course-text-mode')));
          await tap(t, find.byKey(ValueKey('course-option-$id')));
          await primary(t);
          await primary(t);
        }
        expect(find.text(pass == 0 ? '+20 XP' : '+0 XP'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('course-new-quests')),
          pass == 0 ? findsOneWidget : findsNothing,
        );
        expect(LearnerRank(repo, state.learning).xp, 20);
        expect(state.learning.practiceOn(DateTime.now()), 2);
        await state.saveCourse();
        if (pass == 1) {
          await tap(t, find.byKey(const ValueKey('course-next-lesson')));
          expect(
            find.byKey(const ValueKey('course-lesson-preview')),
            findsOneWidget,
          );
          expect(find.text('+20 XP'), findsOneWidget);
          expect(LearnerRank(repo, state.learning).xp, 20);
          await tap(t, find.byKey(const ValueKey('course-preview-start')));
          expect(find.text('ကိုယ့်နာမည် ပြောမယ်'), findsOneWidget);
          expect(state.learning.course.completed.length, 1);
        }
      }
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop restores the actual XP, goal, rank and actionable next lesson rail',
    (t) async {
      t.view.physicalSize = const Size(1280, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final state = AppState();
      await state.load();
      state.learning.course.finish(
        course.units.first.lessons.first.id,
        DateTime.now(),
      );
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        ThaiForMyanmarApp(
          repository: repo,
          appState: state,
          playbackService: service,
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(LearnSupportRail), findsOneWidget);
      expect(find.byKey(const ValueKey('learn-total-xp')), findsOneWidget);
      expect(find.text('20'), findsWidgets);
      expect(find.text('ကိုယ်ပိုင် Rank'), findsOneWidget);
      expect(find.byType(DailyGoalCard), findsOneWidget);
      await tap(t, find.byKey(const ValueKey('learn-next-lesson')));
      expect(
        find.byKey(const ValueKey('course-lesson-preview')),
        findsOneWidget,
      );
      expect(find.text('ကိုယ့်နာမည် ပြောမယ်'), findsWidgets);
      expect(find.text('+20 XP'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'path review cue preserves a resumed cursor and opens the real lesson preview',
    (t) async {
      final state = AppState();
      await state.load();
      final lesson = course.units.first.lessons.first;
      state.learning.course.memory[course.lines.keys.first] =
          ReviewCard.initial(DateTime.now());
      state.learning.course.cursors[lesson.id] = 1;
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LearnScreen(
              repository: repo,
              appState: state,
              playbackService: service,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('course-review-cue')), findsOneWidget);
      await tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('course-review-cue')),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(
        find.byKey(const ValueKey('course-lesson-preview')),
        findsOneWidget,
      );
      expect(state.learning.course.cursors[lesson.id], 1);
      expect(state.learning.course.completed, isEmpty);
      await tap(t, find.byKey(const ValueKey('course-preview-start')));
      expect(find.text('2 / 4'), findsOneWidget);
      expect(state.learning.course.memory.length, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'successful course retry restores the shared XP catalog as well as Learn',
    (t) async {
      final fallback = PhraseRepository(
        categories: repo.categories,
        phrases: repo.phrases,
      );
      final state = AppState();
      await state.load();
      state.learning.course.finish(
        course.units.first.lessons.first.id,
        DateTime.now(),
      );
      final service = ThaiPlaybackService(
        speechService: SpeechService(engine: _Silent()),
        catalog: audio,
        assetPlayer: _Player(),
      );
      addTearDown(service.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LearnScreen(
              repository: fallback,
              appState: state,
              playbackService: service,
            ),
          ),
        ),
      );
      await t.runAsync(() => CourseCatalog.load(rootBundle));
      await t.pumpAndSettle();
      expect(fallback.course, isNotNull);
      expect(LearnerRank(fallback, state.learning).xp, 20);
      expect(find.text('20'), findsWidgets);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Thai TTS fallback unlocks listening answers', (t) async {
    final state = await show(
      t,
      catalog: audio,
      player: _Player(fail: true),
      fallback: _Speaking(),
    );
    await primary(t);
    await primary(t);
    await tap(t, find.byKey(const ValueKey('course-audio-c2_u01_01')));
    await tap(t, find.byKey(const ValueKey('course-option-c2_u01_01')));
    await primary(t);
    expect(state.learning.course.events.single['listened'], isTrue);
  });

  testWidgets(
    'real completed bundled playback enables Myanmar answers and FSRS; interrupted playback cannot',
    (t) async {
      final player = _Player(wait: true);
      final state = await show(t, catalog: audio, player: player);
      await primary(t);
      await primary(t);
      final play = find.byKey(const ValueKey('course-audio-c2_u01_01'));
      await t.ensureVisible(play);
      await t.tap(play);
      await t.pump();
      expect(
        t
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('course-option-c2_u01_01')),
            )
            .onPressed,
        isNull,
      );
      player.pending!.complete();
      await t.pumpAndSettle();
      await tap(t, find.byKey(const ValueKey('course-option-c2_u01_01')));
      await primary(t);
      expect(state.learning.course.memory['c2_u01_01']!.usesFsrs, true);
      expect(state.learning.course.events.single['listened'], true);
      expect(state.learning.course.memory['c2_u01_01']!.intervalDays, 0);
      expect(state.learning.completedLessons, isEmpty);
      await primary(t);
      await state.saveCourse();
      expect(
        state.learning.course.cursors[course.units.first.lessons.first.id],
        3,
      );
      final restored = AppState();
      await restored.load();
      expect(restored.learning.course.memory.length, 1);
    },
  );

  testWidgets(
    'visible transcript remains assisted across steps and cannot grant FSRS',
    (t) async {
      final state = await show(t, catalog: audio);
      await t.tap(find.byTooltip('ထိုင်းစာ ပြ/ဖျောက်'));
      await t.pumpAndSettle();
      await primary(t);
      await primary(t);
      await tap(t, find.byKey(const ValueKey('course-audio-c2_u01_01')));
      await tap(t, find.byKey(const ValueKey('course-option-c2_u01_01')));
      await primary(t);
      expect(state.learning.course.events.single['assisted'], true);
      expect(state.learning.course.memory, isEmpty);
    },
  );

  testWidgets('rapid next taps cannot skip an introduction', (t) async {
    final state = await show(t);
    final next = t
        .widget<FilledButton>(find.byKey(const ValueKey('course-primary')))
        .onPressed!;
    next();
    next();
    await t.pumpAndSettle();
    expect(find.text('2 / 4'), findsOneWidget);
    expect(
      state.learning.course.cursors[course.units.first.lessons.first.id],
      1,
    );
    expect(state.learning.course.completed, isEmpty);
  });

  testWidgets('cancelled bundled playback never unlocks a listening answer', (
    t,
  ) async {
    final state = AppState();
    await state.load();
    final player = _Player(wait: true);
    final service = ThaiPlaybackService(
      speechService: SpeechService(engine: _Silent()),
      catalog: audio,
      assetPlayer: player,
    );
    addTearDown(service.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: CourseLessonScreen(
          course: course,
          unit: course.units.first,
          lesson: course.units.first.lessons.first,
          appState: state,
          playbackService: service,
        ),
      ),
    );
    await t.pumpAndSettle();
    await primary(t);
    await primary(t);
    await t.tap(find.byKey(const ValueKey('course-audio-c2_u01_01')));
    await t.pump();
    await service.stop();
    await t.pumpAndSettle();
    expect(
      t
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('course-option-c2_u01_01')),
          )
          .onPressed,
      isNull,
    );
    expect(state.learning.course.memory, isEmpty);
  });

  testWidgets(
    'sentence chips play exact parts and replay without listening credit',
    (t) async {
      final seed = AppState();
      await seed.load();
      final lesson = course.units.first.lessons[1];
      seed.learning.course.cursors[lesson.id] = lesson.steps.length - 1;
      await seed.saveCourse();

      final player = _Player(wait: true);
      final state = await show(t, lesson: 1, catalog: audio, player: player);
      final parts = course.lines['c2_u01_03']!.parts('female');
      String asset(int i) => audio
          .match(course.lines[parts[i]]!.phrase('female'), 'female')!
          .assetPath;

      await tap(t, find.byKey(const ValueKey('course-part-0')));
      final first = player.pending!;
      expect(player.played, [asset(0)]);
      await tap(t, find.byKey(const ValueKey('course-part-1')));
      expect(first.isCompleted, true);
      expect(player.played, [asset(0), asset(1)]);

      await tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('course-selected-part-0')),
          matching: find.byType(Text),
        ),
      );
      expect(player.played, [asset(0), asset(1), asset(0)]);
      for (var i = 2; i < parts.length; i++) {
        await tap(t, find.byKey(ValueKey('course-part-$i')));
      }
      await primary(t);
      expect(state.learning.course.events.single['listened'], false);
      expect(state.learning.course.memory, isEmpty);
      await primary(t);
      expect(find.byKey(const ValueKey('course-done')), findsOneWidget);
      expect(player.pending!.isCompleted, true);
    },
  );

  testWidgets(
    'missing-audio fallback and aided named construction work at 2x text',
    (t) async {
      t.view.physicalSize = const Size(320, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      t.view.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.platformDispatcher.clearTextScaleFactorTestValue);
      final state = await show(t, lesson: 1, catalog: ThaiAudioCatalog.empty());
      expect(find.text('ထိုင်းအသံဖြင့် ဖတ်မယ်'), findsOneWidget);
      await primary(t);
      final model = course.lines['c2_u01_03']!;
      await tap(
        t,
        find.byKey(ValueKey('course-option-${model.parts('female')[1]}')),
      );
      await primary(t);
      await primary(t);
      for (var i = 0; i < model.parts('female').length; i++) {
        await tap(t, find.byKey(ValueKey('course-part-$i')));
      }
      await primary(t);
      await primary(t);
      expect(state.learning.course.completed.length, 1);
      expect(state.learning.course.memory, isEmpty);
      expect(state.learning.course.events.map((e) => e['kind']), [
        'gap',
        'build',
      ]);
      expect(
        state.learning.course.events.every((e) => e['assisted'] == true),
        true,
      );
      expect(t.takeException(), isNull);
    },
  );
}

class _Player implements ThaiAudioAssetPlayer {
  _Player({this.wait = false, this.fail = false});
  final bool fail;
  final bool wait;
  Completer<void>? pending;
  final played = <String>[];
  final rates = <double>[];
  @override
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  }) async {
    if (fail) throw StateError('Cannot play asset');
    played.add(assetPath);
    rates.add(playbackRate);
    onStarted();
    if (wait) {
      pending = Completer<void>();
      await pending!.future;
    }
  }

  @override
  Future<void> stop() async {
    if (pending != null && !pending!.isCompleted) pending!.complete();
  }

  @override
  Future<void> dispose() async => stop();
}

class _Speaking extends SpeechService {
  _Speaking() : super(engine: _Silent());

  @override
  Future<SpeechResult> speakThai(
    String text, {
    void Function()? onStarted,
    double speed = 1,
  }) async {
    onStarted?.call();
    return SpeechResult.spoken;
  }
}

class _Silent implements SpeechEngine {
  @override
  Future<dynamic> getVoices() async => [];
  @override
  Future<dynamic> setLanguage(String language) async => 1;
  @override
  Future<dynamic> setVoice(Map<String, String> voice) async => 1;
  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;
  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;
  @override
  Future<dynamic> speak(String text) async => 1;
  @override
  Future<dynamic> stop() async => 1;
  @override
  void setStartHandler(void Function() handler) {}
  @override
  void setCompletionHandler(void Function() handler) {}
  @override
  void setErrorHandler(void Function(dynamic error) handler) {}
}
