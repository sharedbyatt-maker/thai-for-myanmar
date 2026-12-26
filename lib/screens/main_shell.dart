import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:app_links/app_links.dart';

import '../data/phrase_repository.dart';
import '../widgets/content_frame.dart';
import '../widgets/remote_notices.dart';
import '../services/ad_slot.dart';
import '../services/remote_controls.dart';
import '../widgets/playful_components.dart';
import '../services/app_haptics.dart';
import '../services/app_state.dart';
import '../services/in_app_review_prompt.dart';
import '../services/thai_playback_service.dart';
import 'learn_screen.dart';
import 'league_screen.dart';
import 'quests_screen.dart';
import 'everyday_screen.dart';
import 'profile_screen.dart';
import 'quiz_screen.dart';
import 'search_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    required this.repository,
    required this.appState,
    required this.playbackService,
    super.key,
  });
  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  int _learnSubTab = 0;
  int _everydaySubTab = 0;
  bool _leagueOpen = false;
  DateTime? _lastPaused;
  StreamSubscription<Uri>? _links;

  Future<void> _openLeague() async {
    if (!mounted || _leagueOpen) return;
    _leagueOpen = true;
    unawaited(widget.playbackService.stop());
    try {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const LeagueScreen()),
      );
    } finally {
      _leagueOpen = false;
    }
  }

  Future<void> _listenForLeagueLinks() async {
    if (kIsWeb) return;
    try {
      final links = AppLinks();
      void handle(Uri uri) {
        if (uri.scheme == 'com.sharedbyatt.thaiformyanmar' &&
            uri.host == 'league-callback') {
          unawaited(_openLeague());
        }
      }

      _links = links.uriLinkStream.listen(handle, onError: (Object _) {});
      final initial = await links.getInitialLink();
      if (mounted && initial != null) handle(initial);
    } catch (_) {
      // Unsupported platforms keep offline learning available.
    }
  }

  final Set<int> _visitedTabs = {0};
  static const _labels = [
    'သင်ယူ',
    'အမြန်သုံး',
    'ပြန်လေ့ကျင့်',
    'စိန်ခေါ်မှု',
    'အဆင့်ဇယား',
    'ကိုယ်ပိုင်',
  ];
  static const _icons = [
    Icons.menu_book_outlined,
    Icons.chat_bubble_outline_rounded,
    Icons.published_with_changes_rounded,
    Icons.task_alt_rounded,
    Icons.leaderboard_outlined,
    Icons.account_circle_outlined,
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.appState.addListener(_maybePromptReview);
    RemoteControls.instance.addListener(_refreshControls);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Uri.base.queryParameters['league-auth'] == '1') {
        unawaited(_openLeague());
      }
      unawaited(_listenForLeagueLinks());
      _maybePromptReview();
    });
  }

  /// Once-per-user review prompt, considered only while the Learn tab is the
  /// visible, topmost surface — never over a lesson, quiz, or dialog route.
  /// The service itself enforces the milestone, once-only persistence, and
  /// silent degradation when the platform flow is unavailable.
  void _maybePromptReview() {
    if (!mounted || _selectedIndex != 0 || _learnSubTab != 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _selectedIndex != 0 ||
          _learnSubTab != 0 ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      unawaited(
        inAppReviewPrompt.maybePrompt(
          completedGuidedLessons:
              widget.appState.learning.course.completed.length,
          streakDays: widget.appState.learning.streak(DateTime.now()),
        ),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _lastPaused = DateTime.now();
    if (state != AppLifecycleState.resumed) {
      unawaited(widget.playbackService.stop());
      return;
    }
    final paused = _lastPaused;
    _lastPaused = null;
    initializeAds();
    final hasUsedApp =
        widget.appState.learning.course.completed.isNotEmpty ||
        widget.appState.learning.totalPractice >= 3 ||
        widget.appState.practicedLetters.isNotEmpty;
    if (paused != null &&
        DateTime.now().difference(paused) >= const Duration(minutes: 2) &&
        hasUsedApp &&
        _selectedIndex >= 0 &&
        _selectedIndex <= 5 &&
        ModalRoute.of(context)?.isCurrent == true) {
      maybeShowAppOpenAd();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.appState.removeListener(_maybePromptReview);
    RemoteControls.instance.removeListener(_refreshControls);
    _links?.cancel();
    unawaited(widget.playbackService.stop());
    super.dispose();
  }

  void _refreshControls() {
    if (mounted) setState(() {});
  }

  void _select(int i) {
    if (i != _selectedIndex) {
      AppHaptics.selection();
      unawaited(widget.playbackService.stop());
    }
    setState(() {
      _selectedIndex = i;
      _visitedTabs.add(i);
    });
    if (i == 0) _maybePromptReview();
  }

  void _selectLearnSubTab(int index) {
    if (index == _learnSubTab && _selectedIndex == 0) return;
    AppHaptics.selection();
    unawaited(widget.playbackService.stop());
    setState(() {
      _selectedIndex = 0;
      _learnSubTab = index;
      _visitedTabs.add(0);
    });
    if (index == 0) _maybePromptReview();
  }

  void _selectEverydaySubTab(int index) {
    if (index == _everydaySubTab && _selectedIndex == 1) return;
    AppHaptics.selection();
    unawaited(widget.playbackService.stop());
    setState(() {
      _selectedIndex = 1;
      _everydaySubTab = index;
      _visitedTabs.add(1);
    });
  }

  void _search() {
    unawaited(widget.playbackService.stop());
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          repository: widget.repository,
          appState: widget.appState,
          playbackService: widget.playbackService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >= 1000 &&
        MediaQuery.sizeOf(context).height >= 600 &&
        MediaQuery.textScalerOf(context).scale(14) <= 20;
    final pages = <Widget>[
      LearnScreen(
        repository: widget.repository,
        appState: widget.appState,
        playbackService: widget.playbackService,
        showSubTabs: !wide,
        subTab: _learnSubTab,
        onSubTabChanged: _selectLearnSubTab,
        onReview: () => _select(2),
      ),
      EverydayScreen(
        repository: widget.repository,
        appState: widget.appState,
        playbackService: widget.playbackService,
        onSearch: _search,
        showSubTabs: !wide,
        subTab: _everydaySubTab,
        onSubTabChanged: _selectEverydaySubTab,
      ),
      QuizScreen(
        active: _selectedIndex == 2,
        repository: widget.repository,
        appState: widget.appState,
        playbackService: widget.playbackService,
      ),
      QuestsScreen(
        active: _selectedIndex == 3,
        repository: widget.repository,
        appState: widget.appState,
        onLearn: () => _selectLearnSubTab(0),
        showAds: true,
      ),
      LeagueScreen(active: _selectedIndex == 4, appState: widget.appState),
      ProfileScreen(
        repository: widget.repository,
        appState: widget.appState,
        playbackService: widget.playbackService,
      ),
    ];
    final title = wide && _selectedIndex == 0 && _learnSubTab == 1
        ? 'အက္ခရာ'
        : wide && _selectedIndex == 1 && _everydaySubTab == 1
        ? 'အမြန်ဆွဲ နားထောင် (Reels)'
        : _labels[_selectedIndex];
    final content = IndexedStack(
      index: _selectedIndex,
      children: List.generate(
        pages.length,
        (i) => _visitedTabs.contains(i)
            ? (i == 0 || i == 1 ? pages[i] : ContentFrame(child: pages[i]))
            : const SizedBox.shrink(),
      ),
    );
    final tabContent = Column(
      children: [
        Offstage(
          offstage: _selectedIndex != 0 && _selectedIndex != 5,
          child: const InlineAdSlot(),
        ),
        RemoteNotices(key: ValueKey(RemoteControls.instance.revision)),
        if (widget.appState.saveFailed)
          ListTile(
            title: const Text('သင်ယူမှုမှတ်တမ်း မသိမ်းနိုင်သေးပါ။'),
            trailing: TextButton(
              onPressed: widget.appState.saveCourse,
              child: const Text('ပြန်သိမ်းမယ်'),
            ),
          ),
        Expanded(child: content),
      ],
    );
    return Scaffold(
      appBar: _selectedIndex == 4
          ? null
          : AppBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.school_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(title)),
                ],
              ),
              actions: [
                IconButton(
                  key: const ValueKey('home-search'),
                  tooltip: 'စကားစုရှာရန်',
                  onPressed: _search,
                  icon: const Icon(Icons.search_rounded),
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: SafeArea(
        top: false,
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _selectedIndex == 0
                        ? _learnSubTab
                        : _selectedIndex == 1
                        ? 2 + _everydaySubTab
                        : _selectedIndex + 2,
                    onDestinationSelected: (i) {
                      if (i == 0) {
                        _selectLearnSubTab(0);
                      } else if (i == 1) {
                        _selectLearnSubTab(1);
                      } else if (i == 2) {
                        _selectEverydaySubTab(0);
                      } else if (i == 3) {
                        _selectEverydaySubTab(1);
                      } else {
                        _select(i - 2);
                      }
                    },
                    leading: const Padding(
                      padding: EdgeInsets.fromLTRB(12, 12, 12, 20),
                      child: SizedBox(
                        width: 184,
                        child: Row(
                          children: [
                            ElephantBuddy(size: 42),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Chang Thai',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    extended: true,
                    minExtendedWidth: 216,
                    labelType: NavigationRailLabelType.none,
                    groupAlignment: -.7,
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.menu_book_outlined),
                        label: Text('သင်ယူ'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.draw_outlined),
                        label: Text('အက္ခရာ'),
                      ),
                      NavigationRailDestination(
                        icon: Icon(_icons[1]),
                        label: Text(_labels[1]),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.play_circle_outline_rounded),
                        label: Text('Reels'),
                      ),
                      for (var i = 2; i < _labels.length; i++)
                        NavigationRailDestination(
                          icon: Icon(_icons[i]),
                          label: Text(_labels[i]),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: tabContent),
                ],
              )
            : tabContent,
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              selectedIndex: _selectedIndex,
              onDestinationSelected: _select,
              destinations: List.generate(
                _labels.length,
                (i) => NavigationDestination(
                  icon: Icon(_icons[i]),
                  label: _labels[i],
                  tooltip: _labels[i],
                ),
              ),
            ),
    );
  }
}
