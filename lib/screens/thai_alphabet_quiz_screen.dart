import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../data/thai_alphabet.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';

enum AlphabetQuizScope {
  consonants('ဗျည်း'),
  vowels('သရ'),
  numerals('ဂဏန်း'),
  all('အားလုံး');

  const AlphabetQuizScope(this.labelMy);
  final String labelMy;

  List<ThaiLetter> get pool => switch (this) {
    AlphabetQuizScope.consonants => thaiConsonants,
    AlphabetQuizScope.vowels => thaiVowels,
    AlphabetQuizScope.numerals => thaiNumerals,
    AlphabetQuizScope.all => allThaiLetters,
  };
}

class ThaiAlphabetQuizScreen extends StatefulWidget {
  const ThaiAlphabetQuizScreen({
    required this.appState,
    required this.playbackService,
    this.initialScope = AlphabetQuizScope.consonants,
    this.random,
    super.key,
  });

  final AppState appState;
  final ThaiPlaybackService playbackService;
  final AlphabetQuizScope initialScope;
  final Random? random;

  @override
  State<ThaiAlphabetQuizScreen> createState() => _ThaiAlphabetQuizScreenState();
}

class _ThaiAlphabetQuizScreenState extends State<ThaiAlphabetQuizScreen> {
  static const int totalQuestions = 10;

  late final Random _rng = widget.random ?? Random();
  late AlphabetQuizScope _scope = widget.initialScope;

  late List<ThaiLetter> _targets;
  late List<ThaiLetter> _choices;
  final Set<int> _wrongIndices = {};

  int _questionIndex = 0;
  int _score = 0;
  int _streak = 0;
  int _bestStreak = 0;
  bool _firstTry = true;
  bool _answeredCorrect = false;
  bool _finished = false;
  bool _recorded = false;

  ThaiLetter get _target => _targets[_questionIndex];

  @override
  void initState() {
    super.initState();
    _startRound(_scope);
  }

  void _startRound(AlphabetQuizScope scope) {
    final pool = List<ThaiLetter>.from(scope.pool)..shuffle(_rng);
    _scope = scope;
    _targets = List.generate(totalQuestions, (i) => pool[i % pool.length]);
    _questionIndex = 0;
    _score = 0;
    _streak = 0;
    _bestStreak = 0;
    _finished = false;
    _recorded = false;
    _prepareChoices();
  }

  void _prepareChoices() {
    _wrongIndices.clear();
    _firstTry = true;
    _answeredCorrect = false;
    final target = _target;
    final distractors =
        _scope.pool.where((l) => l.glyph != target.glyph).toList()
          ..shuffle(_rng);
    _choices = [target, ...distractors.take(3)]..shuffle(_rng);
  }

  void _selectScope(AlphabetQuizScope scope) {
    if (scope == _scope && !_finished) return;
    unawaited(widget.playbackService.stop());
    setState(() => _startRound(scope));
  }

  void _choose(int index) {
    if (_answeredCorrect || _wrongIndices.contains(index)) return;
    final chosen = _choices[index];
    if (chosen.glyph == _target.glyph) {
      setState(() {
        _answeredCorrect = true;
        if (_firstTry) {
          _score += 1;
          _streak += 1;
          if (_streak > _bestStreak) _bestStreak = _streak;
        } else {
          _streak = 0;
        }
      });
      unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume * 0.6));
    } else {
      setState(() {
        _firstTry = false;
        _streak = 0;
        _wrongIndices.add(index);
      });
    }
  }

  void _nextQuestion() {
    unawaited(widget.playbackService.stop());
    if (_questionIndex + 1 >= totalQuestions) {
      if (!_recorded) {
        _recorded = true;
        unawaited(widget.appState.recordAlphabetQuiz(_score));
      }
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _questionIndex += 1;
      _prepareChoices();
    });
  }

  Phrase _phraseFor(ThaiLetter letter) => Phrase(
    id: 'alpha_quiz_${letter.glyph}',
    categoryId: 'alphabet',
    thai: letter.spokenThai ?? letter.nameThai,
    myanmar: letter.nameMy,
    pronunciation: letter.roman,
    english: '',
    keywords: const [],
    tags: const [],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('အက္ခရာ ဉာဏ်စမ်း')),
      body: ContentFrame(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  for (var i = 0; i < AlphabetQuizScope.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _ScopePill(
                        scope: AlphabetQuizScope.values[i],
                        selected: _scope == AlphabetQuizScope.values[i],
                        onTap: () => _selectScope(AlphabetQuizScope.values[i]),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              if (_finished) _buildSummary(context) else _buildQuiz(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuiz(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final target = _target;
    final accent = target.letterClass.accentColor;

    return Column(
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
                    'မေးခွန်း ${_questionIndex + 1} / $totalQuestions',
                    maxLines: 1,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_streak >= 2) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '🔥 $_streak',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFF59E0B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              '⭐ $_score',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value:
                (_questionIndex + (_answeredCorrect ? 1 : 0)) / totalQuestions,
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  'ဘယ်အက္ခရာလဲ?',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  target.nameMy,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'အသံ: ${target.soundMy}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (target.positionMy != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'နေရာ: ${target.positionMy}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ThaiPlaybackButton(
                  phrase: _phraseFor(target),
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
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 10),
                Expanded(child: _buildChoice(context, row * 2 + col)),
              ],
            ],
          ),
        ],
        const SizedBox(height: 16),
        if (_answeredCorrect) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0D9488).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF0D9488).withValues(alpha: 0.6),
              ),
            ),
            child: Text(
              'မှန်ပါတယ်! ${target.nameThai}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                color: const Color(0xFF14B8A6),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey('alpha-quiz-next'),
            onPressed: _nextQuestion,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(
              _questionIndex + 1 >= totalQuestions
                  ? 'ရလဒ်ကြည့်မယ်'
                  : 'နောက်မေးခွန်း',
            ),
          ),
        ] else if (_wrongIndices.isNotEmpty)
          Text(
            'ထပ်ကြိုးစားကြည့်ပါ',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: const Color(0xFFEF4444),
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }

  Widget _buildChoice(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final letter = _choices[index];
    final isWrong = _wrongIndices.contains(index);
    final isCorrectShown = _answeredCorrect && letter.glyph == _target.glyph;

    final bg = isCorrectShown
        ? const Color(0xFF0D9488).withValues(alpha: 0.2)
        : isWrong
        ? const Color(0xFFEF4444).withValues(alpha: 0.14)
        : scheme.surfaceContainerLow;
    final border = isCorrectShown
        ? const Color(0xFF0D9488)
        : isWrong
        ? const Color(0xFFEF4444)
        : scheme.outlineVariant;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border, width: isCorrectShown ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('alpha-quiz-choice-$index'),
        onTap: () => _choose(index),
        child: SizedBox(
          height: 108,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(10),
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
                    color: isCorrectShown
                        ? const Color(0xFF14B8A6)
                        : isWrong
                        ? const Color(0xFFEF4444)
                        : scheme.onSurface,
                    height: 1.05,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final stars = _score >= 9
        ? 3
        : _score >= 7
        ? 2
        : 1;
    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              _score >= 7
                  ? 'တော်လိုက်တာ!'
                  : 'ကောင်းကောင်း လေ့ကျင့်နိုင်ခဲ့တယ်!',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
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
            const SizedBox(height: 14),
            Text(
              'ပထမအကြိမ် အမှန် $_score / $totalQuestions',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text('အများဆုံး ဆက်တိုက် $_bestStreak'),
            const SizedBox(height: 4),
            Text(
              'စံချိန်အကောင်းဆုံး '
              '${widget.appState.alphabetQuizBest} / $totalQuestions',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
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
                    key: const ValueKey('alpha-quiz-replay'),
                    onPressed: () => setState(() => _startRound(_scope)),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('ထပ်ကစားမယ်', maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return _score >= 7 ? Celebration(child: card) : card;
  }
}

class _ScopePill extends StatelessWidget {
  const _ScopePill({
    required this.scope,
    required this.selected,
    required this.onTap,
  });

  final AlphabetQuizScope scope;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? const Color(0xFF0D9488) : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected ? const Color(0xFF0D9488) : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('alpha-quiz-scope-${scope.name}'),
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  scope.labelMy,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? Colors.white : scheme.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
