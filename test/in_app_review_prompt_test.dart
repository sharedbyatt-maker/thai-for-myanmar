import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/services/in_app_review_prompt.dart';

class _FakeReviewRequester implements ReviewRequester {
  _FakeReviewRequester({
    this.available = true,
    this.throwOnAvailable = false,
    this.throwOnRequest = false,
  });

  bool available;
  bool throwOnAvailable;
  bool throwOnRequest;
  int availabilityChecks = 0;
  int requests = 0;

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    if (throwOnAvailable) throw StateError('unavailable');
    return available;
  }

  @override
  Future<void> requestReview() async {
    requests++;
    if (throwOnRequest) throw StateError('request failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('shouldPrompt thresholds', () {
    test('below both milestones does not prompt', () {
      expect(
        InAppReviewPrompt.shouldPrompt(
          completedGuidedLessons: 2,
          streakDays: 2,
        ),
        isFalse,
      );
      expect(
        InAppReviewPrompt.shouldPrompt(
          completedGuidedLessons: 0,
          streakDays: 0,
        ),
        isFalse,
      );
    });

    test('3rd guided lesson prompts', () {
      expect(
        InAppReviewPrompt.shouldPrompt(
          completedGuidedLessons: 3,
          streakDays: 1,
        ),
        isTrue,
      );
    });

    test('3-day streak prompts', () {
      expect(
        InAppReviewPrompt.shouldPrompt(
          completedGuidedLessons: 1,
          streakDays: 3,
        ),
        isTrue,
      );
    });
  });

  test('below threshold never touches the platform or persistence', () async {
    final requester = _FakeReviewRequester();
    final prompt = InAppReviewPrompt(requester: requester);

    expect(
      await prompt.maybePrompt(completedGuidedLessons: 2, streakDays: 2),
      isFalse,
    );
    expect(requester.availabilityChecks, 0);
    expect(requester.requests, 0);

    // Crossing the threshold later in the same session still prompts.
    expect(
      await prompt.maybePrompt(completedGuidedLessons: 3, streakDays: 2),
      isTrue,
    );
    expect(requester.requests, 1);
  });

  test('requests once, persists the flag, and never repeats', () async {
    final requester = _FakeReviewRequester();
    final prompt = InAppReviewPrompt(requester: requester);

    expect(
      await prompt.maybePrompt(completedGuidedLessons: 3, streakDays: 0),
      isTrue,
    );
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(InAppReviewPrompt.requestedKey), isTrue);

    // Same session: no second attempt.
    expect(
      await prompt.maybePrompt(completedGuidedLessons: 9, streakDays: 9),
      isFalse,
    );
    // Later session (new instance): persisted flag blocks it.
    final nextSession = InAppReviewPrompt(requester: requester);
    expect(
      await nextSession.maybePrompt(completedGuidedLessons: 9, streakDays: 9),
      isFalse,
    );
    expect(requester.requests, 1);
  });

  test('streak milestone alone requests the review', () async {
    final requester = _FakeReviewRequester();
    final prompt = InAppReviewPrompt(requester: requester);

    expect(
      await prompt.maybePrompt(completedGuidedLessons: 0, streakDays: 3),
      isTrue,
    );
    expect(requester.requests, 1);
  });

  test(
    'unavailable degrades silently, leaves flag unset, no session retry',
    () async {
      final requester = _FakeReviewRequester(available: false);
      final prompt = InAppReviewPrompt(requester: requester);

      expect(
        await prompt.maybePrompt(completedGuidedLessons: 3, streakDays: 3),
        isFalse,
      );
      expect(requester.requests, 0);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getBool(InAppReviewPrompt.requestedKey), isNull);

      // No repeated platform checks within the same session.
      expect(
        await prompt.maybePrompt(completedGuidedLessons: 4, streakDays: 4),
        isFalse,
      );
      expect(requester.availabilityChecks, 1);

      // A later session may try again once the flow becomes available.
      requester.available = true;
      final nextSession = InAppReviewPrompt(requester: requester);
      expect(
        await nextSession.maybePrompt(completedGuidedLessons: 4, streakDays: 4),
        isTrue,
      );
      expect(requester.requests, 1);
    },
  );

  test('platform errors degrade silently and leave the flag unset', () async {
    final throwingAvailable = _FakeReviewRequester(throwOnAvailable: true);
    expect(
      await InAppReviewPrompt(
        requester: throwingAvailable,
      ).maybePrompt(completedGuidedLessons: 3, streakDays: 0),
      isFalse,
    );

    final throwingRequest = _FakeReviewRequester(throwOnRequest: true);
    expect(
      await InAppReviewPrompt(
        requester: throwingRequest,
      ).maybePrompt(completedGuidedLessons: 0, streakDays: 3),
      isFalse,
    );

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(InAppReviewPrompt.requestedKey), isNull);
  });
}
