import 'package:alarm/alarm.dart';
import 'package:flutter/material.dart';

import '../services/compromissos_alarmes.dart';
import '../shared/acolle_design.dart';

/// Tela de tela-cheia exibida automaticamente quando um alarme de remédio
/// dispara. Cor, textos e tamanhos são livres pra customizar aqui.
class TelaAlarmeTocando extends StatelessWidget {
  const TelaAlarmeTocando({super.key, required this.alarm});

  final AlarmSettings alarm;

  Future<void> _pararAlarme(BuildContext context) async {
    await Alarm.stop(alarm.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Avisos da Agenda usam esta mesma tela, com texto e ícone próprios.
    final daAgenda =
        alarm.payload?.startsWith(CompromissosAlarmes.prefixo) == true;
    return PopScope(
      canPop: false, // impede fechar na unha sem parar o alarme
      child: Scaffold(
        // Cor de fundo do alarme — troque aqui se quiser outra cor.
        backgroundColor: AcolleDesign.roxo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Icon(
                  daAgenda
                      ? Icons.event_available_rounded
                      : Icons.medication_rounded,
                  size: 140,
                  color: Colors.white,
                ),
                const SizedBox(height: 24),
                Text(
                  daAgenda
                      ? alarm.notificationSettings.title
                      : 'Hora do remédio!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  alarm.notificationSettings.body,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  height: 72,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AcolleDesign.roxo,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => _pararAlarme(context),
                    child: Text(
                      daAgenda ? 'ENTENDI' : 'JÁ TOMEI',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
