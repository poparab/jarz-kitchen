// Pure logic: doneness card and voice commands.
import '../../core/db/database.dart';
import '../../core/models/models.dart';

class Doneness {
  final int herTempC;
  final String text;
  final bool wholeCut; // beef/lamb whole cut: his can come off earlier
  const Doneness(this.herTempC, this.text, this.wholeCut);

  /// The card text in English or Arabic.
  String textFor({bool arabic = false}) {
    if (!arabic) return text;
    return wholeCut
        ? 'اسحب طبقها عند $herTempC °م؛ طبقه ممكن يطلع قبل كده.'
        : 'اطهِ لحد $herTempC °م من جوه، نفس الشيء للاتنين.';
  }
}

/// Whole beef/lamb cut (steak, tenderloin, chops), not mince/kebab/kofta.
bool isWholeRedMeatCut(Dish d) {
  final p = (d.proteinType ?? '').toLowerCase();
  final red = p.contains('beef') || p.contains('lamb') || p.contains('veal') || p.contains('red') || p.contains('mutton');
  if (!red) return false;
  final hay = '${d.name} ${d.tagsJson}'.toLowerCase();
  return !RegExp(r'kebab|kofta|kafta|mince|minced|ground|burger|meatball|kabab').hasMatch(hay);
}

Doneness? donenessFor(Dish d) {
  final s = SafetyInfo.parse(d.safetyJson);
  final t = s.herTargetTempC;
  if (t == null) return null;
  final whole = isWholeRedMeatCut(d);
  final text = whole
      ? "Pull hers at $t °C; his can come off earlier."
      : "Cook to $t °C inside, same for both.";
  return Doneness(t, text, whole);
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
