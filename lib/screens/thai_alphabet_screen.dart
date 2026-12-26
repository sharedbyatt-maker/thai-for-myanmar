import 'dart:async';

import 'package:flutter/material.dart';

import '../data/alphabet_tones_audio.dart';
import '../data/thai_alphabet.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';
import '../widgets/thai_writing_pad.dart';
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

  void _openPractice(List<ThaiLetter> letters, int index) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ThaiLetterPracticeScreen(
          letters: letters,
          initialIndex: index,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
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
              ? thaiConsonants
              : thaiConsonants
                    .where((l) => l.letterClass == _consonantFilter)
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
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: _letterSliverGrid(switch (_section) {
                          _AlphabetSection.vowels => filteredVowels,
                          _AlphabetSection.numerals => thaiNumerals,
                          _ => filteredConsonants,
                        }),
                      ),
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
                      Text(
                        '$pct%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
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
        onTap: onSelected,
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

  Widget _letterSliverGrid(List<ThaiLetter> letters) {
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
        final stars = widget.appState.letterStars(letter.glyph);
        final color = letter.letterClass.accentColor;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('alphabet-card-${letter.glyph}'),
            onTap: () => _openPractice(letters, index),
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
                            letter.glyph,
                            style: TextStyle(
                              fontSize: letter.glyph.length >= 4
                                  ? 24
                                  : letter.glyph.length >= 2
                                  ? 28
                                  : 34,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          letter.soundMy,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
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

class ThaiLetterPracticeScreen extends StatefulWidget {
  const ThaiLetterPracticeScreen({
    required this.letters,
    required this.initialIndex,
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final List<ThaiLetter> letters;
  final int initialIndex;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<ThaiLetterPracticeScreen> createState() =>
      _ThaiLetterPracticeScreenState();
}

class _ThaiLetterPracticeScreenState extends State<ThaiLetterPracticeScreen> {
  late int _index;
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.letters.length - 1);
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
        unawaited(widget.appState.markLetterPracticed(letter.glyph));
        unawaited(
          LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final letter = _letter;
    final accent = letter.letterClass.accentColor;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${letter.glyph}  ·  ${_index + 1}/${widget.letters.length}',
        ),
      ),
      body: SafeArea(
        top: false,
        child: AnimatedBuilder(
          animation: widget.appState,
          builder: (context, _) {
            final practiced = widget.appState.isLetterPracticed(letter.glyph);
            return LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 820 && box.maxHeight >= 520;
                if (wide) {
                  final canvasHeight = (box.maxHeight - 235).clamp(
                    240.0,
                    360.0,
                  );
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 320,
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildWideInfoCard(letter, accent),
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
                                    constraints: const BoxConstraints(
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
                final fitInScreen = box.maxHeight >= 560 && textScale <= 1.35;
                if (fitInScreen) {
                  return ContentFrame(
                    child: Column(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildCompactInfoCard(
                                  letter,
                                  accent,
                                  showToneNote: box.maxHeight >= 660,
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
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                          child: _buildNavButtons(compact: true),
                        ),
                      ],
                    ),
                  );
                }

                // Scrollable fallback for tiny screens or enlarged text.
                return ContentFrame(
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          physics: _drawing
                              ? const NeverScrollableScrollPhysics()
                              : null,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: _buildNavButtons(compact: true),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
