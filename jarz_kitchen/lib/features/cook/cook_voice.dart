import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'doneness.dart';

/// Read-aloud and hands-free commands. Everything is guarded: on web or when the engine is
/// missing the methods do nothing and [available] / [listening] stay false.
class CookVoice {
  FlutterTts? _tts;
  SpeechToText? _stt;
  bool _micWanted = false;
  void Function(VoiceCommand)? _onCommand;
  void Function()? onChanged;
  bool listening = false;
  bool _arabic = false;
  String? _localeId;

  bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Picks the first available TTS language from [candidates], else [fallback].
  Future<String> _pickTtsLanguage(List<String> candidates, String fallback) async {
    for (final l in candidates) {
      try {
        final ok = await _tts!.isLanguageAvailable(l);
        if (ok == true || ok == 1) return l;
      } catch (_) {}
    }
    return fallback;
  }

  Future<void> speak(String text, {bool arabic = false}) async {
    if (!supported) return;
    try {
      _tts ??= FlutterTts();
      await _tts!.setLanguage(arabic ? await _pickTtsLanguage(['ar-EG', 'ar'], 'en-US') : 'en-US');
      await _tts!.setSpeechRate(0.45);
      await _tts!.stop();
      await _tts!.speak(text);
    } catch (_) {}
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  /// Returns false if speech recognition is unavailable or not permitted.
  Future<bool> startListening(void Function(VoiceCommand) onCommand, {bool arabic = false}) async {
    if (!supported) return false;
    _onCommand = onCommand;
    _arabic = arabic;
    try {
      _stt ??= SpeechToText();
      final ok = await _stt!.initialize(
        onStatus: (s) {
          if (_micWanted && (s == 'done' || s == 'notListening')) _listen();
        },
        onError: (_) {
          if (_micWanted) Future<void>.delayed(const Duration(seconds: 1), _listen);
        },
      );
      if (!ok) return false;
      _localeId = null;
      if (_arabic) {
        final locales = await _stt!.locales();
        for (final want in ['ar_EG', 'ar-EG', 'ar']) {
          final hit = locales.where((l) => l.localeId == want || l.localeId.startsWith('${want}_')).toList();
          if (hit.isNotEmpty) {
            _localeId = hit.first.localeId;
            break;
          }
        }
      }
      _micWanted = true;
      await _listen();
      return true;
    } catch (_) {
      _micWanted = false;
      return false;
    }
  }

  Future<void> _listen() async {
    final stt = _stt;
    if (!_micWanted || stt == null || stt.isListening) return;
    try {
      listening = true;
      onChanged?.call();
      await stt.listen(
        onResult: (r) {
          final cmd = parseVoiceCommand(r.recognizedWords);
          if (cmd != null && r.finalResult) _onCommand?.call(cmd);
        },
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
      );
    } catch (_) {
      listening = false;
      onChanged?.call();
    }
  }

  Future<void> stopListening() async {
    _micWanted = false;
    listening = false;
    try {
      await _stt?.stop();
    } catch (_) {}
    onChanged?.call();
  }

  Future<void> dispose() async {
    _micWanted = false;
    onChanged = null;
    try {
      await _stt?.cancel();
      await _tts?.stop();
    } catch (_) {}
  }
}
