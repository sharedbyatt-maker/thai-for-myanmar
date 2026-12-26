import 'dart:async';

import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../learning/study_quests.dart';
import '../services/ad_slot.dart';
import '../services/app_state.dart';
import '../widgets/playful_components.dart';

class QuestsScreen extends StatefulWidget {
  const QuestsScreen({
    required this.repository,
    required this.appState,
    this.onLearn,
    this.active = true,
    this.showAds = false,
    this.clock,
    super.key,
  });
  final PhraseRepository repository;
  final AppState appState;
  final VoidCallback? onLearn;
  final bool active;
  final bool showAds;
  final DateTime Function()? clock;

  @override
  State<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends State<QuestsScreen> {
  late final Timer _calendar;
  AppState get appState => widget.appState;
  PhraseRepository get repository => widget.repository;
  VoidCallback? get onLearn => widget.onLearn;
  @override
  void initState() {
    super.initState();
    _calendar = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && widget.active) setState(() {});
    });
  }

  @override
  void dispose() {
    _calendar.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: appState,
    builder: (context, _) {
      final quests = StudyQuests(
        repository,
        appState.learning,
        widget.clock?.call() ?? DateTime.now(),
      );
      final colors = Theme.of(context).colorScheme;
      final pending = quests.daily.where((q) => !q.complete).toList();
      return ListView(
        key: const ValueKey('quests-page'),
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6B43CB), Color(0xFF4740A0)],
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ဒီလရဲ့ စိန်ခေါ်မှု',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    ElephantBuddy(size: 64),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  quests.daysLeft > 0
                      ? 'ကျန်ချိန် ${quests.daysLeft} ရက် ${quests.hoursLeft} နာရီ'
                      : quests.hoursLeft > 0
                      ? 'ကျန်ချိန် ${quests.hoursLeft} နာရီ'
                      : 'ကျန်ချိန် ၁ နာရီအောက်',
                  style: const TextStyle(color: Colors.white),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Icon(
                      quests.monthly.complete
                          ? Icons.workspace_premium_rounded
                          : Icons.shield_rounded,
                      color: const Color(0xFFFFD47A),
                      size: 68,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  quests.monthly.complete
                      ? 'ဒီလရဲ့ ဆုတံဆိပ် ရပါပြီ!'
                      : quests.monthly.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: quests.monthly.fraction,
                  minHeight: 10,
                  color: const Color(0xFFFFCD62),
                  backgroundColor: Colors.white24,
                ),
                const SizedBox(height: 8),
                Text(
                  '${quests.monthly.shown} / ${quests.monthly.target} ရက်',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          Text(
            'ဒီနေ့ရဲ့ ရည်မှန်းချက်',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Card(
            key: const ValueKey('daily-quest-summary'),
            color: colors.secondaryContainer,
            child: ListTile(
              leading: Icon(
                quests.daily.every((q) => q.complete)
                    ? Icons.celebration_rounded
                    : Icons.flag_rounded,
              ),
              title: Text(
                'ဒီနေ့ ${quests.daily.where((q) => q.complete).length} / ${quests.daily.length} ပြီး',
              ),
              subtitle: Text(
                quests.daily.every((q) => q.complete)
                    ? 'ဒီနေ့ရဲ့ ရည်မှန်းချက်အားလုံး ပြည့်ပါပြီ!'
                    : pending.first.title,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...quests.daily.map((q) => _QuestCard(quest: q)),
          _StreakFreezeCard(appState: appState, showAds: widget.showAds),
          _XpBoostRow(appState: appState, showAds: widget.showAds),
          _AllAroundMissionCard(
            appState: appState,
            now: widget.clock?.call() ?? DateTime.now(),
          ),
          if (widget.showAds) const InlineAdSlot(native: true),
          const SizedBox(height: 18),
          Text('ဒီအပတ်', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          _QuestCard(quest: quests.weekly),
          if (quests.earnedMonths.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(
              'ရရှိထားတဲ့ လစဉ်ဆုတံဆိပ်',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: quests.earnedMonths
                  .map(
                    (m) => Chip(
                      avatar: Icon(
                        Icons.workspace_premium_rounded,
                        color: colors.primary,
                      ),
                      label: Text(m),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (onLearn != null) ...[
            const SizedBox(height: 24),
            LiftButton(label: 'သင်ခန်းစာ ဆက်သင်မယ်', onPressed: onLearn),
          ],
        ],
      );
    },
  );
}

class _StreakFreezeCard extends StatelessWidget {
  const _StreakFreezeCard({required this.appState, required this.showAds});

  final AppState appState;
  final bool showAds;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = appState.streakFreezes;
    return Card(
      key: const ValueKey('streak-freeze-card'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.shield_rounded,
                    color: Color(0xFF0D9488),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ရက်ဆက် ကာကွယ်ဒိုင်း ($count / 3)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'တစ်ရက် မေ့ပြီး မလေ့ကျင့်မိရင် ရက်ဆက် '
                        'မပြတ်အောင် အလိုအလျောက် ကာကွယ်ပေးပါတယ်။',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (appState.canAddStreakFreeze && showAds) ...[
              const SizedBox(height: 10),
              AdBonusButton(
                icon: Icons.shield_outlined,
                label: 'ကြော်ငြာကြည့်ပြီး ကာကွယ်ဒိုင်း ၁ ခု ယူမယ်',
                onReward: () async {
                  await appState.grantStreakFreeze();
                },
              ),
            ] else if (!appState.canAddStreakFreeze) ...[
              const SizedBox(height: 10),
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: Chip(
                  avatar: Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF0D9488),
                    size: 18,
                  ),
                  label: Text('ကာကွယ်ဒိုင်း အပြည့်ရှိပြီးပါပြီ ✓'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _XpBoostRow extends StatelessWidget {
  const _XpBoostRow({required this.appState, required this.showAds});

  final AppState appState;
  final bool showAds;

  @override
  Widget build(BuildContext context) {
    if (appState.isXpBoostActive()) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Chip(
            avatar: const Icon(Icons.bolt_rounded, size: 18),
            label: Text(
              'XP ၂ ဆ ဖွင့်ထားပါတယ် '
              '(${appState.xpBoostRemaining().inMinutes + 1} မိနစ်ကျန်)',
            ),
          ),
        ),
      );
    }
    if (!showAds) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: adSlotListenable,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AdBonusButton(
          icon: Icons.bolt_rounded,
          label: 'ကြော်ငြာကြည့်ပြီး ၁၅ မိနစ် XP ၂ ဆ ယူမယ်',
          onReward: () async {
            await appState.activateXpBoost();
          },
        ),
      ),
    );
  }
}

class _AllAroundMissionCard extends StatelessWidget {
  const _AllAroundMissionCard({required this.appState, required this.now});

  final AppState appState;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      (
        'သင်ခန်းစာ / လေ့ကျင့်ခန်း',
        appState.learning.practiceOn(now) > 0,
        Icons.menu_book_rounded,
      ),
      (
        'အက္ခရာ / သရ ရေးကျင့်',
        appState.practicedLetters.isNotEmpty,
        Icons.draw_outlined,
      ),
      (
        'ဉာဏ်စမ်း ဖြေဆို',
        (appState.alphabetQuizCount +
                appState.toneQuizCount +
                appState.quizCount) >
            0,
        Icons.quiz_outlined,
      ),
    ];
    final doneCount = items.where((e) => e.$2).length;
    return Card(
      key: const ValueKey('all-around-mission-card'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'စုံလင်တဲ့ လေ့လာမှု မစ်ရှင်',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$doneCount / 3',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF0D9488),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final (label, done, icon) in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      done ? Icons.check_circle_rounded : icon,
                      size: 20,
                      color: done
                          ? const Color(0xFF0D9488)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({required this.quest});
  final StudyQuest quest;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = switch (quest.id) {
      'xp' => Icons.bolt_rounded,
      'lesson' => Icons.menu_book_rounded,
      'week' => Icons.calendar_month_rounded,
      _ => Icons.track_changes_rounded,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedSwitcher(
                duration: Duration(
                  milliseconds: MediaQuery.disableAnimationsOf(context)
                      ? 0
                      : 200,
                ),
                child: Icon(
                  quest.complete ? Icons.check_rounded : icon,
                  key: ValueKey('${quest.id}-${quest.complete}'),
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    quest.title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: quest.fraction, minHeight: 8),
                  const SizedBox(height: 8),
                  Text(
                    quest.complete
                        ? 'ပြီးပါပြီ ✓'
                        : '${quest.shown} / ${quest.target}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
