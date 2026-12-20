import 'package:flutter/material.dart';

class LessonTopicHeader extends SliverPersistentHeaderDelegate {
  LessonTopicHeader({required this.extent, required this.child});
  final double extent;
  final Widget child;
  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: child);
  @override
  bool shouldRebuild(covariant LessonTopicHeader oldDelegate) =>
      oldDelegate.extent != extent || oldDelegate.child != child;
}

class LessonPathLink extends CustomPainter {
  LessonPathLink({required this.left, required this.color});
  final bool left;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final start = size.width * (left ? .39 : .61);
    final end = size.width * (left ? .61 : .39);
    final path = Path()
      ..moveTo(start, 0)
      ..cubicTo(start, 20, end, 12, end, size.height);
    final paint = Paint()..color = color;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        final t = metric.getTangentForOffset(d);
        if (t != null) canvas.drawCircle(t.position, 2.5, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant LessonPathLink oldDelegate) =>
      oldDelegate.left != left || oldDelegate.color != color;
}
