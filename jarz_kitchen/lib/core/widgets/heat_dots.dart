import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Spice level 0-3 as three chili-coloured dots.
class HeatDots extends StatelessWidget {
  const HeatDots(this.level, {super.key, this.size = 10});

  final int level;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = level.clamp(0, 3);
    final off = Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      label: context.tr('Heat $l of 3', 'الحرارة $l من 3'),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsetsDirectional.only(end: i < 2 ? 3 : 0),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: i < l ? AppColors.chili : off, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}
