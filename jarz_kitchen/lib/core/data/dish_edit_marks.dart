// R7-B5 / R7-B10: what the dish editor leaves in a dish's `serviceJson` (a synced column, so both phones see it).
//
// * `userEdited: true` marks a dish the household saved in the editor. A seed refresh never overwrites such a dish; it only
//   adds Arabic text whose English counterpart is still the seed's own text.
// * The Arabic summary / split note / carb note stay only while their English text is unchanged (the R4-B3 rule).
import 'dart:convert';

const dishEditedKey = 'userEdited';

Map<String, dynamic> _map(String? json) {
  if (json == null || json.trim().isEmpty) return <String, dynamic>{};
  try {
    final d = jsonDecode(json);
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  } catch (_) {
    return <String, dynamic>{};
  }
}

/// True when the household saved this dish in the editor.
bool dishUserEdited(String? serviceJson) => _map(serviceJson)[dishEditedKey] == true;

String _t(String? s) => (s ?? '').trim();

/// The service JSON to store when the editor saves an existing dish: the marker is set, and an Arabic text whose English
/// text changed is dropped.
String serviceJsonAfterEdit(
  String? origServiceJson, {
  required String? origSummary,
  required String? newSummary,
  required String? origSplitNote,
  required String? newSplitNote,
  required String? origCarbSide,
  required String? newCarbSide,
}) {
  final m = _map(origServiceJson);
  if (_t(origSummary) != _t(newSummary)) m.remove('summaryAr');
  if (_t(origSplitNote) != _t(newSplitNote)) m.remove('splitNoteAr');
  if (_t(origCarbSide) != _t(newCarbSide)) m.remove('carbSideAr');
  m[dishEditedKey] = true;
  return jsonEncode(m);
}
