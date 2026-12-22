import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'data/phrase_repository.dart';
import 'services/ad_slot.dart';
import 'services/app_state.dart';
import 'services/daily_reminder_service.dart';
import 'services/speech_service.dart';
import 'services/remote_controls.dart';
import 'services/thai_audio_catalog.dart';
import 'services/thai_playback_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final appState = AppState();
  final repositoryFuture = PhraseRepository.load(rootBundle);
  final audioCatalogFuture = ThaiAudioCatalog.load(rootBundle);
  await Future.wait([repositoryFuture, audioCatalogFuture, appState.load()]);
  final repository = await repositoryFuture;
  final audioCatalog = await audioCatalogFuture;
  runApp(
    ThaiForMyanmarApp(
      repository: repository,
      appState: appState,
      playbackService: ThaiPlaybackService(
        speechService: SpeechService(),
        catalog: audioCatalog,
      ),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await RemoteControls.instance.load(rootBundle);
    await DailyReminderService.syncSchedule(
      streakDays: appState.learning.streak(DateTime.now()),
    );
    initializeAds();
  });
}
