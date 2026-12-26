import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/phrase.dart';
import '../services/app_state.dart';
import '../services/thai_playback_service.dart';
import 'thai_playback_button.dart';

/// Fullscreen card to show phrases clearly to a local speaker with auto font
/// sizing, A-/A+ controls, copy, pronunciation guide, and 0.75x playback.
class SpeakerDialog extends StatefulWidget {
  const SpeakerDialog({
    required this.phrase,
    required this.appState,
    required this.playbackService,
    super.key,
  });

  final Phrase phrase;
  final AppState appState;
  final ThaiPlaybackService playbackService;

  @override
  State<SpeakerDialog> createState() => _SpeakerDialogState();
}

class _SpeakerDialogState extends State<SpeakerDialog> {
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    final len = widget.phrase
        .thaiFor(widget.appState.politeStyle)
        .trim()
        .length;
    if (len <= 24) {
      _fontSize = 38.0;
    } else if (len <= 48) {
      _fontSize = 32.0;
    } else if (len <= 90) {
      _fontSize = 26.0;
    } else {
      _fontSize = 22.0;
    }
  }

  void _adjustFont(double delta) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _fontSize = (_fontSize + delta).clamp(18.0, 52.0);
    });
  }

  Future<void> _copyThai(BuildContext context, String thai) async {
    unawaited(HapticFeedback.lightImpact());
    await Clipboard.setData(ClipboardData(text: thai));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('ထိုင်းစာ Copy ကူးပြီးပါပြီ'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _playSlow(BuildContext context) async {
    if (widget.appState.audioVolume == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'ဆက်တင်မှာ ထိုင်းအသံ အတိုးအကျယ်ကို မြှင့်ပြီးမှ စမ်းပါ။',
            ),
          ),
        );
      return;
    }
    await widget.playbackService.setVolume(widget.appState.audioVolume);
    await widget.playbackService.playThai(
      widget.phrase,
      widget.appState.politeStyle,
      speed: 0.75,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final thai = widget.phrase.thaiFor(widget.appState.politeStyle);
    final pron = widget.phrase
        .pronunciationFor(widget.appState.politeStyle)
        .trim();

    return Dialog.fullscreen(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Builder(
            builder: (scaffoldCtx) => LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    OutlinedButton(
                                      key: const ValueKey('speaker-font-down'),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        minimumSize: const Size(44, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                      onPressed: () => _adjustFont(-4),
                                      child: const Text(
                                        'A-',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    OutlinedButton(
                                      key: const ValueKey('speaker-font-up'),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        minimumSize: const Size(44, 40),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                      onPressed: () => _adjustFont(4),
                                      child: const Text(
                                        'A+',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    IconButton.outlined(
                                      key: const ValueKey('speaker-copy'),
                                      tooltip: 'Copy',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => unawaited(
                                        _copyThai(scaffoldCtx, thai),
                                      ),
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: 'ပိတ်ရန်',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Icon(
                            Icons.translate_rounded,
                            size: 36,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 18),
                          SelectableText(
                            thai,
                            key: const ValueKey('speaker-thai-text'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontSize: _fontSize,
                              height: 1.45,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (pron.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SelectableText(
                              pron,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 16),
                          SelectableText(
                            widget.phrase.myanmar,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge,
                          ),
                          const Spacer(),
                          const SizedBox(height: 24),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              OutlinedButton.icon(
                                key: const ValueKey('speaker-slow-play'),
                                onPressed: () =>
                                    unawaited(_playSlow(scaffoldCtx)),
                                icon: const Icon(
                                  Icons.slow_motion_video_rounded,
                                  size: 18,
                                ),
                                label: const Text('0.75x ဖြည်းဖြည်း'),
                              ),
                              ThaiPlaybackButton(
                                phrase: widget.phrase,
                                appState: widget.appState,
                                playbackService: widget.playbackService,
                                label: 'ထိုင်းအသံ နားထောင်ရန်',
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
