import 'dart:async';

import 'package:flutter/material.dart';

import '../data/phrase_repository.dart';
import '../models/phrase.dart';
import '../services/ad_slot.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import '../widgets/playful_components.dart';
import '../widgets/polite_style_picker.dart';
import '../widgets/phrase_tile.dart';
import '../widgets/content_frame.dart';
import 'phrase_browser_screen.dart';
import 'phrase_reels_screen.dart';
import 'quick_speak_screen.dart';
import 'situations_screen.dart';

class EverydayScreen extends StatefulWidget {
  const EverydayScreen({
    required this.repository,
    required this.appState,
    required this.playbackService,
    required this.onSearch,
    this.showSubTabs = true,
    this.subTab,
    this.onSubTabChanged,
    super.key,
  });
  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final VoidCallback onSearch;
  final bool showSubTabs;
  final int? subTab;
  final ValueChanged<int>? onSubTabChanged;
  @override
  State<EverydayScreen> createState() => _EverydayScreenState();
}

class _EverydayScreenState extends State<EverydayScreen> {
  final _controller = TextEditingController();
  String _query = '';
  bool _saved = false;
  int _limit = 20;
  int _subTab = 0;
  PhraseRepository get repository => widget.repository;
  AppState get appState => widget.appState;
  ThaiPlaybackService get playbackService => widget.playbackService;

  void _selectSubTab(int index) {
    if (index == (widget.subTab ?? _subTab)) return;
    unawaited(playbackService.stop());
    if (widget.onSubTabChanged != null) {
      widget.onSubTabChanged!(index);
    } else {
      setState(() => _subTab = index);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: appState,
    builder: (context, _) {
      void open(Widget page, {String title = 'အမြန်သုံး'}) {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text(title)),
              body: ContentFrame(child: page),
            ),
          ),
        );
      }

      final searching = _query.trim().isNotEmpty || _saved;
      final results = repository
          .search(_query)
          .where((p) => !_saved || appState.isFavorite(p.id))
          .toList();
      final recent = appState.recent
          .expand((id) => repository.searchablePhrases.where((p) => p.id == id))
          .take(3)
          .toList();
      Widget tile(Phrase phrase) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: PhraseTile(
          phrase: phrase,
          repository: repository,
          appState: appState,
          playbackService: playbackService,
        ),
      );
      final activeTab = widget.subTab ?? _subTab;
      final phrasesList = ContentFrame(
        child: ListView(
          key: const ValueKey('everyday-scroll'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            TextField(
              key: const ValueKey('everyday-search'),
              controller: _controller,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              onChanged: (v) => setState(() {
                _query = v;
                _limit = 20;
              }),
              decoration: InputDecoration(
                hintText: 'ဘာပြောချင်လဲ?',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'ဖျက်ရန်',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _query = '';
                            _limit = 20;
                          });
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                avatar: const Icon(Icons.favorite_border_rounded, size: 16),
                label: const Text('သိမ်းထားတာ'),
                selected: _saved,
                onSelected: (selected) => setState(() {
                  _saved = selected;
                  _limit = 20;
                }),
              ),
            ),
            const SizedBox(height: 16),
            if (searching) ...[
              Text(
                '${results.length} ခုတွေ့သည်',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 12),
              if (results.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          _saved
                              ? Icons.favorite_border_rounded
                              : Icons.search_off_rounded,
                          size: 36,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _saved && _query.trim().isEmpty
                              ? 'သိမ်းထားတာ မရှိသေးပါဘူး။'
                              : 'ဒီစကားစုကို မတွေ့ပါဘူး။',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _saved
                              ? 'စကားစုဘေးက နှလုံးပုံနဲ့ သိမ်းနိုင်ပါတယ်။'
                              : 'အခြားစကားလုံးနဲ့ ရှာကြည့်ပါ။',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ...results.take(_limit).map(tile),
              if (results.length > _limit)
                TextButton.icon(
                  onPressed: () => setState(() => _limit += 20),
                  icon: const Icon(Icons.expand_more),
                  label: const Text('ပိုကြည့်မယ်'),
                ),
            ] else ...[
              if (repository.phrases.isNotEmpty) ...[
                Text(
                  'ဒီနေ့ စကားစု ၁ ကြောင်း',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                tile(
                  repository.phrases[DateTime.now()
                          .difference(DateTime(2026))
                          .inDays
                          .abs() %
                      repository.phrases.length],
                ),
                const SizedBox(height: 8),
              ],
              LayoutBuilder(
                builder: (context, constraints) {
                  final heading = Text(
                    'အသုံးများတဲ့ အခြေအနေများ',
                    style: Theme.of(context).textTheme.titleMedium,
                  );
                  final browseAll = TextButton.icon(
                    onPressed: () => open(
                      SituationsScreen(
                        repository: repository,
                        appState: appState,
                        playbackService: playbackService,
                      ),
                      title: 'အခြေအနေအားလုံး',
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    iconAlignment: IconAlignment.end,
                    label: const Text('အားလုံးကြည့်ရန်'),
                    style: TextButton.styleFrom(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHigh,
                    ),
                  );
                  if (constraints.maxWidth <
                      MediaQuery.textScalerOf(context).scale(340)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading,
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: browseAll,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      browseAll,
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  return GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount:
                          constraints.maxWidth >=
                              MediaQuery.textScalerOf(context).scale(400)
                          ? 3
                          : 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent:
                          116 +
                          (MediaQuery.textScalerOf(context).scale(14) - 14)
                                  .clamp(0, 28) *
                              6,
                    ),
                    children: commonSituations.entries
                        .map(
                          (entry) => Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(22),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => PhraseBrowserScreen(
                                    repository: repository,
                                    appState: appState,
                                    playbackService: playbackService,
                                    title: entry.value.label,
                                    categoryId: entry.key,
                                    showCategoryNativeAd: true,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: entry.value.color,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Icon(
                                        entry.value.icon,
                                        size: 24,
                                        color: const Color(0xFF34315B),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      entry.value.label,
                                      textAlign: TextAlign.center,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),

              const InlineAdSlot(native: true),
              const SizedBox(height: 18),
              LiftButton(
                label: 'ထိုင်းလူမျိုးကို ပြမယ်',
                icon: Icons.open_in_full_rounded,
                onPressed: () => open(
                  QuickSpeakScreen(
                    repository: repository,
                    appState: appState,
                    playbackService: playbackService,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              LiftButton(
                key: const ValueKey('everyday-open-reels'),
                label: 'အမြန်ဆွဲ နားထောင် (Reels)',
                icon: Icons.swipe_vertical_rounded,
                onPressed: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  if (widget.showSubTabs || widget.onSubTabChanged != null) {
                    _selectSubTab(1);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PhraseReelsScreen(
                          repository: repository,
                          appState: appState,
                          playbackService: playbackService,
                        ),
                      ),
                    );
                  }
                },
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'နောက်ဆုံး သုံးထားတာ',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...recent.map(tile),
              ],
            ],
            const SizedBox(height: 16),
            PoliteStylePicker(
              appState: appState,
              playbackService: playbackService,
            ),
          ],
        ),
      );
      final body = activeTab == 1
          ? PhraseReelsView(
              repository: repository,
              appState: appState,
              playbackService: playbackService,
            )
          : phrasesList;
      if (!widget.showSubTabs) return body;
      return Column(
        children: [
          _EverydaySubTabBar(
            selectedIndex: activeTab,
            onSelected: _selectSubTab,
          ),
          Expanded(child: body),
        ],
      );
    },
  );
}

class _EverydaySubTabBar extends StatelessWidget {
  const _EverydaySubTabBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
        ),
        child: ContentFrame(
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                _tab(
                  context,
                  index: 0,
                  key: const ValueKey('everyday-subtab-phrases'),
                  label: 'စကားစုများ',
                ),
                _tab(
                  context,
                  index: 1,
                  key: const ValueKey('everyday-subtab-reels'),
                  label: 'Reels (အမြန်ဆွဲ)',
                  icon: Icons.play_arrow_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context, {
    required int index,
    required Key key,
    required String label,
    IconData? icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final active = selectedIndex == index;
    return Expanded(
      child: InkWell(
        key: key,
        onTap: () => onSelected(index),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(
                          icon,
                          size: 16,
                          color: active
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        label,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: active
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (active)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: 84,
                  height: 3,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
