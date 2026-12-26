import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/phrase_repository.dart';
import '../models/phrase.dart';
import '../services/ad_slot.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import '../widgets/thai_playback_button.dart';
import 'phrase_detail_screen.dart';

/// Pure pagination helper that inserts a native ad card every [interval]
/// phrases without placing an ad at index 0 or after the final phrase.
class ReelsFeedLayout {
  const ReelsFeedLayout({
    required this.phraseCount,
    required this.adsEnabled,
    this.interval = 12,
  });

  final int phraseCount;
  final bool adsEnabled;
  final int interval;

  int get adCount => adsEnabled && interval > 0 && phraseCount > interval
      ? (phraseCount - 1) ~/ interval
      : 0;

  int get totalPages => phraseCount + adCount;

  bool isAdPage(int page) =>
      adsEnabled &&
      interval > 0 &&
      page > 0 &&
      page < totalPages &&
      (page + 1) % (interval + 1) == 0;

  int phraseIndexForPage(int page) {
    if (!adsEnabled || interval <= 0) return page;
    return page - ((page + 1) ~/ (interval + 1));
  }
}

class PhraseReelsScreen extends StatelessWidget {
  const PhraseReelsScreen({
    required this.repository,
    required this.appState,
    required this.playbackService,
    this.initialCategoryId,
    super.key,
  });

  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final String? initialCategoryId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('အမြန်ဆွဲ နားထောင်')),
      body: SafeArea(
        top: false,
        child: PhraseReelsView(
          repository: repository,
          appState: appState,
          playbackService: playbackService,
          initialCategoryId: initialCategoryId,
        ),
      ),
    );
  }
}

class PhraseReelsView extends StatefulWidget {
  const PhraseReelsView({
    required this.repository,
    required this.appState,
    required this.playbackService,
    this.initialCategoryId,
    super.key,
  });

  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final String? initialCategoryId;

  @override
  State<PhraseReelsView> createState() => _PhraseReelsViewState();
}

class _PhraseReelsViewState extends State<PhraseReelsView> {
  static const _favoritesFilter = '_favorites';

  late final PageController _pageController = PageController();
  late String? _categoryId = widget.initialCategoryId;
  int _index = 0;
  bool _autoPlay = false;
  DateTime _lastWheelAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _preloadAround(_index, _filteredPhrases());
    });
  }

  @override
  void dispose() {
    unawaited(widget.playbackService.stop());
    _pageController.dispose();
    super.dispose();
  }

  List<Phrase> _filteredPhrases() {
    final all = widget.repository.phrases;
    if (_categoryId == null) return all;
    if (_categoryId == _favoritesFilter) {
      return all.where((p) => widget.appState.isFavorite(p.id)).toList();
    }
    return all.where((p) => p.categoryId == _categoryId).toList();
  }

  String _categoryLabel(String categoryId) {
    for (final cat in widget.repository.categories) {
      if (cat.id == categoryId) return cat.my;
    }
    return 'အမြန်သုံး';
  }

  void _preloadAround(int index, List<Phrase> phrases) {
    if (phrases.isEmpty) return;
    final style = widget.appState.politeStyle;
    final safe = index.clamp(0, phrases.length - 1);
    unawaited(widget.playbackService.preload(phrases[safe], style));
    if (safe + 1 < phrases.length) {
      unawaited(widget.playbackService.preload(phrases[safe + 1], style));
    }
  }

  void _selectCategory(String? next) {
    if (next == _categoryId) return;
    AppHaptics.selection();
    unawaited(widget.playbackService.stop());
    setState(() {
      _categoryId = next;
      _index = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    _preloadAround(0, _filteredPhrases());
  }

  void _setStyle(String nextStyle, Phrase currentPhrase, List<Phrase> phrases) {
    if (widget.appState.politeStyle == nextStyle) return;
    AppHaptics.selection();
    unawaited(widget.playbackService.stop());
    unawaited(widget.appState.setPoliteStyle(nextStyle));
    unawaited(widget.playbackService.preload(currentPhrase, nextStyle));
    final nextIdx = _index + 1;
    if (nextIdx < phrases.length) {
      unawaited(widget.playbackService.preload(phrases[nextIdx], nextStyle));
    }
  }

  void _toggleFavorite(String phraseId) {
    AppHaptics.light();
    unawaited(widget.appState.toggleFavorite(phraseId));
  }

  void _onPageChanged(
    int nextPage,
    List<Phrase> phrases,
    ReelsFeedLayout layout,
  ) {
    if (nextPage < 0 || nextPage >= layout.totalPages) return;
    unawaited(widget.playbackService.stop());
    setState(() => _index = nextPage);
    if (layout.isAdPage(nextPage)) {
      if (nextPage + 1 < layout.totalPages) {
        final upcomingIdx = layout.phraseIndexForPage(nextPage + 1);
        if (upcomingIdx >= 0 && upcomingIdx < phrases.length) {
          _preloadAround(upcomingIdx, phrases);
        }
      }
      return;
    }
    AppHaptics.selection();
    final phraseIdx = layout
        .phraseIndexForPage(nextPage)
        .clamp(0, phrases.length - 1);
    final phrase = phrases[phraseIdx];
    unawaited(widget.appState.remember(phrase.id));
    _preloadAround(phraseIdx, phrases);
    if (_autoPlay) {
      unawaited(
        widget.playbackService.playThai(phrase, widget.appState.politeStyle),
      );
    }
  }

  void _goNext(int length) {
    if (!_pageController.hasClients || _index + 1 >= length) return;
    unawaited(
      _pageController.nextPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _goPrev() {
    if (!_pageController.hasClients || _index <= 0) return;
    unawaited(
      _pageController.previousPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _onPointerSignal(PointerSignalEvent event, int length) {
    if (event is! PointerScrollEvent || length <= 1) return;
    final dy = event.scrollDelta.dy;
    if (dy.abs() < 12) return;
    final now = DateTime.now();
    if (now.difference(_lastWheelAt) < const Duration(milliseconds: 260)) {
      return;
    }
    _lastWheelAt = now;
    if (dy > 0) {
      _goNext(length);
    } else {
      _goPrev();
    }
  }

  void _openDetail(BuildContext context, Phrase phrase) {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PhraseDetailScreen(
          phrase: phrase,
          repository: widget.repository,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
    );
  }

  void _playShortcut(Phrase phrase, {double speed = 1.0}) {
    if (widget.appState.audioVolume == 0) return;
    unawaited(
      widget.playbackService.playThai(
        phrase,
        widget.appState.politeStyle,
        speed: speed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.appState, adSlotListenable]),
      builder: (context, _) {
        final phrases = _filteredPhrases();
        final layout = ReelsFeedLayout(
          phraseCount: phrases.length,
          adsEnabled: hasNativeAdSlot,
        );
        final safePage = layout.totalPages == 0
            ? 0
            : _index.clamp(0, layout.totalPages - 1);
        final isOnAd = phrases.isNotEmpty && layout.isAdPage(safePage);
        final safePhraseIndex = phrases.isEmpty
            ? 0
            : layout.phraseIndexForPage(safePage).clamp(0, phrases.length - 1);
        final currentPhrase = phrases.isEmpty || isOnAd
            ? null
            : phrases[safePhraseIndex];
        final style = widget.appState.politeStyle;
        final scheme = Theme.of(context).colorScheme;

        final bindings = <ShortcutActivator, VoidCallback>{
          if (phrases.isNotEmpty) ...{
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                _goNext(layout.totalPages),
            const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                _goNext(layout.totalPages),
            const SingleActivator(LogicalKeyboardKey.arrowUp): _goPrev,
            const SingleActivator(LogicalKeyboardKey.pageUp): _goPrev,
            if (currentPhrase != null) ...{
              const SingleActivator(LogicalKeyboardKey.space): () =>
                  _playShortcut(currentPhrase),
              const SingleActivator(LogicalKeyboardKey.keyS): () =>
                  _playShortcut(currentPhrase, speed: 0.75),
              const SingleActivator(LogicalKeyboardKey.keyF): () =>
                  _toggleFavorite(currentPhrase.id),
            },
          },
        };

        return CallbackShortcuts(
          bindings: bindings,
          child: Focus(
            autofocus: true,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth >= 680;
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final useRightRailInsideCard =
                    !isDesktop &&
                    constraints.maxWidth >= 350 &&
                    textScale <= 1.35;

                return Column(
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 24 : 16,
                        10,
                        isDesktop ? 24 : 16,
                        8,
                      ),
                      child: Row(
                        children: [
                          _filterChip(null, 'အားလုံး'),
                          const SizedBox(width: 8),
                          _filterChip(_favoritesFilter, 'သိမ်းထားတာ'),
                          for (final cat in widget.repository.categories) ...[
                            const SizedBox(width: 8),
                            _filterChip(cat.id, cat.my),
                          ],
                        ],
                      ),
                    ),
                    if (phrases.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          isDesktop ? 24 : 16,
                          0,
                          isDesktop ? 24 : 16,
                          8,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: (safePhraseIndex + 1) / phrases.length,
                            minHeight: 3,
                            backgroundColor: scheme.surfaceContainerHighest,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF14B8A6),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: phrases.isEmpty
                          ? _buildEmpty(context)
                          : Listener(
                              onPointerSignal: (event) =>
                                  _onPointerSignal(event, layout.totalPages),
                              child: PageView.builder(
                                key: const ValueKey('reels-pageview'),
                                controller: _pageController,
                                scrollDirection: Axis.vertical,
                                itemCount: layout.totalPages,
                                onPageChanged: (i) =>
                                    _onPageChanged(i, phrases, layout),
                                itemBuilder: (context, i) {
                                  if (layout.isAdPage(i)) {
                                    return _buildAdPage(
                                      context,
                                      page: i,
                                      totalPages: layout.totalPages,
                                      isDesktop: isDesktop,
                                    );
                                  }
                                  final phraseIdx = layout
                                      .phraseIndexForPage(i)
                                      .clamp(0, phrases.length - 1);
                                  return _buildPage(
                                    context,
                                    phrases[phraseIdx],
                                    phrases,
                                    style,
                                    index: phraseIdx,
                                    total: phrases.length,
                                    isDesktop: isDesktop,
                                    useRightRailInsideCard:
                                        useRightRailInsideCard,
                                  );
                                },
                              ),
                            ),
                    ),
                    if (isDesktop && phrases.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                          child: Text(
                            '↑ / ↓ နောက်တစ်ကြောင်း • Space အသံဖွင့် • S ဖြည်းဖြည်း • F သိမ်း',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _filterChip(String? value, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _categoryId == value,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => _selectCategory(value),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.favorite_border_rounded,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                const Text(
                  'သိမ်းထားတဲ့ စကားစု မရှိသေးပါဘူး။',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => _selectCategory(null),
                  child: const Text('အားလုံး ပြန်ကြည့်မယ်'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdPage(
    BuildContext context, {
    required int page,
    required int totalPages,
    required bool isDesktop,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final card = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? const Color(0xFFA79BFF).withValues(alpha: 0.24)
              : scheme.outlineVariant.withValues(alpha: 0.8),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF211F36), Color(0xFF171626)]
              : [scheme.surfaceContainerLow, scheme.secondaryContainer],
        ),
      ),
      padding: EdgeInsets.all(isDesktop ? 22 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  'ကြော်ငြာ',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: InlineAdSlot(native: true, medium: true),
              ),
            ),
          ),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'အပေါ်သို့',
                onPressed: page <= 0 ? null : _goPrev,
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: page + 1 >= totalPages
                      ? null
                      : () => _goNext(totalPages),
                  icon: const Icon(Icons.arrow_downward_rounded),
                  label: const Text('ဆက်ဆွဲမယ်'),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (!isDesktop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: card,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
          child: card,
        ),
      ),
    );
  }

  Widget _buildPage(
    BuildContext context,
    Phrase phrase,
    List<Phrase> phrases,
    String style, {
    required int index,
    required int total,
    required bool isDesktop,
    required bool useRightRailInsideCard,
  }) {
    final isFirst = index <= 0;
    final isLast = index + 1 >= total;
    final card = _buildCard(
      context,
      phrase,
      phrases,
      style,
      index: index,
      total: total,
      isFirst: isFirst,
      isLast: isLast,
      isDesktop: isDesktop,
      useRightRailInsideCard: useRightRailInsideCard,
    );

    if (!isDesktop) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: card,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 460,
                  maxHeight: 640,
                ),
                child: card,
              ),
            ),
            const SizedBox(width: 22),
            _buildDesktopRail(
              context,
              phrase,
              isFirst: isFirst,
              isLast: isLast,
              total: total,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    Phrase phrase,
    List<Phrase> phrases,
    String style, {
    required int index,
    required int total,
    required bool isFirst,
    required bool isLast,
    required bool isDesktop,
    required bool useRightRailInsideCard,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isFav = widget.appState.isFavorite(phrase.id);
    final pron = phrase.pronunciationFor(style).trim();
    final english = phrase.english.trim();

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? const Color(0xFFA79BFF).withValues(alpha: 0.24)
              : scheme.outlineVariant.withValues(alpha: 0.8),
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF211F36), Color(0xFF171626)]
              : [scheme.surfaceContainerLow, scheme.secondaryContainer],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.25),
                      radius: 0.9,
                      colors: [
                        (isDark ? const Color(0xFF7C6CF0) : scheme.primary)
                            .withValues(alpha: isDark ? 0.20 : 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, 0.35),
                      radius: 0.8,
                      colors: [
                        const Color(
                          0xFF14B8A6,
                        ).withValues(alpha: isDark ? 0.12 : 0.06),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isDesktop ? 22 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopBar(context, phrase, phrases, style, index, total),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.only(
                          right: useRightRailInsideCard ? 54 : 0,
                          top: 8,
                          bottom: 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              phrase.thaiFor(style),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: isDesktop ? 44 : 36,
                                fontWeight: FontWeight.w800,
                                height: 1.28,
                                color: scheme.onSurface,
                              ),
                            ),
                            if (pron.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF14B8A6,
                                  ).withValues(alpha: isDark ? 0.14 : 0.10),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF14B8A6,
                                    ).withValues(alpha: 0.38),
                                  ),
                                ),
                                child: Text(
                                  pron,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: isDark
                                        ? const Color(0xFF5EEAD4)
                                        : const Color(0xFF0F766E),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              phrase.myanmar,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (english.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                english,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                ThaiPlaybackButton(
                                  phrase: phrase,
                                  appState: widget.appState,
                                  playbackService: widget.playbackService,
                                  label: isDesktop ? 'ပုံမှန် (1x)' : 'ပုံမှန်',
                                ),
                                ThaiPlaybackButton(
                                  phrase: phrase,
                                  appState: widget.appState,
                                  playbackService: widget.playbackService,
                                  label: isDesktop
                                      ? 'ဖြည်းဖြည်း (0.75x)'
                                      : '0.75x',
                                  speed: 0.75,
                                  outlined: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isDesktop)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Mouse Scroll သို့မဟုတ် ↑ ↓ ခလုတ်နှိပ်ပြီး ဆက်ကြည့်ပါ',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  else ...[
                    if (!useRightRailInsideCard)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _compactActionButton(
                              context,
                              key: ValueKey('reels-fav-${phrase.id}'),
                              icon: isFav
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              label: 'သိမ်း',
                              color: isFav ? const Color(0xFFEC4899) : null,
                              onPressed: () => _toggleFavorite(phrase.id),
                            ),
                            _compactActionButton(
                              context,
                              key: const ValueKey('reels-autoplay'),
                              icon: _autoPlay
                                  ? Icons.volume_up_rounded
                                  : Icons.volume_off_outlined,
                              label: 'Auto',
                              active: _autoPlay,
                              onPressed: () =>
                                  setState(() => _autoPlay = !_autoPlay),
                            ),
                            _compactActionButton(
                              context,
                              key: const ValueKey('reels-detail'),
                              icon: Icons.info_outline_rounded,
                              label: 'အသေးစိတ်',
                              onPressed: () => _openDetail(context, phrase),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        IconButton.outlined(
                          key: const ValueKey('reels-prev'),
                          tooltip: 'အရင်တစ်ကြောင်း',
                          onPressed: isFirst ? null : _goPrev,
                          icon: const Icon(Icons.arrow_upward_rounded),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            key: const ValueKey('reels-next'),
                            onPressed: isLast ? null : () => _goNext(total),
                            icon: const Icon(
                              Icons.arrow_downward_rounded,
                              size: 18,
                            ),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('နောက်တစ်ကြောင်း', maxLines: 1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (useRightRailInsideCard)
              Positioned(
                right: 10,
                bottom: 70,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _railCircle(
                      context,
                      key: ValueKey('reels-fav-${phrase.id}'),
                      icon: isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: 'သိမ်း',
                      size: 40,
                      iconColor: isFav ? const Color(0xFFEC4899) : null,
                      onPressed: () => _toggleFavorite(phrase.id),
                    ),
                    const SizedBox(height: 10),
                    _railCircle(
                      context,
                      key: const ValueKey('reels-autoplay'),
                      icon: _autoPlay
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_outlined,
                      label: 'Auto',
                      size: 40,
                      active: _autoPlay,
                      onPressed: () => setState(() => _autoPlay = !_autoPlay),
                    ),
                    const SizedBox(height: 10),
                    _railCircle(
                      context,
                      key: const ValueKey('reels-detail'),
                      icon: Icons.info_outline_rounded,
                      label: 'အသေးစိတ်',
                      size: 40,
                      onPressed: () => _openDetail(context, phrase),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    Phrase phrase,
    List<Phrase> phrases,
    String style,
    int index,
    int total,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final tealFg = isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF14B8A6).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFF14B8A6).withValues(alpha: 0.42),
            ),
          ),
          child: Text(
            _categoryLabel(phrase.categoryId),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: tealFg,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _styleOption(
                  context,
                  key: const ValueKey('reels-style-female'),
                  label: 'မ (ค่ะ)',
                  selected: style != 'male',
                  onTap: () => _setStyle('female', phrase, phrases),
                ),
                _styleOption(
                  context,
                  key: const ValueKey('reels-style-male'),
                  label: 'ကျား (ครับ)',
                  selected: style == 'male',
                  onTap: () => _setStyle('male', phrase, phrases),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '${index + 1} / $total',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _styleOption(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(
            label,
            maxLines: 1,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopRail(
    BuildContext context,
    Phrase phrase, {
    required bool isFirst,
    required bool isLast,
    required int total,
  }) {
    final isFav = widget.appState.isFavorite(phrase.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _railCircle(
          context,
          key: const ValueKey('reels-prev'),
          icon: Icons.arrow_upward_rounded,
          label: 'အရင်',
          size: 48,
          navStyle: true,
          onPressed: isFirst ? null : _goPrev,
        ),
        const SizedBox(height: 12),
        _railCircle(
          context,
          key: const ValueKey('reels-next'),
          icon: Icons.arrow_downward_rounded,
          label: 'နောက်',
          size: 48,
          navStyle: true,
          onPressed: isLast ? null : () => _goNext(total),
        ),
        const SizedBox(height: 18),
        _railCircle(
          context,
          key: ValueKey('reels-fav-${phrase.id}'),
          icon: isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: 'သိမ်း',
          size: 48,
          iconColor: isFav ? const Color(0xFFEC4899) : null,
          onPressed: () => _toggleFavorite(phrase.id),
        ),
        const SizedBox(height: 12),
        _railCircle(
          context,
          key: const ValueKey('reels-autoplay'),
          icon: _autoPlay ? Icons.volume_up_rounded : Icons.volume_off_outlined,
          label: 'Auto',
          size: 48,
          active: _autoPlay,
          onPressed: () => setState(() => _autoPlay = !_autoPlay),
        ),
        const SizedBox(height: 12),
        _railCircle(
          context,
          key: const ValueKey('reels-detail'),
          icon: Icons.info_outline_rounded,
          label: 'အသေးစိတ်',
          size: 48,
          onPressed: () => _openDetail(context, phrase),
        ),
      ],
    );
  }

  Widget _railCircle(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required double size,
    required VoidCallback? onPressed,
    Color? iconColor,
    bool active = false,
    bool navStyle = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final bg = active
        ? const Color(0xFF14B8A6).withValues(alpha: 0.22)
        : navStyle
        ? scheme.primaryContainer.withValues(alpha: 0.45)
        : scheme.surfaceContainerHigh.withValues(alpha: 0.72);
    final border = active
        ? const Color(0xFF14B8A6)
        : scheme.outlineVariant.withValues(alpha: 0.75);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: Material(
            color: onPressed == null ? bg.withValues(alpha: 0.35) : bg,
            shape: CircleBorder(side: BorderSide(color: border)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: onPressed,
              child: Icon(
                icon,
                size: size >= 46 ? 22 : 18,
                color: onPressed == null
                    ? scheme.onSurface.withValues(alpha: 0.35)
                    : iconColor ??
                          (active ? const Color(0xFF5EEAD4) : scheme.onSurface),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _compactActionButton(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    Color? color,
    bool active = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      key: key,
      tooltip: label,
      onPressed: onPressed,
      style: active
          ? IconButton.styleFrom(
              backgroundColor: const Color(0xFF14B8A6).withValues(alpha: 0.22),
              foregroundColor: const Color(0xFF5EEAD4),
            )
          : null,
      icon: Icon(icon, color: color ?? (active ? null : scheme.onSurface)),
    );
  }
}
