import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Big number with a label, optional unit and a delta line (e.g. "-0.8 kg").
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.unit, this.delta, this.deltaGood});

  final String label;
  final String value;
  final String? unit;
  final String? delta;

  /// Colours the delta: true green, false red, null neutral.
  final bool? deltaGood;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final deltaColor = deltaGood == null ? cs.onSurfaceVariant : (deltaGood! ? AppColors.herb : AppColors.chili);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: AppSpace.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(child: Text(value, style: tt.headlineMedium, overflow: TextOverflow.ellipsis)),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(unit!, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ],
            ),
            if (delta != null) ...[
              const SizedBox(height: AppSpace.xs),
              Text(delta!, style: tt.labelLarge?.copyWith(color: deltaColor)),
            ],
          ],
        ),
      ),
    );
  }
}
