import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/screens/phrase_reels_screen.dart';
import 'package:thai_for_myanmar/services/ad_slot_config.dart';

void main() {
  group('AndroidAdsConfig frequency defaults and clamps', () {
    test('uses updated safe defaults when values are omitted', () {
      const config = AndroidAdsConfig({'enabled': true, 'delivery': 'live'});
      expect(config.cooldownMinutes, 4);
      expect(config.dailyLimit, 6);
      expect(config.lessonInterval, 2);
      expect(config.appOpenCooldownHours, 4);
    });

    test('clamps lower and upper boundaries safely', () {
      const low = AndroidAdsConfig({
        'cooldownMinutes': 0,
        'dailyLimit': 0,
        'lessonInterval': 0,
        'appOpenCooldownHours': 0,
      });
      expect(low.cooldownMinutes, 3);
      expect(low.dailyLimit, 1);
      expect(low.lessonInterval, 1);
      expect(low.appOpenCooldownHours, 2);

      const high = AndroidAdsConfig({
        'cooldownMinutes': 999,
        'dailyLimit': 99,
        'lessonInterval': 99,
        'appOpenCooldownHours': 99,
      });
      expect(high.cooldownMinutes, 120);
      expect(high.dailyLimit, 12);
      expect(high.lessonInterval, 30);
      expect(high.appOpenCooldownHours, 24);
    });
  });

  group('AdFrequency.canShow appOpen cooldown', () {
    final now = DateTime(2026, 12, 26, 12, 0);

    test('respects configurable appOpenCooldownHours', () {
      final threeHours59MinAgo = now
          .subtract(const Duration(hours: 3, minutes: 59))
          .millisecondsSinceEpoch;
      final fourHours1MinAgo = now
          .subtract(const Duration(hours: 4, minutes: 1))
          .millisecondsSinceEpoch;

      expect(
        AdFrequency.canShow(
          placement: AdPlacement.appOpen,
          now: now,
          lastShown: null,
          lastAppOpen: threeHours59MinAgo,
          day: AdFrequency.dayKey(now),
          count: 1,
          cooldownMinutes: 4,
          dailyLimit: 6,
          appOpenCooldownHours: 4,
        ),
        isFalse,
      );

      expect(
        AdFrequency.canShow(
          placement: AdPlacement.appOpen,
          now: now,
          lastShown: null,
          lastAppOpen: fourHours1MinAgo,
          day: AdFrequency.dayKey(now),
          count: 1,
          cooldownMinutes: 4,
          dailyLimit: 6,
          appOpenCooldownHours: 4,
        ),
        isTrue,
      );
    });

    test('still enforces cooldownMinutes and dailyLimit', () {
      expect(
        AdFrequency.canShow(
          placement: AdPlacement.interstitial,
          now: now,
          lastShown: now
              .subtract(const Duration(minutes: 3, seconds: 59))
              .millisecondsSinceEpoch,
          lastAppOpen: null,
          day: AdFrequency.dayKey(now),
          count: 1,
          cooldownMinutes: 4,
          dailyLimit: 6,
        ),
        isFalse,
      );
      expect(
        AdFrequency.canShow(
          placement: AdPlacement.interstitial,
          now: now,
          lastShown: now
              .subtract(const Duration(minutes: 10))
              .millisecondsSinceEpoch,
          lastAppOpen: null,
          day: AdFrequency.dayKey(now),
          count: 6,
          cooldownMinutes: 4,
          dailyLimit: 6,
        ),
        isFalse,
      );
    });
  });

  group('ReelsFeedLayout', () {
    test('maps phrases 1-to-1 when ads are disabled', () {
      for (final count in [0, 5, 12, 13, 30, 502]) {
        final layout = ReelsFeedLayout(phraseCount: count, adsEnabled: false);
        expect(layout.adCount, 0);
        expect(layout.totalPages, count);
        for (var i = 0; i < count; i++) {
          expect(layout.isAdPage(i), isFalse);
          expect(layout.phraseIndexForPage(i), i);
        }
      }
    });

    test(
      'inserts native ads every 12 phrases with exact bijective indexing',
      () {
        for (final count in [0, 5, 12, 13, 30, 502]) {
          final layout = ReelsFeedLayout(phraseCount: count, adsEnabled: true);
          final seenPhrases = <int>[];
          final adPages = <int>[];
          for (var page = 0; page < layout.totalPages; page++) {
            if (layout.isAdPage(page)) {
              expect(page, greaterThan(0));
              expect(page, lessThan(layout.totalPages - 1));
              adPages.add(page);
            } else {
              seenPhrases.add(layout.phraseIndexForPage(page));
            }
          }
          expect(adPages.length, layout.adCount);
          expect(seenPhrases, List.generate(count, (i) => i));
        }

        const thirty = ReelsFeedLayout(phraseCount: 30, adsEnabled: true);
        expect(thirty.adCount, 2);
        expect(thirty.totalPages, 32);
        expect(thirty.isAdPage(0), isFalse);
        expect(thirty.isAdPage(12), isTrue);
        expect(thirty.isAdPage(25), isTrue);
        expect(thirty.isAdPage(31), isFalse);
        expect(thirty.phraseIndexForPage(11), 11);
        expect(thirty.phraseIndexForPage(13), 12);
        expect(thirty.phraseIndexForPage(26), 24);
        expect(thirty.phraseIndexForPage(31), 29);

        const fiftyTwoPlus = ReelsFeedLayout(
          phraseCount: 502,
          adsEnabled: true,
        );
        expect(fiftyTwoPlus.isAdPage(12), isTrue);
        expect(fiftyTwoPlus.isAdPage(25), isTrue);
        expect(fiftyTwoPlus.isAdPage(38), isTrue);
      },
    );
  });
}
