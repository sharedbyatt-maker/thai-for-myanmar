import 'package:audioplayers/audioplayers.dart';

class LessonSfx {
  static AudioPlayer? _player;

  static Future<void> playChime({required double volume}) async {
    if (!volume.isFinite || volume <= 0) return;
    final clamped = volume.clamp(0.0, 1.0);
    try {
      final player = _player ??= AudioPlayer();
      await player.setVolume(clamped);
      await player.stop();
      await player.play(
        AssetSource('sfx/chime.wav'),
        mode: PlayerMode.lowLatency,
      );
    } catch (_) {
      // Ignore missing audio channels in tests or browser autoplay blocks.
    }
  }

  static Future<void> disposeForTest() async {
    final player = _player;
    _player = null;
    if (player == null) return;
    try {
      await player.dispose();
    } catch (_) {}
  }
}
