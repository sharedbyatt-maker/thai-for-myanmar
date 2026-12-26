import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/data/alphabet_tones_audio.dart';
import 'package:thai_for_myanmar/data/thai_alphabet.dart';
import 'package:thai_for_myanmar/data/thai_tones.dart';
import 'package:thai_for_myanmar/models/phrase.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';

void main() {
  group('ThaiAudioCatalog', () {
    const phrase = Phrase(
      id: 'greet_hello',
      categoryId: 'greetings',
      thai: 'สวัสดีครับ / สวัสดีค่ะ',
      thaiMale: 'สวัสดีครับ',
      thaiFemale: 'สวัสดีค่ะ',
      myanmar: 'မင်္ဂလာပါ။',
      pronunciation: 'စဝတ်ဒီ',
      english: 'Hello.',
      keywords: [],
      tags: [],
    );

    test('maps selected male and female forms independently', () {
      final catalog = ThaiAudioCatalog.fromJson({
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'audio/thai/greet_hello_male.mp3',
          },
          {
            'phraseId': phrase.id,
            'form': 'female',
            'thai': phrase.thaiFemale,
            'asset': 'audio/thai/greet_hello_female.mp3',
          },
        ],
      });

      expect(
        catalog.match(phrase, 'male')?.assetPath,
        'audio/thai/greet_hello_male.mp3',
      );
      expect(
        catalog.match(phrase, 'female')?.assetPath,
        'audio/thai/greet_hello_female.mp3',
      );
    });

    test('accepts a shared neutral phrase only for matching text', () {
      const neutral = Phrase(
        id: 'water',
        categoryId: 'restaurant',
        thai: 'น้ำเปล่า',
        myanmar: 'ရေသန့်',
        pronunciation: 'နမ်ပလ่าว',
        english: 'Plain water.',
        keywords: [],
        tags: [],
      );
      final catalog = ThaiAudioCatalog.fromJson({
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': neutral.id,
            'form': 'shared',
            'thai': neutral.thai,
            'asset': 'audio/thai/water_shared.mp3',
          },
        ],
      });

      expect(catalog.match(neutral, 'female')?.form, ThaiAudioForm.shared);
      expect(catalog.match(neutral, 'male')?.form, ThaiAudioForm.shared);
    });

    test('rejects a stale mapping when the displayed phrase changed', () {
      final catalog = ThaiAudioCatalog.fromJson({
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': 'สวัสดีครับครับ',
            'asset': 'audio/thai/greet_hello_old.mp3',
          },
        ],
      });

      expect(catalog.match(phrase, 'male'), isNull);
    });

    test('rejects duplicate, remote, and traversal mappings', () {
      final duplicate = {
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'audio/thai/hello.mp3',
          },
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'audio/thai/hello-copy.mp3',
          },
        ],
      };
      final remote = {
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'https://example.test/hello.mp3',
          },
        ],
      };
      final traversal = {
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'audio/thai/../../private.mp3',
          },
        ],
      };
      final nested = {
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': phrase.id,
            'form': 'male',
            'thai': phrase.thaiMale,
            'asset': 'audio/thai/category/hello.mp3',
          },
        ],
      };

      expect(() => ThaiAudioCatalog.fromJson(duplicate), throwsFormatException);
      expect(() => ThaiAudioCatalog.fromJson(remote), throwsFormatException);
      expect(() => ThaiAudioCatalog.fromJson(traversal), throwsFormatException);
      expect(() => ThaiAudioCatalog.fromJson(nested), throwsFormatException);
    });

    test('maps canonical Alphabet & Tone shared audio IDs cleanly', () {
      final letterIds = [for (final l in allThaiLetters) alphabetAudioId(l)!];
      expect(letterIds.length, 86);
      expect(letterIds.toSet().length, 86);
      expect(alphabetAudioId(thaiConsonants.first), 'alpha_c_01');
      expect(alphabetAudioId(thaiConsonants.last), 'alpha_c_44');
      expect(alphabetAudioId(thaiVowels.first), 'alpha_v_01');
      expect(alphabetAudioId(thaiVowels.last), 'alpha_v_32');
      expect(alphabetAudioId(thaiNumerals.first), 'alpha_n_01');
      expect(alphabetAudioId(thaiNumerals.last), 'alpha_n_10');

      final uniqueTones = <String>{
        for (final pair in thaiMinimalPairs)
          for (final w in pair.words) w.thai,
      };
      final toneIds = [for (final w in uniqueTones) toneAudioId(w)!];
      expect(toneIds.length, 23);
      expect(toneIds.toSet().length, 23);

      final firstLetter = thaiConsonants.first;
      final cid = alphabetAudioId(firstLetter)!;
      final uiPhrase = Phrase(
        id: 'alpha_quiz_${firstLetter.glyph}',
        categoryId: 'alphabet',
        thai: firstLetter.spokenThai ?? firstLetter.nameThai,
        myanmar: firstLetter.nameMy,
        pronunciation: firstLetter.roman,
        english: '',
        keywords: const [],
        tags: const [],
        audioSources: sharedAudioSources(cid),
      );
      final catalog = ThaiAudioCatalog.fromJson({
        'schemaVersion': 1,
        'entries': [
          {
            'phraseId': cid,
            'form': 'shared',
            'thai': uiPhrase.thai,
            'asset': 'audio/thai/${cid}_shared.mp3',
          },
        ],
      });
      expect(
        catalog.match(uiPhrase, 'male')?.assetPath,
        'audio/thai/${cid}_shared.mp3',
      );
      expect(
        catalog.match(uiPhrase, 'female')?.assetPath,
        'audio/thai/${cid}_shared.mp3',
      );
    });
  });
}
