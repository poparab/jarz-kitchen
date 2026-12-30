// The note under a rich dinner (Today's dinner card and the planner's day card).
import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';

class RichDinnerNote extends StatelessWidget {
  const RichDinnerNote({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lunch_dining_outlined, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.tr('Rich dinner: take 1½ portions and box the rest for lunch.', 'عشا دسم: خد بورشن ونص وعلّب الباقي للغدا.'),
              key: const Key('rich-dinner-note'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ]),
      );
}
