import 'dart:async';

import 'package:flutter/material.dart';

import '../data/alphabet_tones_audio.dart';
import '../data/thai_alphabet.dart';
import '../data/thai_alphabet_guide.dart';
import '../models/phrase.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';
import '../widgets/thai_writing_pad.dart';
import 'alphabet_guided_lesson_screen.dart';
import 'thai_alphabet_quiz_screen.dart';
import 'thai_tones_screen.dart';

class ThaiAlphabetScreen extends StatelessWidget {
  const ThaiAlphabetScreen({
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ထိုင်းအက္ခရာ')),
      body: ThaiAlphabetView(
        appState: appState,
        playbackService: playbackService,
      ),
    );
  }
}

class ThaiAlphabetView extends StatefulWidget {
  const ThaiAlphabetView({
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<ThaiAlphabetView> createState() => _ThaiAlphabetViewState();
}

enum _AlphabetSection {
  consonants('ဗျည်း'),
  vowels('သရ'),
  numerals('ဂဏန်း'),
  tones('အသံ');

  const _AlphabetSection(this.label);
  final String label;
}

class _ThaiAlphabetViewState extends State<ThaiAlphabetView> {
  _AlphabetSection _section = _AlphabetSection.consonants;
  ThaiLetterClass? _consonantFilter;
  ThaiLetterClass? _vowelFilter;
  bool _consonantSoundGroupView = false;

  void _openPractice(
    List<ThaiLetter> letters,
    int index, {
    LetterPracticeMode initialMode = LetterPracticeMode.learn,
  }) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ThaiLetterPracticeScreen(
          letters: letters,
          initialIndex: index,
          initialMode: initialMode,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
    );
  }

  void _openGuidedStage(List<AlphabetMicroLesson> stages, int stageIndex) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AlphabetGuidedLessonScreen(
          lesson: stages[stageIndex],
          allStageLessons: stages,
          stageIndex: stageIndex,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
    );
  }

  int _nextStageIndex(List<AlphabetMicroLesson> stages) {
    for (var i = 0; i < stages.length; i++) {
      final done = stages[i].glyphs.every(widget.appState.isLetterPracticed);
      if (!done) return i;
    }
    return 0;
  }

  void _showStagePickerSheet(List<AlphabetMicroLesson> stages) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (ctx, controller) => ListView.builder(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: stages.length + 1,
            itemBuilder: (ctx, idx) {
              if (idx == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'အဆင့်လိုက် သင်ခန်းစာ ရွေးပါ',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                );
              }
              final stageIdx = idx - 1;
              final stage = stages[stageIdx];
              final doneCount = stage.glyphs
                  .where(widget.appState.isLetterPracticed)
                  .length;
              final complete = doneCount == stage.glyphs.length;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: complete
                        ? const Color(0xFF0D9488).withValues(alpha: 0.2)
                        : Theme.of(ctx).colorScheme.primaryContainer,
                    child: complete
                        ? const Icon(
                            Icons.check_rounded,
                            color: Color(0xFF14B8A6),
                          )
                        : Text(
                            '${stageIdx + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                  ),
                  title: Text(
                    stage.titleMy,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${stage.subtitleMy} · $doneCount/${stage.glyphs.length}',
                  ),
                  trailing: const Icon(Icons.play_arrow_rounded),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openGuidedStage(stages, stageIdx);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showBlendingGuideSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final scheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.94,
            builder: (ctx, controller) => ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Text(
                  'ထိုင်းစာ ပေါင်းဖတ်နည်း (မြန်မာဖတ်စာ ပုံစံ)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFF14B8A6).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '၁။ ဗျည်း = မြန်မာ က၊ ခ၊ င၊ စ ... နဲ့ အတူတူပါ။\n'
                        '၂။ သရ = อ ကို “အ” လိုခံပြီး အ၊ အာ၊ အိ၊ အီ၊ အု၊ အူ ပုံစံ ဖတ်ပါ။\n'
                        '၃။ အသံအမှတ် (่ ้ ๊ ๋) = မြန်မာ ့ / း လို အသံပြောင်းပေးတာပါ (ဥပမာ กา→ก่า→ก้า)။',
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.55,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'လက်တွေ့ ပေါင်းဖတ်နည်း နမူနာ ${wordBlendExamples.length} ခု',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final ex in wordBlendExamples)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 68,
                          child: Text(
                            ex.thai,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.partsFormula,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${ex.readingMy} (${ex.meaningMy})',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFF5EEAD4)
                                      : const Color(0xFF0F766E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openQuiz(AlphabetQuizScope scope) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ThaiAlphabetQuizScreen(
          appState: widget.appState,
          playbackService: widget.playbackService,
          initialScope: scope,
        ),
      ),
    );
  }

  void _openTones({int initialTab = 0}) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ThaiTonesScreen(
          appState: widget.appState,
          playbackService: widget.playbackService,
          initialTab: initialTab,
        ),
      ),
    );
  }

  void _openCurrentQuiz() {
    switch (_section) {
      case _AlphabetSection.consonants:
        _openQuiz(AlphabetQuizScope.consonants);
      case _AlphabetSection.vowels:
        _openQuiz(AlphabetQuizScope.vowels);
      case _AlphabetSection.numerals:
        _openQuiz(AlphabetQuizScope.numerals);
      case _AlphabetSection.tones:
        _openTones(initialTab: 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ContentFrame(
      child: AnimatedBuilder(
        animation: widget.appState,
        builder: (context, _) {
          final total = allThaiLetters.length;
          final done = allThaiLetters
              .where((l) => widget.appState.isLetterPracticed(l.glyph))
              .length;
          final filteredConsonants = _consonantFilter == null
              ? thaiConsonants.where((l) => !l.obsolete).toList(growable: false)
              : thaiConsonants
                    .where((l) => l.letterClass == _consonantFilter)
                    .toList(growable: false);
          final obsoleteConsonants = thaiConsonants
              .where((l) => l.obsolete)
              .toList(growable: false);
          final filteredVowels = _vowelFilter == null
              ? thaiVowels
              : thaiVowels
                    .where((l) => l.letterClass == _vowelFilter)
                    .toList(growable: false);
          return Column(
            children: [
              _buildSegmentedBar(context),
              Expanded(
                child: CustomScrollView(
                  key: ValueKey('alphabet-scroll-${_section.name}'),
                  slivers: [
                    SliverToBoxAdapter(
                      child: _buildProgressAndQuizBar(context, done, total),
                    ),
                    if (_section == _AlphabetSection.consonants ||
                        _section == _AlphabetSection.vowels)
                      SliverToBoxAdapter(
                        child: _buildGuidedStarterBanner(
                          context,
                          isVowel: _section == _AlphabetSection.vowels,
                        ),
                      ),
                    if (_section == _AlphabetSection.consonants)
                      SliverToBoxAdapter(
                        child: _buildConsonantViewSwitch(context),
                      ),
                    if ((_section == _AlphabetSection.consonants &&
                            !_consonantSoundGroupView) ||
                        _section == _AlphabetSection.vowels)
                      SliverToBoxAdapter(child: _buildFilterRow(context)),
                    if (_section == _AlphabetSection.tones)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                        sliver: SliverList.list(
                          children: buildThaiTonesGuideItems(
                            context,
                            appState: widget.appState,
                            playbackService: widget.playbackService,
                          ),
                        ),
                      )
                    else if (_section == _AlphabetSection.consonants &&
                        _consonantSoundGroupView)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: _soundGroupsSliverList(context),
                      )
                    else if (_section == _AlphabetSection.vowels &&
                        _vowelFilter == null)
                      ..._vowelPairedSlivers(context)
                    else ...[
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: _letterSliverGrid(switch (_section) {
                          _AlphabetSection.vowels => filteredVowels,
                          _AlphabetSection.numerals => thaiNumerals,
                          _ => filteredConsonants,
                        }),
                      ),
                      if (_section == _AlphabetSection.consonants &&
                          _consonantFilter == null &&
                          obsoleteConsonants.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: Text(
                              'မသုံးတော့သော စာလုံးဟောင်း ${obsoleteConsonants.length} လုံး',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                          sliver: _letterSliverGrid(
                            obsoleteConsonants,
                            openFromPool: thaiConsonants,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSegmentedBar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? scheme.surfaceContainerLow
              : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: [
            for (final section in _AlphabetSection.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Material(
                    color: _section == section
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: _section == section
                            ? scheme.primary.withValues(alpha: 0.55)
                            : Colors.transparent,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: ValueKey('alphabet-seg-${section.name}'),
                      onTap: () {
                        if (_section == section) return;
                        AppHaptics.selection();
                        unawaited(widget.playbackService.stop());
                        setState(() => _section = section);
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              section.label,
                              maxLines: 1,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: _section == section
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: _section == section
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressAndQuizBar(BuildContext context, int done, int total) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pct = total == 0 ? 0 : ((done / total) * 100).round();
    final quizFg = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ရေးကျင့်ပြီး $done / $total',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$pct%',
                            maxLines: 1,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0 : done / total,
                      minHeight: 6,
                      backgroundColor: scheme.surfaceContainerHighest,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF14B8A6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: const Color(0xFF0D9488).withValues(alpha: 0.18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: const BorderSide(color: Color(0xFF14B8A6)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('alphabet-open-quiz'),
                onTap: _openCurrentQuiz,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.track_changes_rounded,
                        size: 16,
                        color: quizFg,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'ဉာဏ်စမ်း',
                        maxLines: 1,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: quizFg,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterRow(BuildContext context) {
    final isConsonants = _section == _AlphabetSection.consonants;
    final chips = isConsonants
        ? [
            _filterPill(
              context,
              key: const ValueKey('filter-consonant-all'),
              value: null,
              label: 'အားလုံး',
              selected: _consonantFilter == null,
              onSelected: () => setState(() => _consonantFilter = null),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-consonant-mid'),
              value: ThaiLetterClass.mid,
              label: 'အလယ်',
              selected: _consonantFilter == ThaiLetterClass.mid,
              onSelected: () =>
                  setState(() => _consonantFilter = ThaiLetterClass.mid),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-consonant-high'),
              value: ThaiLetterClass.high,
              label: 'အမြင့်',
              selected: _consonantFilter == ThaiLetterClass.high,
              onSelected: () =>
                  setState(() => _consonantFilter = ThaiLetterClass.high),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-consonant-low'),
              value: ThaiLetterClass.low,
              label: 'အနိမ့်',
              selected: _consonantFilter == ThaiLetterClass.low,
              onSelected: () =>
                  setState(() => _consonantFilter = ThaiLetterClass.low),
            ),
          ]
        : [
            _filterPill(
              context,
              key: const ValueKey('filter-vowel-all'),
              value: null,
              label: 'အားလုံး',
              selected: _vowelFilter == null,
              onSelected: () => setState(() => _vowelFilter = null),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-vowel-short'),
              value: ThaiLetterClass.vowelShort,
              label: 'အသံတို',
              selected: _vowelFilter == ThaiLetterClass.vowelShort,
              onSelected: () =>
                  setState(() => _vowelFilter = ThaiLetterClass.vowelShort),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-vowel-long'),
              value: ThaiLetterClass.vowelLong,
              label: 'အသံရှည်',
              selected: _vowelFilter == ThaiLetterClass.vowelLong,
              onSelected: () =>
                  setState(() => _vowelFilter = ThaiLetterClass.vowelLong),
            ),
            _filterPill(
              context,
              key: const ValueKey('filter-vowel-special'),
              value: ThaiLetterClass.vowelSpecial,
              label: 'အထူး',
              selected: _vowelFilter == ThaiLetterClass.vowelSpecial,
              onSelected: () =>
                  setState(() => _vowelFilter = ThaiLetterClass.vowelSpecial),
            ),
          ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            chips[i],
          ],
        ],
      ),
    );
  }

  Widget _filterPill(
    BuildContext context, {
    required Key key,
    required ThaiLetterClass? value,
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dotColor = value?.accentColor;
    final bg = selected
        ? (dotColor != null
              ? dotColor.withValues(alpha: 0.18)
              : scheme.primaryContainer)
        : scheme.surfaceContainerLow;
    final border = selected
        ? (dotColor ?? scheme.primary.withValues(alpha: 0.7))
        : scheme.outlineVariant.withValues(alpha: 0.65);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: key,
        onTap: () {
          if (!selected) AppHaptics.selection();
          onSelected();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
              ] else if (selected) ...[
                Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected && dotColor == null
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGuidedStarterBanner(
    BuildContext context, {
    required bool isVowel,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final stages = isVowel ? vowelMicroLessons : consonantMicroLessons;
    final nextIdx = _nextStageIndex(stages);
    final stage = stages[nextIdx];
    final tealText = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        key: const ValueKey('alphabet-guided-banner'),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF14B8A6).withValues(alpha: isDark ? 0.20 : 0.12),
              const Color(0xFF7C6CF0).withValues(alpha: isDark ? 0.14 : 0.08),
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF14B8A6).withValues(alpha: 0.38),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final stackButton =
                    constraints.maxWidth < 300 || textScale > 1.35;
                final info = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '✨ ${stage.titleMy}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: tealText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stage.subtitleMy,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
                final startBtn = FilledButton.icon(
                  key: const ValueKey('alphabet-start-guided'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF14B8A6),
                    foregroundColor: const Color(0xFF06211E),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () => _openGuidedStage(stages, nextIdx),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'စသင်မယ်',
                      maxLines: 1,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                );
                if (stackButton) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      info,
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: startBtn,
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: 8),
                    startBtn,
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.list_alt_rounded, size: 15),
                  label: const Text('အဆင့်ရွေး'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showStagePickerSheet(stages),
                ),
                ActionChip(
                  key: const ValueKey('alphabet-blending-guide'),
                  avatar: const Icon(Icons.menu_book_rounded, size: 15),
                  label: const Text('ပေါင်းဖတ်နည်း'),
                  visualDensity: VisualDensity.compact,
                  onPressed: _showBlendingGuideSheet,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsonantViewSwitch(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: _viewModePill(
                context,
                key: const ValueKey('consonant-view-order'),
                label: 'အက္ခရာစဉ် (ก–ฮ)',
                selected: !_consonantSoundGroupView,
                onTap: () {
                  if (!_consonantSoundGroupView) return;
                  AppHaptics.selection();
                  setState(() => _consonantSoundGroupView = false);
                },
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _viewModePill(
                context,
                key: const ValueKey('consonant-view-sound'),
                label: 'အသံအုပ်စုလိုက်',
                selected: _consonantSoundGroupView,
                onTap: () {
                  if (_consonantSoundGroupView) return;
                  AppHaptics.selection();
                  setState(() => _consonantSoundGroupView = true);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _viewModePill(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _soundGroupsSliverList(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SliverList.separated(
      itemCount: consonantSoundGroups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final group = consonantSoundGroups[index];
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        group.soundMy,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        group.noteMy,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in group.glyphs)
                      Builder(
                        builder: (context) {
                          final letter = letterByGlyph(g, isVowel: false);
                          final color = letter.letterClass.accentColor;
                          final cIdx = thaiConsonants.indexWhere(
                            (l) => l.glyph == g,
                          );
                          return ActionChip(
                            key: ValueKey('sound-group-card-$g'),
                            avatar: CircleAvatar(
                              backgroundColor: color,
                              radius: 5,
                            ),
                            label: Text(
                              '$g  (${letter.letterClass.shortLabelMy})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () =>
                                _openPractice(thaiConsonants, cIdx),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _vowelPairedSlivers(BuildContext context) {
    final pairs = buildVowelPairRows();
    final specials = specialThaiVowels;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        sliver: SliverList.separated(
          itemCount: pairs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final row = pairs[idx];
            final s = row.shortVowel;
            final l = row.longVowel;
            final sGuide = vowelGuideFor(s);
            final lGuide = vowelGuideFor(l);
            return Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: _vowelPairTile(context, s, sGuide)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Text(
                          '↔',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(child: _vowelPairTile(context, l, lGuide)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          row.placementMy,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF14B8A6,
                          ).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(
                              0xFF14B8A6,
                            ).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Text(
                          row.codeBadge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? const Color(0xFF5EEAD4)
                                : const Color(0xFF0F766E),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            'အထူးသရ ၄ မျိုး (နေ့စဉ်သုံး အလွန်များ)',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFFDB2777),
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        sliver: _letterSliverGrid(specials, openFromPool: thaiVowels),
      ),
    ];
  }

  Widget _vowelPairTile(
    BuildContext context,
    ThaiLetter vowel,
    VowelGuide guide,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = vowel.letterClass.accentColor;
    final stars = widget.appState.letterStars(vowel.glyph);
    final vIdx = thaiVowels.indexWhere((v) => v.glyph == vowel.glyph);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: color.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('alphabet-card-${vowel.glyph}'),
        onTap: () => _openPractice(thaiVowels, vIdx),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    guide.carrierDisplay,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      guide.soundLabelMy,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            vowel.letterClass.shortLabelMy,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (stars > 0) ...[
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.star_rounded,
                            size: 12,
                            color: Color(0xFFF59E0B),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _letterSliverGrid(
    List<ThaiLetter> letters, {
    List<ThaiLetter>? openFromPool,
  }) {
    final pool = openFromPool ?? letters;
    return SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 112,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.9,
      ),
      itemCount: letters.length,
      itemBuilder: (context, index) {
        final letter = letters[index];
        final isVowel =
            letter.letterClass == ThaiLetterClass.vowelShort ||
            letter.letterClass == ThaiLetterClass.vowelLong ||
            letter.letterClass == ThaiLetterClass.vowelSpecial;
        final vGuide = isVowel ? vowelGuideFor(letter) : null;
        final glyphText = vGuide?.carrierDisplay ?? letter.glyph;
        final subText = vGuide?.soundLabelMy ?? letter.soundMy;
        final stars = widget.appState.letterStars(letter.glyph);
        final color = letter.letterClass.accentColor;
        final poolIndex = openFromPool == null
            ? index
            : pool.indexWhere((l) => l.glyph == letter.glyph);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('alphabet-card-${letter.glyph}'),
            onTap: () => _openPractice(pool, poolIndex < 0 ? 0 : poolIndex),
            child: Stack(
              children: [
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                if (stars > 0)
                  Positioned(
                    top: 6,
                    right: 5,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var s = 0; s < stars; s++)
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFF59E0B),
                            size: 13,
                          ),
                      ],
                    ),
                  ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            glyphText,
                            style: TextStyle(
                              fontSize: glyphText.length >= 4
                                  ? 22
                                  : glyphText.length >= 2
                                  ? 26
                                  : 34,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (vGuide != null)
                          Text(
                            vGuide.dottedPattern,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum LetterPracticeMode { learn, write }

class ThaiLetterPracticeScreen extends StatefulWidget {
  const ThaiLetterPracticeScreen({
    required this.letters,
    required this.initialIndex,
    required this.appState,
    required this.playbackService,
    this.initialMode = LetterPracticeMode.learn,
    super.key,
  });

  final List<ThaiLetter> letters;
  final int initialIndex;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final LetterPracticeMode initialMode;

  @override
  State<ThaiLetterPracticeScreen> createState() =>
      _ThaiLetterPracticeScreenState();
}

class _ThaiLetterPracticeScreenState extends State<ThaiLetterPracticeScreen> {
  late int _index;
  late LetterPracticeMode _mode;
  int _combinerIndex = 0;
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.letters.length - 1);
    _mode = widget.initialMode;
    unawaited(
      widget.playbackService.preload(
        _phraseFor(_letter),
        widget.appState.politeStyle,
      ),
    );
  }

  ThaiLetter get _letter => widget.letters[_index];

  Phrase _phraseFor(ThaiLetter letter) => Phrase(
    id: 'alpha_${letter.glyph}',
    categoryId: 'alphabet',
    thai: letter.spokenThai ?? letter.nameThai,
    myanmar: letter.nameMy,
    pronunciation: letter.roman,
    english: '',
    keywords: const [],
    tags: const [],
    audioSources: sharedAudioSources(alphabetAudioId(letter)),
  );

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.letters.length) return;
    unawaited(widget.playbackService.stop());
    setState(() => _index = next);
    unawaited(
      widget.playbackService.preload(
        _phraseFor(_letter),
        widget.appState.politeStyle,
      ),
    );
  }

  void _completeLetter(ThaiLetter letter, int stars, int? shapeScore) {
    unawaited(widget.appState.markLetterPracticed(letter.glyph, stars: stars));
    unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6));
    if (!mounted) return;
    final hasNext = _index + 1 < widget.letters.length;
    showDialog<void>(
      context: context,
      builder: (ctx) => Celebration(
        child: AlertDialog(
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                padding: const EdgeInsets.all(6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: letter.letterClass.accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    letter.glyph,
                    style: TextStyle(
                      fontSize: letter.glyph.length >= 4
                          ? 32
                          : letter.glyph.length >= 2
                          ? 40
                          : 52,
                      fontWeight: FontWeight.w800,
                      color: letter.letterClass.accentColor,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'တော်လိုက်တာ!',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 32,
                    ),
                ],
              ),
              if (shapeScore != null) ...[
                const SizedBox(height: 4),
                Text(
                  'ပုံစံတူညီမှု $shapeScore%',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                    color: const Color(0xFF14B8A6),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                '${letter.nameThai} · ${letter.nameMy}',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ထပ်ရေးမယ်'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                if (hasNext) _go(1);
              },
              child: Text(hasNext ? 'နောက်တစ်လုံး' : 'ပြီးပါပြီ'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlyphBadge(ThaiLetter letter, Color accent, double size) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size >= 60 ? 6 : 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size >= 60 ? 16 : 12),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          letter.glyph,
          style: TextStyle(
            fontSize: letter.glyph.length >= 4
                ? size * 0.36
                : letter.glyph.length >= 2
                ? size * 0.46
                : size * 0.62,
            fontWeight: FontWeight.w800,
            color: accent,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  Widget _buildTagPill(String text, {Color? dotColor}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            CircleAvatar(backgroundColor: dotColor, radius: 4),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideInfoCard(ThaiLetter letter, Color accent) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  avatar: CircleAvatar(backgroundColor: accent, radius: 6),
                  label: Text(letter.letterClass.labelMy),
                  visualDensity: VisualDensity.compact,
                ),
                if (letter.positionMy != null)
                  Chip(
                    avatar: const Icon(Icons.place_outlined, size: 16),
                    label: Text('နေရာ: ${letter.positionMy}'),
                    visualDensity: VisualDensity.compact,
                  ),
                if (letter.obsolete)
                  const Chip(
                    label: Text('ယခုခေတ် မသုံးသလောက်'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildGlyphBadge(letter, accent, 68),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        letter.nameThai,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(letter.nameMy, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        '${letter.roman} · အသံ: ${letter.soundMy}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              letter.letterClass.toneNoteMy,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (letter.exampleThai != null && letter.exampleMy != null) ...[
              const SizedBox(height: 6),
              Text(
                'ဥပမာ: ${letter.exampleThai} · ${letter.exampleMy}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ThaiPlaybackButton(
                  phrase: _phraseFor(letter),
                  appState: widget.appState,
                  playbackService: widget.playbackService,
                  label: 'အသံနားထောင်မယ်',
                  compact: true,
                ),
                const SizedBox(width: 6),
                ThaiPlaybackButton(
                  phrase: _phraseFor(letter),
                  appState: widget.appState,
                  playbackService: widget.playbackService,
                  label: 'ဖြည်းဖြည်း နားထောင်မယ်',
                  speed: 0.75,
                  compact: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactInfoCard(
    ThaiLetter letter,
    Color accent, {
    bool showToneNote = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildGlyphBadge(letter, accent, 52),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        letter.nameThai,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      _buildTagPill(
                        letter.letterClass.shortLabelMy,
                        dotColor: accent,
                      ),
                      if (letter.positionMy != null)
                        _buildTagPill('နေရာ: ${letter.positionMy}'),
                      if (letter.obsolete) _buildTagPill('မသုံးသလောက်'),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${letter.nameMy} · ${letter.soundMy}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  if (letter.exampleThai != null &&
                      letter.exampleMy != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      'ဥပမာ: ${letter.exampleThai} · ${letter.exampleMy}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ] else if (showToneNote) ...[
                    const SizedBox(height: 1),
                    Text(
                      letter.letterClass.toneNoteMy,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ThaiPlaybackButton(
                  phrase: _phraseFor(letter),
                  appState: widget.appState,
                  playbackService: widget.playbackService,
                  label: 'အသံနားထောင်မယ်',
                  compact: true,
                ),
                const SizedBox(width: 4),
                ThaiPlaybackButton(
                  phrase: _phraseFor(letter),
                  appState: widget.appState,
                  playbackService: widget.playbackService,
                  label: 'ဖြည်းဖြည်း နားထောင်မယ်',
                  speed: 0.75,
                  compact: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavButtons({bool compact = false}) {
    final style = compact
        ? const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('alphabet-prev'),
            style: style,
            onPressed: _index > 0 ? () => _go(-1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: const Text('အရင်'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('alphabet-next'),
            style: style,
            onPressed: _index + 1 < widget.letters.length ? () => _go(1) : null,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right_rounded),
            label: const Text('နောက်'),
          ),
        ),
      ],
    );
  }

  Widget _buildWritingPad(
    ThaiLetter letter,
    Color accent,
    bool practiced, {
    double? maxCanvasHeight,
    bool expandCanvas = false,
  }) {
    return ThaiWritingPad(
      glyph: letter.glyph,
      accentColor: accent,
      practiced: practiced,
      bestStars: widget.appState.letterStars(letter.glyph),
      maxCanvasHeight: maxCanvasHeight,
      expandCanvas: expandCanvas,
      onDrawingChanged: (active) {
        if (_drawing != active) {
          setState(() => _drawing = active);
        }
      },
      onCompleted: (stars, shapeScore) =>
          _completeLetter(letter, stars, shapeScore),
      onMarkPracticed: () {
        AppHaptics.light();
        unawaited(widget.appState.markLetterPracticed(letter.glyph));
        unawaited(
          LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6),
        );
      },
    );
  }

  bool _isVowel(ThaiLetter letter) =>
      letter.letterClass == ThaiLetterClass.vowelShort ||
      letter.letterClass == ThaiLetterClass.vowelLong ||
      letter.letterClass == ThaiLetterClass.vowelSpecial;

  bool _isConsonant(ThaiLetter letter) =>
      letter.letterClass == ThaiLetterClass.mid ||
      letter.letterClass == ThaiLetterClass.high ||
      letter.letterClass == ThaiLetterClass.low;

  Widget _buildModeSwitch(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: _modePill(
                context,
                key: const ValueKey('letter-mode-learn'),
                icon: Icons.menu_book_rounded,
                label: 'လေ့လာမယ်',
                selected: _mode == LetterPracticeMode.learn,
                onTap: () {
                  if (_mode == LetterPracticeMode.learn) return;
                  AppHaptics.selection();
                  setState(() => _mode = LetterPracticeMode.learn);
                },
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _modePill(
                context,
                key: const ValueKey('letter-mode-write'),
                icon: Icons.edit_rounded,
                label: 'ရေးကျင့်မယ်',
                selected: _mode == LetterPracticeMode.write,
                onTap: () {
                  if (_mode == LetterPracticeMode.write) return;
                  AppHaptics.selection();
                  setState(() => _mode = LetterPracticeMode.write);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modePill(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected
                        ? scheme.onPrimary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLearnView(
    BuildContext context,
    ThaiLetter letter,
    Color accent,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isVowel = _isVowel(letter);
    final isConsonant = _isConsonant(letter);
    final vGuide = isVowel ? vowelGuideFor(letter) : null;
    final cGuide = isConsonant ? consonantGuideFor(letter) : null;
    final tealFg = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);

    return ContentFrame(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero Card
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.topCenter,
                        radius: 1.15,
                        colors: [
                          accent.withValues(alpha: isDark ? 0.20 : 0.10),
                          scheme.surfaceContainerLow,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            vGuide?.carrierDisplay ?? letter.glyph,
                            style: const TextStyle(
                              fontSize: 66,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isVowel
                              ? '${vGuide!.soundLabelMy} (${letter.letterClass.shortLabelMy}) · ${vGuide.dottedPattern}'
                              : '${letter.nameThai} · ${letter.nameMy}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (letter.positionMy != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              'နေရာ: ${letter.positionMy}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ThaiPlaybackButton(
                              phrase: _phraseFor(letter),
                              appState: widget.appState,
                              playbackService: widget.playbackService,
                              label: 'ပုံမှန်',
                            ),
                            ThaiPlaybackButton(
                              phrase: _phraseFor(letter),
                              appState: widget.appState,
                              playbackService: widget.playbackService,
                              label: '0.75x',
                              speed: 0.75,
                              outlined: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3-badge strip for Consonants
                  if (cGuide != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _learnStatBadge(
                            context,
                            'အတန်း',
                            letter.letterClass.shortLabelMy,
                            accent: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _learnStatBadge(
                            context,
                            'ရှေ့သံ',
                            cGuide.initialMy,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _learnStatBadge(
                            context,
                            'အသတ်',
                            cGuide.finalMy,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Interactive Vowel Combiner (Phone 3)
                  if (vGuide != null && vGuide.canCombine) ...[
                    _buildVowelCombiner(context, letter, vGuide),
                    const SizedBox(height: 12),
                  ],

                  // Mouth / Memory Tip Card
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '💡 အသံထွက် & မှတ်နည်း',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: const Color(0xFFF59E0B),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            vGuide?.mouthTipMy ??
                                cGuide?.tipMy ??
                                letter.letterClass.toneNoteMy,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.48,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Myanmar-School Reading Strip for Consonants (Phone 2)
                  if (cGuide != null && !letter.obsolete) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '📚 ${cGuide.readingBaseMy}၊ ${cGuide.readingBaseMy}ာ၊ ${cGuide.readingBaseMy}ိ၊ ${cGuide.readingBaseMy}ီ ပေါင်းဖတ်နည်း',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: tealFg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            GridView.count(
                              crossAxisCount: 3,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                              childAspectRatio: 1.45,
                              children: [
                                for (final item in consonantReadingStrip(
                                  letter,
                                ))
                                  Container(
                                    decoration: BoxDecoration(
                                      color: scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: scheme.outlineVariant.withValues(
                                          alpha: 0.55,
                                        ),
                                      ),
                                    ),
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                item.thai,
                                                style: const TextStyle(
                                                  fontSize: 19,
                                                  fontWeight: FontWeight.w800,
                                                  height: 1.1,
                                                ),
                                              ),
                                              Text(
                                                item.readingMy,
                                                style: theme
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: tealFg,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Consonant Real Word Samples
                  if (cGuide != null && cGuide.samples.isNotEmpty) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '🧩 နမူနာ စကားလုံးများ',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            for (final s in cGuide.samples)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 72,
                                      child: Text(
                                        s.thai,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '${s.readingMy} (${s.meaningMy})',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Vowel Example Word Breakdown
                  if (vGuide != null &&
                      vGuide.exampleBreakdownMy.isNotEmpty) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '🧩 ဥပမာ ပေါင်းဖတ်နည်း',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: tealFg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              vGuide.exampleBreakdownMy,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (letter.exampleThai != null &&
                                letter.exampleMy != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'ဥပမာ: ${letter.exampleThai} · ${letter.exampleMy}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Go to Write CTA
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      key: const ValueKey('letter-go-write'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        AppHaptics.selection();
                        setState(() => _mode = LetterPracticeMode.write);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${vGuide?.dottedPattern ?? letter.glyph} ကို လက်နဲ့ ရေးကျင့်မယ် →',
                          maxLines: 1,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: _buildNavButtons(compact: true),
          ),
        ],
      ),
    );
  }

  Widget _buildVowelCombiner(
    BuildContext context,
    ThaiLetter vowel,
    VowelGuide guide,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final selected =
        combinerConsonants[_combinerIndex.clamp(
          0,
          combinerConsonants.length - 1,
        )];
    final result = combineConsonantWithVowel(
      selected.glyph,
      selected.baseMy,
      vowel,
    );
    final tealColor = isDark
        ? const Color(0xFF2DD4BF)
        : const Color(0xFF0F766E);
    final indigoColor = isDark ? const Color(0xFFA79BFF) : scheme.primary;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: indigoColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '✨ ဗျည်း + သရ ပေါင်းကြည့်မယ်',
              style: theme.textTheme.labelLarge?.copyWith(
                color: indigoColor,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < combinerConsonants.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Material(
                      color: i == _combinerIndex
                          ? tealColor.withValues(alpha: 0.18)
                          : scheme.surfaceContainerHighest.withValues(
                              alpha: 0.45,
                            ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: i == _combinerIndex
                              ? tealColor
                              : scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey(
                          'combiner-c-${combinerConsonants[i].glyph}',
                        ),
                        onTap: () {
                          if (i == _combinerIndex) return;
                          AppHaptics.selection();
                          setState(() => _combinerIndex = i);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Center(
                            child: Text(
                              combinerConsonants[i].glyph,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: i == _combinerIndex
                                    ? tealColor
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      selected.glyph,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: tealColor,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '+',
                        style: TextStyle(
                          fontSize: 20,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      guide.dottedPattern,
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: indigoColor,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '=',
                        style: TextStyle(
                          fontSize: 20,
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      key: const ValueKey('combiner-result'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: tealColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: tealColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                                color: indigoColor,
                              ),
                              children: [
                                if (result.prefix.isNotEmpty)
                                  TextSpan(text: result.prefix),
                                TextSpan(
                                  text: result.consonant,
                                  style: TextStyle(color: tealColor),
                                ),
                                if (result.suffix.isNotEmpty)
                                  TextSpan(text: result.suffix),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            result.readingMy,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tealColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '◌ နေရာမှာ ဗျည်းဝင်ထိုင်ပြီး အသံပေါင်းဖတ်ပါတယ်',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _learnStatBadge(
    BuildContext context,
    String label,
    String value, {
    Color? accent,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: accent == null
            ? scheme.surfaceContainerLow
            : accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: accent == null
              ? scheme.outlineVariant.withValues(alpha: 0.65)
              : accent.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final letter = _letter;
    final accent = letter.letterClass.accentColor;
    final titleGlyph = _isVowel(letter)
        ? vowelGuideFor(letter).dottedPattern
        : letter.glyph;
    return Scaffold(
      appBar: AppBar(
        title: Text('$titleGlyph  ·  ${_index + 1}/${widget.letters.length}'),
      ),
      body: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: widget.appState,
          builder: (context, _) {
            final practiced = widget.appState.isLetterPracticed(letter.glyph);
            return Column(
              children: [
                ContentFrame(child: _buildModeSwitch(context)),
                Expanded(
                  child: _mode == LetterPracticeMode.learn
                      ? _buildLearnView(context, letter, accent)
                      : LayoutBuilder(
                          builder: (context, box) {
                            final wide =
                                box.maxWidth >= 820 && box.maxHeight >= 520;
                            if (wide) {
                              final canvasHeight = (box.maxHeight - 275).clamp(
                                240.0,
                                360.0,
                              );
                              return Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 960,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 320,
                                          child: SingleChildScrollView(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _buildWideInfoCard(
                                                  letter,
                                                  accent,
                                                ),
                                                const SizedBox(height: 12),
                                                _buildNavButtons(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 24),
                                        Expanded(
                                          child: SingleChildScrollView(
                                            physics: _drawing
                                                ? const NeverScrollableScrollPhysics()
                                                : null,
                                            child: Center(
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                      maxWidth: 460,
                                                    ),
                                                child: _buildWritingPad(
                                                  letter,
                                                  accent,
                                                  practiced,
                                                  maxCanvasHeight: canvasHeight,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }

                            final textScale =
                                MediaQuery.textScalerOf(context).scale(14) / 14;
                            final fitInScreen =
                                box.maxHeight >= 560 && textScale <= 1.35;
                            if (fitInScreen) {
                              return ContentFrame(
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          8,
                                          16,
                                          10,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            _buildCompactInfoCard(
                                              letter,
                                              accent,
                                              showToneNote:
                                                  box.maxHeight >= 660,
                                            ),
                                            const SizedBox(height: 10),
                                            Expanded(
                                              child: _buildWritingPad(
                                                letter,
                                                accent,
                                                practiced,
                                                expandCanvas: true,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Divider(height: 1),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        8,
                                        16,
                                        10,
                                      ),
                                      child: _buildNavButtons(compact: true),
                                    ),
                                  ],
                                ),
                              );
                            }

                            return ContentFrame(
                              child: Column(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      physics: _drawing
                                          ? const NeverScrollableScrollPhysics()
                                          : null,
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        8,
                                        16,
                                        10,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _buildCompactInfoCard(letter, accent),
                                          const SizedBox(height: 10),
                                          _buildWritingPad(
                                            letter,
                                            accent,
                                            practiced,
                                            maxCanvasHeight: 230,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      8,
                                      16,
                                      10,
                                    ),
                                    child: _buildNavButtons(compact: true),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
