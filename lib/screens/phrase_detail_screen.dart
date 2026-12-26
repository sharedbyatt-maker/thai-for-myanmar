import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/content_frame.dart';

import '../data/phrase_repository.dart';
import '../learning/learning_progress.dart';
import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import '../widgets/thai_playback_button.dart';
import '../widgets/speaker_dialog.dart';
import 'phrase_issue_screen.dart';
import 'study_session_screen.dart';

class PhraseDetailScreen extends StatefulWidget {
  const PhraseDetailScreen({
    required this.phrase,
    required this.repository,
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final Phrase phrase;
  final PhraseRepository repository;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<PhraseDetailScreen> createState() => _PhraseDetailScreenState();
}

class _PhraseDetailScreenState extends State<PhraseDetailScreen> {
  Phrase get phrase => widget.phrase;
  PhraseRepository get repository => widget.repository;
  AppState get appState => widget.appState;
  ThaiPlaybackService get playbackService => widget.playbackService;

  @override
  void initState() {
    super.initState();
    unawaited(playbackService.preload(phrase, appState.politeStyle));
  }

  void _showToSpeaker(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => SpeakerDialog(
        phrase: phrase,
        appState: appState,
        playbackService: playbackService,
      ),
    ).whenComplete(playbackService.stop);
  }

  @override
  Widget build(BuildContext context) {
    final category = repository.categoryFor(phrase.categoryId);
    final isEmergency = phrase.tags.contains('emergency');
    final isSensitive =
        phrase.tags.contains('high-risk') ||
        const {
          'health',
          'hospital',
          'pharmacy',
          'documents',
        }.any(phrase.tags.contains);
    return Scaffold(
      appBar: AppBar(
        title: Text(category?.my ?? 'စကားစု'),
        actions: [
          AnimatedBuilder(
            animation: appState,
            builder: (context, _) => IconButton(
              tooltip: appState.isFavorite(phrase.id)
                  ? 'အကြိုက်ဆုံးမှ ဖယ်ရန်'
                  : 'အကြိုက်ဆုံးသိမ်းရန်',
              onPressed: () => appState.toggleFavorite(phrase.id),
              icon: Icon(
                appState.isFavorite(phrase.id)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
            ),
          ),
        ],
      ),
      body: ContentFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            if (isEmergency)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'အရေးပေါ်အကူအညီလိုပါက ဒေသခံအရေးပေါ်ဝန်ဆောင်မှုကို ချက်ချင်းဆက်သွယ်ပါ။ ဒီစကားစုကို ပြသပြီး အနီးအနားရှိသူထံ အကူအညီတောင်းနိုင်ပါတယ်။',
                  ),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 22, 14, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      phrase.myanmar,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    AnimatedBuilder(
                      animation: appState,
                      builder: (context, _) {
                        final style = appState.politeStyle;
                        final pronunciation = phrase.pronunciationFor(style);
                        return Column(
                          children: [
                            Text(
                              phrase.thaiFor(style),
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    height: 1.4,
                                  ),
                            ),
                            if (pronunciation.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                pronunciation,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final listen = ThaiPlaybackButton(
                          phrase: phrase,
                          appState: appState,
                          playbackService: playbackService,
                          label: 'အသံနားထောင်',
                        );
                        final slow = ThaiPlaybackButton(
                          phrase: phrase,
                          appState: appState,
                          playbackService: playbackService,
                          label: 'ဖြည်းဖြည်း',
                          speed: 0.75,
                          outlined: true,
                        );
                        final show = OutlinedButton.icon(
                          onPressed: () => _showToSpeaker(context),
                          icon: const Icon(Icons.open_in_full_rounded),
                          label: const Text('ထိုင်းလူမျိုးကို ပြရန်'),
                        );
                        if (constraints.maxWidth <
                            MediaQuery.textScalerOf(context).scale(250)) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              listen,
                              const SizedBox(height: 8),
                              slow,
                              const SizedBox(height: 8),
                              show,
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: listen),
                                const SizedBox(width: 8),
                                Expanded(child: slow),
                              ],
                            ),
                            const SizedBox(height: 8),
                            show,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ExpansionTile(
                title: const Text('သုံးနည်းနဲ့ မှတ်ချက်'),
                leading: const Icon(Icons.subtitles_outlined),
                childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(phrase.english),
                  if (phrase.note != null) ...[
                    const SizedBox(height: 12),
                    Text(phrase.note!),
                  ],
                  const SizedBox(height: 12),
                  const Text('အသံထွက်စာက အနီးစပ်ဆုံး လမ်းညွှန်သာဖြစ်ပါတယ်။'),
                ],
              ),
            ),
            if (isSensitive) ...[
              const SizedBox(height: 12),
              Text(
                'ကျန်းမာရေး၊ ဥပဒေ၊ အလုပ်စာချုပ်ဆိုင်ရာ အရေးကြီးကိစ္စတွေမှာ ဒီစကားစုကို ဆက်သွယ်ရေးအကူအညီအဖြစ်သာ သုံးပါ။ ကျွမ်းကျင်သူ သို့မဟုတ် စကားပြန်နဲ့ အချက်အလက်ကို အတည်ပြုပါ။',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => StudySessionScreen(
                    repository: repository,
                    appState: appState,
                    playbackService: playbackService,
                    phrases: [phrase],
                    mode: LearningMode.flashcard,
                    title: 'ဒီစကားစုကို လေ့ကျင့်ရန်',
                  ),
                ),
              ),
              icon: const Icon(Icons.school_outlined),
              label: const Text('ဒီစကားစုကို လေ့ကျင့်မယ်'),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PhraseIssueScreen(phrase: phrase, appState: appState),
                ),
              ),
              icon: const Icon(Icons.report_outlined),
              label: const Text('ဒီစကားစုမှာ အမှားထောက်ပြရန်'),
            ),
          ],
        ),
      ),
    );
  }
}
