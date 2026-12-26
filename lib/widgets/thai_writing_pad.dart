import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/thai_letter_strokes.dart';
import '../learning/thai_tracing_engine.dart';
import '../services/app_haptics.dart';

class ThaiWritingPad extends StatefulWidget {
  const ThaiWritingPad({
    required this.glyph,
    required this.accentColor,
    required this.practiced,
    required this.onCompleted,
    required this.onMarkPracticed,
    this.bestStars = 0,
    this.maxCanvasHeight,
    this.expandCanvas = false,
    this.onDrawingChanged,
    super.key,
  });

  final String glyph;
  final Color accentColor;
  final bool practiced;
  final int bestStars;
  final double? maxCanvasHeight;
  final bool expandCanvas;
  final void Function(int stars, int? shapeScore) onCompleted;
  final VoidCallback onMarkPracticed;
  final ValueChanged<bool>? onDrawingChanged;

  @override
  State<ThaiWritingPad> createState() => _ThaiWritingPadState();
}

class _ThaiWritingPadState extends State<ThaiWritingPad>
    with TickerProviderStateMixin {
  TracingSkill _skill = TracingSkill.beginner;
  late ThaiTracingEngine _engine;
  final List<List<Offset>> _lines = [];
  int? _activePointer;
  ShapeResult? _shapeResult;
  bool _completed = false;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late final AnimationController _demo =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1800),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {});
        }
      });

  bool get _isMaster => _skill == TracingSkill.master;

  @override
  void initState() {
    super.initState();
    _initEngine();
  }

  @override
  void didUpdateWidget(covariant ThaiWritingPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glyph != widget.glyph) {
      _stopInteractions();
      _lines.clear();
      _shapeResult = null;
      _completed = false;
      _initEngine();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _demo.dispose();
    super.dispose();
  }

  void _initEngine() {
    final svg = strokesForThaiLetter(widget.glyph);
    _engine = ThaiTracingEngine(
      svg,
      skill: _skill,
      bestStars: widget.bestStars,
    );
    final totalPoints = max(1, _engine.totalPoints);
    _demo.duration = Duration(
      milliseconds: (totalPoints * 14).clamp(1100, 3800),
    );
  }

  void _stopInteractions() {
    _activePointer = null;
    _engine.end();
    if (_demo.isAnimating) {
      _demo.reset();
    }
    widget.onDrawingChanged?.call(false);
  }

  void _triggerPulse() {
    if (mounted) {
      _pulse.forward(from: 0);
    }
  }

  void _toggleDemo() {
    if (_engine.strokes.isEmpty) return;
    AppHaptics.selection();
    if (_demo.isAnimating) {
      _demo.reset();
      setState(() {});
      return;
    }
    _activePointer = null;
    _engine.end();
    _shapeResult = null;
    setState(() {});
    _demo.forward(from: 0);
  }

  void _selectSkill(TracingSkill next) {
    if (next == _skill) return;
    AppHaptics.selection();
    _stopInteractions();
    setState(() {
      _skill = next;
      _lines.clear();
      _shapeResult = null;
      _completed = false;
      _initEngine();
    });
    _triggerPulse();
  }

  void _undo() {
    AppHaptics.selection();
    _stopInteractions();
    setState(() {
      _shapeResult = null;
      if (_isMaster) {
        if (_lines.isNotEmpty) _lines.removeLast();
      } else {
        _completed = false;
        _engine.undo();
      }
    });
  }

  void _clear() {
    AppHaptics.selection();
    _stopInteractions();
    setState(() {
      _shapeResult = null;
      _completed = false;
      if (_isMaster) {
        _lines.clear();
      } else {
        _engine.clear();
        _initEngine();
      }
    });
    _triggerPulse();
  }

  void _checkMaster() {
    if (_activePointer != null || _engine.strokes.isEmpty) return;
    final match = checkShape(_engine.strokes, _lines);
    setState(() => _shapeResult = match);
    if (match.passed && !_completed) {
      _completed = true;
      AppHaptics.celebrate();
      final stars = match.score >= 88
          ? 3
          : match.score >= 76
          ? 2
          : 1;
      widget.onCompleted(stars, match.score);
    } else if (!match.passed) {
      AppHaptics.error();
    }
  }

  void _onPointerEnd(PointerEvent e) {
    if (_activePointer != e.pointer) return;
    _activePointer = null;
    _engine.end();
    widget.onDrawingChanged?.call(false);
    setState(() {});
  }

  Offset _toLogical(Offset local, BoxConstraints box) {
    final w = max(box.maxWidth, 1.0);
    final h = max(box.maxHeight, 1.0);
    final scale = min(w / 400, h / 360);
    final offsetX = (w - 400 * scale) / 2;
    final offsetY = (h - 360 * scale) / 2;
    return Offset((local.dx - offsetX) / scale, (local.dy - offsetY) / scale);
  }

  String get _guidanceText {
    if (_demo.isAnimating) return 'လမ်းကြောင်းအတိုင်း လိုက်ကြည့်ပါ…';
    if (_isMaster) {
      if (_shapeResult != null) {
        return _shapeResult!.passed
            ? 'ပုံစံတူညီမှု ${_shapeResult!.score}% — ကောင်းလိုက်တာ!'
            : 'ပုံစံတူညီမှု ${_shapeResult!.score}% — ထပ်ကြိုးစားကြည့်ပါ';
      }
      return 'လက်နဲ့ အလွတ်ရေးပြီး «စစ်မယ်» နှိပ်ပါ';
    }
    if (_engine.done) return 'ပြီးစီးပါပြီ!';
    if (_engine.correction != null) return _engine.correction!.hintMy;
    return switch (_skill) {
      TracingSkill.beginner =>
        _engine.previous == 0
            ? 'အစိမ်းရောင်အစက်ကနေ မျဉ်းအတိုင်း ဆွဲပါ'
            : 'မြားညွှန်ရာအတိုင်း ဆက်ဆွဲပါ',
      TracingSkill.intermediate => 'အစက်လေးတွေကို ဆက်ပြီး ဆွဲပါ',
      TracingSkill.advanced => 'အစမှတ်ကနေ လမ်းကြောင်းအတိုင်း ဆွဲပါ',
      TracingSkill.master => 'လက်နဲ့ အလွတ်ရေးပြီး «စစ်မယ်» နှိပ်ပါ',
    };
  }

  int get _progressPercent {
    if (_isMaster) return _shapeResult?.score ?? 0;
    return _engine.progressPercent;
  }

  bool get _canUndo => _isMaster
      ? _lines.isNotEmpty
      : (_engine.stroke > 0 || _engine.previous > 0);

  bool get _canClear => _isMaster
      ? _lines.isNotEmpty
      : (_engine.stroke > 0 || _engine.previous > 0 || _engine.misses > 0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasStrokes = _engine.strokes.isNotEmpty;
    final warningActive =
        (!_isMaster && _engine.correction != null) ||
        (_isMaster && _shapeResult != null && !_shapeResult!.passed);
    final progress = _progressPercent;

    final gap = widget.expandCanvas ? 10.0 : 12.0;
    final canvasBox = Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: warningActive
              ? const Color(0xFFF59E0B)
              : scheme.outlineVariant,
          width: warningActive ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (_, box) {
          return RawGestureDetector(
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              key: const ValueKey('thai-writing-canvas'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                if (_activePointer != null || _demo.isAnimating) {
                  return;
                }
                _activePointer = e.pointer;
                widget.onDrawingChanged?.call(true);
                final point = _toLogical(e.localPosition, box);
                if (_isMaster) {
                  _shapeResult = null;
                  _lines.add([point]);
                } else {
                  if (_engine.start(point)) {
                    AppHaptics.selection();
                  } else {
                    AppHaptics.error();
                    _triggerPulse();
                  }
                }
                setState(() {});
              },
              onPointerMove: (e) {
                if (_activePointer != e.pointer) return;
                final point = _toLogical(e.localPosition, box);
                if (_isMaster) {
                  if (_lines.isNotEmpty &&
                      (point - _lines.last.last).distance >= 0.8) {
                    _lines.last.add(point);
                    setState(() {});
                  }
                } else {
                  final before = (_engine.stroke, _engine.previous);
                  final hadCorrection = _engine.correction != null;
                  final accepted = _engine.move(point);
                  if (accepted && _engine.done && !_completed) {
                    _completed = true;
                    _activePointer = null;
                    AppHaptics.celebrate();
                    widget.onDrawingChanged?.call(false);
                    setState(() {});
                    widget.onCompleted(_engine.stars, null);
                    return;
                  }
                  if (!accepted && _engine.correction != null) {
                    if (!hadCorrection) AppHaptics.error();
                    _triggerPulse();
                  } else if (before.$1 != _engine.stroke) {
                    AppHaptics.light();
                    _triggerPulse();
                  }
                  setState(() {});
                }
              },
              onPointerUp: _onPointerEnd,
              onPointerCancel: _onPointerEnd,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pulse, _demo]),
                  builder: (_, _) => CustomPaint(
                    size: Size.infinite,
                    painter: _ThaiNotebookPainter(
                      glyph: widget.glyph,
                      engine: _engine,
                      skill: _skill,
                      lines: _lines,
                      accentColor: widget.accentColor,
                      isDark: theme.brightness == Brightness.dark,
                      guideColor: scheme.outlineVariant.withValues(alpha: 0.65),
                      watermarkColor: scheme.onSurface.withValues(alpha: 0.11),
                      roadColor: scheme.onSurface.withValues(alpha: 0.14),
                      pulse: _pulse.value,
                      demoProgress: _demo.isAnimating ? _demo.value : null,
                      retryStroke: _shapeResult?.retryStroke,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.expandCanvas ? MainAxisSize.max : MainAxisSize.min,
      children: [
        // Top stroke counter + animated Demo button
        Row(
          children: [
            Expanded(
              child: Text(
                _isMaster
                    ? 'အလွတ်ရေး (${_lines.length} / ${_engine.strokeCount})'
                    : 'မျဉ်းကြောင်း ${_engine.currentStrokeDisplay} / '
                          '${_engine.strokeCount}',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton.tonalIcon(
              key: const ValueKey('alphabet-demo'),
              onPressed: hasStrokes ? _toggleDemo : null,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                foregroundColor: theme.brightness == Brightness.dark
                    ? const Color(0xFFFCD34D)
                    : const Color(0xFFB45309),
              ),
              icon: Icon(
                _demo.isAnimating
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                size: 18,
              ),
              label: Text(_demo.isAnimating ? 'ရပ်မယ်' : 'ပြမယ်'),
            ),
          ],
        ),
        SizedBox(height: gap),
        // 4 Ka Gyi skill level tabs (always 1 single row)
        Row(
          children: [
            for (var i = 0; i < TracingSkill.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _SkillPillButton(
                  skill: TracingSkill.values[i],
                  selected: _skill == TracingSkill.values[i],
                  onTap: () => _selectSkill(TracingSkill.values[i]),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: gap),
        // Interactive ruled tracing canvas (expanded on mobile, bounded on web)
        if (widget.expandCanvas)
          Expanded(child: canvasBox)
        else
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: widget.maxCanvasHeight ?? 340,
              ),
              child: AspectRatio(aspectRatio: 400 / 360, child: canvasBox),
            ),
          ),
        SizedBox(height: gap),
        // Guidance & live percentage banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: warningActive
                ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                : scheme.secondaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: warningActive
                  ? const Color(0xFFF59E0B).withValues(alpha: 0.7)
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _guidanceText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$progress%',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: warningActive
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFF14B8A6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (progress / 100).clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: scheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    warningActive
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF14B8A6),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Action buttons (full-width flush row matching canvas edges)
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                key: const ValueKey('alphabet-undo'),
                icon: Icons.undo_rounded,
                label: 'နောက်ပြန်',
                onPressed: _canUndo ? _undo : null,
                kind: _ActionKind.outlined,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildActionButton(
                key: const ValueKey('alphabet-clear'),
                icon: Icons.cleaning_services_outlined,
                label: 'ပြန်ဖျက်',
                onPressed: _canClear ? _clear : null,
                kind: _ActionKind.outlined,
              ),
            ),
            if (_isMaster) ...[
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionButton(
                  key: const ValueKey('alphabet-check'),
                  icon: Icons.fact_check_outlined,
                  label: 'စစ်မယ်',
                  onPressed: _lines.isNotEmpty ? _checkMaster : null,
                  kind: _ActionKind.filled,
                ),
              ),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: _buildActionButton(
                key: const ValueKey('alphabet-mark-practiced'),
                icon: widget.practiced
                    ? Icons.check_circle_rounded
                    : Icons.check_rounded,
                label: widget.practiced ? 'ရေးကျင့်ပြီး' : 'မှတ်ထားမယ်',
                onPressed: widget.onMarkPracticed,
                kind: _ActionKind.tonal,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required _ActionKind kind,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const padding = EdgeInsets.symmetric(horizontal: 6);
    const minSize = Size(0, 40);
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17),
          const SizedBox(width: 4),
          Text(label, maxLines: 1),
        ],
      ),
    );
    return switch (kind) {
      _ActionKind.outlined => OutlinedButton(
        key: key,
        style: OutlinedButton.styleFrom(
          shape: shape,
          padding: padding,
          minimumSize: minSize,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: child,
      ),
      _ActionKind.filled => FilledButton(
        key: key,
        style: FilledButton.styleFrom(
          shape: shape,
          padding: padding,
          minimumSize: minSize,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: child,
      ),
      _ActionKind.tonal => FilledButton.tonal(
        key: key,
        style: FilledButton.styleFrom(
          shape: shape,
          padding: padding,
          minimumSize: minSize,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: child,
      ),
    };
  }
}

enum _ActionKind { outlined, filled, tonal }

class _SkillPillButton extends StatelessWidget {
  const _SkillPillButton({
    required this.skill,
    required this.selected,
    required this.onTap,
  });

  final TracingSkill skill;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? const Color(0xFF0D9488) : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? const Color(0xFF0D9488) : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('alphabet-skill-${skill.name}'),
        onTap: onTap,
        child: SizedBox(
          height: 38,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  skill.labelMy,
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

class _ThaiNotebookPainter extends CustomPainter {
  const _ThaiNotebookPainter({
    required this.glyph,
    required this.engine,
    required this.skill,
    required this.lines,
    required this.accentColor,
    required this.isDark,
    required this.guideColor,
    required this.watermarkColor,
    required this.roadColor,
    required this.pulse,
    required this.demoProgress,
    required this.retryStroke,
  });

  final String glyph;
  final ThaiTracingEngine engine;
  final TracingSkill skill;
  final List<List<Offset>> lines;
  final Color accentColor;
  final bool isDark;
  final Color guideColor;
  final Color watermarkColor;
  final Color roadColor;
  final double pulse;
  final double? demoProgress;
  final int? retryStroke;

  Paint _strokePaint(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _drawDashedHorizontal(
    Canvas canvas,
    double startX,
    double endX,
    double y,
    Paint paint,
  ) {
    for (var x = startX; x < endX; x += 14.0) {
      canvas.drawLine(Offset(x, y), Offset(min(x + 8.0, endX), y), paint);
    }
  }

  void _drawSmoothLine(
    Canvas canvas,
    List<Offset> points,
    double width,
    Color color,
  ) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      canvas.drawCircle(points.first, width / 2, Paint()..color = color);
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length - 1; i++) {
      final mid = (points[i] + points[i + 1]) * 0.5;
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    canvas.drawPath(path, _strokePaint(color, width));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = max(size.width, 1.0);
    final h = max(size.height, 1.0);
    final scale = min(w / 400, h / 360);
    final offsetX = (w - 400 * scale) / 2;
    final offsetY = (h - 360 * scale) / 2;

    // Notebook lines stretch across the full canvas card width.
    final linePaint = _strokePaint(guideColor, 1.4);
    final topY = offsetY + 72 * scale;
    final midY = offsetY + 180 * scale;
    final baseY = offsetY + 288 * scale;
    final endX = max(16.0, w - 16.0);
    canvas.drawLine(Offset(16, topY), Offset(endX, topY), linePaint);
    _drawDashedHorizontal(canvas, 16, endX, midY, linePaint);
    canvas.drawLine(Offset(16, baseY), Offset(endX, baseY), linePaint);

    canvas.save();
    canvas.translate(offsetX, offsetY);
    canvas.scale(scale, scale);
    try {
      // Master freehand mode (no demo playing).
      if (skill == TracingSkill.master && demoProgress == null) {
        for (var i = 0; i < lines.length; i++) {
          final color = i == retryStroke
              ? const Color(0xFFF97316)
              : accentColor;
          _drawSmoothLine(canvas, lines[i], 16, color);
        }
        return;
      }

      final strokes = engine.strokes;
      if (strokes.isEmpty) return;

      // Guide layer by skill level.
      if (skill == TracingSkill.beginner || demoProgress != null) {
        for (final path in engine.paths) {
          canvas.drawPath(path, _strokePaint(roadColor, 40));
        }
        final dashColor = isDark
            ? Colors.white.withValues(alpha: 0.6)
            : Colors.white.withValues(alpha: 0.9);
        for (final path in engine.guides) {
          canvas.drawPath(path, _strokePaint(dashColor, 3.6));
        }
      } else if (skill == TracingSkill.intermediate) {
        final dotPaint = Paint()..color = accentColor.withValues(alpha: 0.42);
        for (final line in strokes) {
          for (var i = 0; i < line.length; i += 8) {
            canvas.drawCircle(line[i], 5.5, dotPaint);
          }
        }
      } else if (skill == TracingSkill.advanced) {
        final faint = TextPainter(
          text: TextSpan(
            text: glyph,
            style: TextStyle(
              fontSize: 230,
              height: 1.0,
              fontWeight: FontWeight.w500,
              color: watermarkColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        faint.paint(
          canvas,
          Offset(200 - faint.width / 2, 180 - faint.height / 2),
        );
        faint.dispose();
      }

      // Ink layer (either live progress or animated demo).
      var remaining = demoProgress == null
          ? 0
          : (engine.totalPoints * demoProgress!).floor();
      Offset? demoTip;
      for (var i = 0; i < strokes.length; i++) {
        final pts = strokes[i];
        int count;
        if (demoProgress != null) {
          count = remaining.clamp(0, pts.length);
          remaining -= count;
        } else {
          count = i < engine.stroke
              ? pts.length
              : (i == engine.stroke && engine.previous > 0
                    ? engine.previous + 1
                    : 0);
        }
        if (count > 0) {
          final segment = count == pts.length ? pts : pts.sublist(0, count);
          _drawSmoothLine(
            canvas,
            segment,
            20,
            accentColor.withValues(alpha: 0.25),
          );
          _drawSmoothLine(canvas, segment, 13, accentColor);
          demoTip = pts[count - 1];
        }
      }

      // Animated demo stylus marker.
      if (demoProgress != null) {
        final tip = demoTip ?? strokes.first.first;
        canvas.drawCircle(
          tip,
          20,
          Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.28),
        );
        canvas.drawCircle(tip, 11, Paint()..color = const Color(0xFFF59E0B));
        canvas.drawCircle(tip, 5, Paint()..color = Colors.white);
        return;
      }

      if (engine.done) return;

      // Live start / direction cursor dot (Ka Gyi style).
      final origin = engine.cursor;
      final currentPts = strokes[engine.stroke];
      final ahead = engine.ahead;
      final correcting = engine.correction != null;
      final pulseWave = sin(pulse * pi);

      if (!correcting &&
          engine.previous == 0 &&
          skill != TracingSkill.advanced) {
        for (final offsetIdx in [10, 16, 22]) {
          if (offsetIdx < currentPts.length) {
            canvas.drawCircle(
              currentPts[offsetIdx],
              max(2.5, 5.2 - offsetIdx / 10),
              Paint()..color = const Color(0xFF14B8A6).withValues(alpha: 0.55),
            );
          }
        }
      }

      if (correcting) {
        final end = min(engine.previous + 32, currentPts.length - 1);
        final highlight = Path()
          ..addPolygon(currentPts.sublist(engine.previous, end + 1), false);
        canvas.drawPath(
          highlight,
          _strokePaint(const Color(0xFFF59E0B).withValues(alpha: 0.55), 18),
        );
      }

      if (skill != TracingSkill.advanced ||
          !engine.tracing ||
          engine.previous == 0 ||
          correcting) {
        final badgeColor = correcting
            ? const Color(0xFFD97706)
            : const Color(0xFF0D9488);
        canvas.drawCircle(
          origin,
          20 + pulseWave * 7,
          Paint()..color = badgeColor.withValues(alpha: 0.28),
        );
        canvas.drawCircle(origin, 16, Paint()..color = badgeColor);
        canvas.drawCircle(origin, 16, _strokePaint(Colors.white, 2.2));
        if (engine.previous == 0 && !correcting) {
          final label = TextPainter(
            text: TextSpan(
              text: '${engine.stroke + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          label.paint(
            canvas,
            origin - Offset(label.width / 2, label.height / 2),
          );
          label.dispose();
        } else {
          canvas.save();
          canvas.translate(origin.dx, origin.dy);
          canvas.rotate((ahead - origin).direction);
          canvas.drawPath(
            Path()
              ..moveTo(-7, 0)
              ..lineTo(7, 0)
              ..moveTo(1, -6)
              ..lineTo(7, 0)
              ..lineTo(1, 6),
            _strokePaint(Colors.white, 3),
          );
          canvas.restore();
        }
      }
    } finally {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ThaiNotebookPainter old) => true;
}
