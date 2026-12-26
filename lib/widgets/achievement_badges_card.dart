import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../learning/achievement_badges.dart';
import '../services/app_state.dart';

class AchievementBadgesCard extends StatelessWidget {
  const AchievementBadgesCard({
    required this.repository,
    required this.appState,
    this.now,
    super.key,
  });

  final PhraseRepository repository;
  final AppState appState;
  final DateTime? now;

  void _showDetail(BuildContext context, AchievementBadge badge) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = badge.unlocked ? badge.color : scheme.onSurfaceVariant;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: badge.unlocked
                        ? badge.color.withValues(alpha: 0.18)
                        : scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: badge.unlocked
                          ? badge.color
                          : scheme.outlineVariant,
                      width: 2,
                    ),
                  ),
                  child: Icon(badge.icon, size: 36, color: accent),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                badge.titleMy,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                badge.unlocked ? 'ရရှိပြီးပါပြီ ✓' : badge.requirementMy,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: badge.unlocked ? badge.color : scheme.onSurfaceVariant,
                  fontWeight: badge.unlocked
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: badge.progress,
                  minHeight: 8,
                  color: badge.unlocked ? badge.color : scheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${badge.clampedCurrent} / ${badge.target}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('သိပါပြီ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badges = evaluateAchievementBadges(
      repository: repository,
      appState: appState,
      now: now,
    );
    final unlocked = badges.where((b) => b.unlocked).length;

    return Card(
      key: const ValueKey('achievement-badges-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFF59E0B),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'အောင်မြင်မှု တံဆိပ်ခန်း',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$unlocked / ${badges.length}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: badges.isEmpty ? 0 : unlocked / badges.length,
                minHeight: 6,
                semanticsLabel: 'အောင်မြင်မှု တံဆိပ် တိုးတက်မှု',
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 520 ? 4 : 3;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 122,
                  ),
                  itemCount: badges.length,
                  itemBuilder: (context, i) {
                    final badge = badges[i];
                    return _BadgeTile(
                      badge: badge,
                      onTap: () => _showDetail(context, badge),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.onTap});

  final AchievementBadge badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unlocked = badge.unlocked;
    final bg = unlocked
        ? badge.color.withValues(alpha: 0.16)
        : scheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final border = unlocked ? badge.color : scheme.outlineVariant;
    final iconColor = unlocked
        ? Colors.white
        : scheme.onSurfaceVariant.withValues(alpha: 0.72);
    final circleColor = unlocked
        ? badge.color
        : scheme.onSurfaceVariant.withValues(alpha: 0.16);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border, width: unlocked ? 1.4 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('badge-tile-${badge.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(badge.icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Center(
                  child: Text(
                    badge.titleMy,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: unlocked ? FontWeight.w800 : FontWeight.w600,
                      color: unlocked
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                unlocked
                    ? 'ရပြီး ✓'
                    : '${badge.clampedCurrent}/${badge.target}',
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: unlocked ? badge.color : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
