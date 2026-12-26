import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/alphabet_tones_audio.dart';
import '../data/thai_alphabet.dart';
import '../data/thai_alphabet_guide.dart';
import '../models/phrase.dart';
import '../services/ad_slot.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';

enum _MicroStepKind { teach, glyphToMyanmar, audioToGlyph }

class _MicroStep {
  const _MicroStep({
    required this.kind,
    required this.letter,
    this.choices = const [],
  });

  final _MicroStepKind kind;
  final ThaiLetter letter;
  final List<ThaiLetter> choices;
}

class AlphabetGuidedLessonScreen extends StatefulWidget {
  const AlphabetGuidedLessonScreen({
    required this.lesson,
    required this.allStageLessons,
    required this.stageIndex,
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final AlphabetMicroLesson lesson;
  final List<AlphabetMicroLesson> allStageLessons;
  final int stageIndex;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<AlphabetGuidedLessonScreen> createState() =>
      _AlphabetGuidedLessonScreenState();
}

class _AlphabetGuidedLessonScreenState
    extends State<AlphabetGuidedLessonScreen> {
  late final List<ThaiLetter> _letters;
  late final List<_MicroStep> _steps;
  int _stepIndex = 0;
  int _quizCount = 0;
  int _quizScore = 0;
  bool _firstTry = true;
  bool _answeredCorrect = false;
  final Set<int> _wrongIndices = {};
  bool _finished = false;
  bool _recorded = false;

  @override
  void initState() {
    super.initState();
    _letters = [
      for (final g in widget.lesson.glyphs)
        letterByGlyph(g, isVowel: widget.lesson.isVowel),
    ];
    _steps = _buildSteps();
    _preloadCurrent();
  }

  @override
  void dispose() {
    unawaited(widget.playbackService.stop());
    super.dispose();
  }

  List<_MicroStep> _buildSteps() {
    final rng = Random(widget.lesson.id.hashCode);
    final pool =
        (widget.lesson.isVowel
                ? thaiVowels.where((l) => !l.obsolete)
                : thaiConsonants.where((l) => !l.obsolete))
            .toList(growable: false);

    String choiceLabelKey(ThaiLetter letter) => widget.lesson.isVowel
        ? vowelGuideFor(letter).soundLabelMy
        : consonantGuideFor(letter).initialMy;

    List<ThaiLetter> makeChoices(ThaiLetter target, {required bool bySound}) {
      final usedKeys = <String>{
        bySound ? choiceLabelKey(target) : target.glyph,
      };
      final distractors = <ThaiLetter>[];
      final candidates = pool.where((l) => l.glyph != target.glyph).toList()
        ..shuffle(rng);
      for (final cand in candidates) {
        final key = bySound ? choiceLabelKey(cand) : cand.glyph;
        if (usedKeys.add(key)) {
          distractors.add(cand);
          if (distractors.length == 3) break;
        }
      }
      return [target, ...distractors]..shuffle(rng);
    }

    final steps = <_MicroStep>[];
    var quizIdx = 0;
    for (final letter in _letters) {
      steps.add(_MicroStep(kind: _MicroStepKind.teach, letter: letter));
      final kind = quizIdx.isEven
          ? _MicroStepKind.glyphToMyanmar
          : _MicroStepKind.audioToGlyph;
      steps.add(
        _MicroStep(
          kind: kind,
          letter: letter,
          choices: makeChoices(
            letter,
            bySound: kind == _MicroStepKind.glyphToMyanmar,
          ),
        ),
      );
      quizIdx += 1;
    }
    _quizCount = quizIdx;
    return steps;
  }

  Phrase _phraseFor(ThaiLetter letter) => Phrase(
    id: 'micro_${widget.lesson.id}_${letter.glyph}',
    categoryId: 'alphabet',
    thai: letter.spokenThai ?? letter.nameThai,
    myanmar: letter.nameMy,
    pronunciation: letter.roman,
    english: '',
    keywords: const [],
    tags: const [],
    audioSources: sharedAudioSources(alphabetAudioId(letter)),
  );

  void _preloadCurrent() {
    if (_finished || _stepIndex >= _steps.length) return;
    unawaited(
      widget.playbackService.preload(
        _phraseFor(_steps[_stepIndex].letter),
        widget.appState.politeStyle,
      ),
    );
  }

  void _advance() {
    unawaited(widget.playbackService.stop());
    if (_stepIndex + 1 >= _steps.length) {
      if (!_recorded) {
        _recorded = true;
        final pct = _quizCount == 0 ? 1.0 : _quizScore / _quizCount;
        final earnedStars = pct >= 0.85
            ? 3
            : pct >= 0.6
            ? 2
            : 1;
        for (final letter in _letters) {
          final current = widget.appState.letterStars(letter.glyph);
          final target = current > earnedStars ? current : earnedStars;
          unawaited(
            widget.appState.markLetterPracticed(letter.glyph, stars: target),
          );
        }
        AppHaptics.celebrate();
        unawaited(
          LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6),
        );
      }
      setState(() => _finished = true);
      unawaited(showQuizCompletionAd());
      return;
    }
    setState(() {
      _stepIndex += 1;
      _firstTry = true;
      _answeredCorrect = false;
      _wrongIndices.clear();
    });
    _preloadCurrent();
  }

  void _choose(int index, _MicroStep step) {
    if (_answeredCorrect || _wrongIndices.contains(index)) return;
    if (step.choices[index].glyph == step.letter.glyph) {
      setState(() {
        _answeredCorrect = true;
        if (_firstTry) _quizScore += 1;
      });
      AppHaptics.success();
      unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6));
    } else {
      AppHaptics.error();
      setState(() {
        _firstTry = false;
        _wrongIndices.add(index);
      });
    }
  }

  void _openNextStage() {
    final nextIdx = widget.stageIndex + 1;
    if (nextIdx >= widget.allStageLessons.length) {
      Navigator.pop(context);
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AlphabetGuidedLessonScreen(
          lesson: widget.allStageLessons[nextIdx],
          allStageLessons: widget.allStageLessons,
          stageIndex: nextIdx,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.titleMy)),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          child: _finished
              ? _buildSummary(context)
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value:
                                    (_stepIndex + (_answeredCorrect ? 1 : 0)) /
                                    _steps.length,
                                minHeight: 7,
                                backgroundColor: scheme.surfaceContainerHighest,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF14B8A6),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${_stepIndex + 1} / ${_steps.length}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_steps[_stepIndex].kind == _MicroStepKind.teach)
                        _buildTeachStep(context, _steps[_stepIndex])
                      else
                        _buildQuizStep(context, _steps[_stepIndex]),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildTeachStep(BuildContext context, _MicroStep step) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final letter = step.letter;
    final accent = letter.letterClass.accentColor;
    final isVowel = widget.lesson.isVowel;
    final vGuide = isVowel ? vowelGuideFor(letter) : null;
    final cGuide = isVowel ? null : consonantGuideFor(letter);
    final combo = isVowel && vGuide!.canCombine
        ? combineConsonantWithVowel('ก', 'က', letter)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(
                0xFF0D9488,
              ).withValues(alpha: isDark ? 0.18 : 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFF14B8A6).withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              isVowel ? '✨ သရအသစ်' : '✨ ဗျည်းအသစ်',
              style: theme.textTheme.labelMedium?.copyWith(
                color: isDark
                    ? const Color(0xFF5EEAD4)
                    : const Color(0xFF0F766E),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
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
                  isVowel ? vGuide!.carrierDisplay : letter.glyph,
                  style: const TextStyle(
                    fontSize: 68,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVowel
                    ? '${vGuide!.soundLabelMy} (${letter.letterClass.shortLabelMy}) · ${vGuide.dottedPattern}'
                    : '${letter.nameThai} · ${letter.nameMy}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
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
        if (!isVowel && cGuide != null)
          Row(
            children: [
              Expanded(
                child: _statTile(
                  context,
                  'အတန်း',
                  letter.letterClass.shortLabelMy,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _statTile(context, 'ရှေ့သံ', cGuide.initialMy)),
              const SizedBox(width: 8),
              Expanded(child: _statTile(context, 'အသတ်', cGuide.finalMy)),
            ],
          )
        else if (isVowel && vGuide != null)
          Row(
            children: [
              Expanded(
                child: _statTile(
                  context,
                  'အရှည်',
                  letter.letterClass.shortLabelMy,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statTile(
                  context,
                  'နေရာ',
                  letter.positionMy ?? 'သီးခြား',
                ),
              ),
              if (combo != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _statTile(
                    context,
                    'ก နဲ့ပေါင်း',
                    '${combo.combined} (${combo.readingMy})',
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: 12),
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
                  isVowel ? vGuide!.mouthTipMy : cGuide!.tipMy,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                ),
                if (isVowel && vGuide!.exampleBreakdownMy.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'ဥပမာ: ${vGuide.exampleBreakdownMy}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF5EEAD4)
                          : const Color(0xFF0F766E),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            key: const ValueKey('micro-lesson-continue'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _advance,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'နားလည်ပြီ · ဆက်မယ်',
                maxLines: 1,
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuizStep(BuildContext context, _MicroStep step) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isAudio = step.kind == _MicroStepKind.audioToGlyph;
    final isVowel = widget.lesson.isVowel;

    String displayFor(ThaiLetter l) {
      if (isAudio) {
        return isVowel ? vowelGuideFor(l).carrierDisplay : l.glyph;
      }
      return isVowel
          ? '${vowelGuideFor(l).soundLabelMy} (${l.letterClass.shortLabelMy})'
          : consonantGuideFor(l).initialMy;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFF14B8A6).withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            children: [
              Text(
                isAudio
                    ? 'အသံနားထောင်ပြီး မှန်တဲ့စာလုံး ရွေးပါ'
                    : 'ဒီစာလုံးက မြန်မာလို ဘာအသံထွက်လဲ?',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              if (isAudio)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ThaiPlaybackButton(
                      phrase: _phraseFor(step.letter),
                      appState: widget.appState,
                      playbackService: widget.playbackService,
                      label: 'အသံနားထောင်မယ်',
                    ),
                    ThaiPlaybackButton(
                      phrase: _phraseFor(step.letter),
                      appState: widget.appState,
                      playbackService: widget.playbackService,
                      label: '0.75x',
                      speed: 0.75,
                      outlined: true,
                    ),
                  ],
                )
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    isVowel
                        ? vowelGuideFor(step.letter).carrierDisplay
                        : step.letter.glyph,
                    style: const TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < step.choices.length; i++) ...[
          Builder(
            builder: (context) {
              final cand = step.choices[i];
              final isWrong = _wrongIndices.contains(i);
              final isCorrect =
                  _answeredCorrect && cand.glyph == step.letter.glyph;
              final bg = isCorrect
                  ? const Color(0xFF0D9488).withValues(alpha: 0.2)
                  : isWrong
                  ? const Color(0xFFEF4444).withValues(alpha: 0.14)
                  : scheme.surfaceContainerLow;
              final border = isCorrect
                  ? const Color(0xFF0D9488)
                  : isWrong
                  ? const Color(0xFFEF4444)
                  : scheme.outlineVariant;
              return Material(
                color: bg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: border, width: isCorrect ? 2 : 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('micro-quiz-choice-$i'),
                  onTap: () => _choose(i, step),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              displayFor(cand),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: isAudio ? 26 : 18,
                                fontWeight: FontWeight.w800,
                                color: isCorrect
                                    ? (isDark
                                          ? const Color(0xFF5EEAD4)
                                          : const Color(0xFF0F766E))
                                    : isWrong
                                    ? const Color(0xFFEF4444)
                                    : scheme.onSurface,
                              ),
                            ),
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
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        if (_answeredCorrect)
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              key: const ValueKey('micro-quiz-next'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _advance,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _stepIndex + 1 >= _steps.length
                      ? 'ရလဒ်ကြည့်မယ်'
                      : 'နောက်တစ်ခု',
                  maxLines: 1,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          )
        else if (_wrongIndices.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFEF4444).withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              'ထပ်ရွေးကြည့်ပါ — အသံကိုလည်း ပြန်နားထောင်နိုင်ပါတယ်',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFFEF4444),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _statTile(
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
        borderRadius: BorderRadius.circular(12),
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

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final pct = _quizCount == 0 ? 1.0 : _quizScore / _quizCount;
    final stars = pct >= 0.85
        ? 3
        : pct >= 0.6
        ? 2
        : 1;
    final hasNext = widget.stageIndex + 1 < widget.allStageLessons.length;
    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              '${widget.lesson.titleMy} ပြီးပါပြီ!',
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
                    i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: const Color(0xFFF59E0B),
                    size: 38,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'ပထမအကြိမ် အမှန် $_quizScore / $_quizCount',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final l in _letters)
                  Chip(
                    label: Text(
                      widget.lesson.isVowel
                          ? '${vowelGuideFor(l).carrierDisplay} (${vowelGuideFor(l).soundLabelMy})'
                          : '${l.glyph} (${consonantGuideFor(l).initialMy})',
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('ပြန်သွားမယ်', maxLines: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('micro-lesson-next-stage'),
                    onPressed: _openNextStage,
                    icon: Icon(
                      hasNext
                          ? Icons.arrow_forward_rounded
                          : Icons.check_rounded,
                      size: 18,
                    ),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        hasNext ? 'နောက်အဆင့်' : 'ပြီးပါပြီ',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ],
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
          stars >= 2 ? Celebration(child: card) : card,
          const SizedBox(height: 12),
          const InlineAdSlot(native: true),
        ],
      ),
    );
  }
}
