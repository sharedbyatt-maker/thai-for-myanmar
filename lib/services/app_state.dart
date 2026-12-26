import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../learning/learning_progress.dart';
import '../models/phrase_issue.dart';
import 'app_haptics.dart';

class AppState extends ChangeNotifier {
  static const _favoritesKey = 'thai_for_myanmar.favorites.v1';
  static const _learnedKey = 'thai_for_myanmar.learned.v1';
  static const _recentKey = 'thai_for_myanmar.recent.v1';
  static const _themeKey = 'thai_for_myanmar.theme.v1';
  static const _hapticsKey = 'thai_for_myanmar.haptics.v1';
  static const _politeKey = 'thai_for_myanmar.polite.v1';
  static const _quizKey = 'thai_for_myanmar.quiz_count.v1';
  static const _learningKey = 'thai_for_myanmar.learning.v1';
  static const _backupKey = '$_learningKey.backup';
  bool _saveFailed = false;
  bool get saveFailed => _saveFailed;
  String? _lastGood;

  static const _volumeKey = 'thai_for_myanmar.audio_volume.v1';
  static const _issuesKey = 'thai_for_myanmar.phrase_issues.v1';
  static const _xpBoostKey = 'thai_for_myanmar.xp_boost_until.v1';
  static const _practicedLettersKey = 'thai_for_myanmar.practiced_letters.v1';
  static const _letterStarsKey = 'thai_for_myanmar.letter_stars.v1';
  static const _alphabetQuizBestKey = 'thai_for_myanmar.alphabet_quiz_best.v1';
  static const _alphabetQuizCountKey =
      'thai_for_myanmar.alphabet_quiz_count.v1';
  static const _toneQuizBestKey = 'thai_for_myanmar.tone_quiz_best.v1';
  static const _toneQuizCountKey = 'thai_for_myanmar.tone_quiz_count.v1';

  SharedPreferences? _preferences;
  final Set<String> _favorites = <String>{};
  final Set<String> _learned = <String>{};
  final Set<String> _practicedLetters = <String>{};
  final Map<String, int> _letterStars = <String, int>{};
  int _alphabetQuizBest = 0;
  int _alphabetQuizCount = 0;
  int _toneQuizBest = 0;
  int _toneQuizCount = 0;
  final List<String> _recent = <String>[];
  String _themePreference = 'system';
  bool _hapticsEnabled = true;
  String _politeStyle = 'female';
  int _quizCount = 0;
  LearningProgress _learning = LearningProgress();
  double _audioVolume = 1;
  DateTime? _xpBoostUntil;
  final List<PhraseIssue> _issues = [];
  Future<void> _issueWrites = Future<void>.value();
  Future<void> _learningWrites = Future<void>.value();

  Set<String> get favorites => Set<String>.unmodifiable(_favorites);
  Set<String> get learned => Set<String>.unmodifiable(_learned);
  Set<String> get practicedLetters =>
      Set<String>.unmodifiable(_practicedLetters);
  bool isLetterPracticed(String glyph) => _practicedLetters.contains(glyph);
  int letterStars(String glyph) =>
      _letterStars[glyph] ?? (_practicedLetters.contains(glyph) ? 1 : 0);
  int get alphabetQuizBest => _alphabetQuizBest;
  int get alphabetQuizCount => _alphabetQuizCount;
  int get toneQuizBest => _toneQuizBest;
  int get toneQuizCount => _toneQuizCount;
  int get streakFreezes => _learning.streakFreezes;
  bool get canAddStreakFreeze =>
      _learning.streakFreezes < LearningProgress.maxStreakFreezes;
  List<String> get recent => List<String>.unmodifiable(_recent);
  String get themePreference => _themePreference;
  bool get hapticsEnabled => _hapticsEnabled;
  String get politeStyle => _politeStyle;
  int get quizCount => _quizCount;
  LearningProgress get learning => _learning;
  double get audioVolume => _audioVolume;
  DateTime? get xpBoostUntil => _xpBoostUntil;
  bool isXpBoostActive([DateTime? now]) =>
      _xpBoostUntil != null && _xpBoostUntil!.isAfter(now ?? DateTime.now());
  Duration xpBoostRemaining([DateTime? now]) {
    final current = now ?? DateTime.now();
    if (_xpBoostUntil == null || !_xpBoostUntil!.isAfter(current)) {
      return Duration.zero;
    }
    return _xpBoostUntil!.difference(current);
  }

  Future<void> activateXpBoost({
    Duration duration = const Duration(minutes: 15),
    DateTime? now,
  }) async {
    final until = (now ?? DateTime.now()).add(duration);
    _xpBoostUntil = until;
    try {
      await _preferences?.setInt(_xpBoostKey, until.millisecondsSinceEpoch);
    } catch (_) {
      // Keep the active boost in memory even if local storage fails.
    }
    notifyListeners();
  }

  List<PhraseIssue> get phraseIssues => List.unmodifiable(_issues);

  Future<void> load() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      Object? read(String key) => _preferences!.get(key);
      List<String> strings(String key) {
        final value = read(key);
        return value is List
            ? value
                  .whereType<String>()
                  .where((s) => s.isNotEmpty)
                  .toSet()
                  .toList()
            : <String>[];
      }

      _favorites
        ..clear()
        ..addAll(strings(_favoritesKey));
      _learned
        ..clear()
        ..addAll(strings(_learnedKey));
      _practicedLetters
        ..clear()
        ..addAll(strings(_practicedLettersKey));
      _letterStars.clear();
      final rawStars = read(_letterStarsKey);
      if (rawStars is String && rawStars.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawStars);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              final value = entry.value;
              if (entry.key is String &&
                  (entry.key as String).isNotEmpty &&
                  value is int) {
                final clamped = value.clamp(1, 3);
                _letterStars[entry.key as String] = clamped;
                _practicedLetters.add(entry.key as String);
              }
            }
          }
        } catch (_) {
          // Ignore malformed star metadata while preserving practiced glyphs.
        }
      }
      _recent
        ..clear()
        ..addAll(strings(_recentKey).take(12));
      final theme = read(_themeKey);
      _themePreference = const {'system', 'light', 'dark'}.contains(theme)
          ? theme as String
          : 'system';
      final haptics = read(_hapticsKey);
      _hapticsEnabled = haptics is bool ? haptics : true;
      AppHaptics.enabled = _hapticsEnabled;
      final polite = read(_politeKey);
      _politeStyle = const {'male', 'female'}.contains(polite)
          ? polite as String
          : 'female';
      final quizCount = read(_quizKey);
      _quizCount = quizCount is int && quizCount >= 0 ? quizCount : 0;
      int nonNeg(String key) {
        final v = read(key);
        return v is int && v >= 0 ? v : 0;
      }

      _alphabetQuizBest = nonNeg(_alphabetQuizBestKey).clamp(0, 10);
      _alphabetQuizCount = nonNeg(_alphabetQuizCountKey);
      _toneQuizBest = nonNeg(_toneQuizBestKey).clamp(0, 8);
      _toneQuizCount = nonNeg(_toneQuizCountKey);
      final volume = read(_volumeKey);
      _audioVolume = volume is num && volume.isFinite
          ? volume.toDouble().clamp(0.0, 1.0)
          : 1;
      final boostMs = read(_xpBoostKey);
      _xpBoostUntil = boostMs is int && boostMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(boostMs)
          : null;
      _issues.clear();
      try {
        final savedIssues = read(_issuesKey);
        if (savedIssues is String) {
          final rows = jsonDecode(savedIssues) as List<dynamic>;
          for (final row in rows.take(100)) {
            final issue = PhraseIssue.tryParse(row);
            if (issue != null) _issues.add(issue);
          }
        }
      } catch (_) {
        _issues.clear();
      }
      _learning = LearningProgress();
      _lastGood = null;
      for (final key in [_learningKey, _backupKey]) {
        final saved = read(key);
        if (saved is! String) continue;
        try {
          final data = jsonDecode(saved) as Map<String, dynamic>;
          if (data['schemaVersion'] != 1) continue;
          _learning = LearningProgress.fromJson(data);
          _lastGood = saved;
          break;
        } catch (_) {
          // Try the previous successful snapshot.
        }
      }
      if (_learning.applyStreakFreezeIfNeeded(DateTime.now())) {
        unawaited(_persistLearning());
      }
    } catch (_) {
      // Keep the bundled learning experience usable if local storage is unavailable.
      _preferences = null;
    }
    notifyListeners();
  }

  bool isFavorite(String phraseId) => _favorites.contains(phraseId);

  Future<void> toggleFavorite(String phraseId) async {
    if (!_favorites.add(phraseId)) _favorites.remove(phraseId);
    await _saveStringList(_favoritesKey, _favorites.toList()..sort());
    notifyListeners();
  }

  Future<void> markLearned(String phraseId) async {
    if (_learned.add(phraseId)) {
      await _saveStringList(_learnedKey, _learned.toList()..sort());
      notifyListeners();
    }
  }

  Future<void> markLetterPracticed(String glyph, {int stars = 3}) async {
    if (glyph.isEmpty) return;
    final clamped = stars.clamp(1, 3);
    final added = _practicedLetters.add(glyph);
    final prevStars = _letterStars[glyph] ?? 0;
    final improved = clamped > prevStars;
    if (added) {
      await _saveStringList(
        _practicedLettersKey,
        _practicedLetters.toList()..sort(),
      );
    }
    if (improved) {
      _letterStars[glyph] = clamped;
      try {
        await _preferences?.setString(
          _letterStarsKey,
          jsonEncode(_letterStars),
        );
      } catch (_) {
        // Keep stars in memory even if local storage fails.
      }
    }
    if (added || improved) {
      notifyListeners();
    }
  }

  Future<void> remember(String phraseId) async {
    _recent.remove(phraseId);
    _recent.insert(0, phraseId);
    if (_recent.length > 12) _recent.removeRange(12, _recent.length);
    await _saveStringList(_recentKey, _recent);
    notifyListeners();
  }

  Future<void> setThemePreference(String value) async {
    if (!const {'system', 'light', 'dark'}.contains(value)) return;
    _themePreference = value;
    await _saveValue(() async {
      await _preferences?.setString(_themeKey, value);
    });
    notifyListeners();
  }

  Future<void> setHapticsEnabled(bool value) async {
    if (_hapticsEnabled == value) return;
    _hapticsEnabled = value;
    AppHaptics.enabled = value;
    await _saveValue(() async {
      await _preferences?.setBool(_hapticsKey, value);
    });
    notifyListeners();
  }

  Future<void> setPoliteStyle(String value) async {
    if (!const {'male', 'female'}.contains(value)) return;
    _politeStyle = value;
    await _saveValue(() async {
      await _preferences?.setString(_politeKey, value);
    });
    notifyListeners();
  }

  Future<void> recordQuizCompletion() async {
    _quizCount += 1;
    await _saveValue(() async {
      await _preferences?.setInt(_quizKey, _quizCount);
    });
    notifyListeners();
  }

  Future<void> recordAlphabetQuiz(int score) async {
    final clamped = score.clamp(0, 10);
    _alphabetQuizCount += 1;
    if (clamped > _alphabetQuizBest) _alphabetQuizBest = clamped;
    await _saveValue(() async {
      await _preferences?.setInt(_alphabetQuizCountKey, _alphabetQuizCount);
      await _preferences?.setInt(_alphabetQuizBestKey, _alphabetQuizBest);
    });
    notifyListeners();
  }

  Future<void> recordToneQuiz(int score) async {
    final clamped = score.clamp(0, 8);
    _toneQuizCount += 1;
    if (clamped > _toneQuizBest) _toneQuizBest = clamped;
    await _saveValue(() async {
      await _preferences?.setInt(_toneQuizCountKey, _toneQuizCount);
      await _preferences?.setInt(_toneQuizBestKey, _toneQuizBest);
    });
    notifyListeners();
  }

  Future<bool> grantStreakFreeze() async {
    if (!canAddStreakFreeze) return false;
    _learning.streakFreezes += 1;
    await saveCourse();
    return true;
  }

  Future<void> recordReview(
    String phraseId,
    LearningMode mode,
    int quality, {
    DateTime? now,
  }) async {
    _learning.record(phraseId, mode, quality, now ?? DateTime.now());
    if (quality >= 3) _learned.add(phraseId);
    notifyListeners();
    await _persistLearning();
    await _saveStringList(_learnedKey, _learned.toList()..sort());
  }

  Future<void> completePracticalLesson(String id) async {
    _learning.completePractical(id, DateTime.now());
    notifyListeners();
    await _persistLearning();
  }

  Future<void> saveCourse() async {
    notifyListeners();
    await _persistLearning();
  }

  Future<void> finishStudySession({String? lessonId}) async {
    _learning.finishSession(lessonId: lessonId);
    notifyListeners();
    await _persistLearning();
  }

  Future<void> setDailyGoal(int goal) async {
    if (!const {5, 10, 20}.contains(goal)) return;
    _learning.dailyGoal = goal;
    notifyListeners();
    await _persistLearning();
  }

  Future<void> completeOnboarding() async {
    _learning.onboardingComplete = true;
    notifyListeners();
    await _persistLearning();
  }

  Future<void> setAudioVolume(double volume) async {
    if (!volume.isFinite) return;
    _audioVolume = volume.clamp(0.0, 1.0);
    notifyListeners();
    await _saveValue(() async {
      await _preferences?.setDouble(_volumeKey, _audioVolume);
    });
  }

  Future<bool> savePhraseIssue({
    required String phraseId,
    required String thai,
    required String myanmar,
    required String description,
  }) {
    final trimmed = description.trim();
    if (trimmed.isEmpty || trimmed.length > 1000 || phraseId.isEmpty) {
      return Future<bool>.value(false);
    }
    final issue = PhraseIssue(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      phraseId: phraseId,
      thai: thai,
      myanmar: myanmar,
      description: trimmed,
      createdAt: DateTime.now(),
    );
    final result = _issueWrites.then((_) async {
      if (_issues.length >= 100 || _preferences == null) return false;
      final next = [issue, ..._issues];
      try {
        final saved = await _preferences!.setString(
          _issuesKey,
          jsonEncode(next.map((row) => row.toJson()).toList()),
        );
        if (!saved) return false;
        _issues
          ..clear()
          ..addAll(next);
        notifyListeners();
        return true;
      } catch (_) {
        return false;
      }
    });
    _issueWrites = result.then<void>((_) {});
    return result;
  }

  Future<bool> removePhraseIssue(String id) {
    final result = _issueWrites.then((_) async {
      final next = _issues.where((row) => row.id != id).toList();
      if (next.length == _issues.length || _preferences == null) return false;
      try {
        final saved = await _preferences!.setString(
          _issuesKey,
          jsonEncode(next.map((row) => row.toJson()).toList()),
        );
        if (!saved) return false;
        _issues
          ..clear()
          ..addAll(next);
        notifyListeners();
        return true;
      } catch (_) {
        return false;
      }
    });
    _issueWrites = result.then<void>((_) {});
    return result;
  }

  Future<void> _persistLearning() {
    final snapshot = jsonEncode(_learning.toJson());
    _learningWrites = _learningWrites.then((_) async {
      var saved = false;
      for (var attempt = 0; attempt < 2 && !saved; attempt++) {
        try {
          _preferences ??= await SharedPreferences.getInstance();
          final prefs = _preferences!;
          final original = prefs.get(_learningKey);
          final previous = _lastGood ?? (original is String ? original : null);
          if (previous != null && previous != snapshot) {
            if (!await prefs.setString(_backupKey, previous)) continue;
          }
          saved = await prefs.setString(_learningKey, snapshot);
          if (saved) _lastGood = snapshot;
        } catch (_) {
          // Retry once, keeping the last known good snapshot intact.
        }
      }
      if (_saveFailed == saved) {
        _saveFailed = !saved;
        notifyListeners();
      }
    });
    return _learningWrites;
  }

  Future<void> _saveValue(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {
      // A failed write never prevents the current session or a UI update.
    }
  }

  Future<void> _saveStringList(String key, List<String> value) async {
    try {
      await _preferences?.setStringList(key, value);
    } catch (_) {
      // State remains available in memory for the current app session.
    }
  }
}
