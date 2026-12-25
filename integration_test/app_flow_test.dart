import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/app.dart';
import 'package:thai_for_myanmar/learning/study_catalog.dart';
import 'package:thai_for_myanmar/learning/learner_rank.dart';
import 'package:thai_for_myanmar/screens/everyday_screen.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

late ThaiAudioCatalog _testCatalog;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late PhraseRepository repository;

  setUpAll(() async {
    LessonSfx.enabled = false;
    repository = await PhraseRepository.load(rootBundle);
    _testCatalog = await ThaiAudioCatalog.load(rootBundle);
  });

  if (kIsWeb) {
    testWidgets('responsive home and direct search render in Chrome', (
      tester,
    ) async {
      final state = AppState();
      await state.load();
      await state.setThemePreference('light');
      await tester.pumpWidget(
        ThaiForMyanmarApp(
          repository: repository,
          appState: state,
          playbackService: _playbackService(),
        ),
      );
      await tester.pumpAndSettle();
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect([390, 1280], contains(width.round()));
      expect(
        find.byType(width >= 1000 ? NavigationRail : NavigationBar),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await binding.takeScreenshot('${width.round()}-home');
      await state.setThemePreference('dark');
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-home-dark');
      await state.setThemePreference('light');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('ယူနစ် လမ်းညွှန်'));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-course-unit');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('course-lesson-u01-1')));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-course-preview');
      await tester.tap(find.byKey(const ValueKey('course-preview-start')));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-course-model');
      await tester.tap(find.byKey(const ValueKey('course-primary')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('course-primary')));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-course-listening');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-everyday');
      await tester.enterText(
        find.byKey(const ValueKey('everyday-search')),
        'ဗိုက်နာ',
      );
      await tester.pumpAndSettle();
      expect(find.text('1 ခုတွေ့သည်'), findsOneWidget);
      await binding.takeScreenshot('${width.round()}-inline-search');
      await tester.enterText(find.byKey(const ValueKey('everyday-search')), '');
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu_book_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-search')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ဗိုက်နာ');
      await tester.pumpAndSettle();
      expect(find.text('1 ခုတွေ့သည်'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await binding.takeScreenshot('${width.round()}-search');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('course-unit-u26')),
        500,
        maxScrolls: 150,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('course-main-path')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-path-end');
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.task_alt_rounded));
      await tester.pumpAndSettle();
      expect(find.text('ဒီလရဲ့ စိန်ခေါ်မှု'), findsOneWidget);
      await binding.takeScreenshot('${width.round()}-quests');
      await tester.scrollUntilVisible(find.text('သင်ခန်းစာ ဆက်သင်မယ်'), 220);
      await tester.pumpAndSettle();
      await tester.tap(find.text('သင်ခန်းစာ ဆက်သင်မယ်'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.account_circle_outlined));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-profile');
      await tester.tap(find.byIcon(Icons.published_with_changes_rounded));
      await tester.pumpAndSettle();
      await binding.takeScreenshot('${width.round()}-practice');
    });
  }

  testWidgets(
    'course text completion is durable and never becomes listening or league credit',
    (tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      final state = AppState();
      await state.load();
      await tester.pumpWidget(
        ThaiForMyanmarApp(
          repository: repository,
          appState: state,
          playbackService: _playbackService(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('course-lesson-u01-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('course-preview-start')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const ValueKey('course-primary')));
        await tester.pumpAndSettle();
      }
      for (final id in ['c2_u01_01', 'c2_u01_02']) {
        await tester.ensureVisible(
          find.byKey(const ValueKey('course-text-mode')),
        );
        await tester.tap(find.byKey(const ValueKey('course-text-mode')));
        await tester.pumpAndSettle();
        final option = find.byKey(ValueKey('course-option-$id'));
        await tester.ensureVisible(option);
        await tester.tap(option);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('course-primary')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('course-primary')));
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const ValueKey('course-done')), findsOneWidget);
      expect(state.learning.course.completed.length, 1);
      expect(
        find.byKey(const ValueKey('course-completion-details')),
        findsOneWidget,
      );
      expect(LearnerRank(repository, state.learning).xp, 20);
      expect(find.text('+20 XP'), findsOneWidget);
      expect(state.learning.course.memory, isEmpty);
      expect(state.learning.completedLessons, isEmpty);
      expect(state.learning.totalReviews, 0);
      await state.saveCourse();
      final restored = AppState();
      await restored.load();
      expect(restored.learning.course.completed.length, 1);
      expect(LearnerRank(repository, restored.learning).xp, 20);
      if (kIsWeb) {
        final width =
            tester.view.physicalSize.width / tester.view.devicePixelRatio;
        await binding.takeScreenshot('${width.round()}-course-text-summary');
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Unit 1 pilot gap and dialogue keep existing XP and saved progress',
    (tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      final state = AppState();
      await state.load();
      final course = repository.course!;
      for (final lesson in course.units.first.lessons.take(3)) {
        state.learning.course.finish(lesson.id, DateTime.now());
      }
      final service = _playbackService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        ThaiForMyanmarApp(
          repository: repository,
          appState: state,
          playbackService: service,
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> next() => tap(find.byKey(const ValueKey('course-primary')));
      Future<void> picture(String label) async {
        if (kIsWeb) {
          final width =
              tester.view.physicalSize.width / tester.view.devicePixelRatio;
          await binding.takeScreenshot('${width.round()}-unit1-$label');
        }
      }

      await tap(find.byKey(const ValueKey('course-lesson-u01-4')));
      expect(find.text('3 ဆင့်'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-preview-start')));
      await next();
      await picture('gap');
      final oldName = course.lines['c2_u01_03']!.parts(state.politeStyle)[2];
      final newName = course.lines['c2_u01_05']!.parts(state.politeStyle)[2];
      await tap(find.byKey(ValueKey('course-option-$oldName')));
      await next();
      expect(
        find.byKey(const ValueKey('unit-one-answer-feedback')).hitTestable(),
        findsOneWidget,
      );
      await picture('gap-feedback');
      await next();
      await tap(find.byKey(ValueKey('course-option-$newName')));
      await next();
      await next();
      for (
        var i = 0;
        i < course.lines['c2_u01_05']!.parts(state.politeStyle).length;
        i++
      ) {
        await tap(find.byKey(ValueKey('course-part-$i')));
      }
      await next();
      await next();
      expect(find.text('+20 XP'), findsOneWidget);
      expect(LearnerRank(repository, state.learning).xp, 80);
      await tap(find.byKey(const ValueKey('course-next-lesson')));
      expect(find.text('3 ဆင့်'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-preview-start')));
      await picture('dialogue');
      for (final answer in ['c2_u01_01', 'c2_u01_03', 'c2_u01_02']) {
        await tap(find.byKey(const ValueKey('course-text-mode')));
        await tap(find.byKey(ValueKey('course-option-$answer')));
        await next();
        await picture('reply-$answer');
        await next();
      }
      expect(find.text('+20 XP'), findsOneWidget);
      expect(LearnerRank(repository, state.learning).xp, 100);
      expect(state.learning.course.memory, isEmpty);
      expect(state.learning.course.events.first['correct'], false);
      expect(
        state.learning.course.events.every((e) => e['assisted'] == true),
        true,
      );
      expect(state.learning.course.stepBookmarks, isEmpty);
      final restored = AppState();
      await restored.load();
      expect(LearnerRank(repository, restored.learning).xp, 100);
      expect(restored.learning.course.completed.length, 5);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Unit 4 guided gap, replies and transfer checkpoint preserve saved XP',
    (tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      final state = AppState();
      await state.load();
      final course = repository.course!, unit = course.units[3];
      for (final earlier in course.units.take(3)) {
        for (final lesson in earlier.lessons) {
          state.learning.course.finish(lesson.id, DateTime.now());
        }
      }
      for (final lesson in unit.lessons.take(4)) {
        state.learning.course.finish(lesson.id, DateTime.now());
      }
      final before = LearnerRank(repository, state.learning).xp;
      final service = _playbackService();
      addTearDown(service.dispose);
      await tester.pumpWidget(
        ThaiForMyanmarApp(
          repository: repository,
          appState: state,
          playbackService: service,
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        if (f.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            f,
            140,
            maxScrolls: 50,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await Scrollable.ensureVisible(tester.element(f), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      Future<void> next() => tap(find.byKey(const ValueKey('course-primary')));
      Future<void> picture(String label) async {
        if (kIsWeb) {
          await binding.takeScreenshot(
            '${(tester.view.physicalSize.width / tester.view.devicePixelRatio).round()}-guided-$label',
          );
        }
      }

      Future<void> build(String id) async {
        for (
          var i = 0;
          i < course.lines[id]!.parts(state.politeStyle).length;
          i++
        ) {
          await tap(find.byKey(ValueKey('course-part-$i')));
        }
        await next();
        await next();
      }

      await tap(find.byKey(const ValueKey('course-lesson-u04-5')));
      expect(find.text('3 ဆင့်'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-preview-start')));
      await next();
      await picture('request-gap');
      await tap(find.byKey(const ValueKey('course-option-c2_w_f40da9b0d15a')));
      await next();
      await picture('request-gap-feedback');
      await next();
      await tap(find.byKey(const ValueKey('course-option-c2_w_c7f7ed66b94f')));
      await next();
      await next();
      await build('c2_u04_05');
      expect(find.text('+20 XP'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-next-lesson')));
      expect(find.text('3 ဆင့်'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-preview-start')));
      await picture('conversation');
      for (final id in ['c2_u04_02', 'c2_u04_04', 'c2_u04_05']) {
        await tap(find.byKey(const ValueKey('course-text-mode')));
        await tap(find.byKey(ValueKey('course-option-$id')));
        await next();
        await next();
      }
      await tap(find.byKey(const ValueKey('course-next-lesson')));
      expect(find.text('9 ဆင့်'), findsOneWidget);
      await tap(find.byKey(const ValueKey('course-preview-start')));
      for (final id in unit.models) {
        await tap(find.byKey(const ValueKey('course-text-mode')));
        await tap(find.byKey(ValueKey('course-option-$id')));
        await next();
        await next();
      }
      await picture('transfer');
      for (final id in ['c2_u04_05', 'c2_u04_04']) {
        await tap(find.byKey(ValueKey('course-option-$id')));
        await next();
        await picture('transfer-$id');
        await next();
      }
      await build('c2_u04_05');
      await picture('reflection');
      await next();
      expect(find.text('+20 XP'), findsOneWidget);
      expect(LearnerRank(repository, state.learning).xp, before + 60);
      expect(state.learning.course.memory, isEmpty);
      expect(state.learning.course.events.first['correct'], false);
      expect(
        state.learning.course.events.every(
          (e) => e['assisted'] == true && e['listened'] == false,
        ),
        true,
      );
      final restored = AppState();
      await restored.load();
      expect(LearnerRank(repository, restored.learning).xp, before + 60);
      expect(
        unit.lessons.every(
          (l) => restored.learning.course.completed.containsKey(l.id),
        ),
        true,
      );
      expect(restored.learning.course.stepBookmarks, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('guided lesson completes and restores local learning progress', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
    final state = AppState();
    await state.load();
    await tester.pumpWidget(
      ThaiForMyanmarApp(
        repository: repository,
        appState: state,
        playbackService: _playbackService(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('legacy-learning-history')),
      500,
      maxScrolls: 150,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('course-main-path')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const ValueKey('legacy-learning-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('သင်ခန်းစာ ကြည့်မယ်'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lesson-preview')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('lesson-preview-start')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lesson-preview-start')));
    await tester.pump(const Duration(milliseconds: 500));
    final phrases = StudyCatalog.lessons(repository).first.phrases;
    for (var index = 0; index < phrases.length; index++) {
      await tester.ensureVisible(find.text('အဓိပ္ပာယ်ကြည့်မယ်'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('အဓိပ္ပာယ်ကြည့်မယ်'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('စမ်းဖြေမယ်'));
      await tester.pumpAndSettle();
      {
        if (kIsWeb) {
          await binding.takeScreenshot(
            '${(tester.view.physicalSize.width / tester.view.devicePixelRatio).round()}-lesson-listening',
          );
        }
        await tester.tap(find.byKey(const ValueKey('guided-audio')));
        await tester.pumpAndSettle();
      }
      final option = find.byKey(ValueKey('guided-option-${phrases[index].id}'));
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pump();
      await tester.tap(find.text('အဖြေစစ်မယ်'));
      await tester.pumpAndSettle();
      if (kIsWeb && index == 0) {
        await binding.takeScreenshot(
          '${(tester.view.physicalSize.width / tester.view.devicePixelRatio).round()}-lesson-feedback',
        );
      }
      await tester.tap(
        find.text(index + 1 == phrases.length ? 'ရလဒ်ကြည့်မယ်' : 'နောက်စကားစု'),
      );
      await tester.pumpAndSettle();
    }
    expect(find.text('ဒီအကြိမ် ပြီးပါပြီ'), findsOneWidget);
    expect(state.learning.totalReviews, 5);
    expect(state.learning.completedSessions, 1);
    expect(state.learning.completedLessons, hasLength(1));
    expect(
      state.learning.lessonsOn(DateTime.now()),
      contains(state.learning.completedLessons.single),
    );
    expect(find.text('+45 XP'), findsOneWidget);
    await tester.ensureVisible(find.text('နောက်သင်ခန်းစာ ဆက်မယ်'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Await a queued settings save to drain the preceding review snapshots.
    await state.setDailyGoal(10);
    final restored = AppState();
    await restored.load();
    expect(restored.learning.totalReviews, 5);
    expect(restored.learning.reviewXp, 25);
    expect(
      restored.learning.cards.values.every((card) => card.usesFsrs),
      isTrue,
    );
    expect(restored.learning.completedLessons, state.learning.completedLessons);
    await tester.tap(find.text('နောက်သင်ခန်းစာ ဆက်မယ်'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lesson-preview')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lesson-preview-start')));
    await tester.pumpAndSettle();
    expect(find.text('ဒီအကြိမ် ပြီးပါပြီ'), findsNothing);
    expect(find.text('အဓိပ္ပာယ်ကြည့်မယ်'), findsOneWidget);
    expect(state.learning.totalReviews, 5);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.published_with_changes_rounded));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scheduled-review')), findsOneWidget);
    expect(find.byKey(const ValueKey('start-scheduled-review')), findsNothing);
    if (kIsWeb) {
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      await binding.takeScreenshot('${width.round()}-scheduled-review');
    }
  });

  testWidgets('Quick Speak searches, displays, and saves a phrase', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
    final state = AppState();
    await state.load();

    await tester.pumpWidget(
      ThaiForMyanmarApp(
        repository: repository,
        appState: state,
        playbackService: _playbackService(),
      ),
    );
    await _pumpUi(tester);
    expect(find.text('သင်ယူ'), findsWidgets);

    await tester.tap(find.byIcon(Icons.chat_bubble_outline_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('ထိုင်းလူမျိုးကို ပြမယ်'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(EverydayScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ထိုင်းလူမျိုးကို ပြမယ်'));
    await tester.pumpAndSettle();
    expect(find.text('အမြန်သုံး'), findsWidgets);
    final emergencyHelp = repository.phrases.singleWhere(
      (phrase) => phrase.id == 'emergency_help',
    );
    expect(
      find.text(emergencyHelp.thaiFor(state.politeStyle)),
      findsAtLeastNWidgets(1),
    );

    await tester.enterText(find.byType(TextField), 'ဗိုက်နာ');
    await _pumpUi(tester);
    expect(find.text('1 ခုတွေ့သည်'), findsOneWidget);

    final stomachResult = find.ancestor(
      of: find.text('ဗိုက်နာနေပါတယ်။'),
      matching: find.byType(ListTile),
    );
    expect(stomachResult, findsOneWidget);
    await tester.tap(stomachResult);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('ปวดท้องค่ะ'), findsWidgets);
    expect(find.textContaining('အသံထွက်'), findsWidgets);

    await tester.tap(find.byTooltip('အကြိုက်ဆုံးအဖြစ် သိမ်းရန်'));
    await _pumpUi(tester);
    expect(state.isFavorite('health_stomach'), isTrue);

    final restored = AppState();
    await restored.load();
    expect(restored.isFavorite('health_stomach'), isTrue);
  });
}

Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
}

ThaiPlaybackService _playbackService() => ThaiPlaybackService(
  speechService: SpeechService(),
  catalog: _testCatalog,
  assetPlayer: _NoopAssetPlayer(),
);

class _NoopAssetPlayer implements ThaiAudioAssetPlayer {
  @override
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  }) async {
    onStarted();
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
