// A dish's make-steps for a component (e.g. "air-fry the eggplant" for the baba ghanoug) are
// replaced by "Baba ghanoug: from the fridge" when a batch of that component is in stock. One pure
// place for Cook mode (service + full recipe) and Today's step list.
import '../../core/models/models.dart';

final _trailingQty = RegExp(r'\s*\([^)]*\)\s*$');

/// Name of [componentId] as the card's pull list writes it ("Baba ghanoug (640 g)" -> "Baba ghanoug").
({String en, String? ar}) pullNameOf(ServiceCard card, String componentId) {
  for (final p in card.pull) {
    if (p.componentId == componentId) {
      return (en: p.text.replaceAll(_trailingQty, ''), ar: p.textAr?.replaceAll(_trailingQty, ''));
    }
  }
  return (en: componentId, ar: null);
}

String _fridgeEn(String name) => '$name: from the fridge';
String _fridgeAr(String name) => '$name: من التلاجة';

/// The fire list with in-stock make-steps replaced by a one-line "from the fridge" step.
List<FireStep> fireWithStock(ServiceCard card, bool Function(String componentId) inStock) => [
      for (final f in card.fire)
        if (f.makesComponentId != null && inStock(f.makesComponentId!))
          _fireFromFridge(f, pullNameOf(card, f.makesComponentId!))
        else
          f,
    ];

FireStep _fireFromFridge(FireStep f, ({String en, String? ar}) n) => FireStep(
      atMin: f.atMin,
      text: _fridgeEn(n.en),
      textAr: _fridgeAr(n.ar ?? n.en),
    );

/// The dish's numbered recipe steps with in-stock make-steps replaced the same way.
List<CookStep> stepsWithStock(List<CookStep> steps, ServiceCard card, bool Function(String componentId) inStock) => [
      for (final s in steps)
        if (s.makesComponentId != null && inStock(s.makesComponentId!))
          CookStep(
            text: _fridgeEn(pullNameOf(card, s.makesComponentId!).en),
            textAr: _fridgeAr(pullNameOf(card, s.makesComponentId!).ar ?? pullNameOf(card, s.makesComponentId!).en),
          )
        else
          s,
    ];
