enum AdPlacement {
  banner,
  native,
  interstitial,
  rewarded,
  rewardedInterstitial,
  appOpen;

  bool get fullScreen => this != banner && this != native;
}

class AndroidAdsConfig {
  const AndroidAdsConfig(this.values);
  final Map<String, dynamic> values;

  static const testDefaults = AndroidAdsConfig({
    'enabled': true,
    'delivery': 'test',
    'formats': {
      'banner': {'enabled': true},
      'native': {'enabled': true},
      'interstitial': {'enabled': true},
      'rewarded': {'enabled': true},
      'rewardedInterstitial': {'enabled': true},
      'appOpen': {'enabled': true},
    },
  });

  bool get enabled => values['enabled'] == true;
  bool get deliversLive => enabled && values['delivery'] == 'live';
  bool get deliversTest => enabled && values['delivery'] == 'test';

  bool formatEnabled(AdPlacement placement) =>
      _format(placement.name)?['enabled'] == true;

  bool get categoryNativeEnabled =>
      enabled && _format('categoryNative')?['enabled'] == true;

  Map<Object?, Object?>? _format(String key) {
    final formats = values['formats'];
    final format = formats is Map ? formats[key] : null;
    return format is Map ? format : null;
  }

  bool get hasLessonBanner =>
      lessonBannerEnabled(answered: false) ||
      lessonBannerEnabled(answered: true);

  bool lessonBannerEnabled({required bool answered}) {
    final placements = values['lessonBanners'];
    return enabled &&
        placements is Map &&
        placements[answered ? 'afterAnswer' : 'beforeAnswer'] == true;
  }

  static final adUnitPattern = RegExp(r'^ca-app-pub-[0-9]{16}/[0-9]{10}$');

  int get cooldownMinutes => _number('cooldownMinutes', 4, 3, 120);
  int get dailyLimit => _number('dailyLimit', 6, 1, 12);
  int get lessonInterval => _number('lessonInterval', 2, 1, 30);
  int get appOpenCooldownHours => _number('appOpenCooldownHours', 4, 2, 24);

  int _number(String key, int fallback, int min, int max) {
    final value = values[key];
    return value is int ? value.clamp(min, max) : fallback;
  }

  String? unit(AdPlacement placement) =>
      formatEnabled(placement) ? _liveUnit(placement.name) : null;

  String? get lessonBannerUnit =>
      hasLessonBanner ? _liveUnit(AdPlacement.banner.name) : null;

  String? get categoryNativeUnit {
    if (!categoryNativeEnabled) return null;
    final id = _liveUnit('categoryNative');
    return id == _liveUnit(AdPlacement.native.name) ? null : id;
  }

  String? _liveUnit(String key) {
    if (!deliversLive) return null;
    final id = _format(key)?['unitId'];
    return id is String && adUnitPattern.hasMatch(id) ? id : null;
  }
}

class AdFrequency {
  static String counter(AdPlacement placement) =>
      placement == AdPlacement.rewarded ? 'ads.rewarded' : 'ads';

  static const rewardedLimit = 5;
  static const rewardedCooldownMinutes = 1;

  static String dayKey(DateTime now) => '${now.year}-${now.month}-${now.day}';

  static bool canShow({
    required AdPlacement placement,
    required DateTime now,
    required int? lastShown,
    required int? lastAppOpen,
    required String? day,
    required int count,
    required int cooldownMinutes,
    required int dailyLimit,
    int appOpenCooldownHours = 4,
  }) {
    final time = now.millisecondsSinceEpoch;
    if (lastShown != null &&
        time - lastShown < Duration(minutes: cooldownMinutes).inMilliseconds) {
      return false;
    }
    if (day == dayKey(now) && count >= dailyLimit) return false;
    return placement != AdPlacement.appOpen ||
        lastAppOpen == null ||
        time - lastAppOpen >=
            Duration(hours: appOpenCooldownHours).inMilliseconds;
  }
}
