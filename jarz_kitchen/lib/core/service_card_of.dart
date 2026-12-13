import 'db/database.dart';
import 'models/models.dart';


/// The service card of a dish. A dish that has none of its own (the library dishes, a swap made after prep) gets a pull
/// list derived from its ingredient groups: the protein with its seasoning, then each sauce / side group on its own
/// line (R4-U3). The cook steps and fire timings stay the dish's own.
ServiceCard serviceCardOf(Dish dish, {DateTime? cookDay}) {
  final own = ServiceCard.parse(dish.serviceJson);
  if (!own.isEmpty || dish.mealType != 'dinner') return cookDay?.weekday == DateTime.friday ? _freshOnFriday(own) : own;
  final lines = decodeList(dish.ingredientsJson, IngredientLine.fromJson);
  final groups = <String, List<IngredientLine>>{};
  for (final l in lines) {
    groups.putIfAbsent((l.group ?? '').trim(), () => []).add(l);
  }
  String q(IngredientLine l, bool ar) {
    final n = ar ? (l.nameAr ?? l.name) : l.name;
    final qty = l.qty == null ? '' : ' ${l.qty! % 1 == 0 ? l.qty!.toInt() : l.qty!.toStringAsFixed(1)} ${ar ? (l.unit == 'g' ? 'جم' : l.unit == 'ml' ? 'مل' : l.unit) : l.unit}';
    return '$n$qty';
  }

  const groupAr = {'Protein': 'البروتين', 'Grill': 'الشوي', 'Salad': 'السلطة', 'Sauce': 'الصوص', 'Side': 'الطبق الجانبي', 'Extra heat': 'حرارة زيادة'};
  final pull = <PullItem>[
    for (final e in groups.entries)
      if (e.value.isNotEmpty)
        PullItem(
          text: '${e.key.isEmpty ? 'Ingredients' : e.key}: ${e.value.map((l) => q(l, false)).join(', ')}',
          textAr: '${e.key.isEmpty ? 'المكونات' : (groupAr[e.key] ?? e.key)}: ${e.value.map((l) => q(l, true)).join('، ')}',
        ),
  ];
  return ServiceCard(pull: pull);
}


/// Friday's dinner is bought and cooked that day: its pull line never says "(thawed)" (R4-U6).
ServiceCard _freshOnFriday(ServiceCard c) {
  String en(String t) => t.replaceAll(RegExp(r',?\s*\((?:thawed)\)'), '');
  String? ar(String? t) => t?.replaceAll(RegExp(r'\s*\((?:متفلّجة|مفكوكة|متفلجة)\)'), '');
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
