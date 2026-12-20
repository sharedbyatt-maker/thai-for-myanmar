import 'package:flutter/material.dart';

class MatchingCard extends StatelessWidget {
  const MatchingCard({
    required this.done,
    required this.selected,
    required this.label,
    required this.reading,
    required this.onTap,
    super.key,
  });

  final bool done;
  final bool selected;
  final String label;
  final String? reading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        color: done
            ? Theme.of(context).colorScheme.primaryContainer
            : selected
            ? Theme.of(context).colorScheme.secondaryContainer
            : null,
        child: InkWell(
          onTap: done ? null : onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Text(label),
                if (reading != null) ...[
                  const SizedBox(height: 8),
                  Text(reading!, style: Theme.of(context).textTheme.bodySmall),
                ],
                if (done) const Icon(Icons.check_circle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
