// Pure logic: doneness card and voice commands.
import '../../core/db/database.dart';
import '../../core/models/models.dart';

class Doneness {
  final int herTempC;
  final String text;
  final bool wholeCut; // beef/lamb whole cut: his can come off earlier

  /// His pull temperature range for a whole cut (null when the dish does not state one).
  final int? hisMinC;
  final int? hisMaxC;
  const Doneness(this.herTempC, this.text, this.wholeCut, {this.hisMinC, this.hisMaxC});

  /// "56-58" / "54" or null.
  String? get hisRange {
    final lo = hisMinC, hi = hisMaxC;
    if (lo == null && hi == null) return null;
    if (lo == null || hi == null || lo == hi) return '${lo ?? hi}';
    return '$lo-$hi';
  }

  /// The card text in English or Arabic.
  String textFor({bool arabic = false}) {
    if (!arabic) return text;
    if (!wholeCut) return 'اطهِ لحد $herTempC °م من جوه، نفس الشيء للاتنين.';
    final his = hisRange;
    return his == null
        ? 'اسحب طبقها عند $herTempC °م وسيبه يرتاح 3 دقايق على الأقل؛ طبقه ممكن يطلع قبل كده.'
        : 'طبقه: $his °م. اسحب طبقها لاحقاً عند $herTempC °م وسيبه يرتاح 3 دقايق على الأقل.';
  }
}

final _mincedName = RegExp(r'\b(kofta|kafta|kefta|mince|minced|ground|burger|meatball|meatballs|koobideh|adana)\b');

// Notes that say the meat is braised / sliced thin / cooked through: no separate "his" pull.
final _cookedThrough = RegExp(r'braise|well (past|above|over)|far above|thin|strips|cooked through|no pink|boil|tender|pull-apart|reheat');

/// Whole beef/lamb cut (steak, tenderloin, chops), not mince, braise or thin strips. The seed states
/// it with `safety.wholeCut`; older rows are decided from the protein, her 63 degree target and the note.
bool isWholeRedMeatCut(Dish d) {
  final p = (d.proteinType ?? '').toLowerCase();
  final red = p.contains('beef') || p.contains('lamb') || p.contains('veal') || p.contains('red') || p.contains('mutton');
  if (!red) return false;
  final s = SafetyInfo.parse(d.safetyJson);
  if (s.wholeCut != null) return s.wholeCut!;
  if (_mincedName.hasMatch(d.name.toLowerCase())) return false;
  final her = s.herTargetTempC;
  if (her != null && her != 63) return false; // mince 71, pulled beef 74
  return !_cookedThrough.hasMatch((s.note ?? '').toLowerCase());
}

Doneness? donenessFor(Dish d) {
  final s = SafetyInfo.parse(d.safetyJson);
  final t = s.herTargetTempC;
  if (t == null) return null;
  final whole = isWholeRedMeatCut(d);
  if (!whole) return Doneness(t, 'Cook to $t °C inside, same for both.', false);
  final probe = Doneness(t, '', true, hisMinC: s.hisMinC, hisMaxC: s.hisMaxC);
  final his = probe.hisRange;
  final text = his == null
      ? 'Pull hers at $t °C, then rest at least 3 min; his can come off earlier.'
      : 'His: $his °C. Pull hers later, at $t °C, then rest at least 3 min.';
  return Doneness(t, text, true, hisMinC: s.hisMinC, hisMaxC: s.hisMaxC);
}

enum VoiceCommand { next, back, repeat, startTimer }

/// Maps recognised speech to a command. Returns null when nothing matches.
VoiceCommand? parseVoiceCommand(String words) {
  final t = words.toLowerCase().trim();
  if (t.isEmpty) return null;
  bool has(String p) => RegExp('\\b$p\\b').hasMatch(t);
  if (RegExp(r'(مؤقت|تايمر|ابدأ العد)').hasMatch(t)) return VoiceCommand.startTimer;
  if (RegExp(r'(كرر|أعد|اعد|تاني|مرة تانية)').hasMatch(t)) return VoiceCommand.repeat;
  if (RegExp(r'(رجوع|ارجع|السابق|الخطوة اللي فاتت)').hasMatch(t)) return VoiceCommand.back;
  if (RegExp(r'(التالي|التاليه|التالية|كمل|الجاي|بعدين)').hasMatch(t)) return VoiceCommand.next;
  if (has('start timer') || has('timer') || has('start the timer') || has('set timer')) return VoiceCommand.startTimer;
  if (has('repeat') || has('again') || has('say again') || has('read')) return VoiceCommand.repeat;
  if (has('back') || has('previous') || has('go back')) return VoiceCommand.back;
  if (has('next') || has('continue') || has('done') || has('forward')) return VoiceCommand.next;
  return null;
}
