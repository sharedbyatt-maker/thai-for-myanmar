import 'thai_alphabet.dart';
import 'thai_tones.dart';

/// Canonical ASCII-safe IDs matching `tool/generate_thai_audio.py` 1-to-1.
/// Keeping UI `phrase.id` unique while pointing `audioSources` at these IDs
/// prevents simultaneous buttons from sharing playback-active state while
/// resolving to the exact bundled MP3 file.
String? alphabetAudioId(ThaiLetter letter) {
  final cIdx = thaiConsonants.indexWhere((l) => l.glyph == letter.glyph);
  if (cIdx >= 0) return 'alpha_c_${(cIdx + 1).toString().padLeft(2, '0')}';

  final vIdx = thaiVowels.indexWhere((l) => l.glyph == letter.glyph);
  if (vIdx >= 0) return 'alpha_v_${(vIdx + 1).toString().padLeft(2, '0')}';

  final nIdx = thaiNumerals.indexWhere((l) => l.glyph == letter.glyph);
  if (nIdx >= 0) return 'alpha_n_${(nIdx + 1).toString().padLeft(2, '0')}';

  return null;
}

final Map<String, String> _toneAudioIds = _buildToneAudioIds();

Map<String, String> _buildToneAudioIds() {
  final map = <String, String>{};
  var n = 1;
  for (final pair in thaiMinimalPairs) {
    for (final word in pair.words) {
      if (!map.containsKey(word.thai)) {
        map[word.thai] = 'tone_w_${n.toString().padLeft(2, '0')}';
        n += 1;
      }
    }
  }
  return Map<String, String>.unmodifiable(map);
}

String? toneAudioId(String thai) => _toneAudioIds[thai];

Map<String, String> sharedAudioSources(String? canonicalId) =>
    canonicalId == null
    ? const <String, String>{}
    : <String, String>{'male': canonicalId, 'female': canonicalId};
