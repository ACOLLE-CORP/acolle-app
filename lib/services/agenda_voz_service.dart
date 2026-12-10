import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Lê textos da Agenda em voz alta ("Ouvir meu dia").
class AgendaVozService {
  AgendaVozService._();

  static FlutterTts? _tts;

  /// `true` enquanto o aparelho está lendo em voz alta.
  static final ValueNotifier<bool> falando = ValueNotifier<bool>(false);

  static Future<FlutterTts> _preparar() async {
    final existente = _tts;
    if (existente != null) return existente;
    final tts = FlutterTts();
    await tts.setLanguage('pt-BR');
    // Um pouco mais devagar que o normal, para ficar fácil de entender.
    await tts.setSpeechRate(0.42);
    await tts.setPitch(1.0);
    tts.setCompletionHandler(() => falando.value = false);
    tts.setCancelHandler(() => falando.value = false);
    tts.setErrorHandler((_) => falando.value = false);
    _tts = tts;
    return tts;
  }

  /// Fala [texto]. Retorna `false` se o aparelho não conseguiu falar.
  static Future<bool> falar(String texto) async {
    try {
      final tts = await _preparar();
      await tts.stop();
      falando.value = true;
      await tts.speak(texto);
      return true;
    } catch (e) {
      falando.value = false;
      debugPrint('Erro ao falar: ${e.runtimeType}');
      return false;
    }
  }

  static Future<void> parar() async {
    try {
      await _tts?.stop();
    } catch (_) {}
    // Depois do await: seguro mesmo quando chamado ao fechar uma tela.
    falando.value = false;
  }
}
