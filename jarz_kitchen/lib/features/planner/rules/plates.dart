import '../../../core/db/database.dart';
import '../../../core/models/models.dart';

/// What each person eats of a dish: her plate is one portion; his is two portions unless the
/// dish's service card says otherwise (breakfasts: one portion + boiled eggs + a second salad share).
class PlateNumbers {
  final double kcal;
  final double proteinG;
  const PlateNumbers(this.kcal, this.proteinG);
}

PlateNumbers herPlate(Dish d) => PlateNumbers(d.kcalPerPortion ?? 0, d.proteinPerPortion ?? 0);

PlateNumbers himPlate(Dish d) {
  final hp = ServiceCard.parse(d.serviceJson).himPlate;
  final portions = hp?.portions ?? 2;
  return PlateNumbers(
    (d.kcalPerPortion ?? 0) * portions + (hp?.extraKcal ?? 0),
    (d.proteinPerPortion ?? 0) * portions + (hp?.extraProteinG ?? 0),
  );
}
