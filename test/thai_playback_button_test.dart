import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thai_for_myanmar/models/phrase.dart';
import 'package:thai_for_myanmar/services/app_state.dart';
import 'package:thai_for_myanmar/services/speech_service.dart';
import 'package:thai_for_myanmar/services/thai_audio_catalog.dart';
import 'package:thai_for_myanmar/services/thai_playback_service.dart';
import 'package:thai_for_myanmar/widgets/thai_playback_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'muted playback explains settings and cannot add recent history',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final state = AppState();
      await state.load();
      await state.setAudioVolume(0);
      final player = WaitingThaiAssetPlayer()..releaseInitialStop();
      final playback = ThaiPlaybackService(
        speechService: SpeechService(
          engine: NoThaiSpeechEngine(),
          voiceLookupWindow: Duration.zero,
        ),
        catalog: _catalog(),
        assetPlayer: player,
      );
      addTearDown(playback.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ThaiPlaybackButton(
              phrase: _phrase,
              appState: state,
              playbackService: playback,
              label: 'အသံထွက်',
            ),
          ),
        ),
      );
      await tester.tap(find.text('အသံထွက်'));
      await tester.pumpAndSettle();
      expect(find.textContaining('အတိုးအကျယ်ကို မြှင့်'), findsOneWidget);
      expect(playback.state, ThaiPlaybackState.idle);
      expect(state.recent, isEmpty);
    },
  );

  testWidgets(
    'a reused audio button cancels the old phrase without recording the new one',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final state = AppState();
      await state.load();
      final player = WaitingThaiAssetPlayer()..releaseInitialStop();
      final playback = ThaiPlaybackService(
        speechService: SpeechService(
          engine: NoThaiSpeechEngine(),
          voiceLookupWindow: Duration.zero,
        ),
        catalog: _catalog(),
        assetPlayer: player,
      );
      addTearDown(playback.dispose);
      Widget page(Phrase phrase) => MaterialApp(
        home: Scaffold(
          body: ThaiPlaybackButton(
            phrase: phrase,
            appState: state,
            playbackService: playback,
            label: 'အသံထွက်',
          ),
        ),
      );
      await tester.pumpWidget(page(_phrase));
      await tester.tap(find.text('အသံထွက်'));
      await tester.pump();
      await tester.pump();
      expect(playback.state, ThaiPlaybackState.playing);
      const next = Phrase(
        id: 'next',
        categoryId: 'greetings',
        thai: 'ขอบคุณ',
        myanmar: 'ကျေးဇူးတင်ပါတယ်။',
        pronunciation: '',
        english: '',
        keywords: [],
        tags: [],
      );
      await tester.pumpWidget(page(next));
      await tester.pumpAndSettle();
      expect(playback.state, ThaiPlaybackState.idle);
      expect(state.recent, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final compact in [false, true]) {
    testWidgets(
      'button compact=$compact shows loading and playing states and can stop',
      (tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final appState = AppState();
        await appState.load();
        final player = WaitingThaiAssetPlayer();
        final playbackService = ThaiPlaybackService(
          speechService: SpeechService(
            engine: NoopSpeechEngine(),
            voiceLookupWindow: Duration.zero,
          ),
          catalog: _catalog(),
          assetPlayer: player,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ThaiPlaybackButton(
                  phrase: _phrase,
                  appState: appState,
                  playbackService: playbackService,
                  label: 'အသံထွက်',
                  compact: compact,
                ),
              ),
            ),
          ),
        );

        await tester.tap(
          compact ? find.byTooltip('အသံထွက်') : find.text('အသံထွက်'),
        );
        await tester.pump();
        expect(
          compact ? find.byTooltip('ဖွင့်နေသည်') : find.text('ဖွင့်နေသည်'),
          findsOneWidget,
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        player.releaseInitialStop();
        await tester.pump();
        await tester.pump();
        expect(
          compact ? find.byTooltip('အသံရပ်ရန်') : find.text('အသံရပ်ရန်'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.stop_rounded), findsOneWidget);

        await tester.tap(
          compact ? find.byTooltip('အသံရပ်ရန်') : find.text('အသံရပ်ရန်'),
        );
        await tester.pumpAndSettle();
        expect(
          compact ? find.byTooltip('အသံထွက်') : find.text('အသံထွက်'),
          findsOneWidget,
        );
        expect(playbackService.state, ThaiPlaybackState.idle);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('unavailable TTS explains the device limit and can retry', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final appState = AppState();
    await appState.load();
    final speechEngine = NoThaiSpeechEngine();
    final assetPlayer = WaitingThaiAssetPlayer()..releaseInitialStop();
    final playbackService = ThaiPlaybackService(
      speechService: SpeechService(
        engine: speechEngine,
        voiceLookupWindow: Duration.zero,
      ),
      catalog: ThaiAudioCatalog.empty(),
      assetPlayer: assetPlayer,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ThaiPlaybackButton(
              phrase: _phrase,
              appState: appState,
              playbackService: playbackService,
              label: 'အသံထွက်',
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('အသံထွက်'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'ဒီစက် သို့မဟုတ် ဘရောက်ဇာမှာ ထိုင်းအသံ မရရှိပါ။ နောက်မှ ထပ်စမ်းနိုင်ပါတယ်။',
      ),
      findsOneWidget,
    );
    expect(find.text('ထပ်စမ်းရန်'), findsOneWidget);

    await tester.tap(find.text('ထပ်စမ်းရန်'));
    await tester.pumpAndSettle();
    expect(speechEngine.voiceLookups, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });
}

const _phrase = Phrase(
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

ThaiAudioCatalog _catalog() => ThaiAudioCatalog.fromJson({
  'schemaVersion': 1,
  'entries': [
    {
      'phraseId': _phrase.id,
      'form': 'female',
      'thai': _phrase.thaiFemale,
      'asset': 'audio/thai/greet_hello_female.mp3',
    },
  ],
});

class WaitingThaiAssetPlayer implements ThaiAudioAssetPlayer {
  final _initialStop = Completer<void>();
  Completer<void>? _playback;

  void releaseInitialStop() => _initialStop.complete();

  @override
  Future<void> play(
    String assetPath, {
    required double playbackRate,
    required void Function() onStarted,
  }) async {
    _playback = Completer<void>();
    onStarted();
    await _playback!.future;
  }

  @override
  Future<void> stop() async {
    if (!_initialStop.isCompleted) {
      await _initialStop.future;
      return;
    }
    final playback = _playback;
    if (playback != null && !playback.isCompleted) playback.complete();
  }

  @override
  Future<void> dispose() async {}
}

class NoopSpeechEngine implements SpeechEngine {
  @override
  Future<dynamic> getVoices() async => const [
    {'name': 'Thai voice', 'locale': 'th-TH'},
  ];

  @override
  Future<dynamic> setLanguage(String language) async => 1;

  @override
  Future<dynamic> setVoice(Map<String, String> voice) async => 1;

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;

  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;

  @override
  Future<dynamic> speak(String text) async => 1;

  @override
  Future<dynamic> stop() async => 1;

  @override
  void setStartHandler(void Function() handler) {}

  @override
  void setCompletionHandler(void Function() handler) {}

  @override
  void setErrorHandler(void Function(dynamic error) handler) {}
}

class NoThaiSpeechEngine implements SpeechEngine {
  int voiceLookups = 0;

  @override
  Future<dynamic> getVoices() async {
    voiceLookups++;
    return const <Map<String, String>>[];
  }

  @override
  Future<dynamic> setLanguage(String language) async => 0;

  @override
  Future<dynamic> setVoice(Map<String, String> voice) async => 0;

  @override
  Future<dynamic> setSpeechRate(double rate) async => 1;

  @override
  Future<dynamic> awaitSpeakCompletion(bool awaitCompletion) async => 1;

  @override
  Future<dynamic> speak(String text) async => 0;

  @override
  Future<dynamic> stop() async => 1;

  @override
  void setStartHandler(void Function() handler) {}

  @override
  void setCompletionHandler(void Function() handler) {}

  @override
  void setErrorHandler(void Function(dynamic error) handler) {}
}
