// Reads the data an at-thaw note needs (dish + components) and returns its text.
import '../../core/db/database.dart';
import 'at_thaw.dart';

/// All the at-thaw work of [dish] cooked on [cookDay] as one line ("Mix the Shish tawook marinade and add
/// it to the chicken as it thaws. At thaw: add 30 g lime juice ..."), or null when there is none (made
/// Friday, nothing frozen in, no acid held back, no own at-thaw step).
Future<String?> atThawNoteFor(AppDatabase db, Dish dish, DateTime cookDay, {bool arabic = false}) async =>
    atThawItemsNote(await atThawItemsForDish(db, dish, cookDay), arabic: arabic);
