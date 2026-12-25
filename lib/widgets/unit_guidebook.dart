import 'package:flutter/material.dart';

import '../learning/course_catalog.dart';
import '../learning/course_practice.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import 'thai_playback_button.dart';

class UnitGuidebookContent extends StatelessWidget {
  const UnitGuidebookContent({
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = appState.politeStyle;
    final models = unit.models;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unit.tips.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  color: scheme.onSecondaryContainer,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    unit.tips,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Text(
          'အဓိက ဝါကျများ (${models.length} ကြောင်း)',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < models.length; i++) ...[
                _GuidebookRow(
                  line: course.lines[models[i]]!,
                  unit: unit,
                  style: style,
                  appState: appState,
                  playbackService: playbackService,
                ),
                if (i < models.length - 1)
                  const Divider(height: 1, indent: 16, endIndent: 16),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _GuidebookRow extends StatelessWidget {
  const _GuidebookRow({
    required this.line,
    required this.unit,
    required this.style,
    required this.appState,
    required this.playbackService,
  });

  final CourseLine line;
  final CourseUnit unit;
  final String style;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final roman = line.romanized(style);
    final tip = CoursePractice.teachingTip(unit, line.id);
    final showTip = tip.isNotEmpty && tip != unit.tips;
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.myFor(style),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  line.thai(style),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (roman.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(roman, style: theme.textTheme.bodySmall),
                ],
                if (showTip) ...[
                  const SizedBox(height: 6),
                  Text(
                    tip,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ThaiPlaybackButton(
            phrase: line.phrase(style),
            appState: appState,
            playbackService: playbackService,
            label: 'နားထောင်မယ်',
            compact: true,
          ),
        ],
      ),
    );
  }
}

Future<void> showUnitGuidebookSheet({
  required BuildContext context,
  required CourseCatalog course,
  required CourseUnit unit,
  required AppState appState,
  required ThaiPlaybackService playbackService,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheetContext) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.78,
    minChildSize: 0.45,
    maxChildSize: 0.94,
    builder: (context, scrollController) => Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.menu_book_rounded),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  unit.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'ပိတ်မယ်',
                onPressed: () => Navigator.pop(sheetContext),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              UnitGuidebookContent(
                course: course,
                unit: unit,
                appState: appState,
                playbackService: playbackService,
              ),
            ],
          ),
        ),
      ],
    ),
  ),
);
