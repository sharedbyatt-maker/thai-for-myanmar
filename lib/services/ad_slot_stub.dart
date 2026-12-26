import 'package:flutter/widgets.dart';

final Listenable _noopListenable = Listenable.merge(const []);

Listenable get adSlotListenable => _noopListenable;
bool get hasNativeAdSlot => false;

void initializeAds() {}
void preloadLessonAds() {}
void maybeShowAppOpenAd() {}
Future<void> showQuizCompletionAd() async {}

Future<void> showLessonCompletionAd(
  BuildContext context, {
  required int completedLessons,
  required Future<void> Function()? onReward,
}) async {}

class InlineAdSlot extends StatelessWidget {
  const InlineAdSlot({super.key, this.native = false, this.medium = false});
  final bool native;
  final bool medium;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class CategoryNativeAdSlot extends StatelessWidget {
  const CategoryNativeAdSlot({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class LessonBannerAdSlot extends StatelessWidget {
  const LessonBannerAdSlot({super.key, required this.answered});
  final bool answered;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class AdBonusButton extends StatelessWidget {
  const AdBonusButton({
    super.key,
    required this.onReward,
    this.label,
    this.icon,
  });
  final Future<void> Function() onReward;
  final String? label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class AdPrivacyOptions extends StatelessWidget {
  const AdPrivacyOptions({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class AdTestSettings extends StatelessWidget {
  const AdTestSettings({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
