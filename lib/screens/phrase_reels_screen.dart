import 'dart:async';

import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import '../widgets/content_frame.dart';
import '../widgets/thai_playback_button.dart';
import 'phrase_detail_screen.dart';

class PhraseReelsScreen extends StatefulWidget {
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
  State<PhraseReelsScreen> createState() => _PhraseReelsScreenState();
}

class _PhraseReelsScreenState extends State<PhraseReelsScreen> {
  static const _favoritesFilter = '_favorites';

  late final PageController _pageController = PageController();
  late String? _categoryId = widget.initialCategoryId;
  int _index = 0;
  bool _autoPlay = false;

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

  void _selectCategory(String? next) {
    if (next == _categoryId) return;
    unawaited(widget.playbackService.stop());
    setState(() {
      _categoryId = next;
      _index = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  void _onPageChanged(int next, List<Phrase> phrases) {
    if (next < 0 || next >= phrases.length) return;
    unawaited(widget.playbackService.stop());
    final phrase = phrases[next];
    setState(() => _index = next);
    unawaited(widget.appState.remember(phrase.id));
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
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final phrases = _filteredPhrases();
        final safeIndex = phrases.isEmpty
            ? 0
            : _index.clamp(0, phrases.length - 1);
        final style = widget.appState.politeStyle;
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(
            title: const Text('အမြန်ဆွဲ နားထောင်'),
            actions: [
              if (phrases.isNotEmpty)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${safeIndex + 1} / ${phrases.length}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              IconButton(
                key: const ValueKey('reels-autoplay'),
                tooltip: _autoPlay
                    ? 'အလိုအလျောက် အသံဖွင့်: ဖွင့်'
                    : 'အလိုအလျောက် အသံဖွင့်: ပိတ်',
                onPressed: () => setState(() => _autoPlay = !_autoPlay),
                icon: Icon(
                  _autoPlay
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_outlined,
                  color: _autoPlay ? scheme.primary : null,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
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
                Expanded(
                  child: phrases.isEmpty
                      ? _buildEmpty(context)
                      : PageView.builder(
                          key: const ValueKey('reels-pageview'),
                          controller: _pageController,
                          scrollDirection: Axis.vertical,
                          itemCount: phrases.length,
                          onPageChanged: (i) => _onPageChanged(i, phrases),
                          itemBuilder: (context, i) => _buildCard(
                            context,
                            phrases[i],
                            style,
                            isLast: i + 1 >= phrases.length,
                            total: phrases.length,
                          ),
                        ),
                ),
              ],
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

  Widget _buildCard(
    BuildContext context,
    Phrase phrase,
    String style, {
    required bool isLast,
    required int total,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isFav = widget.appState.isFavorite(phrase.id);
    final isDark = theme.brightness == Brightness.dark;

    return ContentFrame(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [const Color(0xFF23203A), const Color(0xFF181628)]
                  : [scheme.surfaceContainerLow, scheme.secondaryContainer],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Chip(
                      label: Text(
                        _categoryLabel(phrase.categoryId),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: ValueKey('reels-fav-${phrase.id}'),
                    tooltip: isFav ? 'သိမ်းထားတာ ဖျက်ရန်' : 'သိမ်းထားရန်',
                    onPressed: () =>
                        unawaited(widget.appState.toggleFavorite(phrase.id)),
                    icon: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFav ? const Color(0xFFEC4899) : null,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          phrase.thaiFor(style),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          phrase.pronunciationFor(style),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: const Color(0xFF14B8A6),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          phrase.myanmar,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ThaiPlaybackButton(
                              phrase: phrase,
                              appState: widget.appState,
                              playbackService: widget.playbackService,
                              label: 'ပုံမှန်',
                            ),
                            OutlinedButton.icon(
                              onPressed: () => unawaited(
                                widget.playbackService.playThai(
                                  phrase,
                                  style,
                                  speed: 0.78,
                                ),
                              ),
                              icon: const Icon(
                                Icons.slow_motion_video_rounded,
                                size: 18,
                              ),
                              label: const Text('ဖြည်းဖြည်း'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      key: const ValueKey('reels-detail'),
                      onPressed: () {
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
                      },
                      icon: const Icon(Icons.info_outline_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('အသေးစိတ်', maxLines: 1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('reels-next'),
                      onPressed: isLast ? null : () => _goNext(total),
                      icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('နောက်တစ်ကြောင်း', maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
