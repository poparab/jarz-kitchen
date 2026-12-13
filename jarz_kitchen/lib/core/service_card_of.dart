import 'db/database.dart';
import 'group_names_ar.dart';
import 'models/models.dart';


/// The service card of a dish. A dish that has none of its own (the library dishes, a swap made after prep) gets a pull
/// list derived from its ingredient groups: the protein with its seasoning, then each sauce / side group on its own
/// line (R4-U3). The cook steps and fire timings stay the dish's own.
/// [namesAr] (ingredient id -> Arabic name, `ingredientNamesAr(db)` / `ingredientNamesArProvider`) puts the derived pull
/// list in Arabic ingredient and group names (R5-B2).
ServiceCard serviceCardOf(Dish dish, {DateTime? cookDay, Map<String, String> namesAr = const {}}) {
  final own = ServiceCard.parse(dish.serviceJson);
  if (!own.isEmpty || dish.mealType != 'dinner') return cookDay?.weekday == DateTime.friday ? _freshOnFriday(own) : own;
  final lines = decodeList(dish.ingredientsJson, IngredientLine.fromJson);
  final groups = <String, List<IngredientLine>>{};
  for (final l in lines) {
    groups.putIfAbsent((l.group ?? '').trim(), () => []).add(l);
  }
  String q(IngredientLine l, bool ar) {
    final n = l.nameIn(ar, namesAr);
    final qty = l.qty == null ? '' : ' ${l.qty! % 1 == 0 ? l.qty!.toInt() : l.qty!.toStringAsFixed(1)} ${ar ? (unitAr[l.unit] ?? l.unit) : l.unit}';
    return '$n$qty';
  }

  final pull = <PullItem>[
    for (final e in groups.entries)
      if (e.value.isNotEmpty)
        PullItem(
          text: '${e.key.isEmpty ? 'Ingredients' : e.key}: ${e.value.map((l) => q(l, false)).join(', ')}',
          textAr: '${e.key.isEmpty ? 'المكونات' : (ingredientGroupAr[e.key] ?? 'المكونات')}: ${e.value.map((l) => q(l, true)).join('، ')}',
        ),
  ];
  return ServiceCard(pull: pull);
}


/// Friday's dinner is bought and cooked that day: its pull line never says "(thawed)" (R4-U6).
ServiceCard _freshOnFriday(ServiceCard c) {
  String en(String t) => t.replaceAll(RegExp(r',?\s*\((?:thawed)\)'), '');
  String? ar(String? t) => t?.replaceAll(RegExp(r'\s*\((?:متفلّجة|متفلّج|مفكوكة|متفلجة|متفلج)\)'), '');
  return ServiceCard(
    activeMin: c.activeMin,
    pull: [for (final p in c.pull) PullItem(componentId: p.componentId, text: en(p.text), textAr: ar(p.textAr))],
    fire: c.fire,
    finish: c.finish,
    herNote: c.herNote,
    herNoteAr: c.herNoteAr,
    mode: c.mode,
    appliance: c.appliance,
    waitMin: c.waitMin,
    nightBefore: c.nightBefore,
    himPlate: c.himPlate,
  );
}
