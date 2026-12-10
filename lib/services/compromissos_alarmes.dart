import 'package:alarm/alarm.dart';
import 'package:flutter/foundation.dart';

import '../shared/acolle_design.dart';
import 'compromissos_service.dart';
import 'notificacao_service.dart';

/// Um aviso (alarme) calculado para um compromisso.
class AvisoCompromisso {
  const AvisoCompromisso({
    required this.chave,
    required this.quando,
    required this.titulo,
    required this.corpo,
  });

  /// Identificador estável: `compromisso:<uid>:<id>:<aviso>:<momento>`.
  final String chave;
  final DateTime quando;
  final String titulo;
  final String corpo;
}

/// Agenda os alarmes de aviso dos compromissos.
///
/// Usa o mesmo pacote de alarmes dos remédios, mas com payload próprio
/// (`compromisso:`), para os dois nunca se misturarem.
class CompromissosAlarmes {
  CompromissosAlarmes._();

  static const prefixo = 'compromisso:';

  static const _maxAvisos = 40;
  static const _horaVespera = 18;

  static bool get _suportaAlarmes =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Reagenda tudo. Passa pela mesma fila dos alarmes de remédio, então
  /// nunca roda ao mesmo tempo que eles.
  static Future<void> atualizar(String uid) async {
    if (!_suportaAlarmes) return;
    try {
      await NotificacaoService.sincronizarLembretes(uid);
    } catch (e) {
      // Sem internet a parte dos remédios falha, mas os avisos da agenda
      // já foram agendados no começo da sincronização.
      debugPrint('Sincronização de lembretes: ${e.runtimeType}');
    }
  }

  /// Calcula os avisos futuros (puro, sem plugins; usado nos testes).
  static List<AvisoCompromisso> calcular(
    String uid,
    List<Compromisso> compromissos,
    DateTime agora,
  ) {
    final hoje = CompromissosService.somenteData(agora);
    final avisos = <AvisoCompromisso>[];

    for (final c in compromissos) {
      if (c.avisos.isEmpty) continue;
      final dia = c.proxima(hoje);
      if (dia == null) continue;
      final momento = c.momentoEm(dia);

      for (final tipoAviso in c.avisos) {
        final DateTime quando;
        switch (tipoAviso) {
          case Compromisso.avisoVespera:
            quando = DateTime(dia.year, dia.month, dia.day - 1, _horaVespera);
          case Compromisso.avisoDuasHoras:
            if (c.hora == null) continue;
            quando = momento.subtract(const Duration(hours: 2));
          case Compromisso.avisoNaHora:
            quando = momento;
          default:
            continue;
        }
        if (!quando.isAfter(agora)) continue;
        avisos.add(
          AvisoCompromisso(
            chave:
                '$prefixo$uid:${c.id}:$tipoAviso:${quando.millisecondsSinceEpoch}',
            quando: quando,
            titulo: _titulo(c),
            corpo: _corpo(c, tipoAviso),
          ),
        );
      }
    }

    avisos.sort((a, b) => a.quando.compareTo(b.quando));
    return avisos.take(_maxAvisos).toList();
  }

  static String _titulo(Compromisso c) => switch (c.tipo) {
    TipoCompromisso.consulta => 'Consulta médica 🩺',
    TipoCompromisso.conta => 'Conta a pagar 🧾',
    TipoCompromisso.aniversario => 'Aniversário 🎂',
    TipoCompromisso.outro => 'Lembrete da agenda 📌',
  };

  static String _corpo(Compromisso c, String tipoAviso) {
    final hora = c.hora != null ? ' às ${c.hora}' : '';
    if (c.tipo == TipoCompromisso.aniversario) {
      return tipoAviso == Compromisso.avisoVespera
          ? 'Amanhã é aniversário de ${c.titulo}'
          : 'Hoje é aniversário de ${c.titulo}';
    }
    return switch (tipoAviso) {
      Compromisso.avisoVespera => 'Amanhã: ${c.titulo}$hora',
      Compromisso.avisoDuasHoras => 'Daqui a 2 horas: ${c.titulo}$hora',
      _ => c.hora != null ? 'Agora: ${c.titulo}$hora' : 'Hoje: ${c.titulo}',
    };
  }

  /// Agenda no aparelho os alarmes dos compromissos de [uid].
  ///
  /// Chamado de dentro de `NotificacaoService.sincronizarLembretes`, que já
  /// garante a fila e a checagem do usuário logado.
  static Future<void> sincronizar(String uid) async {
    if (!_suportaAlarmes) return;

    final todos = await CompromissosService.carregar(uid);
    final desejados = {
      for (final a in calcular(uid, todos, DateTime.now())) a.chave: a,
    };

    final existentes = await Alarm.getAlarms();
    final usados = existentes.map((a) => a.id).toSet();
    final tocando = Alarm.ringing.value.alarms.map((a) => a.id).toSet();

    for (final alarme in existentes) {
      final chave = alarme.payload;
      if (chave == null || !chave.startsWith(prefixo)) continue;
      final desejado = desejados[chave];
      if (desejado != null &&
          alarme.dateTime == desejado.quando &&
          alarme.notificationSettings.body == desejado.corpo) {
        desejados.remove(chave);
        continue;
      }
      if (tocando.contains(alarme.id)) continue;
      await Alarm.stop(alarme.id);
    }

    var id = 20000000;
    for (final aviso in desejados.values) {
      while (usados.contains(id)) {
        id++;
      }
      final configuracao = AlarmSettings(
        id: id++,
        dateTime: aviso.quando,
        payload: aviso.chave,
        assetAudioPath: 'assets/alarme.mp3',
        androidStopAlarmOnTermination: false,
        allowSameSecondScheduling: true,
        allowAlarmOverlap: true,
        volumeSettings: const VolumeSettings.fixed(
          volumeEnforced: false,
          showSystemUI: false,
        ),
        notificationSettings: NotificationSettings(
          title: aviso.titulo,
          body: aviso.corpo,
          stopButton: 'Entendi',
          iconColor: AcolleDesign.roxo,
        ),
      );
      try {
        await Alarm.set(alarmSettings: configuracao);
      } catch (e) {
        debugPrint('Não foi possível agendar aviso: ${e.runtimeType}');
      }
    }
  }
}
