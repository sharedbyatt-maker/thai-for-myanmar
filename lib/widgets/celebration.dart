import 'dart:math';

import 'package:flutter/material.dart';

class Celebration extends StatelessWidget {
  const Celebration({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final scheme = Theme.of(context).colorScheme;
    final palette = [
      scheme.primary,
      scheme.secondary,
      const Color(0xFFF59E0B),
      const Color(0xFF0D9488),
      scheme.tertiary,
    ];
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1900),
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, value, child) =>
          CustomPaint(foregroundPainter: _Shower(value, palette), child: child),
    );
  }
}

class _Shower extends CustomPainter {
  _Shower(this.t, this.palette);

  final double t;
  final List<Color> palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final rng = Random(71);
    final alpha = ((1 - t) * 310).round().clamp(0, 255);
    for (var i = 0; i < 58; i++) {
      final x = rng.nextDouble() * size.width;
      final y = size.height * (t * 1.65 - rng.nextDouble() * 0.65);
      if (y < 0 || y > size.height) continue;
      canvas.save();
      canvas.translate(x + 12 * sin(i + t * 8), y);
      canvas.rotate(i + t * 10);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-3, -6, 6, 12),
          const Radius.circular(2),
        ),
        Paint()..color = palette[i % palette.length].withAlpha(alpha),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Shower old) => old.t != t || old.palette != palette;
}
