import 'dart:async';

import 'package:flutter/material.dart';

import '../data/thai_alphabet.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';
import '../widgets/thai_writing_pad.dart';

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

class _ThaiAlphabetViewState extends State<ThaiAlphabetView> {
  ThaiLetterClass? _filter;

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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: ContentFrame(
        child: AnimatedBuilder(
          animation: widget.appState,
          builder: (context, _) {
            final total = allThaiLetters.length;
            final done = allThaiLetters
                .where((l) => widget.appState.isLetterPracticed(l.glyph))
                .length;
            final filtered = _filter == null
                ? thaiConsonants
                : thaiConsonants
                      .where((l) => l.letterClass == _filter)
                      .toList(growable: false);
            return Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'ဗျည်း ၄၄ လုံး (ก–ฮ)'),
                    Tab(text: 'ဂဏန်း ၁၀ လုံး (๐–๙)'),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.secondaryContainer.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.draw_outlined, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ရေးကျင့်ပြီး $done / $total',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${((done / total) * 100).round()}%',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.start,
                              children: [
                                _filterChip(null, 'အားလုံး (44)'),
                                _filterChip(ThaiLetterClass.mid, 'အလယ် (9)'),
                                _filterChip(
                                  ThaiLetterClass.high,
                                  'အမြင့် (11)',
                                ),
                                _filterChip(ThaiLetterClass.low, 'အနိမ့် (24)'),
                              ],
                            ),
                          ),
                          Expanded(child: _letterGrid(filtered)),
                        ],
                      ),
                      _letterGrid(thaiNumerals),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _filterChip(ThaiLetterClass? value, String label) {
    final selected = _filter == value;
    final color = value?.accentColor;
    return ChoiceChip(
      avatar: color == null
          ? null
          : CircleAvatar(radius: 5, backgroundColor: color),
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _letterGrid(List<ThaiLetter> letters) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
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
                        Text(
                          letter.glyph,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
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
  }

  ThaiLetter get _letter => widget.letters[_index];

  Phrase _phraseFor(ThaiLetter letter) => Phrase(
    id: 'alpha_${letter.glyph}',
    categoryId: 'alphabet',
    thai: letter.nameThai,
    myanmar: letter.nameMy,
    pronunciation: letter.roman,
    english: '',
    keywords: const [],
    tags: const [],
  );

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.letters.length) return;
    unawaited(widget.playbackService.stop());
    setState(() => _index = next);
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
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: letter.letterClass.accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  letter.glyph,
                  style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    color: letter.letterClass.accentColor,
                    height: 1.0,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letter = _letter;
    final accent = letter.letterClass.accentColor;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${letter.glyph}  ·  ${_index + 1}/${widget.letters.length}',
        ),
      ),
      body: ContentFrame(
        child: AnimatedBuilder(
          animation: widget.appState,
          builder: (context, _) {
            final practiced = widget.appState.isLetterPracticed(letter.glyph);
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: _drawing
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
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
                                      avatar: CircleAvatar(
                                        backgroundColor: accent,
                                        radius: 6,
                                      ),
                                      label: Text(letter.letterClass.labelMy),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    if (letter.obsolete)
                                      const Chip(
                                        label: Text('ယခုခေတ် မသုံးသလောက်'),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 72,
                                      height: 72,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        letter.glyph,
                                        style: TextStyle(
                                          fontSize: 44,
                                          fontWeight: FontWeight.w800,
                                          color: accent,
                                          height: 1.0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            letter.nameThai,
                                            style: theme.textTheme.titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            letter.nameMy,
                                            style: theme.textTheme.titleSmall,
                                          ),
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
                                const SizedBox(height: 10),
                                ThaiPlaybackButton(
                                  phrase: _phraseFor(letter),
                                  appState: widget.appState,
                                  playbackService: widget.playbackService,
                                  label: 'အသံနားထောင်မယ်',
                                  compact: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ThaiWritingPad(
                          glyph: letter.glyph,
                          accentColor: accent,
                          practiced: practiced,
                          bestStars: widget.appState.letterStars(letter.glyph),
                          onDrawingChanged: (active) {
                            if (_drawing != active) {
                              setState(() => _drawing = active);
                            }
                          },
                          onCompleted: (stars, shapeScore) =>
                              _completeLetter(letter, stars, shapeScore),
                          onMarkPracticed: () {
                            unawaited(
                              widget.appState.markLetterPracticed(letter.glyph),
                            );
                            unawaited(
                              LessonSfx.playChime(
                                volume: widget.appState.audioVolume * 0.6,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('alphabet-prev'),
                          onPressed: _index > 0 ? () => _go(-1) : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                          label: const Text('အရင်'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          key: const ValueKey('alphabet-next'),
                          onPressed: _index + 1 < widget.letters.length
                              ? () => _go(1)
                              : null,
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.chevron_right_rounded),
                          label: const Text('နောက်'),
                        ),
                      ),
                    ],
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
