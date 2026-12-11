import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Seam over the platform review APIs so unit tests never touch platform
/// channels.
abstract interface class ReviewRequester {
  Future<bool> isAvailable();

  Future<void> requestReview();
}

class PlatformReviewRequester implements ReviewRequester {
  const PlatformReviewRequester();

  @override
  Future<bool> isAvailable() {
    // The native review flow is a mobile-store feature; never attempt it on
    // web. Desktop and other unsupported platforms report unavailable (or
    // throw, which the prompt service swallows).
    if (kIsWeb) return Future<bool>.value(false);
    return InAppReview.instance.isAvailable();
  }

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();
}

/// Gentle, once-per-user Google Play in-app review prompt.
///
/// Fires at most once per user: after the 3rd completed guided lesson or a
/// 3-day streak, whichever comes first. Callers must invoke [maybePrompt]
/// only at a safe moment (back on the Learn/home surface), never mid-quiz or
/// mid-lesson. Any unavailability or error degrades silently.
class InAppReviewPrompt {
  InAppReviewPrompt({
    ReviewRequester? requester,
    Future<SharedPreferences> Function()? preferencesLoader,
  }) : _requester = requester ?? const PlatformReviewRequester(),
       _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance;

  static const requestedKey = 'in_app_review_requested_v1';
  static const lessonThreshold = 3;
  static const streakThreshold = 3;

  final ReviewRequester _requester;
  final Future<SharedPreferences> Function() _preferencesLoader;

  /// Guards against repeated attempts within one app session when the
  /// platform flow is unavailable. The persisted flag is only written after
  /// a successful request, so a later session may try again.
  bool _attemptedThisSession = false;

  static bool shouldPrompt({
    required int completedGuidedLessons,
    required int streakDays,
  }) =>
      completedGuidedLessons >= lessonThreshold ||
      streakDays >= streakThreshold;

  /// Returns true only when a review request was actually made.
  Future<bool> maybePrompt({
    required int completedGuidedLessons,
    required int streakDays,
  }) async {
    if (_attemptedThisSession ||
        !shouldPrompt(
          completedGuidedLessons: completedGuidedLessons,
          streakDays: streakDays,
        )) {
      return false;
    }
    _attemptedThisSession = true;
    try {
      final preferences = await _preferencesLoader();
      if (preferences.getBool(requestedKey) ?? false) return false;
      if (!await _requester.isAvailable()) return false;
      await _requester.requestReview();
      await preferences.setBool(requestedKey, true);
      return true;
    } catch (_) {
      // Unavailable platform, missing store, or any plugin error: stay
      // silent and leave the persisted flag unset.
      return false;
    }
  }
}

/// Shared instance so the once-per-session guard spans every call site.
final inAppReviewPrompt = InAppReviewPrompt();
