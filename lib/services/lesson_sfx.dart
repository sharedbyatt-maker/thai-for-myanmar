import 'package:audioplayers/audioplayers.dart';

class LessonSfx {
  static bool enabled = true;
  static bool _playing = false;
  static AudioPlayer? _player;

  static Future<void> playChime({required double volume}) async {
    if (!enabled || _playing || !volume.isFinite || volume <= 0) return;
    _playing = true;
    final clamped = volume.clamp(0.0, 1.0);
    try {
      final player = _player ??= AudioPlayer();
      await player.setVolume(clamped).timeout(const Duration(seconds: 2));
      await player.stop().timeout(const Duration(seconds: 2));
      await player
          .play(AssetSource('sfx/chime.wav'))
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Ignore missing audio channels in tests or browser autoplay blocks.
    } finally {
      _playing = false;
    }
  }

  static Future<void> disposeForTest() async {
    final player = _player;
    _player = null;
    _playing = false;
    if (player == null) return;
    try {
      await player.dispose();
    } catch (_) {}
  }
}
