import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../learning/course_catalog.dart';
import '../learning/course_progress.dart';
import '../learning/thai_tone_cue.dart';
import '../learning/course_insights.dart';
import '../learning/course_practice.dart';
import '../widgets/lesson_answer_feedback.dart';
import '../widgets/playful_components.dart';
import '../learning/review_card.dart';
import '../services/ad_slot.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/lesson_sfx.dart';
import '../services/thai_playback_service.dart';
import '../widgets/celebration.dart';
import '../widgets/lesson_preview.dart';
import '../widgets/bonus_practice.dart';

class CourseLessonScreen extends StatefulWidget {
  const CourseLessonScreen({
    required this.course,
    required this.unit,
    required this.lesson,
    required this.appState,
    required this.playbackService,
    super.key,
  });
  final CourseCatalog course;
  final CourseUnit unit;
  final CourseLesson lesson;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  @override
  State<CourseLessonScreen> createState() => _CourseLessonScreenState();
}

class _CourseLessonScreenState extends State<CourseLessonScreen> {
  late final String _style;
  late final List<Map<String, dynamic>> _steps;
  int _index = 0, _generation = 0, _attempts = 0, _replays = 0;
  int _partRequest = 0;
  bool _heard = false,
      _busy = false,
      _text = false,
      _hint = false,
      _answered = false,
      _correct = false,
      _finished = false,
      _memoryRecorded = false;
  bool _showThai = false;
  bool _moving = false;
  int _earnedXp = 0;
  final List<CourseLine> _missedLines = [];
  late final DateTime _sessionDay;
  late final int _goalBefore;
  bool _unitJustCompleted = false;
  final _name = TextEditingController();
  String? _selected;
  String? _feedback;
  List<CourseLine> _options = [];
  List<int> _order = [], _selectedParts = [];
  Map<String, dynamic> get _step => _steps[_index];
  CourseLine? get _line => widget.course.lines[_step['line']];
  String get _kind => _step['kind'] as String;
  String get _lessonId => widget.lesson.id;
  bool get _pilot => CoursePractice.enabled(widget.unit);
  bool get _supported =>
      _kind == 'gap' || _kind == 'reply' || _kind == 'situation';
  CourseLine? get _prompt => widget.course.lines[_step['prompt']];
  String? get _gapAnswer =>
      _kind == 'gap' ? _line!.parts(_style)[_step['gapIndex'] as int] : null;
  bool get _needsSelection => _kind == 'choice' || _supported;
  bool get _canCheck => _kind == 'build'
      ? _selectedParts.length == _line!.parts(_style).length
      : _selected != null &&
            (_kind == 'gap' || _kind == 'situation' || _heard || _text);

  @override
  void initState() {
    super.initState();
    _style = widget.appState.politeStyle;
    final now = DateTime.now();
    _sessionDay = now;
    _goalBefore = widget.appState.learning.practiceOn(now);
    final due =
        widget.appState.learning.course.memory.entries
            .where(
              (e) =>
                  e.value.isDue(now) && widget.course.lines.containsKey(e.key),
            )
            .toList()
          ..sort((a, b) => a.value.due.compareTo(b.value.due));
    // Stable base steps retain resume positions; review is inserted only on a fresh run.
    final cursor = widget.appState.learning.course.cursors[_lessonId] ?? 0;
    final baseSteps = CoursePractice.steps(widget.unit, widget.lesson);
    final bookmark = widget.appState.learning.course.stepBookmarks[_lessonId];
    final hasBookmark =
        bookmark != null && baseSteps.any((s) => s['pilotKey'] == bookmark);
    final resuming = cursor > 0 || hasBookmark;
    final probe = widget.course.dueUnitProbe(
      widget.appState.learning.course,
      now,
    );
    _steps = [
      if (!resuming && probe != null) probe,
      if (!resuming)
        ...due
            .take(2)
            .map(
              (e) => <String, dynamic>{
                'kind': 'choice',
                'line': e.key,
                'review': true,
              },
            ),
      ...baseSteps,
    ];
    _index = resuming
        ? CoursePractice.resumeIndex(baseSteps, cursor, bookmark)
        : 0;
    _prepare();
  }

  Set<String> _known() {
    final ids = <String>{};
    for (final u in widget.course.units) {
      for (final lesson in u.lessons) {
        if (lesson.id == _lessonId ||
            widget.appState.learning.course.completed.containsKey(lesson.id)) {
          final steps = lesson.id == _lessonId
              ? _steps.take(_index + 1)
              : lesson.steps;
          for (final s in steps) {
            if (s['kind'] == 'teach' || s['kind'] == 'notice') {
              if (s['line'] is String) ids.add(s['line'] as String);
            }
          }
        }
      }
    }
    return ids;
  }

  void _prepare() {
    _generation++;
    _attempts = 0;
    _replays = 0;
    _heard = false;
    _busy = false;
    _text = false;
    _hint = _showThai;
    _answered = false;
    _correct = false;
    _memoryRecorded = false;
    _selected = null;
    _feedback = null;
    _selectedParts = [];
    final line = _line;
    if (line != null) {
      final unit = widget.course.units.firstWhere(
        (u) => u.models.contains(line.id),
        orElse: () => widget.unit,
      );
      final known = _known()..add(line.id);
      _options =
          widget.course
              .choices(unit, line)
              .where((v) => known.contains(v.id))
              .toList()
            ..shuffle();
      if (_kind == 'reply' ||
          _kind == 'situation' ||
          _step['options'] is List) {
        final candidates =
            List<String>.from(
                  _step['options'] as List? ??
                      ['c2_u01_01', 'c2_u01_02', 'c2_u01_03'],
                )
                .where((id) => _supported || known.contains(id))
                .map((id) => widget.course.lines[id]!)
                .toList();
        final meanings = {line.myFor(_style)};
        _options = [
          line,
          ...candidates.where((v) => meanings.add(v.myFor(_style))).take(3),
        ]..shuffle();
      } else if (_kind == 'gap') {
        final ids = {
          _gapAnswer!,
          if (_step['gapAlternateLine'] is String)
            widget.course.lines[_step['gapAlternateLine']]!.parts(
              _style,
            )[_step['gapAlternatePart'] as int]
          else if (_step['gapAlternatives'] is List)
            ...List<String>.from(_step['gapAlternatives'] as List)
          else if (_step['gapDistractorIndices'] is List)
            for (final index in _step['gapDistractorIndices'] as List)
              line.parts(_style)[index as int]
          else ...[
            widget.course.lines['c2_u01_03']!.parts(_style)[2],
            line.parts(_style)[1],
          ],
        };
        _options = ids.map((id) => widget.course.lines[id]!).toList()
          ..shuffle();
      }
      _order = List.generate(line.parts(_style).length, (i) => i)..shuffle();
      unawaited(widget.playbackService.preload(line.phrase(_style), _style));
    }
  }

  Future<void> _playBuildPart(CourseLine part) async {
    final phrase = part.phrase(_style);
    final volume = widget.appState.audioVolume;
    if (_busy ||
        _moving ||
        volume == 0 ||
        !widget.playbackService.hasBundledAudio(phrase, _style)) {
      return;
    }
    final generation = _generation;
    final request = ++_partRequest;
    await widget.playbackService.setVolume(volume);
    if (!mounted ||
        _moving ||
        generation != _generation ||
        request != _partRequest) {
      return;
    }
    // Use the shared player's latest-request cancellation without setting
    // listening evidence or blocking another chip selection.
    await widget.playbackService.playThai(phrase, _style);
  }

  Future<void> _play(CourseLine line, {double speed = 1}) async {
    if (_busy || widget.appState.audioVolume == 0) {
      return;
    }
    final generation = _generation;
    _partRequest++;
    setState(() => _busy = true);
    await widget.playbackService.setVolume(widget.appState.audioVolume);
    if (!mounted || generation != _generation) return;
    final result = await widget.playbackService.playThai(
      line.phrase(_style),
      _style,
      speed: speed,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _busy = false;
      if (result == ThaiPlaybackResult.cancelled) return;
      if (result == ThaiPlaybackResult.audioAsset ||
          result == ThaiPlaybackResult.spoken) {
        _feedback = null;
        _heard = true;
        _replays++;
      } else {
        _feedback = 'အသံမရသေးပါ။ စာသားနဲ့ ဆက်လေ့ကျင့်နိုင်ပါတယ်။';
      }
    });
  }

  void _check() {
    if (_answered || _line == null) return;
    if (_needsSelection && !_canCheck) return;
    final parts = _line!.parts(_style);
    if (_kind == 'build' && _selectedParts.length != parts.length) return;
    final correct = _kind == 'build'
        ? List.generate(parts.length, (i) => i).join(',') ==
              _selectedParts.join(',')
        : _selected == (_kind == 'gap' ? _gapAnswer : _line!.id);
    _attempts++;
    if (correct && _step['probeUnit'] is String && _step['probeStage'] is int) {
      widget.appState.learning.course.probeStages[_step['probeUnit']
              as String] =
          _step['probeStage'] as int;
    }
    widget.appState.learning.course.event({
      'lesson': _lessonId,
      'line': _line!.id,
      'kind': _kind,
      'at': DateTime.now().toUtc().toIso8601String(),
      'correct': correct,
      'firstAttempt': _attempts == 1,
      'attempt': _attempts,
      'assisted': _supported || _kind == 'build' || _hint || _text,
      'listened': !_supported && _heard && !_text,
      if (_kind == 'reply') ...{
        'prompt': _step['prompt'],
        'promptListened': _heard && !_text,
      },
      'replays': _replays,
      if (_step['probeUnit'] != null) 'probeUnit': _step['probeUnit'],
    });
    if (_kind == 'choice' && _heard && !_text && !_hint && !_memoryRecorded) {
      final memory = widget.appState.learning.course.memory;
      memory[_line!.id] =
          (memory[_line!.id] ?? ReviewCard.initial(DateTime.now())).review(
            correct ? 4 : 2,
            DateTime.now(),
          );
      _memoryRecorded = true;
    }
    if (correct) {
      widget.appState.learning.course.recordPractice(
        _lessonId,
        _line!.id,
        _kind,
        DateTime.now(),
      );
    }
    unawaited(widget.appState.saveCourse());
    if (correct) {
      AppHaptics.success();
      unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume * .45));
    } else {
      AppHaptics.error();
    }
    setState(() {
      _answered = true;
      _correct = correct;
      if (!correct && _missedLines.every((l) => l.id != _line!.id)) {
        _missedLines.add(_line!);
      }
      _feedback = correct
          ? (_text ? 'စာသားလေ့ကျင့်မှု မှန်ပါတယ်။' : 'မှန်ပါတယ်။')
          : 'မကိုက်သေးပါ။ အပိုင်းတွေကို ပြန်ကြည့်ပြီး စမ်းပါ။';
    });
  }

  Future<void> _next() async {
    if (_busy || _moving || _finished) return;
    _moving = true;
    unawaited(widget.playbackService.stop());
    if (_index + 1 == _steps.length) {
      final now = DateTime.now();
      final alreadyDone = widget.appState.learning.course.completed.containsKey(
        _lessonId,
      );
      final boosted = widget.appState.isXpBoostActive(now);
      _earnedXp = alreadyDone ? 0 : CourseProgress.lessonXp * (boosted ? 2 : 1);
      final wasUnitDone = widget.unit.lessons.every(
        (l) => widget.appState.learning.course.completed.containsKey(l.id),
      );
      widget.appState.learning.course.finish(_lessonId, now, boosted: boosted);
      _unitJustCompleted =
          !wasUnitDone &&
          widget.unit.lessons.every(
            (l) => widget.appState.learning.course.completed.containsKey(l.id),
          );
      await widget.appState.saveCourse();
      if (!mounted) return;
      if (_earnedXp > 0) {
        await showLessonCompletionAd(
          context,
          completedLessons: widget.appState.learning.course.completed.length,
          onReward: _bonusLines.length >= 2 ? _showBonusPractice : null,
        );
      }
      if (mounted) {
        preloadLessonAds();
        AppHaptics.celebrate();
        unawaited(LessonSfx.playChime(volume: widget.appState.audioVolume));
        setState(() {
          _finished = true;
          _moving = false;
          _generation++;
        });
      }
      return;
    }
    // Persist the base-step position, not the temporary inserted-review offset.
    final reviewCount = _steps.where((s) => s['review'] == true).length;
    final next = _steps[_index + 1];
    widget.appState.learning.course.cursors[_lessonId] =
        next['baseIndex'] is int
        ? next['baseIndex'] as int
        : max(0, _index + 1 - reviewCount);
    if (next['pilotKey'] is String) {
      widget.appState.learning.course.stepBookmarks[_lessonId] =
          next['pilotKey'] as String;
    }
    await widget.appState.saveCourse();
    if (mounted) {
      setState(() {
        _moving = false;
        _index++;
        _prepare();
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _generation++;
    unawaited(widget.playbackService.stop());
    super.dispose();
  }

  Widget _audio(CourseLine line) {
    final ready = widget.playbackService.hasBundledAudio(
      line.phrase(_style),
      _style,
    );
    final canPlay = !_busy && widget.appState.audioVolume > 0;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.tonalIcon(
          key: ValueKey('course-audio-${line.id}'),
          onPressed: !canPlay ? null : () => _play(line),
          icon: Icon(_busy ? Icons.hourglass_top : Icons.volume_up_rounded),
          label: Text(ready ? 'ပုံမှန်' : 'ထိုင်းအသံဖြင့် ဖတ်မယ်'),
        ),
        OutlinedButton.icon(
          key: ValueKey('course-audio-slow-${line.id}'),
          onPressed: canPlay ? () => _play(line, speed: 0.8) : null,
          icon: const Icon(Icons.volume_down_rounded),
          label: const Text('ဖြည်းဖြည်း'),
        ),
        if (widget.appState.audioVolume == 0)
          const Text('ဆက်တင်မှာ အသံအတိုးအကျယ် မြှင့်ပါ။'),
      ],
    );
  }

  Widget _partAudioControls(CourseLine part) {
    final canPlay = !_busy && widget.appState.audioVolume > 0;
    return IconButton(
      key: ValueKey('course-part-audio-normal-${part.id}'),
      tooltip: 'ပုံမှန်',
      onPressed: canPlay ? () => _play(part) : null,
      icon: const Icon(Icons.volume_up_outlined),
    );
  }

  Widget _thaiWithPronunciation(
    CourseLine line, {
    TextStyle? style,
    TextAlign? textAlign,
  }) {
    final pronunciation = line.romanized(_style);
    final pronunciationStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(fontSize: 14, height: 1.35);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: textAlign == TextAlign.center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(line.thai(_style), style: style, textAlign: textAlign),
        if (pronunciation.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              pronunciation,
              textAlign: textAlign,
              style: pronunciationStyle,
            ),
          ),
        if (textAlign == TextAlign.center)
          if (ThaiToneCue.cueFor(line.thai(_style)) case final cue?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                cue,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
      ],
    );
  }

  String _partMeaning(CourseLine part, {bool teaching = false}) =>
      switch (part.thai(_style)) {
        'ครับ' => 'ခင်ဗျာ ( ယဉ်ကျေးအဆုံးသတ် )',
        'ค่ะ' || 'คะ' => 'ရှင့် ( ယဉ်ကျေးအဆုံးသတ် )',
        _ => teaching ? part.myFor(_style) : part.my,
      };

  Widget _teachingPart(CourseLine part) => Padding(
    key: ValueKey('course-pronunciation-part-${part.id}'),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _partMeaning(part, teaching: true),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _thaiWithPronunciation(part),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _partAudioControls(part),
      ],
    ),
  );

  Widget _lineCard(
    CourseLine line, {
    bool partsOnly = false,
    bool teaching = false,
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line.scene, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 18),
          if (!partsOnly) ...[
            _thaiWithPronunciation(
              line,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Text(line.myFor(_style), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            _audio(line),
          ],
          if (line.parts(_style).isNotEmpty) ...[
            const SizedBox(height: 16),
            if (_pilot && teaching)
              ExpansionTile(
                title: const Text('စကားလုံးခွဲပြီး လေ့လာရန်'),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Text(
                      CoursePractice.teachingTip(widget.unit, line.id),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  for (var i = 0; i < line.parts(_style).length; i++) ...[
                    _teachingPart(widget.course.lines[line.parts(_style)[i]]!),
                    if (i < line.parts(_style).length - 1)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                  ],
                ],
              )
            else ...[
              const Text('စကားလုံးအပိုင်းတွေ'),
              const SizedBox(height: 8),
              for (final id in line.parts(_style))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _thaiWithPronunciation(widget.course.lines[id]!),
                            const SizedBox(height: 4),
                            Text(_partMeaning(widget.course.lines[id]!)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _partAudioControls(widget.course.lines[id]!),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    ),
  );

  String _answerExplanation() {
    if (_step['explanation'] is String) return _step['explanation'] as String;
    if (_kind == 'build') {
      return 'အစဉ်: ${_line!.parts(_style).map((id) => widget.course.lines[id]!.myFor(_style)).join(' → ')}';
    }
    return 'ဒီစကားရဲ့ မြန်မာအဓိပ္ပာယ်က «${_line!.myFor(_style)}» ပါ။';
  }

  void _showAnswerDetails() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .65,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_answerExplanation()),
              const SizedBox(height: 12),
              _lineCard(_line!),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _supportedExercise() {
    final line = _line!;
    return [
      Text(
        _step['instruction'] as String? ??
            (_kind == 'situation'
                ? line.scene
                : 'နာမည်အသစ်နဲ့ အပိုင်းတစ်ခု ဖြည့်ပါ'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      if (_step['useNewName'] == true)
        Text(
          'ဒီတစ်ခါ သုံးမယ့်နာမည်: ${widget.course.lines[line.parts(_style)[2]]!.myFor(_style)}',
        ),
      if (_kind == 'reply') ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    CourseMascot(pose: CourseMascotPose.speak, size: 44),
                    SizedBox(width: 10),
                    Expanded(child: Text('တစ်ဖက်လူ')),
                  ],
                ),
                const SizedBox(height: 8),
                _audio(_prompt!),
                if (_text) Text(_prompt!.myFor(_style)),
                if (_showThai) _thaiWithPronunciation(_prompt!),
              ],
            ),
          ),
        ),
        if (!_text)
          TextButton(
            key: const ValueKey('course-text-mode'),
            onPressed: _answered
                ? null
                : () => setState(() {
                    _text = true;
                    _hint = true;
                  }),
            child: const Text('စာသားနဲ့ ဆက်လေ့ကျင့်မယ်'),
          ),
      ] else if (_kind == 'situation') ...[
        const Row(
          children: [
            CourseMascot(pose: CourseMascotPose.speak, size: 44),
            SizedBox(width: 10),
            Expanded(child: Text('အခြေအနေအသစ်မှာ သုံးကြည့်မယ်')),
          ],
        ),
      ] else ...[
        Text(line.myFor(_style)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < line.parts(_style).length; i++)
              Chip(
                label: Text(
                  i == _step['gapIndex']
                      ? (_selected == null
                            ? '…'
                            : widget.course.lines[_selected]!.myFor(_style))
                      : widget.course.lines[line.parts(_style)[i]]!.myFor(
                          _style,
                        ),
                ),
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      for (final option in _options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            key: ValueKey('course-option-${option.id}'),
            onPressed: _answered || (_kind == 'reply' && !_heard && !_text)
                ? null
                : () {
                    AppHaptics.selection();
                    setState(() => _selected = option.id);
                  },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              backgroundColor: _selected == option.id
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
            ),
            child: Text(option.myFor(_style)),
          ),
        ),
      if (_answered && (_kind == 'reply' || _kind == 'situation')) ...[
        Text('ကိုယ်ပြန်ပြောမယ့် စကား · ${line.myFor(_style)}'),
        _audio(line),
        if (_showThai) _thaiWithPronunciation(line),
      ],
      Text(
        'အကူအညီနဲ့ လေ့ကျင့်မှုပါ။ နားထောင်/စကားပြောကျွမ်းကျင်မှု စစ်ဆေးချက် မဟုတ်ပါ။',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final line = _line;
    final parts = _kind == 'build' ? line!.parts(_style) : const <String>[];
    CourseLine part(int i) => widget.course.lines[parts[i]]!;
    Widget partLabel(int i) => _showThai
        ? _thaiWithPronunciation(part(i), textAlign: TextAlign.center)
        : Text(part(i).my);
    final interactive = _needsSelection || _kind == 'build';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title),
        actions: [
          IconButton(
            tooltip: 'ထိုင်းစာ ပြ/ဖျောက်',
            onPressed: () => setState(() {
              _showThai = !_showThai;
              if (_kind == 'choice' && _showThai) _hint = true;
            }),
            icon: const Icon(Icons.subtitles_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: _finished
                ? _summary()
                : Column(
                    children: [
                      if (interactive) LessonBannerAdSlot(answered: _answered),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                        child: LinearProgressIndicator(
                          value: _index / _steps.length,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          '${_index + 1} / ${_steps.length}${_step['review'] == true ? ' · ပြန်လေ့ကျင့်' : ''}',
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          key: ValueKey('course-step-$_index'),
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (_kind == 'teach' || _kind == 'notice') ...[
                              _lineCard(
                                line!,
                                partsOnly: !_pilot && _kind == 'notice',
                                teaching: true,
                              ),
                              if (!_pilot) ...[
                                const SizedBox(height: 12),
                                Text(widget.unit.tips),
                              ],
                            ],
                            if (_kind == 'dialogue') ...[
                              Text(
                                'အလှည့်ကျ နားထောင်၊ ပြောကြည့်ပါ',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              for (final id in List<String>.from(
                                _step['lines'] as List,
                              ))
                                _lineCard(widget.course.lines[id]!),
                              const Text(
                                'ကိုယ်တိုင် ပြောကြည့်ခြင်းဖြစ်ပြီး အသံထွက်ကို အလိုအလျောက် စစ်မထားပါ။',
                              ),
                            ],
                            if (_kind == 'reflect') ...[
                              const Icon(
                                Icons.record_voice_over_rounded,
                                size: 56,
                              ),
                              const SizedBox(height: 18),
                              Text(
                                widget.unit.goal,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'နမူနာမကြည့်ဘဲ ကိုယ်တိုင် ပြောကြည့်ပါ။ ပြောကြည့်ပြီးတာကို မှတ်သားနိုင်ပေမယ့် အသံထွက်မှန်ကြောင်း အမှတ်မပေးပါ။',
                              ),
                              if (CoursePractice.reflectionPrompts(
                                widget.unit,
                              ).isNotEmpty) ...[
                                const SizedBox(height: 16),
                                for (final prompt
                                    in CoursePractice.reflectionPrompts(
                                      widget.unit,
                                    ))
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Text(prompt),
                                  ),
                                ExpansionTile(
                                  key: const ValueKey(
                                    'course-unit-reflection-help',
                                  ),
                                  title: const Text(
                                    'မမှတ်မိရင် နမူနာ ပြန်ကြည့်မယ်',
                                  ),
                                  children: [
                                    for (final id in widget.unit.models)
                                      _lineCard(widget.course.lines[id]!),
                                  ],
                                ),
                              ],
                              if (widget.unit.id == 'u01') ...[
                                const SizedBox(height: 18),
                                const Text(
                                  'နမူနာကို ပိတ်ပြီး အခြေအနေ ၃ ခုမှာ ကိုယ်တိုင် ပြောကြည့်ပါ။',
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  '၁။ အလုပ်ခွင်က လူသစ်တစ်ယောက်ကို နှုတ်ဆက်ပါ။\n၂။ ကိုယ့်နာမည်နဲ့ မိတ်ဆက်ပါ။\n၃။ သူ့နာမည်ကို ပြန်မေးပြီး ကျေးဇူးတင်ပါ။',
                                ),
                                const SizedBox(height: 12),
                                ExpansionTile(
                                  key: const ValueKey('course-reflection-help'),
                                  title: const Text(
                                    'မမှတ်မိရင် နမူနာ ပြန်ကြည့်မယ်',
                                  ),
                                  children: [
                                    for (final id in [
                                      'c2_u01_01',
                                      'c2_u01_03',
                                      'c2_u01_04',
                                      'c2_u01_02',
                                    ])
                                      _lineCard(widget.course.lines[id]!),
                                  ],
                                ),
                                TextField(
                                  controller: _name,
                                  maxLength: 60,
                                  key: const ValueKey('course-own-name'),
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'ကိုယ့်နာမည်နဲ့ ပြောကြည့်မယ်',
                                    helperText:
                                        'နာမည်ကို စက်ထဲမှာသာ သုံးပါတယ်။',
                                  ),
                                ),
                                if (_name.text.trim().isNotEmpty)
                                  Text(
                                    'ကိုယ့်နာမည်: ${_name.text.trim()}\nနမူနာနာမည်နေရာမှာ ကိုယ့်နာမည်ကို အစားထိုးပြောကြည့်ပါ။',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleLarge,
                                  ),
                                const Text(
                                  'ကိုယ့်နာမည်ကို ကိုယ်တိုင်ပြောပါ။ နမူနာနာမည်အသံနဲ့ အစားမထိုးပါ။',
                                ),
                              ],
                            ],
                            if (_supported) ..._supportedExercise(),
                            if (_kind == 'choice') ...[
                              if (_step['contextual'] == true &&
                                  (_text || _answered)) ...[
                                Text(line!.scene),
                                const SizedBox(height: 12),
                              ],
                              Text(
                                _text
                                    ? (_step['contextual'] == true
                                          ? 'အခြေအနေနဲ့ ကိုက်တဲ့ အဓိပ္ပာယ် ရွေးပါ'
                                          : line!.scene)
                                    : 'နားထောင်ပြီး မြန်မာအဓိပ္ပာယ် ရွေးပါ',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 18),
                              _audio(line!),
                              if (!_text)
                                TextButton(
                                  key: const ValueKey('course-text-mode'),
                                  onPressed: () => setState(() {
                                    _text = true;
                                    _hint = true;
                                  }),
                                  child: const Text('စာသားနဲ့ ဆက်လေ့ကျင့်မယ်'),
                                ),
                              if (_text)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    'စာသားလေ့ကျင့်မှု · နားထောင်စစ်ဆေးမှုအဖြစ် မတွက်ပါ။',
                                  ),
                                ),
                              if (_text && _step['wordPractice'] == true)
                                Text('နမူနာအဓိပ္ပာယ် · ${line.myFor(_style)}'),
                              if (_showThai || _answered)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  child: _thaiWithPronunciation(
                                    line,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                ),
                              for (final option in _options)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: OutlinedButton(
                                    key: ValueKey('course-option-${option.id}'),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: _selected == option.id
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primaryContainer
                                          : null,
                                      padding: const EdgeInsets.all(18),
                                    ),
                                    onPressed: _answered || (!_heard && !_text)
                                        ? null
                                        : () {
                                            AppHaptics.selection();
                                            setState(
                                              () => _selected = option.id,
                                            );
                                          },
                                    child: Text(option.myFor(_style)),
                                  ),
                                ),
                            ],
                            if (_kind == 'build') ...[
                              Text(
                                'အပိုင်းတွေကို တွဲသုံးကြည့်ပါ',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 10),
                              Text(line!.myFor(_style)),
                              const SizedBox(height: 18),
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (_selectedParts.isEmpty)
                                        const Text('ဒီနေရာမှာ ဝါကျဖွဲ့မယ်'),
                                      for (final i in _selectedParts)
                                        InputChip(
                                          key: ValueKey(
                                            'course-selected-part-$i',
                                          ),
                                          label: partLabel(i),
                                          onPressed: () => unawaited(
                                            _playBuildPart(part(i)),
                                          ),
                                          onDeleted: _answered
                                              ? null
                                              : () {
                                                  AppHaptics.selection();
                                                  setState(
                                                    () => _selectedParts.remove(
                                                      i,
                                                    ),
                                                  );
                                                },
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final i in _order)
                                    ActionChip(
                                      key: ValueKey('course-part-$i'),
                                      label: partLabel(i),
                                      onPressed:
                                          _answered ||
                                              _selectedParts.contains(i)
                                          ? null
                                          : () {
                                              AppHaptics.selection();
                                              setState(
                                                () => _selectedParts.add(i),
                                              );
                                              unawaited(
                                                _playBuildPart(part(i)),
                                              );
                                            },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'အကူအညီနဲ့ ဝါကျဖွဲ့ခြင်းပါ။ ကိုယ်တိုင်လွတ်လပ်စွာ ပြောနိုင်မှုကို မစစ်ရသေးပါ။',
                              ),
                              if (_answered && !_pilot) ...[
                                const SizedBox(height: 16),
                                _lineCard(line),
                              ],
                            ],
                            if (_feedback != null && !(_pilot && _answered))
                              Padding(
                                padding: const EdgeInsets.only(top: 18),
                                child: Text(
                                  _feedback!,
                                  style: TextStyle(
                                    color: _correct
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_pilot && _answered)
                                LessonAnswerFeedback(
                                  correct: _correct,
                                  explanation: _answerExplanation(),
                                  onDetails: _showAnswerDetails,
                                ),
                              FilledButton(
                                key: const ValueKey('course-primary'),
                                onPressed: _busy
                                    ? null
                                    : interactive && !_answered
                                    ? (_canCheck ? _check : null)
                                    : _answered && !_correct
                                    ? () => setState(() {
                                        _answered = false;
                                        _selected = null;
                                        _selectedParts = [];
                                        _feedback = null;
                                        _hint = true;
                                      })
                                    : _next,
                                child: Text(
                                  interactive && !_answered
                                      ? 'အဖြေစစ်မယ်'
                                      : _answered && !_correct
                                      ? 'ပြန်စမ်းမယ်'
                                      : _index + 1 == _steps.length
                                      ? 'လေ့ကျင့်မှု သိမ်းမယ်'
                                      : 'ဆက်သွားမယ်',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  ({CourseUnit unit, CourseLesson lesson})? get _nextTarget {
    final rows = [
      for (final u in widget.course.units)
        for (final l in u.lessons) (unit: u, lesson: l),
    ];
    final index = rows.indexWhere((r) => r.lesson.id == _lessonId);
    if (index < 0 || index + 1 == rows.length) return null;
    final next = rows[index + 1];
    final done = widget.appState.learning.course.completed;
    final ready = next.unit.prerequisites.every(
      (id) => widget.course.units
          .firstWhere((u) => u.id == id)
          .lessons
          .every((l) => done.containsKey(l.id)),
    );
    final position = next.unit.lessons.indexWhere(
      (l) => l.id == next.lesson.id,
    );
    return ready &&
            (position == 0 ||
                done.containsKey(next.unit.lessons[position - 1].id))
        ? next
        : null;
  }

  Future<void> _continueLesson(BuildContext anchor) async {
    final next = _nextTarget;
    if (_moving || next == null) return;
    final box = anchor.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _moving = true;
    try {
      final start = await showCourseLessonPreview(
        context: context,
        lesson: next.lesson,
        unit: next.unit,
        completed: widget.appState.learning.course.completed.containsKey(
          next.lesson.id,
        ),
        anchor: box.localToGlobal(Offset.zero) & box.size,
        color: previewUnitColor(next.unit),
      );
      if (start != true || !mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CourseLessonScreen(
            course: widget.course,
            unit: next.unit,
            lesson: next.lesson,
            appState: widget.appState,
            playbackService: widget.playbackService,
          ),
        ),
      );
    } finally {
      _moving = false;
    }
  }

  List<CourseLine> get _bonusLines {
    final usedMeanings = <String>{};
    return widget.unit.models
        .map((id) => widget.course.lines[id])
        .whereType<CourseLine>()
        .where((line) => usedMeanings.add(line.myFor(_style)))
        .take(3)
        .toList();
  }

  Future<void> _showBonusPractice() =>
      showBonusPractice(context, _bonusLines, _style);

  Future<void> _showMistakeReview() async {
    if (_missedLines.isEmpty) return;
    if (_missedLines.length >= 2) {
      await showBonusPractice(context, _missedLines, _style);
      return;
    }
    final missed = _missedLines.first;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('မှားခဲ့တာ ပြန်ကျင့်မယ်'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              missed.thai(_style),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (missed.romanized(_style).isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(missed.romanized(_style)),
            ],
            const SizedBox(height: 8),
            Text(missed.myFor(_style)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ပိတ်မယ်'),
          ),
        ],
      ),
    );
  }

  Widget _completionDetails() {
    final now = DateTime.now();
    final p = widget.appState.learning;
    final sameDay =
        now.year == _sessionDay.year &&
        now.month == _sessionDay.month &&
        now.day == _sessionDay.day;
    final goalNow = p.practiceOn(now);
    final unitDone = CourseInsights(
      widget.course,
      p.course,
      now,
    ).completedIn(widget.unit);
    final goalJustCompleted =
        sameDay && _goalBefore < p.dailyGoal && goalNow >= p.dailyGoal;
    return Card(
      key: const ValueKey('course-completion-details'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ဒီတစ်ခါ လေ့ကျင့်ခဲ့တာ',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Text(
              widget.lesson.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            Text(
              sameDay
                  ? 'ဒီနေ့ ပန်းတိုင် $_goalBefore → $goalNow / ${p.dailyGoal}'
                  : 'ဒီနေ့ ပန်းတိုင် $goalNow / ${p.dailyGoal}',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (goalNow / p.dailyGoal).clamp(0.0, 1.0),
            ),
            const SizedBox(height: 14),
            Text('ယူနစ် $unitDone / ${widget.unit.lessons.length} ပြီး'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: unitDone / widget.unit.lessons.length,
            ),
            if (goalJustCompleted) ...[
              const SizedBox(height: 14),
              const Text(
                'ဒီနေ့ ပန်းတိုင် ပြည့်သွားပါပြီ ✓',
                key: ValueKey('course-new-quests'),
              ),
            ],
            if (_unitJustCompleted) ...[
              const SizedBox(height: 14),
              const Icon(Icons.emoji_events_rounded, size: 48),
              Text(
                'ယူနစ်လေ့ကျင့်မှု ပြီးပါပြီ!',
                textAlign: TextAlign.center,
                key: const ValueKey('course-unit-complete'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(widget.unit.goal, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              const Text(
                '၁ ရက်နဲ့ ၇ ရက်အကြာမှာ အချိန်ခြား ပြန်စမ်းပါမယ်။',
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summary() => Celebration(
    child: Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('course-summary-scroll'),
            padding: const EdgeInsets.all(24),
            children: [
              const Center(
                child: CourseMascot(pose: CourseMascotPose.celebrate, size: 96),
              ),
              const SizedBox(height: 16),
              Text(
                'ဒီ lesson လေ့ကျင့်ပြီးပါပြီ',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: .9, end: 1),
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 240,
                ),
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Text(
                  '+$_earnedXp XP',
                  key: const ValueKey('course-earned-xp'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_earnedXp == 0)
                const Text(
                  'ဒီသင်ခန်းစာရဲ့ XP ကို ရရှိပြီးသားပါ။',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
              _completionDetails(),
              if (_missedLines.isNotEmpty) ...[
                FilledButton.tonalIcon(
                  key: const ValueKey('course-mistake-review'),
                  onPressed: _showMistakeReview,
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(
                    'မှားခဲ့တာ ${_missedLines.length} ခု ပြန်ကျင့်မယ်',
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (_bonusLines.length >= 2)
                AdBonusButton(onReward: _showBonusPractice),
              if (widget.appState.isXpBoostActive()) ...[
                const SizedBox(height: 8),
                Chip(
                  avatar: const Icon(Icons.bolt_rounded, size: 18),
                  label: Text(
                    'XP ၂ ဆ ဖွင့်ထားပါတယ် (${widget.appState.xpBoostRemaining().inMinutes + 1} မိနစ်ကျန်)',
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                AdBonusButton(
                  icon: Icons.bolt_rounded,
                  label: 'ကြော်ငြာကြည့်ပြီး ၁၅ မိနစ် XP ၂ ဆ ယူမယ်',
                  onReward: () async {
                    await widget.appState.activateXpBoost();
                    if (mounted) setState(() {});
                  },
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'လေ့ကျင့်မှုကို သိမ်းထားပါတယ်။ အသံမစုံသေးတဲ့အပိုင်းတွေရဲ့ နားထောင်စစ်ဆေးမှုကို နောက်မှ ပြန်လုပ်နိုင်ပါတယ်။ စကားပြောကျွမ်းကျင်မှု အတည်ပြုချက် မဟုတ်ပါ။',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_nextTarget != null) ...[
                  Builder(
                    builder: (anchor) => FilledButton.icon(
                      key: const ValueKey('course-next-lesson'),
                      onPressed: () => _continueLesson(anchor),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('နောက်သင်ခန်းစာ ဆက်မယ်'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  key: const ValueKey('course-done'),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('လမ်းကြောင်းကို ပြန်သွားမယ်'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
