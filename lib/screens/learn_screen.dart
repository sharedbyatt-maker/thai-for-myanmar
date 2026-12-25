import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/phrase_repository.dart';
import '../learning/course_catalog.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import '../widgets/course_learning_path.dart';
import '../widgets/learn_support.dart';
import '../widgets/unit_guidebook.dart';
import 'quiz_screen.dart';
import 'legacy_learn_screen.dart';
import 'thai_alphabet_screen.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({
    required this.repository,
    required this.appState,
    required this.playbackService,
    this.showSubTabs = true,
    this.subTab,
    this.onSubTabChanged,
    this.onSearch,
    this.onReview,
    super.key,
  });
  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final bool showSubTabs;
  final int? subTab;
  final ValueChanged<int>? onSubTabChanged;
  final VoidCallback? onSearch;
  final VoidCallback? onReview;
  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  late Future<CourseCatalog> _catalog;
  int _subTab = 0;

  @override
  void initState() {
    super.initState();
    final cached = widget.repository.course;
    _catalog = cached != null
        ? Future.value(cached)
        : CourseCatalog.load(rootBundle);
  }

  void _selectSubTab(int index) {
    if (index == (widget.subTab ?? _subTab)) return;
    unawaited(widget.playbackService.stop());
    if (widget.onSubTabChanged != null) {
      widget.onSubTabChanged!(index);
    } else {
      setState(() => _subTab = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = widget.subTab ?? _subTab;
    final body = activeTab == 1
        ? ThaiAlphabetView(
            appState: widget.appState,
            playbackService: widget.playbackService,
          )
        : _buildLessons(context);
    if (!widget.showSubTabs) return body;
    return Column(
      children: [
        _LearnSubTabBar(selectedIndex: activeTab, onSelected: _selectSubTab),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildLessons(BuildContext context) => FutureBuilder<CourseCatalog>(
    future: _catalog,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: FilledButton(
            onPressed: () =>
                setState(() => _catalog = CourseCatalog.load(rootBundle)),
            child: const Text('သင်ရိုး ပြန်ဖွင့်မယ်'),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final course = snapshot.data!;
      widget.repository.cacheCourse(course);
      return AnimatedBuilder(
        animation: widget.appState,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 900 &&
                box.maxHeight >= 550 &&
                MediaQuery.textScalerOf(context).scale(14) <= 20;
            void openHistory() => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('အရင်သင်ခန်းစာများ')),
                  body: LegacyLearnScreen(
                    repository: widget.repository,
                    appState: widget.appState,
                    playbackService: widget.playbackService,
                    onSearch: widget.onSearch,
                  ),
                ),
              ),
            );
            final currentUnit = course.units.firstWhere(
              (u) => u.lessons.any(
                (l) => !widget.appState.learning.course.completed.containsKey(
                  l.id,
                ),
              ),
              orElse: () => course.units.last,
            );
            final current = currentUnit.lessons.firstWhere(
              (l) =>
                  !widget.appState.learning.course.completed.containsKey(l.id),
              orElse: () => currentUnit.lessons.last,
            );
            final path = CourseLearningPath(
              course: course,
              repository: widget.repository,
              showStats: !wide,
              appState: widget.appState,
              playbackService: widget.playbackService,
              openUnit: (unit) => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => CourseUnitScreen(
                    course: course,
                    unit: unit,
                    appState: widget.appState,
                    playbackService: widget.playbackService,
                  ),
                ),
              ),
              openHistory: openHistory,
            );
            return SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(child: path),
                  if (wide)
                    SizedBox(
                      width: 304,
                      child: LearnSupportRail(
                        repository: widget.repository,
                        appState: widget.appState,
                        unit: currentUnit,
                        lesson: current,
                        continueLesson: (anchor) => previewCourseLesson(
                          context: anchor,
                          course: course,
                          unit: currentUnit,
                          lesson: current,
                          appState: widget.appState,
                          playbackService: widget.playbackService,
                        ),
                        openHistory: openHistory,
                        openReview:
                            widget.onReview ??
                            () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => Scaffold(
                                  appBar: AppBar(
                                    title: const Text('ပြန်လေ့ကျင့်'),
                                  ),
                                  body: QuizScreen(
                                    repository: widget.repository,
                                    appState: widget.appState,
                                    playbackService: widget.playbackService,
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

class CourseUnitScreen extends StatelessWidget {
  const CourseUnitScreen({
    required this.course,
    required this.unit,
    required this.appState,
    required this.playbackService,
    super.key,
  });
  final CourseCatalog course;
  final CourseUnit unit;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(unit.title),
      actions: [
        TextButton.icon(
          key: const ValueKey('unit-guidebook-button'),
          onPressed: () => showUnitGuidebookSheet(
            context: context,
            course: course,
            unit: unit,
            appState: appState,
            playbackService: playbackService,
          ),
          icon: const Icon(Icons.menu_book_rounded),
          label: const Text('အနှစ်ချုပ်'),
        ),
      ],
    ),
    body: AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final p = appState.learning.course;
        final missing = unit.prerequisites
            .where(
              (id) => !course.units
                  .firstWhere((u) => u.id == id)
                  .lessons
                  .every((l) => p.completed.containsKey(l.id)),
            )
            .toList();
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(unit.goal, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                ExpansionTile(
                  title: const Text('ဒီ unit အတွက် လမ်းညွှန်'),
                  subtitle: Text(
                    'အဓိက ဝါကျ ${unit.models.length} ကြောင်းနဲ့ အသံထွက်',
                  ),
                  tilePadding: EdgeInsets.zero,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: UnitGuidebookContent(
                        course: course,
                        unit: unit,
                        appState: appState,
                        playbackService: playbackService,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (missing.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('လိုအပ်တဲ့ အခြေခံကို အရင်လေ့ကျင့်ကြမယ်။'),
                          const SizedBox(height: 8),
                          Text(
                            course.units
                                .firstWhere((u) => u.id == missing.first)
                                .title,
                          ),
                          TextButton(
                            onPressed: () => Navigator.pushReplacement(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => CourseUnitScreen(
                                  course: course,
                                  unit: course.units.firstWhere(
                                    (u) => u.id == missing.first,
                                  ),
                                  appState: appState,
                                  playbackService: playbackService,
                                ),
                              ),
                            ),
                            child: const Text('အခြေခံမှ စမယ်'),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (var i = 0; i < unit.lessons.length; i++)
                  Builder(
                    builder: (context) {
                      final lesson = unit.lessons[i];
                      final complete = p.completed.containsKey(lesson.id);
                      final unlocked =
                          missing.isEmpty &&
                          (i == 0 ||
                              p.completed.containsKey(unit.lessons[i - 1].id));
                      return CoursePathNode(
                        nodeKey: ValueKey('course-lesson-${unit.id}-${i + 1}'),
                        index: i,
                        height:
                            144 *
                            (MediaQuery.textScalerOf(context).scale(14) / 14)
                                .clamp(1.0, 1.5),
                        title: lesson.title,
                        color: courseUnitColor(unit),
                        completed: complete,
                        current: unlocked && !complete,
                        locked: !unlocked,
                        last: i == unit.lessons.length - 1,
                        icon: i == unit.lessons.length - 1
                            ? Icons.emoji_events_rounded
                            : Icons.star_rounded,
                        onPressed: (anchor) => unlocked
                            ? previewCourseLesson(
                                context: anchor,
                                course: course,
                                unit: unit,
                                lesson: lesson,
                                appState: appState,
                                playbackService: playbackService,
                              )
                            : ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'အခြေခံ lesson ကို အရင်လေ့ကျင့်ပါ။',
                                  ),
                                ),
                              ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _LearnSubTabBar extends StatelessWidget {
  const _LearnSubTabBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                _tab(
                  context,
                  index: 0,
                  key: const ValueKey('learn-subtab-lessons'),
                  label: 'သင်ခန်းစာ',
                ),
                _tab(
                  context,
                  index: 1,
                  key: const ValueKey('learn-subtab-alphabet'),
                  label: 'အက္ခရာ (ก–ฮ)',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context, {
    required int index,
    required Key key,
    required String label,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final active = selectedIndex == index;
    return Expanded(
      child: InkWell(
        key: key,
        onTap: () => onSelected(index),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: active
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
            if (active)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: 84,
                  height: 3,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
