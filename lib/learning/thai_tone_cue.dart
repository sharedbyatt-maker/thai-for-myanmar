class ThaiToneCue {
  static String? cueFor(String thai) {
    final hasLow = thai.contains('\u0E48'); // ่ mai ek
    final hasFalling = thai.contains('\u0E49'); // ้ mai tho
    final hasHigh = thai.contains('\u0E4A'); // ๊ mai tri
    final hasRising = thai.contains('\u0E4B'); // ๋ mai chattawa

    final hasDown = hasLow || hasFalling;
    final hasUp = hasHigh || hasRising;
    if (hasDown && hasUp) {
      return '↘↗ အသံအနိမ့်အမြင့် ဂရုစိုက်ပြီး ပြောပါ';
    }
    if (hasUp) {
      return '↗ အသံမြှင့်ပြီး ပြောပါ';
    }
    if (hasFalling) {
      return '↘ အသံချပြီး ပြောပါ';
    }
    if (hasLow) {
      return '↘ အသံနိမ့်ပြီး ပြောပါ';
    }
    return null;
  }
}
