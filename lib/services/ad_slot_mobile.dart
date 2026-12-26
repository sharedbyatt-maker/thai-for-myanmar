import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_slot_config.dart';
import 'remote_controls.dart';

const _enabled = bool.fromEnvironment('ENABLE_ADS');
const _production = bool.fromEnvironment('ADMOB_PRODUCTION');
bool get _supported =>
    _enabled &&
    defaultTargetPlatform == TargetPlatform.android &&
    (!kReleaseMode || _production);
const _testIds = {
  AdPlacement.banner: 'ca-app-pub-3940256099942544/6300978111',
  AdPlacement.native: 'ca-app-pub-3940256099942544/2247696110',
  AdPlacement.interstitial: 'ca-app-pub-3940256099942544/1033173712',
  AdPlacement.rewarded: 'ca-app-pub-3940256099942544/5224354917',
  AdPlacement.rewardedInterstitial: 'ca-app-pub-3940256099942544/5354046379',
  AdPlacement.appOpen: 'ca-app-pub-3940256099942544/9257395921',
};

final _ads = _MobileAdsController();

Listenable get adSlotListenable => _ads;
bool get hasNativeAdSlot =>
    _supported && _ads._ready && _ads._unit(AdPlacement.native) != null;

void initializeAds() {
  if (_supported) unawaited(_ads.initialize());
}

Future<void> showQuizCompletionAd() async {
  if (_ads.canShow(AdPlacement.interstitial)) {
    await _ads.show(AdPlacement.interstitial);
  }
}

class _MobileAdsController extends ChangeNotifier {
  final _loaded = <AdPlacement, ({AdWithoutView ad, DateTime time})>{};
  final _loading = <AdPlacement>{};
  final _retryAfter = <AdPlacement, DateTime>{};
  SharedPreferences? _prefs;
  bool _ready = false;
  bool _initializing = false;
  bool _listeningRemote = false;
  bool _showing = false;
  bool privacyOptionsRequired = false;

  void _onRemoteChanged() {
    if (!_ready && !_initializing && _hasUnits) {
      unawaited(initialize());
    } else if (_ready) {
      preload();
      notifyListeners();
    }
  }

  AndroidAdsConfig get config => RemoteControls.instance.androidAds;
  bool get _testTools => !kReleaseMode || config.deliversTest;
  bool get _hasUnits =>
      _lessonBannerUnit != null ||
      _categoryNativeUnit != null ||
      AdPlacement.values.any((placement) => _configuredUnit(placement) != null);

  String? get _lessonBannerUnit {
    if (!config.hasLessonBanner) return null;
    return _testTools ? _testIds[AdPlacement.banner] : config.lessonBannerUnit;
  }

  String? get _categoryNativeUnit {
    if (!config.categoryNativeEnabled) return null;
    return _testTools
        ? _testIds[AdPlacement.native]
        : config.categoryNativeUnit;
  }

  String? _configuredUnit(AdPlacement placement) {
    if (!kReleaseMode || (_testTools && config.formatEnabled(placement))) {
      return _testIds[placement];
    }
    return config.unit(placement);
  }

  String? _unit(AdPlacement placement) =>
      _ready ? _configuredUnit(placement) : null;

  Future<void> initialize() async {
    if (!_listeningRemote) {
      _listeningRemote = true;
      RemoteControls.instance.addListener(_onRemoteChanged);
    }
    if (_ready) {
      preload();
      return;
    }
    if (_initializing) return;
    _initializing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      final consent = ConsentInformation.instance;
      final update = Completer<bool>();
      consent.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => update.complete(true),
        (_) => update.complete(false),
      );
      if (await update.future) {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
      }
      privacyOptionsRequired =
          await consent.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
      if (!_hasUnits || !await consent.canRequestAds()) {
        notifyListeners();
        return;
      }
      await MobileAds.instance.initialize();
      _ready = true;
      notifyListeners();
      preload();
    } catch (_) {
      // Ads are optional. A failed SDK or consent request leaves them off.
      notifyListeners();
    } finally {
      _initializing = false;
    }
  }

  void _preload(AdPlacement placement) {
    final id = _unit(placement);
    if (id == null || _showing || _loading.contains(placement)) return;
    final now = DateTime.now();
    final last = _loaded[placement];
    if (last != null &&
        now.difference(last.time) < const Duration(minutes: 45)) {
      return;
    }
    if (_retryAfter[placement]?.isAfter(now) ?? false) return;
    final expired = _loaded.remove(placement);
    if (expired != null) unawaited(expired.ad.dispose());
    _loading.add(placement);
    void loaded(AdWithoutView ad) {
      _loading.remove(placement);
      if (_unit(placement) != id) {
        unawaited(ad.dispose());
        return;
      }
      _loaded[placement] = (ad: ad, time: DateTime.now());
      notifyListeners();
    }

    void failed(LoadAdError _) {
      _loading.remove(placement);
      _retryAfter[placement] = DateTime.now().add(const Duration(minutes: 2));
    }

    const request = AdRequest();
    final Future<void> load;
    switch (placement) {
      case AdPlacement.interstitial:
        load = InterstitialAd.load(
          adUnitId: id,
          request: request,
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: loaded,
            onAdFailedToLoad: failed,
          ),
        );
      case AdPlacement.rewarded:
        load = RewardedAd.load(
          adUnitId: id,
          request: request,
          rewardedAdLoadCallback: RewardedAdLoadCallback(
            onAdLoaded: loaded,
            onAdFailedToLoad: failed,
          ),
        );
      case AdPlacement.rewardedInterstitial:
        load = RewardedInterstitialAd.load(
          adUnitId: id,
          request: request,
          rewardedInterstitialAdLoadCallback:
              RewardedInterstitialAdLoadCallback(
                onAdLoaded: loaded,
                onAdFailedToLoad: failed,
              ),
        );
      case AdPlacement.appOpen:
        load = AppOpenAd.load(
          adUnitId: id,
          request: request,
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: loaded,
            onAdFailedToLoad: failed,
          ),
        );
      case AdPlacement.banner:
      case AdPlacement.native:
        _loading.remove(placement);
        return;
    }
    unawaited(
      load.catchError((Object _) {
        _loading.remove(placement);
        _retryAfter[placement] = DateTime.now().add(const Duration(minutes: 2));
      }),
    );
  }

  void preload() {
    for (final placement in AdPlacement.values.where(
      (format) => format.fullScreen,
    )) {
      _preload(placement);
    }
  }

  bool canShow(AdPlacement placement, {bool test = false}) {
    final item = _loaded[placement];
    final prefs = _prefs;
    if (_unit(placement) == null || item == null || _showing || prefs == null) {
      return false;
    }
    final now = DateTime.now();
    if (now.difference(item.time) >= const Duration(minutes: 45)) return false;
    if (test) return _testTools;
    final key = AdFrequency.counter(placement);
    final voluntary = placement == AdPlacement.rewarded;
    return AdFrequency.canShow(
      placement: placement,
      now: now,
      lastShown: prefs.getInt('$key.lastShown'),
      lastAppOpen: prefs.getInt('ads.lastAppOpen'),
      day: prefs.getString('$key.day'),
      count: prefs.getInt('$key.count') ?? 0,
      cooldownMinutes: voluntary
          ? AdFrequency.rewardedCooldownMinutes
          : config.cooldownMinutes,
      dailyLimit: voluntary ? AdFrequency.rewardedLimit : config.dailyLimit,
      appOpenCooldownHours: config.appOpenCooldownHours,
    );
  }

  void _recordImpression(AdPlacement placement) {
    final prefs = _prefs!;
    final now = DateTime.now();
    final key = AdFrequency.counter(placement);
    final day = AdFrequency.dayKey(now);
    final count = prefs.getString('$key.day') == day
        ? prefs.getInt('$key.count') ?? 0
        : 0;
    unawaited(prefs.setInt('$key.lastShown', now.millisecondsSinceEpoch));
    unawaited(prefs.setString('$key.day', day));
    unawaited(prefs.setInt('$key.count', count + 1));
    if (placement == AdPlacement.appOpen) {
      unawaited(prefs.setInt('ads.lastAppOpen', now.millisecondsSinceEpoch));
    }
  }

  Future<bool> show(AdPlacement placement, {bool test = false}) async {
    if (!canShow(placement, test: test)) return false;
    final ad = _loaded.remove(placement)!.ad;
    _showing = true;
    final done = Completer<bool>();
    var earned = false;
    var displayed = false;
    void record(AdWithoutView _) {
      if (displayed) return;
      displayed = true;
      if (!test) _recordImpression(placement);
    }

    void finish(AdWithoutView _) {
      if (!done.isCompleted) done.complete(earned);
    }

    void fail(AdWithoutView _, AdError error) {
      finish(ad);
    }

    try {
      switch (ad) {
        case InterstitialAd():
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdShowedFullScreenContent: record,
            onAdDismissedFullScreenContent: finish,
            onAdFailedToShowFullScreenContent: fail,
          );
          await ad.show();
        case RewardedAd():
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdShowedFullScreenContent: record,
            onAdDismissedFullScreenContent: finish,
            onAdFailedToShowFullScreenContent: fail,
          );
          await ad.show(onUserEarnedReward: (_, _) => earned = true);
        case RewardedInterstitialAd():
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdShowedFullScreenContent: record,
            onAdDismissedFullScreenContent: finish,
            onAdFailedToShowFullScreenContent: fail,
          );
          await ad.show(onUserEarnedReward: (_, _) => earned = true);
        case AppOpenAd():
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdShowedFullScreenContent: record,
            onAdDismissedFullScreenContent: finish,
            onAdFailedToShowFullScreenContent: fail,
          );
          await ad.show();
        default:
          finish(ad);
      }
      final receivedReward = await done.future.timeout(
        const Duration(minutes: 2),
      );
      if (!test ||
          placement == AdPlacement.rewarded ||
          placement == AdPlacement.rewardedInterstitial) {
        return receivedReward;
      }
      return displayed;
    } catch (_) {
      return earned;
    } finally {
      await ad.dispose().catchError((Object _) {});
      _showing = false;
      notifyListeners();
      preload();
    }
  }

  Future<void> changePrivacyOptions() async {
    final previous = _ready;
    _ready = false;
    for (final item in _loaded.values) {
      unawaited(item.ad.dispose());
    }
    _loaded.clear();
    notifyListeners();
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
      final allowed =
          _hasUnits && await ConsentInformation.instance.canRequestAds();
      if (allowed && !previous) {
        _prefs = await SharedPreferences.getInstance();
        await MobileAds.instance.initialize();
      }
      _ready = allowed;
    } catch (_) {
      // Keep ads off until consent can be verified.
    }
    notifyListeners();
    preload();
  }
}

void preloadLessonAds() => _ads.preload();

void maybeShowAppOpenAd() {
  unawaited(_ads.show(AdPlacement.appOpen));
  _ads.preload();
}

Future<void> showLessonCompletionAd(
  BuildContext context, {
  required int completedLessons,
  required Future<void> Function()? onReward,
}) async {
  final interval = _ads.config.lessonInterval;
  if (completedLessons < interval || completedLessons % interval != 0) return;

  final interstitialReady = _ads.canShow(AdPlacement.interstitial);
  final preferRewarded = (completedLessons ~/ interval).isEven;
  if (onReward != null &&
      (preferRewarded || !interstitialReady) &&
      _ads.canShow(AdPlacement.rewardedInterstitial)) {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('အပိုလေ့ကျင့်ခန်း ၁ ခု'),
        content: const Text(
          'ကြော်ငြာကို ပြီးအောင်ကြည့်လျှင် အပိုလေ့ကျင့်ခန်း ၁ ခု ရပါမယ်။ '
          'ကျော်ပြီး နောက်သင်ခန်းစာ ဆက်နိုင်ပါတယ်။',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ကျော်ပြီး ဆက်မယ်'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ကြော်ငြာကြည့်မယ်'),
          ),
        ],
      ),
    );
    if (accepted == true &&
        context.mounted &&
        await _ads.show(AdPlacement.rewardedInterstitial) &&
        context.mounted) {
      await onReward();
    }
    return;
  }
  if (interstitialReady) await _ads.show(AdPlacement.interstitial);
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _ads,
    builder: (context, _) => _ads.canShow(AdPlacement.rewarded)
        ? OutlinedButton.icon(
            icon: Icon(icon ?? Icons.ondemand_video_outlined),
            label: Text(
              label ?? 'ကြော်ငြာကြည့်ပြီး အပိုလေ့ကျင့်ခန်း ၁ ခု ရယူမယ်',
            ),
            onPressed: () async {
              if (await _ads.show(AdPlacement.rewarded) && context.mounted) {
                await onReward();
              }
            },
          )
        : const SizedBox.shrink(),
  );
}

class AdPrivacyOptions extends StatelessWidget {
  const AdPrivacyOptions({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _ads,
    builder: (context, _) => _ads.privacyOptionsRequired
        ? ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('ကြော်ငြာ ကိုယ်ရေးအချက်အလက် ရွေးချယ်မှု'),
            onTap: _ads.changePrivacyOptions,
          )
        : const SizedBox.shrink(),
  );
}

class InlineAdSlot extends StatelessWidget {
  const InlineAdSlot({super.key, this.native = false, this.medium = false});
  final bool native;
  final bool medium;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _ads,
    builder: (context, _) {
      final id = _ads._unit(native ? AdPlacement.native : AdPlacement.banner);
      if (id == null) {
        return const SizedBox.shrink();
      }
      return LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 320
            ? const SizedBox.shrink()
            : _InlineAd(
                key: ValueKey((id, native, medium)),
                id: id,
                native: native,
                medium: medium,
                width: constraints.maxWidth.floor().clamp(320, 728),
              ),
      );
    },
  );
}

class CategoryNativeAdSlot extends StatelessWidget {
  const CategoryNativeAdSlot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _ads,
      builder: (context, _) {
        final id = _ads._categoryNativeUnit;
        if (id == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 320) return const SizedBox.shrink();
            // Reserve space so a late ad cannot replace a phrase mid-tap.
            return SizedBox(
              height: 132,
              child: _ads._ready
                  ? _InlineAd(
                      key: ValueKey(id),
                      id: id,
                      native: true,
                      keepAlive: true,
                    )
                  : null,
            );
          },
        );
      },
    );
  }
}

class LessonBannerAdSlot extends StatelessWidget {
  const LessonBannerAdSlot({super.key, required this.answered});
  final bool answered;

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _ads,
      builder: (context, _) {
        final id = _ads._lessonBannerUnit;
        if (id == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < AdSize.banner.width) {
              return const SizedBox.shrink();
            }
            return _LessonBanner(
              key: ValueKey(id),
              id: id,
              width: constraints.maxWidth.floor().clamp(320, 728),
              show:
                  _ads._ready &&
                  _ads.config.lessonBannerEnabled(answered: answered),
            );
          },
        );
      },
    );
  }
}

class _LessonBanner extends StatefulWidget {
  const _LessonBanner({
    super.key,
    required this.id,
    required this.width,
    required this.show,
  });
  final String id;
  final int width;
  final bool show;

  @override
  State<_LessonBanner> createState() => _LessonBannerState();
}

class _LessonBannerState extends State<_LessonBanner> {
  late bool _requested = widget.show;

  @override
  void didUpdateWidget(covariant _LessonBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    _requested = _requested || widget.show;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    // Keep the question and its controls in place as the ad loads or hides.
    height: 96,
    child: _requested
        ? Visibility(
            visible: widget.show,
            maintainState: true,
            child: _InlineAd(id: widget.id, native: false, width: widget.width),
          )
        : null,
  );
}

class _InlineAd extends StatefulWidget {
  const _InlineAd({
    super.key,
    required this.id,
    required this.native,
    this.medium = false,
    this.width = 320,
    this.showTestStatus = false,
    this.keepAlive = false,
  });
  final String id;
  final bool native;
  final bool medium;
  final int width;
  final bool showTestStatus;
  final bool keepAlive;

  @override
  State<_InlineAd> createState() => _InlineAdState();
}

class _InlineAdState extends State<_InlineAd>
    with AutomaticKeepAliveClientMixin<_InlineAd> {
  @override
  bool get wantKeepAlive => widget.keepAlive;

  AdWithView? _ad;
  AdSize _bannerSize = AdSize.banner;
  bool _loaded = false;
  bool _failed = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    if (widget.native) {
      _loadNative();
    } else {
      unawaited(_loadAdaptiveBanner());
    }
  }

  void _onLoaded(Ad _) {
    if (mounted && !_disposed) setState(() => _loaded = true);
  }

  void _onFailed(Ad ad, LoadAdError _) {
    if (!mounted || _disposed || _ad != ad) {
      unawaited(ad.dispose());
      return;
    }
    setState(() {
      _ad = null;
      _failed = true;
    });
    unawaited(ad.dispose());
  }

  void _loadNative() {
    final ad = NativeAd(
      adUnitId: widget.id,
      request: const AdRequest(),
      nativeTemplateStyle: NativeTemplateStyle(
        templateType: widget.medium ? TemplateType.medium : TemplateType.small,
      ),
      listener: NativeAdListener(
        onAdLoaded: _onLoaded,
        onAdFailedToLoad: _onFailed,
      ),
    );
    _ad = ad;
    unawaited(
      ad.load().catchError((Object _) {
        if (!mounted || _disposed || _ad != ad) return;
        _ad = null;
        unawaited(ad.dispose());
      }),
    );
  }

  Future<void> _loadAdaptiveBanner() async {
    AdSize size = AdSize.banner;
    try {
      final adaptive =
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
            widget.width.clamp(320, 728),
          );
      if (adaptive != null) size = adaptive;
    } catch (_) {
      size = AdSize.banner;
    }
    if (!mounted || _disposed) return;
    _bannerSize = size;
    final ad = BannerAd(
      adUnitId: widget.id,
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: _onLoaded,
        onAdFailedToLoad: _onFailed,
      ),
    );
    _ad = ad;
    unawaited(
      ad.load().catchError((Object _) {
        if (!mounted || _disposed || _ad != ad) return;
        _ad = null;
        unawaited(ad.dispose());
      }),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ad = _ad;
    if (!_loaded || ad == null) {
      return widget.showTestStatus
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_failed ? 'Test ad မရသေးပါ။' : 'Test ad ယူနေပါတယ်…'),
            )
          : const SizedBox.shrink();
    }
    final double slotWidth = widget.native
        ? (widget.medium ? widget.width.toDouble().clamp(320, 420) : 320)
        : _bannerSize.width.toDouble();
    final double slotHeight = widget.native
        ? (widget.medium ? 320 : 100)
        : _bannerSize.height.toDouble();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(
          width: slotWidth,
          height: slotHeight,
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}

class AdTestSettings extends StatelessWidget {
  const AdTestSettings({super.key});

  static const _names = {
    AdPlacement.banner: 'Banner',
    AdPlacement.native: 'Native',
    AdPlacement.interstitial: 'Interstitial',
    AdPlacement.rewarded: 'Rewarded',
    AdPlacement.rewardedInterstitial: 'Rewarded interstitial',
    AdPlacement.appOpen: 'App open',
  };

  Future<void> _runTest(BuildContext context, AdPlacement placement) async {
    if (!_ads._testTools || _ads._unit(placement) == null) return;
    if (!placement.fullScreen) {
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text('${_names[placement]} · Test ad'),
              ),
              _InlineAd(
                id: _testIds[placement]!,
                native: placement == AdPlacement.native,
                showTestStatus: true,
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ပိတ်မယ်'),
              ),
            ],
          ),
        ),
      );
      return;
    }
    final success = await _ads.show(placement, test: true);
    if (!context.mounted) return;
    final rewarded =
        placement == AdPlacement.rewarded ||
        placement == AdPlacement.rewardedInterstitial;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (rewarded
                    ? 'Test reward callback ရပါပြီ။'
                    : 'Test ad ပြပြီးပါပြီ။')
              : 'Test ad မပြနိုင်သေးပါ သို့မဟုတ် reward မရသေးပါ။',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _ads,
      builder: (context, _) {
        if (!_ads._testTools) return const SizedBox.shrink();
        return ExpansionTile(
          leading: const Icon(Icons.science_outlined),
          title: const Text('AdMob Test ads'),
          subtitle: const Text('Google Test ads ပုံစံ ၆ မျိုး စမ်းပါ။'),
          childrenPadding: const EdgeInsets.all(12),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final entry in _names.entries)
                  OutlinedButton(
                    onPressed:
                        _ads._unit(entry.key) == null ||
                            (entry.key.fullScreen &&
                                !_ads.canShow(entry.key, test: true))
                        ? null
                        : () => _runTest(context, entry.key),
                    child: Text(entry.value),
                  ),
                TextButton(
                  onPressed: _ads.preload,
                  child: const Text('Test ads ပြန်ယူမယ်'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
