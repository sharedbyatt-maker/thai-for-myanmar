import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thai_for_myanmar/models/phrase.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';

void main() {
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

  group('ThaiPlaybackService', () {
    test(
      'slow audio is request scoped and normal playback restores its rate',
      () async {
        final player = FakeThaiAudioAssetPlayer();
        final service = _service(
          player,
          FakeSpeechEngine(),
          _catalog(phrase, femaleAsset: 'audio/thai/greet_hello_female.mp3'),
        );
        addTearDown(service.dispose);
        expect(
          await service.playThai(phrase, 'female', speed: .8),
          ThaiPlaybackResult.audioAsset,
        );
        expect(
          await service.playThai(phrase, 'female'),
          ThaiPlaybackResult.audioAsset,
        );
        expect(player.rates, [.8, 1]);
      },
    );
    test(
      'plays exact male and female assets before asking system TTS',
      () async {
        final player = FakeThaiAudioAssetPlayer();
        final speechEngine = FakeSpeechEngine();
        final service = _service(
          player,
          speechEngine,
          _catalog(
            phrase,
            maleAsset: 'audio/thai/greet_hello_male.mp3',
            femaleAsset: 'audio/thai/greet_hello_female.mp3',
          ),
        );

        expect(
          await service.playThai(phrase, 'male'),
          ThaiPlaybackResult.audioAsset,
        );
        expect(
          await service.playThai(phrase, 'female'),
          ThaiPlaybackResult.audioAsset,
        );
        expect(player.paths, [
          'audio/thai/greet_hello_male.mp3',
          'audio/thai/greet_hello_female.mp3',
        ]);
        expect(speechEngine.spokenTexts, isEmpty);
      },
    );

    test(
      'missing mapping falls back to the selected Thai system voice',
      () async {
        final player = FakeThaiAudioAssetPlayer();
        final speechEngine = FakeSpeechEngine();
        final service = _service(
          player,
          speechEngine,
          ThaiAudioCatalog.empty(),
        );

        expect(
          await service.playThai(phrase, 'female'),
          ThaiPlaybackResult.spoken,
        );
        expect(player.paths, isEmpty);
        expect(speechEngine.spokenTexts, ['สวัสดีค่ะ']);
      },
    );

    test(
      'stale text is skipped rather than playing a mismatched asset',
      () async {
        final player = FakeThaiAudioAssetPlayer();
        final speechEngine = FakeSpeechEngine();
        final catalog = ThaiAudioCatalog.fromJson({
          'schemaVersion': 1,
          'entries': [
            {
              'phraseId': phrase.id,
              'form': 'male',
              'thai': 'สวัสดีครับครับ',
              'asset': 'audio/thai/greet_hello_stale.mp3',
            },
          ],
        });
        final service = _service(player, speechEngine, catalog);

        expect(
          await service.playThai(phrase, 'male'),
          ThaiPlaybackResult.spoken,
        );
        expect(player.paths, isEmpty);
        expect(speechEngine.spokenTexts, ['สวัสดีครับ']);
      },
    );

    test('playback errors use the safe Thai TTS fallback', () async {
      final player = FakeThaiAudioAssetPlayer(fail: true);
      final speechEngine = FakeSpeechEngine();
      final service = _service(
        player,
        speechEngine,
        _catalog(phrase, maleAsset: 'audio/thai/greet_hello_male.mp3'),
      );

      expect(await service.playThai(phrase, 'male'), ThaiPlaybackResult.spoken);
      expect(player.paths, ['audio/thai/greet_hello_male.mp3']);
      expect(speechEngine.spokenTexts, ['สวัสดีครับ']);
    });

    test('never uses an unrelated system voice when no audio exists', () async {
      final player = FakeThaiAudioAssetPlayer();
      final speechEngine = FakeSpeechEngine(
        voices: const [
          {'name': 'English voice', 'locale': 'en-US'},
          {'name': 'Spanish voice', 'locale': 'es-ES'},
        ],
      );
      final service = _service(player, speechEngine, ThaiAudioCatalog.empty());

      expect(
        await service.playThai(phrase, 'female'),
        ThaiPlaybackResult.unavailable,
      );
      expect(speechEngine.spokenTexts, isEmpty);
      expect(service.state, ThaiPlaybackState.unavailable);
    });

    test('a new request stops and replaces an active form', () async {
      final player = FakeThaiAudioAssetPlayer(waitForStop: true);
      final speechEngine = FakeSpeechEngine();
      final service = _service(
        player,
        speechEngine,
        _catalog(
          phrase,
          maleAsset: 'audio/thai/greet_hello_male.mp3',
          femaleAsset: 'audio/thai/greet_hello_female.mp3',
        ),
      );

      final first = service.playThai(phrase, 'male');
      await player.waitForPlayCount(1);
      expect(service.state, ThaiPlaybackState.playing);
      expect(service.isActiveFor(phrase.id, 'male'), isTrue);

      final second = service.playThai(phrase, 'female');
      expect(await first, ThaiPlaybackResult.cancelled);
      await player.waitForPlayCount(2);
      player.finishAll();

      expect(await second, ThaiPlaybackResult.audioAsset);
      expect(player.paths, [
        'audio/thai/greet_hello_male.mp3',
        'audio/thai/greet_hello_female.mp3',
      ]);
      expect(service.state, ThaiPlaybackState.idle);
    });

    test('stop cancels an in-progress playback request', () async {
      final player = FakeThaiAudioAssetPlayer(waitForStop: true);
      final service = _service(
        player,
        FakeSpeechEngine(),
        _catalog(phrase, maleAsset: 'audio/thai/greet_hello_male.mp3'),
      );

      final result = service.playThai(phrase, 'male');
      await player.waitForPlayCount(1);
      await service.stop();

      expect(await result, ThaiPlaybackResult.cancelled);
      expect(service.state, ThaiPlaybackState.idle);
    });

    test('switching phrases cancels the previous system TTS request', () async {
      const nextPhrase = Phrase(
        id: 'greet_thanks',
        categoryId: 'greetings',
        thai: 'ขอบคุณครับ / ขอบคุณค่ะ',
        thaiMale: 'ขอบคุณครับ',
        thaiFemale: 'ขอบคุณค่ะ',
        myanmar: 'ကျေးဇူးတင်ပါတယ်။',
        pronunciation: 'ခေါပ်ခွန်',
        english: 'Thank you.',
        keywords: [],
        tags: [],
      );
      final speechEngine = FakeSpeechEngine(holdFirstSpeech: true);
      final service = _service(
        FakeThaiAudioAssetPlayer(),
        speechEngine,
        ThaiAudioCatalog.empty(),
      );

      final first = service.playThai(phrase, 'female');
      while (speechEngine.spokenTexts.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      final second = service.playThai(nextPhrase, 'male');

      expect(await first, ThaiPlaybackResult.cancelled);
      expect(await second, ThaiPlaybackResult.spoken);
      expect(speechEngine.spokenTexts, ['สวัสดีค่ะ', 'ขอบคุณครับ']);
      expect(speechEngine.stopCalls, 1);
      expect(service.state, ThaiPlaybackState.idle);
    });

    test('stop while idle does not call platform audio players', () async {
      final player = FakeThaiAudioAssetPlayer();
      final speechEngine = FakeSpeechEngine();
      final service = _service(player, speechEngine, ThaiAudioCatalog.empty());

      await service.stop();

      expect(player.stopCalls, 0);
      expect(speechEngine.stopCalls, 0);
    });
  });

  group('AudioPlayersThaiAssetPlayer', () {
    test(
      'sets playback rate after setSource when slow is pressed first',
      () async {
        final fake = _RecordingAudioPlayer();
        final assetPlayer = AudioPlayersThaiAssetPlayer(player: fake);
        addTearDown(assetPlayer.dispose);

        await assetPlayer.play(
          'audio/thai/first.mp3',
          playbackRate: 0.75,
          onStarted: () {},
        );

        expect(fake.calls, [
          'setReleaseMode:stop',
          'setSource:audio/thai/first.mp3',
          'setPlaybackRate:0.75',
          'resume',
        ]);
      },
    );

    test(
      're-applies slow rate after preload loads a new asset even at same rate',
      () async {
        final fake = _RecordingAudioPlayer();
        final assetPlayer = AudioPlayersThaiAssetPlayer(player: fake);
        addTearDown(assetPlayer.dispose);

        await assetPlayer.play(
          'audio/thai/first.mp3',
          playbackRate: 0.75,
          onStarted: () {},
        );
        fake.calls.clear();

        await assetPlayer.preload('audio/thai/second.mp3');
        await assetPlayer.play(
          'audio/thai/second.mp3',
          playbackRate: 0.75,
          onStarted: () {},
        );

        expect(fake.calls, [
          'setSource:audio/thai/second.mp3',
          'setPlaybackRate:0.75',
          'resume',
        ]);
      },
    );

    test(
      'normal after slow on same asset skips setSource and resets rate',
      () async {
        final fake = _RecordingAudioPlayer();
        final assetPlayer = AudioPlayersThaiAssetPlayer(player: fake);
        addTearDown(assetPlayer.dispose);

        await assetPlayer.play(
          'audio/thai/first.mp3',
          playbackRate: 0.75,
          onStarted: () {},
        );
        fake.calls.clear();

        await assetPlayer.play(
          'audio/thai/first.mp3',
          playbackRate: 1.0,
          onStarted: () {},
        );

        expect(fake.calls, ['setPlaybackRate:1.0', 'resume']);
      },
    );
  });
}

class _RecordingAudioPlayer extends Fake implements AudioPlayer {
  final _stateController = StreamController<PlayerState>.broadcast();
  final _completeController = StreamController<void>.broadcast();
  final List<String> calls = [];

  @override
  Stream<PlayerState> get onPlayerStateChanged => _stateController.stream;

  @override
  Stream<void> get onPlayerComplete => _completeController.stream;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {
    calls.add('setReleaseMode:${releaseMode.name}');
  }

  @override
  Future<void> setSource(Source source) async {
    final label = source is AssetSource ? source.path : source.toString();
    calls.add('setSource:$label');
  }

  @override
  Future<void> setPlaybackRate(double playbackRate) async {
    calls.add('setPlaybackRate:$playbackRate');
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    _stateController.add(PlayerState.playing);
    scheduleMicrotask(() => _completeController.add(null));
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> dispose() async {
    await _stateController.close();
    await _completeController.close();
  }
}

ThaiAudioCatalog _catalog(
  Phrase phrase, {
  String? maleAsset,
  String? femaleAsset,
}) {
  final entries = <Map<String, String>>[];
  if (maleAsset != null) {
    entries.add({
      'phraseId': phrase.id,
      'form': 'male',
      'thai': phrase.thaiMale ?? phrase.thai,
      'asset': maleAsset,
    });
  }
  if (femaleAsset != null) {
    entries.add({
      'phraseId': phrase.id,
      'form': 'female',
      'thai': phrase.thaiFemale ?? phrase.thai,
      'asset': femaleAsset,
    });
  }
  return ThaiAudioCatalog.fromJson({'schemaVersion': 1, 'entries': entries});
}

ThaiPlaybackService _service(
  FakeThaiAudioAssetPlayer player,
  FakeSpeechEngine engine,
  ThaiAudioCatalog catalog,
) {
  return ThaiPlaybackService(
    speechService: SpeechService(
      engine: engine,
      voiceLookupWindow: Duration.zero,
      speechTimeout: const Duration(seconds: 1),
    ),
    catalog: catalog,
    assetPlayer: player,
  );
}

class FakeThaiAudioAssetPlayer implements ThaiAudioAssetPlayer {
  FakeThaiAudioAssetPlayer({this.fail = false, this.waitForStop = false});

  final bool fail;
  final bool waitForStop;
  final List<String> paths = [];
  final List<double> rates = [];
  final List<Completer<void>> _playSignals = [];
  final List<Completer<void>> _pending = [];
  int stopCalls = 0;

  @override
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  }) async {
    paths.add(assetPath);
    rates.add(playbackRate);
    final signal = Completer<void>();
    _playSignals.add(signal);
    signal.complete();
    onStarted();
    if (fail) throw StateError('simulated damaged asset');
    if (waitForStop) {
      final playback = Completer<void>();
      _pending.add(playback);
      await playback.future;
    }
  }

  Future<void> waitForPlayCount(int count) async {
    while (_playSignals.length < count) {
      await Future<void>.delayed(Duration.zero);
    }
    await _playSignals[count - 1].future;
  }

  void finishAll() {
    for (final playback in _pending) {
      if (!playback.isCompleted) playback.complete();
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    finishAll();
  }

  @override
  Future<void> dispose() async {}
}

class FakeSpeechEngine implements SpeechEngine {
  FakeSpeechEngine({
    this.voices = const [
      {'name': 'Thai voice', 'locale': 'th-TH'},
    ],
    this.holdFirstSpeech = false,
  });

  final dynamic voices;
  final bool holdFirstSpeech;
  final List<String> spokenTexts = [];
  final _firstSpeechRelease = Completer<void>();
  int stopCalls = 0;
  void Function()? _startHandler;
  void Function()? _completionHandler;

  @override
  Future<dynamic> getVoices() async => voices;

  @override
  Future<dynamic> setLanguage(String language) async => 1;

  @override
  Future<dynamic> setVoice(Map<String, String> voice) async => 1;

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;

  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;

  @override
  Future<dynamic> speak(String text) async {
    spokenTexts.add(text);
    _startHandler?.call();
    if (holdFirstSpeech && spokenTexts.length == 1) {
      await _firstSpeechRelease.future;
    }
    _completionHandler?.call();
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    stopCalls++;
    if (holdFirstSpeech &&
        spokenTexts.isNotEmpty &&
        !_firstSpeechRelease.isCompleted) {
      _firstSpeechRelease.complete();
    }
    return 1;
  }

  @override
  void setStartHandler(void Function() handler) => _startHandler = handler;

  @override
  void setCompletionHandler(void Function() handler) =>
      _completionHandler = handler;

  @override
  void setErrorHandler(void Function(dynamic error) handler) {}
}
