import 'package:flutter/material.dart';

class ThaiWritingPad extends StatefulWidget {
  const ThaiWritingPad({
    required this.glyph,
    required this.accentColor,
    required this.practiced,
    required this.onMarkPracticed,
    this.onDrawingChanged,
    super.key,
  });

  final String glyph;
  final Color accentColor;
  final bool practiced;
  final VoidCallback onMarkPracticed;
  final ValueChanged<bool>? onDrawingChanged;

  @override
  State<ThaiWritingPad> createState() => _ThaiWritingPadState();
}

class _ThaiWritingPadState extends State<ThaiWritingPad> {
  final List<List<Offset>> _strokes = [];
  bool _showGuide = true;

  @override
  void didUpdateWidget(covariant ThaiWritingPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glyph != widget.glyph) {
      _strokes.clear();
    }
  }

  void _startStroke(Offset point) {
    setState(() => _strokes.add([point]));
  }

  void _appendPoint(Offset point) {
    if (_strokes.isEmpty) return;
    final current = _strokes.last;
    if (current.isEmpty || (current.last - point).distance >= 1.5) {
      setState(() => current.add(point));
    }
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(_strokes.removeLast);
  }

  void _clear() {
    if (_strokes.isEmpty) return;
    setState(_strokes.clear);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final guideColor = scheme.outlineVariant.withValues(alpha: 0.7);
    final hasStrokes = _strokes.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 248,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => widget.onDrawingChanged?.call(true),
            onPointerUp: (_) => widget.onDrawingChanged?.call(false),
            onPointerCancel: (_) => widget.onDrawingChanged?.call(false),
            child: GestureDetector(
              key: const ValueKey('thai-writing-canvas'),
              behavior: HitTestBehavior.opaque,
              onPanStart: (details) => _startStroke(details.localPosition),
              onPanUpdate: (details) => _appendPoint(details.localPosition),
              onPanEnd: (_) => widget.onDrawingChanged?.call(false),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _GridPainter(guideColor: guideColor)),
                  if (_showGuide)
                    IgnorePointer(
                      child: Center(
                        child: Text(
                          widget.glyph,
                          style: TextStyle(
                            fontSize: 152,
                            height: 1.0,
                            fontWeight: FontWeight.w500,
                            color: scheme.onSurface.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                    ),
                  CustomPaint(
                    painter: _StrokesPainter(
                      strokes: _strokes,
                      color: widget.accentColor,
                    ),
                  ),
                  if (!hasStrokes)
                    Positioned(
                      bottom: 10,
                      left: 12,
                      right: 12,
                      child: IgnorePointer(
                        child: Text(
                          'လက်နဲ့ အပေါ်ကနေ လိုက်ဆွဲကျင့်ပါ',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('alphabet-undo'),
              onPressed: hasStrokes ? _undo : null,
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: const Text('နောက်ပြန်'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('alphabet-clear'),
              onPressed: hasStrokes ? _clear : null,
              icon: const Icon(Icons.cleaning_services_outlined, size: 18),
              label: const Text('ရှင်းမယ်'),
            ),
            FilterChip(
              key: const ValueKey('alphabet-guide-toggle'),
              avatar: const Icon(Icons.visibility_outlined, size: 16),
              label: const Text('လမ်းညွှန်'),
              selected: _showGuide,
              onSelected: (value) => setState(() => _showGuide = value),
            ),
            FilledButton.icon(
              key: const ValueKey('alphabet-mark-practiced'),
              onPressed: widget.onMarkPracticed,
              icon: Icon(
                widget.practiced
                    ? Icons.check_circle_rounded
                    : Icons.check_rounded,
                size: 18,
              ),
              label: Text(widget.practiced ? 'ရေးကျင့်ပြီး' : 'မှတ်ထားမယ်'),
            ),
          ],
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.guideColor});

  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = guideColor
      ..strokeWidth = 1.0;
    final midX = size.width / 2;
    final midY = size.height / 2;
    final topY = size.height * 0.22;
    final baseY = size.height * 0.78;
    _drawDashedLine(
      canvas,
      Offset(16, topY),
      Offset(size.width - 16, topY),
      paint,
    );
    _drawDashedLine(
      canvas,
      Offset(16, midY),
      Offset(size.width - 16, midY),
      paint,
    );
    _drawDashedLine(
      canvas,
      Offset(16, baseY),
      Offset(size.width - 16, baseY),
      paint,
    );
    _drawDashedLine(
      canvas,
      Offset(midX, 16),
      Offset(midX, size.height - 16),
      paint,
    );
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    const dash = 6.0;
    const gap = 6.0;
    final total = (end - start).distance;
    if (total == 0) return;
    final dir = (end - start) / total;
    var offset = 0.0;
    while (offset < total) {
      final segmentEnd = (offset + dash).clamp(0.0, total);
      canvas.drawLine(start + dir * offset, start + dir * segmentEnd, paint);
      offset += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.guideColor != guideColor;
}

class _StrokesPainter extends CustomPainter {
  const _StrokesPainter({required this.strokes, required this.color});

  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 5, Paint()..color = color);
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length - 1; i++) {
        final p0 = stroke[i];
        final p1 = stroke[i + 1];
        path.quadraticBezierTo(
          p0.dx,
          p0.dy,
          (p0.dx + p1.dx) / 2,
          (p0.dy + p1.dy) / 2,
        );
      }
      path.lineTo(stroke.last.dx, stroke.last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokesPainter old) => true;
}
