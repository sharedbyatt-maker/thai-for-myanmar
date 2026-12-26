import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/alphabet_tones_audio.dart';
import '../data/thai_tones.dart';
import '../models/phrase.dart';
import '../services/ad_slot.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';

class ThaiTonesScreen extends StatefulWidget {
  const ThaiTonesScreen({
    required this.appState,
    required this.playbackService,
    this.initialTab = 0,
    this.random,
    super.key,
  });

  final AppState appState;
  final ThaiPlaybackService playbackService;
  final int initialTab;
  final Random? random;

  @override
  State<ThaiTonesScreen> createState() => _ThaiTonesScreenState();
}

class _ThaiTonesScreenState extends State<ThaiTonesScreen> {
  late final Random _rng = widget.random ?? Random();
  late List<_ToneQuestion> _questions;

  int _index = 0;
  int _score = 0;
  bool _firstTry = true;
  bool _answeredCorrect = false;
  bool _finished = false;
  bool _recorded = false;
  final Set<int> _wrongIndices = {};

  @override
  void initState() {
    super.initState();
    _startQuiz();
  }

  void _startQuiz() {
    final sets = List<ThaiMinimalPairSet>.from(thaiMinimalPairs)..shuffle(_rng);
    _questions = [
      for (final set in sets)
        _ToneQuestion(set: set, targetIndex: _rng.nextInt(set.words.length)),
    ];
    _index = 0;
    _score = 0;
    _firstTry = true;
    _answeredCorrect = false;
    _finished = false;
    _recorded = false;
    _wrongIndices.clear();
    _preloadCurrent();
  }

  void _preloadCurrent() {
    if (_questions.isEmpty || _index >= _questions.length) return;
    final q = _questions[_index];
    final target = q.set.words[q.targetIndex];
    unawaited(
      widget.playbackService.preload(
        _phraseFor('tone_q_$_index', target.thai, target.myanmar, target.roman),
        widget.appState.politeStyle,
      ),
    );
  }

  Phrase _phraseFor(String id, String thai, String myanmar, String roman) =>
      Phrase(
        id: id,
        categoryId: 'tones',
        thai: thai,
        myanmar: myanmar,
        pronunciation: roman,
        english: '',
        keywords: const [],
        tags: const [],
        audioSources: sharedAudioSources(toneAudioId(thai)),
      );

  void _choose(int choiceIndex) {
    if (_answeredCorrect || _wrongIndices.contains(choiceIndex)) return;
    final q = _questions[_index];
    if (choiceIndex == q.targetIndex) {
      setState(() {
        _answeredCorrect = true;
        if (_firstTry) _score += 1;
      });
      AppHaptics.success();
      unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6));
    } else {
      AppHaptics.error();
      setState(() {
        _firstTry = false;
        _wrongIndices.add(choiceIndex);
      });
    }
  }

  void _nextQuestion() {
    unawaited(widget.playbackService.stop());
    if (_index + 1 >= _questions.length) {
      if (!_recorded) {
        _recorded = true;
        unawaited(widget.appState.recordToneQuiz(_score));
      }
      AppHaptics.celebrate();
      setState(() => _finished = true);
      unawaited(showQuizCompletionAd());
      return;
    }
    setState(() {
      _index += 1;
      _firstTry = true;
      _answeredCorrect = false;
      _wrongIndices.clear();
    });
    _preloadCurrent();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ထိုင်းအသံ ၅ မျိုး'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'အသံ ၅ မျိုး & နှိုင်းယှဉ်'),
              Tab(text: 'အသံခွဲ ဉာဏ်စမ်း'),
            ],
          ),
        ),
        body: ContentFrame(
          child: TabBarView(
            children: [_buildGuideTab(context), _buildQuizTab(context)],
          ),
        ),
      ),
    );
  }

  Widget _buildGuideTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: buildThaiTonesGuideItems(
        context,
        appState: widget.appState,
        playbackService: widget.playbackService,
      ),
    );
  }

  Widget _buildQuizTab(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (_finished) {
      final stars = _score >= 7
          ? 3
          : _score >= 5
          ? 2
          : 1;
      final summary = Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _score >= 6
                    ? 'နားထောင်အား ကောင်းလိုက်တာ!'
                    : 'ဆက်လေ့ကျင့်ကြမယ်!',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < stars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 36,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'ပထမအကြိမ် အမှန် $_score / ${_questions.length}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'စံချိန်အကောင်းဆုံး '
                '${widget.appState.toneQuizBest} / ${_questions.length}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const ValueKey('tone-quiz-replay'),
                onPressed: () => setState(_startQuiz),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('ထပ်စမ်းမယ်'),
              ),
            ],
          ),
        ),
      );
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _score >= 6 ? Celebration(child: summary) : summary,
            const SizedBox(height: 12),
            const InlineAdSlot(native: true),
          ],
        ),
      );
    }

    final q = _questions[_index];
    final target = q.set.words[q.targetIndex];
    final isDark = theme.brightness == Brightness.dark;
    final scoreFg = isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309);

    Widget buildHeader() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'မေးခွန်း ${_index + 1} / ${_questions.length}',
                    maxLines: 1,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: Color(0xFFF59E0B),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '$_score',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scoreFg,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: (_index + (_answeredCorrect ? 1 : 0)) / _questions.length,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF14B8A6)),
          ),
        ),
      ],
    );

    Widget buildHeroCard({required bool expandContent}) {
      final inner = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(
                0xFF0D9488,
              ).withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFF14B8A6).withValues(alpha: 0.42),
              ),
            ),
            child: Text(
              q.set.titleMy,
              style: theme.textTheme.labelMedium?.copyWith(
                color: isDark
                    ? const Color(0xFF5EEAD4)
                    : const Color(0xFF0F766E),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'ဘယ်စကားလုံး အသံလဲ?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ThaiPlaybackButton(
                phrase: _phraseFor(
                  'tone_q_$_index',
                  target.thai,
                  target.myanmar,
                  target.roman,
                ),
                appState: widget.appState,
                playbackService: widget.playbackService,
                label: 'အသံနားထောင်မယ်',
              ),
              ThaiPlaybackButton(
                phrase: _phraseFor(
                  'tone_q_$_index',
                  target.thai,
                  target.myanmar,
                  target.roman,
                ),
                appState: widget.appState,
                playbackService: widget.playbackService,
                label: 'ဖြည်းဖြည်း နားထောင်မယ်',
                speed: 0.75,
                compact: true,
              ),
            ],
          ),
        ],
      );
      return Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topCenter,
            radius: 1.15,
            colors: [
              const Color(0xFF0D9488).withValues(alpha: isDark ? 0.14 : 0.08),
              scheme.surfaceContainerLow,
            ],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: const Color(0xFF14B8A6).withValues(alpha: 0.32),
          ),
        ),
        child: expandContent
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: inner,
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 20,
                ),
                child: inner,
              ),
      );
    }

    Widget buildChoices() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < q.set.words.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final word = q.set.words[i];
              final info = toneInfoFor(word.toneId);
              final isWrong = _wrongIndices.contains(i);
              final isCorrect = _answeredCorrect && i == q.targetIndex;
              return Material(
                color: isCorrect
                    ? const Color(0xFF0D9488).withValues(alpha: 0.18)
                    : isWrong
                    ? const Color(0xFFEF4444).withValues(alpha: 0.14)
                    : scheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isCorrect
                        ? const Color(0xFF0D9488)
                        : isWrong
                        ? const Color(0xFFEF4444)
                        : scheme.outlineVariant,
                    width: isCorrect ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('tone-quiz-choice-$i'),
                  onTap: () => _choose(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                word.myanmar,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _answeredCorrect
                                    ? '${word.thai} · ${info.shortMy}'
                                    : word.thai,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: _answeredCorrect
                                      ? info.color
                                      : scheme.onSurfaceVariant,
                                  fontWeight: _answeredCorrect
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isCorrect)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF0D9488),
                          )
                        else if (isWrong)
                          const Icon(
                            Icons.cancel_rounded,
                            color: Color(0xFFEF4444),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );

    Widget buildFooterSlot() {
      if (_answeredCorrect) {
        return SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const ValueKey('tone-quiz-next'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _nextQuestion,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _index + 1 >= _questions.length
                    ? 'ရလဒ်ကြည့်မယ်'
                    : 'နောက်မေးခွန်း',
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        );
      }
      if (_wrongIndices.isNotEmpty) {
        return Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFEF4444).withValues(alpha: 0.55),
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'အသံကို ပြန်နားထောင်ပြီး ထပ်ရွေးကြည့်ပါ',
                maxLines: 1,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFFEF4444),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        );
      }
      return Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'အသံနားထောင်ပြီး မှန်တဲ့စကားလုံး ရွေးပါ',
              maxLines: 1,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox.expand(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final minHeight = q.set.words.length >= 4 ? 660 : 580;
          final useScrollFallback =
              constraints.maxHeight < minHeight || textScale > 1.35;
          if (useScrollFallback) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  buildHeader(),
                  const SizedBox(height: 14),
                  buildHeroCard(expandContent: false),
                  const SizedBox(height: 14),
                  buildChoices(),
                  const SizedBox(height: 12),
                  buildFooterSlot(),
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildHeader(),
                const SizedBox(height: 14),
                Expanded(child: buildHeroCard(expandContent: true)),
                const SizedBox(height: 14),
                buildChoices(),
                const SizedBox(height: 12),
                buildFooterSlot(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ToneQuestion {
  const _ToneQuestion({required this.set, required this.targetIndex});
  final ThaiMinimalPairSet set;
  final int targetIndex;
}

class _PitchCurvePainter extends CustomPainter {
  const _PitchCurvePainter({required this.points, required this.color});

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height * 0.5),
      Offset(size.width, size.height * 0.5),
      guide,
    );

    if (points.length < 2) return;
    final scaled = [
      for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
    ];
    final path = Path()..moveTo(scaled.first.dx, scaled.first.dy);
    for (var i = 1; i < scaled.length - 1; i++) {
      final mid = (scaled[i] + scaled[i + 1]) * 0.5;
      path.quadraticBezierTo(scaled[i].dx, scaled[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(scaled.last.dx, scaled.last.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(scaled.last, 3.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PitchCurvePainter old) =>
      old.color != color || old.points != points;
}

Phrase _tonePhraseFor(String id, String thai, String myanmar, String roman) =>
    Phrase(
      id: id,
      categoryId: 'tones',
      thai: thai,
      myanmar: myanmar,
      pronunciation: roman,
      english: '',
      keywords: const [],
      tags: const [],
      audioSources: sharedAudioSources(toneAudioId(thai)),
    );

/// Builds the 5 Thai Tone pitch-curve cards and minimal pair comparisons
/// shared between [ThaiTonesScreen] and the inline Alphabet `အသံ` section.
List<Widget> buildThaiTonesGuideItems(
  BuildContext context, {
  required AppState appState,
  required ThaiPlaybackService playbackService,
}) {
  final theme = Theme.of(context);
  return [
    Text(
      'အသံ ၅ မျိုး ပုံစံ',
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
    const SizedBox(height: 8),
    for (final tone in thaiTones) ...[
      _buildToneGuideCard(
        context,
        tone: tone,
        appState: appState,
        playbackService: playbackService,
      ),
      const SizedBox(height: 10),
    ],
    const SizedBox(height: 8),
    Text(
      'အသံဆင်တူ စကားလုံးတွဲများ',
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
    const SizedBox(height: 4),
    Text(
      'တစ်လုံးချင်း ဆက်တိုက်နှိပ်ပြီး အသံကွာခြားချက်ကို နားထောင်ပါ။',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
    const SizedBox(height: 10),
    for (final pair in thaiMinimalPairs) ...[
      _buildToneMinimalPairCard(
        context,
        pair: pair,
        appState: appState,
        playbackService: playbackService,
      ),
      const SizedBox(height: 10),
    ],
  ];
}

Widget _buildToneGuideCard(
  BuildContext context, {
  required ThaiToneInfo tone,
  required AppState appState,
  required ThaiPlaybackService playbackService,
}) {
  final theme = Theme.of(context);
  return Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 68,
                height: 40,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: tone.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CustomPaint(
                  painter: _PitchCurvePainter(
                    points: tone.pitchPoints,
                    color: tone.color,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tone.nameThai,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tone.color,
                      ),
                    ),
                    Text(
                      tone.nameMy,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      tone.markMy,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ThaiPlaybackButton(
                    phrase: _tonePhraseFor(
                      'tone_${tone.id.name}',
                      tone.exampleThai,
                      tone.exampleMy,
                      tone.exampleRoman,
                    ),
                    appState: appState,
                    playbackService: playbackService,
                    label: 'အသံနားထောင်မယ်',
                    compact: true,
                  ),
                  const SizedBox(width: 4),
                  ThaiPlaybackButton(
                    phrase: _tonePhraseFor(
                      'tone_${tone.id.name}',
                      tone.exampleThai,
                      tone.exampleMy,
                      tone.exampleRoman,
                    ),
                    appState: appState,
                    playbackService: playbackService,
                    label: 'ဖြည်းဖြည်း နားထောင်မယ်',
                    speed: 0.75,
                    compact: true,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tone.tipMy, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            'ဥပမာ: ${tone.exampleThai} (${tone.exampleRoman}) · '
            '${tone.exampleMy}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildToneMinimalPairCard(
  BuildContext context, {
  required ThaiMinimalPairSet pair,
  required AppState appState,
  required ThaiPlaybackService playbackService,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pair.titleMy,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            pair.noteMy,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < pair.words.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            Builder(
              builder: (context) {
                final word = pair.words[i];
                final info = toneInfoFor(word.toneId);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  word.thai,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: info.color.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    info.shortMy,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: info.color,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${word.myanmar} · ${word.roman}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ThaiPlaybackButton(
                            phrase: _tonePhraseFor(
                              'pair_${pair.id}_$i',
                              word.thai,
                              word.myanmar,
                              word.roman,
                            ),
                            appState: appState,
                            playbackService: playbackService,
                            label: 'အသံနားထောင်မယ်',
                            compact: true,
                          ),
                          const SizedBox(width: 4),
                          ThaiPlaybackButton(
                            phrase: _tonePhraseFor(
                              'pair_${pair.id}_$i',
                              word.thai,
                              word.myanmar,
                              word.roman,
                            ),
                            appState: appState,
                            playbackService: playbackService,
                            label: 'ဖြည်းဖြည်း နားထောင်မယ်',
                            speed: 0.75,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    ),
  );
}
