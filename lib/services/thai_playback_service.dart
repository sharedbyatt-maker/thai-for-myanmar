import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/phrase.dart';
import 'speech_service.dart';
import 'thai_audio_catalog.dart';

enum ThaiPlaybackState { idle, loading, playing, unavailable }

enum ThaiPlaybackResult { audioAsset, spoken, unavailable, cancelled }

abstract interface class ThaiAudioVolumeControl {
  Future<void> setVolume(double volume);
}

abstract interface class ThaiAudioPreloader {
  Future<void> preload(String assetPath);
}

abstract interface class ThaiAudioAssetPlayer {
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  });
  Future<void> stop();
  Future<void> dispose();
}

class ThaiPlaybackService extends ChangeNotifier {
  ThaiPlaybackService({
    required SpeechService speechService,
    required ThaiAudioCatalog catalog,
    ThaiAudioAssetPlayer? assetPlayer,
  }) : _speechService = speechService,
       _catalog = catalog,
       _assetPlayer = assetPlayer ?? AudioPlayersThaiAssetPlayer();

  final SpeechService _speechService;
  final ThaiAudioCatalog _catalog;
  final ThaiAudioAssetPlayer _assetPlayer;

  SpeechService get speechService => _speechService;

  ThaiPlaybackState _state = ThaiPlaybackState.idle;
  String? _activePhraseId;
  String? _activeStyle;
  double? _activeSpeed;
  double? _appliedVolume;
  bool _speechActive = false;
  int _requestId = 0;
  bool _disposed = false;

  ThaiPlaybackState get state => _state;
  bool hasBundledAudio(Phrase phrase, String style) =>
      _catalog.match(phrase, style) != null;

  Future<void> setVolume(double volume) async {
    if (!volume.isFinite) return;
    final bounded = volume.clamp(0.0, 1.0);
    _speechService.volume = bounded;
    if (_appliedVolume == bounded) return;
    if (_assetPlayer case final ThaiAudioVolumeControl player) {
      try {
        await player.setVolume(bounded).timeout(const Duration(seconds: 2));
        _appliedVolume = bounded;
      } catch (_) {
        // Volume support is optional; normal playback still works.
      }
    }
  }

  Future<void> preload(Phrase phrase, String politeStyle) async {
    if (_disposed ||
        _state == ThaiPlaybackState.loading ||
        _state == ThaiPlaybackState.playing) {
      return;
    }
    final entry = _catalog.match(phrase, politeStyle);
    if (entry == null) return;
    if (_assetPlayer case final ThaiAudioPreloader preloader) {
      try {
        await preloader
            .preload(entry.assetPath)
            .timeout(const Duration(seconds: 4));
      } catch (_) {
        // Preloading is strictly best-effort and must never surface errors.
      }
    }
  }

  bool isActiveFor(String phraseId, String politeStyle, {double? speed}) =>
      (_state == ThaiPlaybackState.loading ||
          _state == ThaiPlaybackState.playing) &&
      _activePhraseId == phraseId &&
      _activeStyle == politeStyle &&
      (speed == null || _activeSpeed == speed);

  Future<ThaiPlaybackResult> playThai(
    Phrase phrase,
    String politeStyle, {
    double speed = 1,
  }) async {
    final rate = speed.isFinite ? speed.clamp(.5, 1.5).toDouble() : 1.0;
    final requestId = ++_requestId;
    _publish(ThaiPlaybackState.loading, phrase.id, politeStyle, rate);
    await _stopPlayers();
    if (requestId != _requestId) return ThaiPlaybackResult.cancelled;

    final text = phrase.thaiFor(politeStyle);
    final entry = _catalog.match(phrase, politeStyle);
    if (entry != null) {
      try {
        if (requestId != _requestId) return ThaiPlaybackResult.cancelled;
        await _assetPlayer.play(
          entry.assetPath,
          playbackRate: rate,
          onStarted: () => _publishIfCurrent(
            requestId,
            ThaiPlaybackState.playing,
            phrase.id,
            politeStyle,
            rate,
          ),
        );
        if (requestId != _requestId) return ThaiPlaybackResult.cancelled;
        _publish(ThaiPlaybackState.idle, null, null, null);
        return ThaiPlaybackResult.audioAsset;
      } catch (_) {
        if (requestId != _requestId) return ThaiPlaybackResult.cancelled;
      }
    }

    if (requestId != _requestId) return ThaiPlaybackResult.cancelled;
    _speechActive = true;
    final SpeechResult speechResult;
    try {
      speechResult = await _speechService.speakThai(
        text,
        speed: rate,
        onStarted: () => _publishIfCurrent(
          requestId,
          ThaiPlaybackState.playing,
          phrase.id,
          politeStyle,
          rate,
        ),
      );
    } finally {
      _speechActive = false;
    }
    if (requestId != _requestId) return ThaiPlaybackResult.cancelled;
    if (speechResult == SpeechResult.cancelled) {
      _publish(ThaiPlaybackState.idle, null, null, null);
      return ThaiPlaybackResult.cancelled;
    }
    if (speechResult == SpeechResult.spoken) {
      _publish(ThaiPlaybackState.idle, null, null, null);
      return ThaiPlaybackResult.spoken;
    }
    _publish(ThaiPlaybackState.unavailable, phrase.id, politeStyle, null);
    return ThaiPlaybackResult.unavailable;
  }

  Future<void> stop() async {
    if (_state != ThaiPlaybackState.loading &&
        _state != ThaiPlaybackState.playing) {
      return;
    }
    ++_requestId;
    _publish(ThaiPlaybackState.idle, null, null, null);
    await _stopPlayers();
  }

  Future<void> _stopPlayers() async {
    await Future.wait<void>([_stopAssetPlayer(), _stopSpeech()]);
  }

  Future<void> _stopAssetPlayer() async {
    try {
      await _assetPlayer.stop().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Stopping an unavailable platform player is best-effort.
    }
  }

  Future<void> _stopSpeech() async {
    if (!_speechActive) return;
    _speechActive = false;
    try {
      await _speechService.stop().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Stopping an unavailable platform voice is best-effort.
    }
  }

  void _publishIfCurrent(
    int requestId,
    ThaiPlaybackState state,
    String phraseId,
    String politeStyle,
    double? speed,
  ) {
    if (requestId == _requestId) _publish(state, phraseId, politeStyle, speed);
  }

  void _publish(
    ThaiPlaybackState state,
    String? phraseId,
    String? style,
    double? speed,
  ) {
    if (_disposed) return;
    _state = state;
    _activePhraseId = phraseId;
    _activeStyle = style;
    _activeSpeed =
        state == ThaiPlaybackState.loading || state == ThaiPlaybackState.playing
        ? speed
        : null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_requestId;
    if (_speechActive) {
      _speechActive = false;
      unawaited(_speechService.stop());
    }
    unawaited(_assetPlayer.dispose());
    super.dispose();
  }
}

class AudioPlayersThaiAssetPlayer
    implements
        ThaiAudioAssetPlayer,
        ThaiAudioVolumeControl,
        ThaiAudioPreloader {
  AudioPlayersThaiAssetPlayer({AudioPlayer? player})
    : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  _PendingAssetPlayback? _pending;
  bool _releaseModeConfigured = false;
  bool _isPlaying = false;
  double? _appliedPlaybackRate;
  String? _preparedAssetPath;
  int _preloadGeneration = 0;

  Source _sourceFor(String assetPath) {
    final uri = Uri.tryParse(assetPath);
    return switch (uri?.scheme) {
      'file' => DeviceFileSource(uri!.toFilePath()),
      'https' => UrlSource(assetPath),
      _ => AssetSource(assetPath),
    };
  }

  Future<void> _ensureReleaseMode() async {
    if (_releaseModeConfigured) return;
    await _player.setReleaseMode(ReleaseMode.stop);
    _releaseModeConfigured = true;
  }

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> preload(String assetPath) async {
    if (_pending != null || _isPlaying || _preparedAssetPath == assetPath) {
      return;
    }
    final gen = ++_preloadGeneration;
    try {
      await _ensureReleaseMode();
      if (gen != _preloadGeneration || _pending != null || _isPlaying) return;
      await _player.setSource(_sourceFor(assetPath));
      if (gen == _preloadGeneration && _pending == null && !_isPlaying) {
        _preparedAssetPath = assetPath;
        _appliedPlaybackRate = null;
      }
    } catch (_) {
      // Best-effort preload only.
    }
  }

  @override
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  }) async {
    ++_preloadGeneration;
    if (_pending != null || _isPlaying) {
      await stop();
    }
    final pending = _PendingAssetPlayback();
    _pending = pending;
    _isPlaying = true;
    final stateSubscription = _player.onPlayerStateChanged.listen(
      (state) {
        if (state == PlayerState.playing) {
          if (!pending.started.isCompleted) pending.started.complete();
          onStarted();
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        pending.fail(error, stackTrace);
      },
    );
    final completeSubscription = _player.onPlayerComplete.listen(
      (_) {
        if (!pending.completed.isCompleted) pending.completed.complete();
      },
      onError: (Object error, StackTrace stackTrace) {
        pending.fail(error, stackTrace);
      },
    );

    try {
      await _ensureReleaseMode();
      if (pending.cancelled) throw const _AssetPlaybackCancelled();
      if (_preparedAssetPath != assetPath) {
        await _player.setSource(_sourceFor(assetPath));
        _preparedAssetPath = assetPath;
        _appliedPlaybackRate = null;
      }
      if (pending.cancelled) throw const _AssetPlaybackCancelled();
      // Apply playback rate AFTER setSource so HTMLAudioElement.load() /
      // MediaPlayer.reset() cannot wipe a 0.75x slow rate back to 1.0x.
      if (_appliedPlaybackRate != playbackRate) {
        await _player.setPlaybackRate(playbackRate);
        _appliedPlaybackRate = playbackRate;
      }
      if (pending.cancelled) throw const _AssetPlaybackCancelled();
      await _player.resume();
      await pending.started.future.timeout(const Duration(seconds: 5));
      pending.throwIfFailed();
      if (pending.cancelled) throw const _AssetPlaybackCancelled();
      await pending.completed.future.timeout(const Duration(seconds: 20));
      pending.throwIfFailed();
      if (pending.cancelled) throw const _AssetPlaybackCancelled();
    } catch (_) {
      _preparedAssetPath = null;
      _appliedPlaybackRate = null;
      if (!pending.cancelled) await _stopPlatformPlayer();
      rethrow;
    } finally {
      _isPlaying = false;
      await stateSubscription.cancel();
      await completeSubscription.cancel();
      if (identical(_pending, pending)) _pending = null;
    }
  }

  @override
  Future<void> stop() async {
    final pending = _pending;
    final hadActive = pending != null || _isPlaying;
    if (pending != null && !pending.cancelled) {
      pending.cancelled = true;
      if (!pending.started.isCompleted) pending.started.complete();
      if (!pending.completed.isCompleted) pending.completed.complete();
    }
    _isPlaying = false;
    if (hadActive) {
      await _stopPlatformPlayer();
    }
  }

  Future<void> _stopPlatformPlayer() async {
    try {
      await _player.stop();
    } catch (_) {
      // Best-effort when a browser or device has no usable audio output.
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}

class _PendingAssetPlayback {
  final started = Completer<void>();
  final completed = Completer<void>();
  Object? error;
  StackTrace? stackTrace;
  bool cancelled = false;

  void fail(Object error, StackTrace stackTrace) {
    this.error = error;
    this.stackTrace = stackTrace;
    if (!started.isCompleted) started.complete();
    if (!completed.isCompleted) completed.complete();
  }

  void throwIfFailed() {
    final playbackError = error;
    if (playbackError != null) {
      Error.throwWithStackTrace(
        playbackError,
        stackTrace ?? StackTrace.current,
      );
    }
  }
}

class _AssetPlaybackCancelled implements Exception {
  const _AssetPlaybackCancelled();
}
