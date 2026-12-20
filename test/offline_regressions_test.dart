import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/data/phrase_repository.dart';
import 'package:thai_for_myanmar/services/ad_slot_config.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('course search preserves category limits and both voices', () async {
    final repo = await PhraseRepository.load(rootBundle);
    final audio = await ThaiAudioCatalog.load(rootBundle);
    expect(repo.search('').length, repo.phrases.length);
    expect(repo.search('စျေး'), repo.search('ဈေး'));
    expect(repo.search('စျေး'), isNotEmpty);
    final first = repo.search('คุณอยู่ที่ไหนครับ').first;
    expect(first.categoryId, 'course');
    expect(repo.search('คุณอยู่ที่ไหนครับ', categoryId: 'food'), isEmpty);
    for (final phrase in repo.searchablePhrases) {
      if (phrase.categoryId != 'course') continue;
      for (final style in ['male', 'female']) {
        expect(audio.match(phrase, style), isNotNull, reason: phrase.id);
      }
    }
  });

  test('corrupt primary progress restores a previous snapshot', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.load();
    await state.setDailyGoal(20);
    await state.setDailyGoal(5);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('thai_for_myanmar.learning.v1', '{');
    final recovered = AppState();
    await recovered.load();
    expect(recovered.learning.dailyGoal, 20);
    await recovered.saveCourse();
    expect(recovered.saveFailed, isFalse);
  });

  test('only user-initiated rewards get a separate quota', () {
    for (final placement in AdPlacement.values) {
      expect(
        AdFrequency.counter(placement),
        placement == AdPlacement.rewarded ? 'ads.rewarded' : 'ads',
      );
    }
  });
}
