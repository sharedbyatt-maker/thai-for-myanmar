import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum AppHapticKind { selection, light, success, celebrate, error }

/// Centralized, policy-safe haptic feedback helper backed strictly by Flutter's
/// built-in [HapticFeedback] APIs (zero extra packages, zero Android `VIBRATE`
/// permission, and never uses [HapticFeedback.vibrate]).
class AppHaptics {
  AppHaptics._();

  static bool enabled = true;
  static DateTime? _lastErrorAt;

  @visibleForTesting
  static const Duration errorThrottle = Duration(milliseconds: 120);

  @visibleForTesting
  static void Function(AppHapticKind kind)? testDispatcher;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @visibleForTesting
  static void resetForTest() {
    enabled = true;
    _lastErrorAt = null;
    testDispatcher = null;
    clock = DateTime.now;
  }

  static void selection() =>
      _emit(AppHapticKind.selection, HapticFeedback.selectionClick);

  static void light() => _emit(AppHapticKind.light, HapticFeedback.lightImpact);

  static void success() =>
      _emit(AppHapticKind.success, HapticFeedback.lightImpact);

  static void celebrate() =>
      _emit(AppHapticKind.celebrate, HapticFeedback.mediumImpact);

  static void error() {
    if (!enabled) return;
    final now = clock();
    final last = _lastErrorAt;
    if (last != null && now.difference(last) < errorThrottle) return;
    _lastErrorAt = now;
    _emit(AppHapticKind.error, HapticFeedback.heavyImpact);
  }

  static void _emit(AppHapticKind kind, Future<void> Function() action) {
    if (!enabled) return;
    final dispatcher = testDispatcher;
    if (dispatcher != null) {
      dispatcher(kind);
      return;
    }
    try {
      unawaited(action().catchError((Object _) {}));
    } catch (_) {
      // Ignore missing platform haptic channels on Web/Desktop/tests.
    }
  }
}
