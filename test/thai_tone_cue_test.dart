import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/learning/thai_tone_cue.dart';

void main() {
  test('ThaiToneCue shows a neutral tone reminder when tone marks appear', () {
    expect(ThaiToneCue.cueFor('มา'), isNull);
    expect(ThaiToneCue.cueFor('ไม่เผ็ด'), contains('🎵'));
    expect(ThaiToneCue.cueFor('น้ำ'), contains('🎵'));
    expect(ThaiToneCue.cueFor('ร้อน'), contains('🎵'));
    expect(ThaiToneCue.cueFor('โต๊ะ'), contains('🎵'));
    expect(ThaiToneCue.cueFor('ก๋วยเตี๋ยว'), contains('🎵'));
  });
}
