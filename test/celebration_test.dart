import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/services/lesson_sfx.dart';
import 'package:thai_for_myanmar/widgets/celebration.dart';

void main() {
  testWidgets('Celebration renders child and settles cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Celebration(child: Text('Done'))),
      ),
    );
    expect(find.text('Done'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Celebration skips animation when reduced motion is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: Celebration(child: Text('Done'))),
        ),
      ),
    );
    expect(find.text('Done'), findsOneWidget);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test(
    'LessonSfx.playChime handles muted, disabled and unmuted safely in tests',
    () async {
      LessonSfx.enabled = false;
      await LessonSfx.playChime(volume: 1);
      LessonSfx.enabled = true;
      await LessonSfx.playChime(volume: 0);
      await LessonSfx.playChime(volume: double.nan);
      await LessonSfx.playChime(volume: 1);
      await LessonSfx.disposeForTest();
    },
  );
}
