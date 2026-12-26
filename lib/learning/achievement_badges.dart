import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../data/thai_alphabet.dart';
import '../services/app_state.dart';
import 'learner_rank.dart';

class AchievementBadge {
  const AchievementBadge({
    required this.id,
    required this.titleMy,
    required this.requirementMy,
    required this.icon,
    required this.color,
    required this.current,
    required this.target,
  });

  final String id;
  final String titleMy;
  final String requirementMy;
  final IconData icon;
  final Color color;
  final int current;
  final int target;

  bool get unlocked => current >= target;
  int get clampedCurrent => current.clamp(0, target);
  double get progress => target <= 0 ? 1 : (current / target).clamp(0.0, 1.0);
}

List<AchievementBadge> evaluateAchievementBadges({
  required PhraseRepository repository,
  required AppState appState,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final completedLessons = LearnerRank(repository, appState.learning).completed;
  final completedUnits =
      repository.course?.units
          .where(
            (u) =>
                u.lessons.isNotEmpty &&
                u.lessons.every(
                  (l) => appState.learning.course.completed.containsKey(l.id),
                ),
          )
          .length ??
      0;
  final streak = appState.learning.streak(today);
  final practicedCount = appState.practicedLetters.length;
  final practicedVowels = thaiVowels
      .where((v) => appState.isLetterPracticed(v.glyph))
      .length;
  final shields = appState.streakFreezes + appState.learning.frozenDays.length;

  return [
    AchievementBadge(
      id: 'first_lesson',
      titleMy: 'ပထမခြေလှမ်း',
      requirementMy: 'သင်ခန်းစာ ၁ ခု ပြီးအောင် လေ့လာပါ',
      icon: Icons.flag_rounded,
      color: const Color(0xFF0D9488),
      current: completedLessons,
      target: 1,
    ),
    AchievementBadge(
      id: 'five_lessons',
      titleMy: 'တက်ကြွလေ့လာသူ',
      requirementMy: 'သင်ခန်းစာ ၅ ခု ပြီးအောင် လေ့လာပါ',
      icon: Icons.school_rounded,
      color: const Color(0xFF6366F1),
      current: completedLessons,
      target: 5,
    ),
    AchievementBadge(
      id: 'first_unit',
      titleMy: 'ယူနစ် ၁ ခု ပြီး',
      requirementMy: 'ယူနစ် ၁ ခုလုံး အပြီးသတ်ပါ',
      icon: Icons.workspace_premium_rounded,
      color: const Color(0xFFF59E0B),
      current: completedUnits,
      target: 1,
    ),
    AchievementBadge(
      id: 'streak_3',
      titleMy: '၃ ရက်ဆက်',
      requirementMy: '၃ ရက်ဆက်တိုက် လေ့ကျင့်ပါ',
      icon: Icons.local_fire_department_rounded,
      color: const Color(0xFFF97316),
      current: streak,
      target: 3,
    ),
    AchievementBadge(
      id: 'streak_7',
      titleMy: '၇ ရက်ဆက် ဇွဲ',
      requirementMy: '၇ ရက်ဆက်တိုက် လေ့ကျင့်ပါ',
      icon: Icons.whatshot_rounded,
      color: const Color(0xFFEF4444),
      current: streak,
      target: 7,
    ),
    AchievementBadge(
      id: 'first_letter',
      titleMy: 'အက္ခရာ စရေးသူ',
      requirementMy: 'ထိုင်းအက္ခရာ ၁ လုံး ရေးကျင့်ပါ',
      icon: Icons.draw_rounded,
      color: const Color(0xFF0EA5E9),
      current: practicedCount,
      target: 1,
    ),
    AchievementBadge(
      id: 'ten_letters',
      titleMy: 'အက္ခရာ ၁၀ လုံး',
      requirementMy: 'ထိုင်းအက္ခရာ ၁၀ လုံး ရေးကျင့်ပါ',
      icon: Icons.edit_note_rounded,
      color: const Color(0xFF8B5CF6),
      current: practicedCount,
      target: 10,
    ),
    AchievementBadge(
      id: 'vowels_starter',
      titleMy: 'သရ ၁၀ လုံး',
      requirementMy: 'ထိုင်းသရ ၁၀ လုံး ရေးကျင့်ပါ',
      icon: Icons.text_fields_rounded,
      color: const Color(0xFFEC4899),
      current: practicedVowels,
      target: 10,
    ),
    AchievementBadge(
      id: 'alpha_quiz_pro',
      titleMy: 'အက္ခရာ ဉာဏ်စမ်း',
      requirementMy: 'အက္ခရာ ဉာဏ်စမ်းမှာ ၈/၁၀ နှင့်အထက် ဖြေပါ',
      icon: Icons.quiz_rounded,
      color: const Color(0xFF10B981),
      current: appState.alphabetQuizBest,
      target: 8,
    ),
    AchievementBadge(
      id: 'tone_ear_pro',
      titleMy: 'အသံ ၅ မျိုး နားပါးသူ',
      requirementMy: 'အသံခွဲ ဉာဏ်စမ်းမှာ ၆/၈ နှင့်အထက် ဖြေပါ',
      icon: Icons.graphic_eq_rounded,
      color: const Color(0xFF3B82F6),
      current: appState.toneQuizBest,
      target: 6,
    ),
    AchievementBadge(
      id: 'saved_ten',
      titleMy: 'စကားစု ၁၀ ခု သိမ်း',
      requirementMy: 'အသုံးဝင်တဲ့ စကားစု ၁၀ ခု သိမ်းထားပါ',
      icon: Icons.favorite_rounded,
      color: const Color(0xFFF43F5E),
      current: appState.favorites.length,
      target: 10,
    ),
    AchievementBadge(
      id: 'shield_keeper',
      titleMy: 'ရက်ဆက် ကာကွယ်သူ',
      requirementMy: 'ရက်ဆက် ကာကွယ်ဒိုင်း ၁ ခု ရယူပါ',
      icon: Icons.shield_rounded,
      color: const Color(0xFF0284C7),
      current: shields,
      target: 1,
    ),
  ];
}
