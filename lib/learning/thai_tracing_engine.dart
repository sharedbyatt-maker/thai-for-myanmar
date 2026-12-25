import 'dart:math';
import 'dart:ui';

enum TracingSkill {
  beginner('အခြေခံ', 26),
  intermediate('အလယ်အလတ်', 20),
  advanced('အဆင့်မြင့်', 15),
  master('ကျွမ်းကျင်', 0);

  const TracingSkill(this.labelMy, this.radius);

  final String labelMy;
  final double radius;
}

enum TracingCorrection { start, reverse, returnToDot, slowDown }

extension TracingCorrectionHint on TracingCorrection {
  String get hintMy => switch (this) {
    TracingCorrection.start => 'အစိမ်းရောင်အစက် (①) ကနေ စဆွဲပါ',
    TracingCorrection.reverse => 'မြားညွှန်ရာဘက်အတိုင်း ရှေ့ဆက်ဆွဲပါ',
    TracingCorrection.returnToDot =>
      'လမ်းကြောင်းလွဲသွားပါတယ် — အစက်ဆီ ပြန်ဆွဲပါ',
    TracingCorrection.slowDown => 'ဖြည်းဖြည်းလေး ညင်သာစွာ ဆွဲပါ',
  };
}

class ShapeResult {
  const ShapeResult(this.score, this.retryStroke);

  final int score;
  final int? retryStroke;

  bool get passed => retryStroke == null;
}

/// Parses a subset of absolute SVG path commands (M, L, H, V, C, S, Q, Z).
Path parseSvgPath(String d) {
  final path = Path();
  final tokens = RegExp(
    r'[MLHVCSQZmlhvcsqz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  ).allMatches(d).map((m) => m.group(0)!).toList();

  var i = 0;
  var cmd = '';
  var curX = 0.0;
  var curY = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  var lastCtrlX = 0.0;
  var lastCtrlY = 0.0;
  var prevCmd = '';

  double nextNum() => double.parse(tokens[i++]);
  bool isCmd(String t) => t.length == 1 && RegExp(r'[A-Za-z]').hasMatch(t);

  while (i < tokens.length) {
    if (isCmd(tokens[i])) {
      cmd = tokens[i++];
    } else if (cmd == 'M') {
      cmd = 'L';
    } else if (cmd == 'm') {
      cmd = 'l';
    }

    switch (cmd) {
      case 'M':
        curX = nextNum();
        curY = nextNum();
        startX = curX;
        startY = curY;
        path.moveTo(curX, curY);
      case 'm':
        curX += nextNum();
        curY += nextNum();
        startX = curX;
        startY = curY;
        path.moveTo(curX, curY);
      case 'L':
        curX = nextNum();
        curY = nextNum();
        path.lineTo(curX, curY);
      case 'l':
        curX += nextNum();
        curY += nextNum();
        path.lineTo(curX, curY);
      case 'H':
        curX = nextNum();
        path.lineTo(curX, curY);
      case 'h':
        curX += nextNum();
        path.lineTo(curX, curY);
      case 'V':
        curY = nextNum();
        path.lineTo(curX, curY);
      case 'v':
        curY += nextNum();
        path.lineTo(curX, curY);
      case 'C':
        final x1 = nextNum();
        final y1 = nextNum();
        final x2 = nextNum();
        final y2 = nextNum();
        curX = nextNum();
        curY = nextNum();
        lastCtrlX = x2;
        lastCtrlY = y2;
        path.cubicTo(x1, y1, x2, y2, curX, curY);
      case 'c':
        final x1 = curX + nextNum();
        final y1 = curY + nextNum();
        final x2 = curX + nextNum();
        final y2 = curY + nextNum();
        final ex = curX + nextNum();
        final ey = curY + nextNum();
        lastCtrlX = x2;
        lastCtrlY = y2;
        curX = ex;
        curY = ey;
        path.cubicTo(x1, y1, x2, y2, curX, curY);
      case 'S':
        final refX = (prevCmd == 'C' || prevCmd == 'S')
            ? 2 * curX - lastCtrlX
            : curX;
        final refY = (prevCmd == 'C' || prevCmd == 'S')
            ? 2 * curY - lastCtrlY
            : curY;
        final x2 = nextNum();
        final y2 = nextNum();
        curX = nextNum();
        curY = nextNum();
        lastCtrlX = x2;
        lastCtrlY = y2;
        path.cubicTo(refX, refY, x2, y2, curX, curY);
      case 'Q':
        final x1 = nextNum();
        final y1 = nextNum();
        curX = nextNum();
        curY = nextNum();
        lastCtrlX = x1;
        lastCtrlY = y1;
        path.quadraticBezierTo(x1, y1, curX, curY);
      case 'Z':
      case 'z':
        path.close();
        curX = startX;
        curY = startY;
      default:
        throw FormatException('Unsupported SVG path command: $cmd');
    }
    prevCmd = cmd.toUpperCase();
  }
  return path;
}

/// Builds a dashed copy of [source] without external packages.
Path buildDashedPath(Path source, {double dash = 8, double gap = 10}) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    var dist = 0.0;
    while (dist < metric.length) {
      final end = min(dist + dash, metric.length);
      out.addPath(metric.extractPath(dist, end), Offset.zero);
      dist += dash + gap;
    }
  }
  return out;
}

class ThaiTracingEngine {
  ThaiTracingEngine(
    List<String> svgPaths, {
    this.skill = TracingSkill.beginner,
    this.bestStars = 0,
  }) : paths = svgPaths.map(parseSvgPath).toList(growable: false) {
    guides = [for (final path in paths) buildDashedPath(path)];
    strokes = [
      for (final path in paths)
        for (final metric in path.computeMetrics())
          [
            for (var d = 0.0; d < metric.length; d += step)
              metric.getTangentForOffset(d)!.position,
            metric.getTangentForOffset(metric.length)!.position,
          ],
    ];
    totalPoints = strokes.fold<int>(0, (sum, line) => sum + line.length);
  }

  static const double step = 2.2;

  final TracingSkill skill;
  final int bestStars;
  final List<Path> paths;
  late final List<Path> guides;
  late final List<List<Offset>> strokes;
  late final int totalPoints;

  TracingCorrection? correction;
  int stroke = 0;
  int previous = 0;
  int misses = 0;
  Offset? _last;
  bool _off = false;
  final List<(int, int, int)> _history = [];

  double get tolerance =>
      skill.radius - bestStars.clamp(0, 2) + min(misses, 3) * 1.5;

  bool get tracing => _last != null;
  bool get done => stroke >= strokes.length;
  int get strokeCount => strokes.length;
  int get currentStrokeDisplay =>
      strokes.isEmpty ? 0 : min(stroke + 1, strokes.length);

  int get stars => misses == 0
      ? 3
      : misses <= 3
      ? 2
      : 1;

  int get completedPoints {
    var count = 0;
    for (var i = 0; i < strokes.length; i++) {
      if (i < stroke) {
        count += strokes[i].length;
      } else if (i == stroke) {
        count += min(previous, strokes[i].length);
      }
    }
    return count;
  }

  int get progressPercent {
    if (done) return 100;
    if (totalPoints == 0) return 0;
    return ((completedPoints / totalPoints) * 100).round().clamp(0, 99);
  }

  Offset get cursor => strokes[stroke][previous];

  Offset get ahead {
    final pts = strokes[stroke];
    return pts[min(previous + 6, pts.length - 1)];
  }

  bool start(Offset point) {
    if (done) return false;
    end();
    if ((point - cursor).distance > tolerance + 2) {
      return _reject(TracingCorrection.start);
    }
    _history.add((stroke, previous, misses));
    correction = null;
    _last = point;
    return true;
  }

  bool _reject(TracingCorrection reason) {
    correction = reason;
    if (!_off) misses++;
    _off = true;
    return false;
  }

  bool move(Offset point) {
    if (done || _last == null) return false;
    final travel = (point - _last!).distance;
    if (travel < 0.35) return false;
    final forward = min(12, ((3 + travel * 1.7) / step).ceil());
    final points = strokes[stroke];
    var nearest = previous;
    var distance = (point - cursor).distance;
    // Compare locally so loops may cross earlier ink safely.
    for (
      var i = max(0, previous - 20);
      i <= min(points.length - 1, previous + forward);
      i++
    ) {
      final gap = (point - points[i]).distance;
      if (gap < distance) {
        nearest = i;
        distance = gap;
      }
    }
    if (nearest < previous - 3) {
      return _reject(TracingCorrection.reverse);
    }
    if (travel > 42) {
      return _reject(TracingCorrection.slowDown);
    }
    if (distance > tolerance ||
        (point - cursor).distance > forward * step + tolerance) {
      return _reject(TracingCorrection.returnToDot);
    }
    // Reject cutting a chord across a tight curve even if endpoints match.
    if (nearest > previous + 2) {
      final delta = point - _last!;
      for (var i = previous + 1; i < nearest; i++) {
        final offset = points[i] - _last!;
        final t =
            ((offset.dx * delta.dx + offset.dy * delta.dy) /
                    delta.distanceSquared)
                .clamp(0.0, 1.0);
        if ((offset - delta * t).distance > tolerance) {
          return _reject(TracingCorrection.returnToDot);
        }
      }
    }
    correction = null;
    _last = point;
    _off = false;
    previous = max(previous, nearest);
    if (previous >= points.length - 2) {
      stroke++;
      previous = 0;
      end();
    }
    return true;
  }

  void end() {
    _last = null;
    _off = false;
  }

  void undo() {
    correction = null;
    end();
    if (_history.isEmpty) return;
    final snapshot = _history.removeLast();
    stroke = snapshot.$1;
    previous = snapshot.$2;
    misses = snapshot.$3;
  }

  void clear() {
    correction = null;
    end();
    _history.clear();
    stroke = 0;
    previous = 0;
    misses = 0;
  }
}

/// Compares freehand strokes in order at equal arc-length intervals.
ShapeResult checkShape(List<List<Offset>> model, List<List<Offset>> input) {
  if (input.length != model.length || input.isEmpty) {
    return ShapeResult(0, min(input.length, model.length - 1));
  }
  Rect bounds(List<List<Offset>> lines) => lines
      .expand((line) => line)
      .fold<Rect?>(
        null,
        (box, v) => box == null
            ? Rect.fromPoints(v, v)
            : box.expandToInclude(Rect.fromPoints(v, v)),
      )!;
  if (input.any((line) => line.length < 2)) {
    return ShapeResult(0, input.indexWhere((line) => line.length < 2));
  }
  final a = bounds(model);
  final b = bounds(input);
  final scale = a.longestSide / max(b.longestSide, 1);
  if (scale < 0.65 || scale > 1.8) return const ShapeResult(0, 0);
  var worst = 100;
  var index = 0;
  for (var i = 0; i < model.length; i++) {
    final reference = _curve(model[i]);
    final filtered = _smooth(input[i]);
    final actual = _curve(
      filtered.map((v) => (v - b.center) * scale + a.center).toList(),
    );
    if (actual == null || reference == null) return ShapeResult(0, i);
    var total = 0.0;
    var peak = 0.0;
    for (var k = 0; k <= 48; k++) {
      final u = reference
          .getTangentForOffset(reference.length * k / 48)!
          .position;
      final v = actual.getTangentForOffset(actual.length * k / 48)!.position;
      final d = (u - v).distance;
      total += d;
      peak = max(peak, d);
    }
    final penalty =
        total / 49 * 1.15 +
        peak * 0.26 +
        35 * (actual.length / reference.length - 1).abs();
    final score = (100 - penalty).round().clamp(0, 100);
    if (score < worst) {
      worst = score;
      index = i;
    }
  }
  return ShapeResult(worst, worst >= 65 ? null : index);
}

PathMetric? _curve(List<Offset> points) {
  final curves = (Path()..addPolygon(points, false)).computeMetrics().iterator;
  return curves.moveNext() ? curves.current : null;
}

List<Offset> _smooth(List<Offset> points) => [
  points.first,
  for (var i = 1; i < points.length - 1; i++)
    if (_reverses(points[i] - points[i - 1], points[i + 1] - points[i]) &&
        (points[i] - points[i - 1]).distance < 5 &&
        (points[i] - points[i + 1]).distance < 5)
      (points[i - 1] + points[i] * 2 + points[i + 1]) / 4
    else
      points[i],
  points.last,
];

bool _reverses(Offset incoming, Offset outgoing) =>
    incoming.dx * outgoing.dx + incoming.dy * outgoing.dy < 0;
