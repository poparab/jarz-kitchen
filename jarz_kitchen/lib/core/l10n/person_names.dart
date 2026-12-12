// Person names from the people data (Settings can rename them), shared by every screen.
//
// The seed stores "Him" / "Her" as placeholders; those (and empty names) show as the default
// household names in the app language. Any other stored name is shown as typed.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart' show Person;
import '../providers.dart' show dbProvider;
import 'l10n.dart';

/// id -> stored name, live from the people table.
final personNamesProvider = StreamProvider<Map<String, String>>((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.people)..where((t) => t.deleted.equals(false))).watch().map(
        (rows) => {for (final p in rows) p.id: p.name},
      );
});

/// Holds the current names for the widget tree; [personLabelById] reads it.
class PersonNames extends InheritedWidget {
  const PersonNames({super.key, required this.names, required super.child});
  final Map<String, String> names;

  static Map<String, String> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PersonNames>()?.names ?? const {};

  @override
  bool updateShouldNotify(PersonNames old) => old.names.length != names.length || names.entries.any((e) => old.names[e.key] != e.value);
}

/// Put once near the app root (inside the ProviderScope).
class PersonNamesScope extends ConsumerWidget {
  const PersonNamesScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PersonNames(names: ref.watch(personNamesProvider).value ?? const {}, child: child);
}

/// Name to show for a stored person name: the placeholders become the household defaults.
String resolvePersonName(BuildContext context, String id, String? stored) {
  final s = (stored ?? '').trim();
  final placeholder = s.isEmpty || s == 'Him' || s == 'Her';
  if (placeholder) {
    if (id == 'him') return context.tr('Abdelrahman', 'عبد الرحمن');
    if (id == 'her') return context.tr('Reem', 'ريم');
  }
  if (s.isEmpty) return id;
  if (s == 'Abdelrahman' && id == 'him') return context.tr('Abdelrahman', 'عبد الرحمن');
  if (s == 'Reem' && id == 'her') return context.tr('Reem', 'ريم');
  return s;
}

/// Name for a person id ('him' | 'her'), following renames made in Settings.
String personLabelById(BuildContext context, String id) => resolvePersonName(context, id, PersonNames.of(context)[id]);

/// Name for a [Person] row.
String personLabel(BuildContext context, Person person) => resolvePersonName(context, person.id, person.name);
