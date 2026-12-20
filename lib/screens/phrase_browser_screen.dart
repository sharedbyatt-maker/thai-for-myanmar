import 'package:flutter/material.dart';

import '../widgets/content_frame.dart';

import '../data/phrase_repository.dart';
import '../services/ad_slot.dart';
import '../services/app_state.dart';
import '../services/remote_controls.dart';
import '../services/thai_playback_service.dart';
import '../widgets/phrase_tile.dart';
import '../widgets/polite_style_picker.dart';

class PhraseBrowserScreen extends StatefulWidget {
  const PhraseBrowserScreen({
    required this.repository,
    required this.appState,
    required this.playbackService,
    required this.title,
    this.categoryId,
    this.showCategoryNativeAd = false,
    super.key,
  });

  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  final String title;
  final String? categoryId;
  final bool showCategoryNativeAd;

  @override
  State<PhraseBrowserScreen> createState() => _PhraseBrowserScreenState();
}

class _PhraseBrowserScreenState extends State<PhraseBrowserScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    RemoteControls.instance.addListener(_refresh);
  }

  void _refresh() {
    if (_query.isNotEmpty) setState(() {});
  }

  @override
  void dispose() {
    RemoteControls.instance.removeListener(_refresh);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phrases = widget.repository.search(
      _query,
      categoryId: widget.categoryId,
    );
    const phrasesBeforeAd = 8;
    final showAd =
        widget.showCategoryNativeAd &&
        _query.trim().isEmpty &&
        phrases.length >= 12;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ContentFrame(
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  decoration: InputDecoration(
                    hintText: 'မြန်မာ၊ ထိုင်း၊ အင်္ဂလိပ်လို ရှာရန်',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'ဖျက်ရန်',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final count = Text(
                      '${phrases.length} ခုတွေ့သည်',
                      style: Theme.of(context).textTheme.labelLarge,
                    );
                    final picker = TextButton.icon(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => SafeArea(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: PoliteStylePicker(
                                initiallyExpanded: true,
                                appState: widget.appState,
                                playbackService: widget.playbackService,
                              ),
                            ),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.voice_chat_outlined),
                      label: const Text('ပြောသူပုံစံ'),
                    );
                    if (constraints.maxWidth <
                        MediaQuery.textScalerOf(context).scale(300)) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          count,
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: picker,
                          ),
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: count),
                        picker,
                      ],
                    );
                  },
                ),
              ),
              Expanded(
                child: phrases.isEmpty
                    ? const _EmptySearch()
                    : ListView.separated(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: phrases.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final tile = PhraseTile(
                            phrase: phrases[index],
                            repository: widget.repository,
                            appState: widget.appState,
                            playbackService: widget.playbackService,
                          );
                          if (!showAd || index != phrasesBeforeAd - 1) {
                            return tile;
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [tile, const CategoryNativeAdSlot()],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySearch extends StatelessWidget {
  const _EmptySearch();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 44,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'ဒီစကားစုကို မတွေ့ပါဘူး။',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 5),
              const Text(
                'အခြားစကားလုံးနဲ့ ထပ်ရှာကြည့်ပါ။',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
