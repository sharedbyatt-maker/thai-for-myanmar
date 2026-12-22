import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/learning/thai_tone_cue.dart';

void main() {
  test('ThaiToneCue detects low, falling, rising, high, and mixed tones', () {
    expect(ThaiToneCue.cueFor('มา'), isNull);
    expect(ThaiToneCue.cueFor('ไม่เผ็ด'), contains('↘'));
    expect(ThaiToneCue.cueFor('น้ำ'), contains('↘'));
    expect(ThaiToneCue.cueFor('โต๊ะ'), contains('↗'));
    expect(ThaiToneCue.cueFor('ก๋วยเตี๋ยว'), contains('↗'));
    expect(ThaiToneCue.cueFor('ไม่เป็นไรจ๋า'), contains('↘↗'));
  });
}
