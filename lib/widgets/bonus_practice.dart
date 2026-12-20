import 'package:flutter/material.dart';

import '../learning/course_catalog.dart';

Future<void> showBonusPractice(
  BuildContext context,
  List<CourseLine> lines,
  String style,
) async {
  if (lines.length < 2) return;
  final options = [...lines]..shuffle();
  var index = 0;
  CourseLine? answer;
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text('အပိုလေ့ကျင့်ခန်း ${index + 1}/${lines.length}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('မြန်မာအဓိပ္ပာယ် ရွေးပါ။'),
              Text(lines[index].thai(style)),
              for (final option in options)
                TextButton(
                  onPressed: answer != null
                      ? null
                      : () => setDialogState(() => answer = option),
                  child: Text(option.myFor(style)),
                ),
              if (answer != null)
                Text(
                  answer == lines[index]
                      ? 'မှန်ပါတယ်။'
                      : 'အဖြေမှန် — ${lines[index].myFor(style)}',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ပိတ်မယ်'),
          ),
          if (answer != null && index + 1 < lines.length)
            FilledButton(
              onPressed: () => setDialogState(() {
                index++;
                answer = null;
              }),
              child: const Text('ဆက်မယ်'),
            ),
        ],
      ),
    ),
  );
}
