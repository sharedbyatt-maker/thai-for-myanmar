class ThaiToneCue {
  static const _toneMarks = ['\u0E48', '\u0E49', '\u0E4A', '\u0E4B'];

  static String? cueFor(String thai) {
    if (_toneMarks.any(thai.contains)) {
      return '🎵 အသံအနိမ့်အမြင့်ကို နားထောင်ပြီး အတိအကျ လိုက်ပြောပါ';
    }
    return null;
  }
}
