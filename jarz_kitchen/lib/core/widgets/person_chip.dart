import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Colour + label for a person id ('him' | 'her'). Anything else shows as neutral.
class PersonChip extends StatelessWidget {
  const PersonChip(this.person, {super.key});

  final String person;

  static Color colorFor(String person) => switch (person) {
        'him' => AppColors.him,
        'her' => AppColors.her,
        _ => AppColors.charcoal,
      };

  static String labelFor(String person) => switch (person) {
        'him' => 'Abdelrahman',
        'her' => 'Reem',
        'either' => 'Either',
        _ => person,
      };

  /// Localized label for the current app language.
  static String localizedLabel(BuildContext context, String person) => switch (person) {
        'him' => context.tr('Abdelrahman', 'عبد الرحمن'),
        'her' => context.tr('Reem', 'ريم'),
        'either' => context.tr('Either', 'أي واحد'),
        _ => person,
      };

  @override
  Widget build(BuildContext context) {
    final c = colorFor(person);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(20)),
      child: Text(
        localizedLabel(context, person),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Colors.white),
      ),
    );
  }
}
