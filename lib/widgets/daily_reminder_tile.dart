import 'package:flutter/material.dart';

import '../services/app_state.dart';
import '../services/daily_reminder_service.dart';

class DailyReminderTile extends StatefulWidget {
  const DailyReminderTile({required this.appState, super.key});

  final AppState appState;

  @override
  State<DailyReminderTile> createState() => _DailyReminderTileState();
}

class _DailyReminderTileState extends State<DailyReminderTile> {
  bool _enabled = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await DailyReminderService.isEnabled();
    if (!mounted) return;
    setState(() => _enabled = enabled);
  }

  Future<void> _toggle(bool value) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _enabled = value;
    });
    await DailyReminderService.setEnabled(
      value,
      streakDays: widget.appState.learning.streak(DateTime.now()),
    );
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: const Text('နေ့စဉ် လေ့ကျင့်ရန် သတိပေးချက်'),
          subtitle: const Text(
            'နေ့တိုင်း ည ၈:၀၀ နာရီမှာ ထိုင်းစကားလေ့ကျင့်ဖို့ သတိပေးမယ်',
          ),
          value: _enabled,
          onChanged: _busy ? null : _toggle,
        ),
      ),
    );
  }
}
