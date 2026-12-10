import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'compromissos_alarmes.dart';

/// Tipos de compromisso da Agenda.
enum TipoCompromisso {
  consulta('Consulta', Icons.local_hospital_rounded, Color(0xFF2962FF)),
  conta('Conta', Icons.receipt_long_rounded, Color(0xFFBF5500)),
  aniversario('Aniversário', Icons.cake_rounded, Color(0xFFD81B60)),
  outro('Outro', Icons.push_pin_rounded, Color(0xFF2E7D32));

  const TipoCompromisso(this.nome, this.icone, this.cor);

  final String nome;
  final IconData icone;
  final Color cor;
}

/// Um compromisso da agenda (consulta, conta, aniversário ou outro).
///
/// - Aniversário repete todo ano.
/// - Conta pode repetir todo mês.
/// - Consulta e outro acontecem uma vez só.
class Compromisso {
  const Compromisso({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.data,
    this.hora,
    this.detalhe,
    this.repete = false,
    this.avisos = const [],
    this.feitoEm,
  });

  final String id;
  final TipoCompromisso tipo;
  final String titulo;

  /// Data do compromisso (ou da primeira ocorrência, se repetir).
  final DateTime data;

  /// Horário no formato "HH:mm" (opcional).
  final String? hora;

  /// Local, valor ou observação (opcional).
  final String? detalhe;

  /// Só vale para contas: repete todo mês.
  final bool repete;

  /// Quando avisar com alarme: 'vespera', 'duasHoras' e/ou 'naHora'.
  final List<String> avisos;

  /// Data da última ocorrência marcada como feita/paga.
  final DateTime? feitoEm;

  static const avisoVespera = 'vespera';
  static const avisoDuasHoras = 'duasHoras';
  static const avisoNaHora = 'naHora';
  static const _avisosValidos = {avisoVespera, avisoDuasHoras, avisoNaHora};

  bool get repeteMensal => tipo == TipoCompromisso.conta && repete;
  bool get repeteAnual => tipo == TipoCompromisso.aniversario;

  /// Pode ser marcado como "feito" ou "pago".
  bool get podeConcluir => tipo != TipoCompromisso.aniversario;

  Compromisso comFeitoEm(DateTime? valor) => copyWith(
    feitoEm: valor,
    limparFeitoEm: valor == null,
  );

  Compromisso copyWith({
    TipoCompromisso? tipo,
    String? titulo,
    DateTime? data,
    String? hora,
    bool limparHora = false,
    String? detalhe,
    bool limparDetalhe = false,
    bool? repete,
    List<String>? avisos,
    DateTime? feitoEm,
    bool limparFeitoEm = false,
  }) => Compromisso(
    id: id,
    tipo: tipo ?? this.tipo,
    titulo: titulo ?? this.titulo,
    data: data ?? this.data,
    hora: limparHora ? null : (hora ?? this.hora),
    detalhe: limparDetalhe ? null : (detalhe ?? this.detalhe),
    repete: repete ?? this.repete,
    avisos: avisos ?? this.avisos,
    feitoEm: limparFeitoEm ? null : (feitoEm ?? this.feitoEm),
  );

  /// Data e hora da ocorrência em [dia]. Sem horário, considera 09:00
  /// (usado só para calcular os avisos).
  DateTime momentoEm(DateTime dia) {
    final partes = (hora ?? '09:00').split(':');
    return DateTime(
      dia.year,
      dia.month,
      dia.day,
      int.tryParse(partes.first) ?? 9,
      int.tryParse(partes.last) ?? 0,
    );
  }

  /// Próxima ocorrência ainda pendente, a partir de [hoje] (só a data).
  ///
  /// Retorna `null` quando o compromisso já foi concluído e não se repete.
  /// Pode retornar uma data anterior a [hoje] (compromisso que passou sem
  /// ser concluído).
  DateTime? proxima(DateTime hoje) {
    final base = CompromissosService.somenteData(data);

    if (repeteAnual) {
      var ocorrencia = CompromissosService.noMes(
        hoje.year,
        base.month,
        base.day,
      );
      if (ocorrencia.isBefore(hoje)) {
        ocorrencia = CompromissosService.noMes(
          hoje.year + 1,
          base.month,
          base.day,
        );
      }
      return ocorrencia;
    }

    if (repeteMensal) {
      final feito = feitoEm == null
          ? null
          : CompromissosService.somenteData(feitoEm!);
      var meses = 0;
      var ocorrencia = base;
      while (feito != null && !ocorrencia.isAfter(feito) && meses < 1200) {
        meses++;
        ocorrencia = CompromissosService.noMes(
          base.year,
          base.month + meses,
          base.day,
        );
      }
      return ocorrencia;
    }

    return feitoEm == null ? base : null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipo': tipo.name,
    'titulo': titulo,
    'data': CompromissosService.somenteData(data).toIso8601String(),
    'hora': hora,
    'detalhe': detalhe,
    'repete': repete,
    'avisos': avisos,
    'feitoEm': feitoEm == null
        ? null
        : CompromissosService.somenteData(feitoEm!).toIso8601String(),
  };

  static Compromisso? fromJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final titulo = bruto['titulo'];
    final data = DateTime.tryParse('${bruto['data']}');
    if (id is! String || titulo is! String || data == null) return null;
    final tipo = TipoCompromisso.values.firstWhere(
      (t) => t.name == bruto['tipo'],
      orElse: () => TipoCompromisso.outro,
    );
    final hora = bruto['hora'];
    final detalhe = bruto['detalhe'];
    return Compromisso(
      id: id,
      tipo: tipo,
      titulo: titulo,
      data: data,
      hora: hora is String && hora.isNotEmpty ? hora : null,
      detalhe: detalhe is String && detalhe.isNotEmpty ? detalhe : null,
      repete: bruto['repete'] == true,
      avisos: bruto['avisos'] is List
          ? (bruto['avisos'] as List)
                .whereType<String>()
                .where(_avisosValidos.contains)
                .toList()
          : const [],
      feitoEm: DateTime.tryParse('${bruto['feitoEm']}'),
    );
  }
}

/// Uma linha do cartão "Hoje".
class LinhaResumo {
  const LinhaResumo({
    required this.icone,
    required this.texto,
    this.fala,
    this.tipo,
    this.alerta = false,
  });

  final IconData icone;
  final String texto;

  /// Versão para leitura em voz alta (sem emojis), se for diferente.
  final String? fala;
  final TipoCompromisso? tipo;
  final bool alerta;
}

/// Remédio previsto para hoje (lido da coleção `remedios`, só leitura).
typedef RemedioHoje = ({String nome, TimeOfDay horario});

/// Guarda e organiza os compromissos da Agenda.
///
/// Os compromissos ficam salvos no próprio aparelho (SharedPreferences),
/// separados por usuário, sem mexer no Firestore nem nos alarmes de remédios.
class CompromissosService {
  CompromissosService._();

  static const _meses = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  static const _diasSemana = [
    'segunda-feira',
    'terça-feira',
    'quarta-feira',
    'quinta-feira',
    'sexta-feira',
    'sábado',
    'domingo',
  ];

  // ------------------------------------------------------------
  // DATAS
  // ------------------------------------------------------------

  static DateTime somenteData(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime hoje() => somenteData(DateTime.now());

  /// Data no mês/ano pedidos; se o dia não existir (ex.: 31 em abril),
  /// usa o último dia do mês.
  static DateTime noMes(int ano, int mes, int dia) {
    final primeiro = DateTime(ano, mes, 1);
    final ultimo = DateTime(primeiro.year, primeiro.month + 1, 0).day;
    return DateTime(
      primeiro.year,
      primeiro.month,
      dia > ultimo ? ultimo : dia,
    );
  }

  static String doisDigitos(int n) => n.toString().padLeft(2, '0');

  static String formatarData(DateTime d) =>
      '${doisDigitos(d.day)}/${doisDigitos(d.month)}/${d.year}';

  static String formatarDiaMes(DateTime d) => '${d.day} de ${_meses[d.month - 1]}';

  static String formatarHorario(TimeOfDay t) =>
      '${doisDigitos(t.hour)}:${doisDigitos(t.minute)}';

  static String nomeDiaSemana(DateTime d) => _diasSemana[d.weekday - 1];

  /// Ex.: "quarta-feira, 25 de novembro".
  static String dataPorExtenso(DateTime d) =>
      '${nomeDiaSemana(d)}, ${formatarDiaMes(d)}';

  /// "Hoje", "Amanhã", "Em 3 dias", "Ontem", "Há 2 dias".
  static String rotuloRelativo(DateTime data, DateTime hoje) {
    final dias = somenteData(data).difference(hoje).inDays;
    if (dias == 0) return 'Hoje';
    if (dias == 1) return 'Amanhã';
    if (dias == -1) return 'Ontem';
    if (dias > 1) return 'Em $dias dias';
    return 'Há ${-dias} dias';
  }

  // ------------------------------------------------------------
  // ARMAZENAMENTO
  // ------------------------------------------------------------

  static String? get uidAtual {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  static String _chave(String uid) => 'compromissos_$uid';

  static Future<List<Compromisso>> carregar(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(_chave(uid));
      if (bruto == null) return [];
      final lista = jsonDecode(bruto);
      if (lista is! List) return [];
      return lista.map(Compromisso.fromJson).whereType<Compromisso>().toList();
    } catch (e) {
      debugPrint('Erro ao carregar compromissos: $e');
      return [];
    }
  }

  static Future<void> _salvar(String uid, List<Compromisso> lista) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _chave(uid),
      jsonEncode(lista.map((c) => c.toJson()).toList()),
    );
    // Reagenda os alarmes de aviso. Falha aqui nunca impede de salvar.
    try {
      await CompromissosAlarmes.atualizar(uid);
    } catch (e) {
      debugPrint('Erro ao agendar avisos: $e');
    }
  }

  static Future<void> adicionar(String uid, Compromisso compromisso) async {
    final lista = await carregar(uid);
    lista.add(compromisso);
    await _salvar(uid, lista);
  }

  /// Substitui o compromisso de mesmo id (edição).
  static Future<void> atualizar(String uid, Compromisso compromisso) async {
    final lista = await carregar(uid);
    final indice = lista.indexWhere((c) => c.id == compromisso.id);
    if (indice < 0) {
      lista.add(compromisso);
    } else {
      lista[indice] = compromisso;
    }
    await _salvar(uid, lista);
  }

  static Future<void> remover(String uid, String id) async {
    final lista = await carregar(uid);
    lista.removeWhere((c) => c.id == id);
    await _salvar(uid, lista);
  }

  /// Marca a ocorrência [ocorrencia] como feita/paga.
  static Future<void> concluir(
    String uid,
    String id,
    DateTime ocorrencia,
  ) async {
    final lista = await carregar(uid);
    final indice = lista.indexWhere((c) => c.id == id);
    if (indice < 0) return;
    lista[indice] = lista[indice].comFeitoEm(somenteData(ocorrencia));
    await _salvar(uid, lista);
  }

  // ------------------------------------------------------------
  // ORGANIZAÇÃO
  // ------------------------------------------------------------

  /// Compromissos que acontecem exatamente em [dia].
  static List<Compromisso> doDia(List<Compromisso> todos, DateTime dia) {
    final alvo = somenteData(dia);
    final lista = todos.where((c) => c.proxima(alvo) == alvo).toList();
    lista.sort(_porHora);
    return lista;
  }

  /// Próximo compromisso pendente depois de [hoje] (não inclui hoje).
  static ({Compromisso compromisso, DateTime data})? proximoDepoisDeHoje(
    List<Compromisso> todos,
    DateTime hoje,
  ) {
    ({Compromisso compromisso, DateTime data})? melhor;
    for (final c in todos) {
      final data = c.proxima(hoje);
      if (data == null || !data.isAfter(hoje)) continue;
      if (melhor == null || data.isBefore(melhor.data)) {
        melhor = (compromisso: c, data: data);
      }
    }
    return melhor;
  }

  static int _porHora(Compromisso a, Compromisso b) =>
      (a.hora ?? '99:99').compareTo(b.hora ?? '99:99');

  // ------------------------------------------------------------
  // RESUMO DO DIA
  // ------------------------------------------------------------

  static String saudacao(DateTime agora) {
    if (agora.hour < 12) return 'Bom dia!';
    if (agora.hour < 18) return 'Boa tarde!';
    return 'Boa noite!';
  }

  /// Monta as linhas do cartão "Hoje". [remedios] é `null` quando não foi
  /// possível ler os remédios (a linha some).
  static List<LinhaResumo> montarResumo({
    required List<Compromisso> compromissos,
    required List<RemedioHoje>? remedios,
    required DateTime agora,
  }) {
    final hoje = somenteData(agora);
    final linhas = <LinhaResumo>[];

    if (remedios != null) {
      final minutosAgora = agora.hour * 60 + agora.minute;
      final restantes = remedios
          .where((r) => r.horario.hour * 60 + r.horario.minute >= minutosAgora)
          .toList();
      final n = remedios.length;
      final String texto;
      if (n == 0) {
        texto = 'Nenhum remédio para hoje.';
      } else if (restantes.isEmpty) {
        texto = n == 1
            ? 'O remédio de hoje já passou do horário.'
            : 'Os $n remédios de hoje já passaram do horário.';
      } else {
        final prox = restantes.first;
        texto =
            '${n == 1 ? '1 remédio' : '$n remédios'} hoje. Próximo: ${prox.nome}, às ${formatarHorario(prox.horario)}.';
      }
      linhas.add(LinhaResumo(icone: Icons.medication_rounded, texto: texto));
    }

    final deHoje = doDia(compromissos, hoje);
    for (final c in deHoje) {
      if (c.tipo == TipoCompromisso.aniversario) {
        linhas.add(
          LinhaResumo(
            icone: c.tipo.icone,
            tipo: c.tipo,
            texto: 'Hoje é aniversário de ${c.titulo}! 🎂',
            fala: 'Hoje é aniversário de ${c.titulo}!',
          ),
        );
        continue;
      }
      final prefixo = switch (c.tipo) {
        TipoCompromisso.consulta => 'Consulta hoje',
        TipoCompromisso.conta => 'Conta vence hoje',
        _ => 'Lembrete de hoje',
      };
      linhas.add(
        LinhaResumo(
          icone: c.tipo.icone,
          tipo: c.tipo,
          texto: '$prefixo: ${c.titulo}${c.hora != null ? ', às ${c.hora}' : ''}.',
        ),
      );
    }
    if (deHoje.isEmpty) {
      linhas.add(
        const LinhaResumo(
          icone: Icons.wb_sunny_rounded,
          texto: 'Nenhum compromisso marcado para hoje.',
        ),
      );
    }

    final atrasadas = compromissos
        .where(
          (c) =>
              c.tipo == TipoCompromisso.conta &&
              (c.proxima(hoje)?.isBefore(hoje) ?? false),
        )
        .toList();
    if (atrasadas.isNotEmpty) {
      linhas.add(
        LinhaResumo(
          icone: Icons.warning_amber_rounded,
          alerta: true,
          texto: atrasadas.length == 1
              ? 'Conta atrasada: ${atrasadas.first.titulo}.'
              : '${atrasadas.length} contas atrasadas.',
        ),
      );
    }

    final proximo = proximoDepoisDeHoje(compromissos, hoje);
    if (proximo != null) {
      linhas.add(
        LinhaResumo(
          icone: Icons.upcoming_rounded,
          texto:
              'Próximo: ${proximo.compromisso.titulo}, ${rotuloRelativo(proximo.data, hoje).toLowerCase()}.',
        ),
      );
    }
    return linhas;
  }

  /// Texto lido em voz alta pelo botão "Ouvir meu dia".
  static String falaDoResumo(DateTime agora, List<LinhaResumo> linhas) =>
      '${saudacao(agora)} Hoje é ${dataPorExtenso(agora)}. '
      '${linhas.map((l) => l.fala ?? l.texto).join(' ')}';

  /// Texto lido em voz alta para um compromisso.
  static String falaDoCompromisso(Compromisso c, DateTime? proxima, DateTime hoje) {
    final quando = proxima == null
        ? 'já concluído'
        : '${rotuloRelativo(proxima, hoje).toLowerCase()}, ${dataPorExtenso(proxima)}';
    final hora = c.hora != null ? ', às ${c.hora}' : '';
    final detalhe = c.detalhe != null ? '. ${c.detalhe}' : '';
    return '${c.tipo.nome}: ${c.titulo}. $quando$hora$detalhe.';
  }

  // ------------------------------------------------------------
  // REMÉDIOS DE HOJE (somente leitura)
  // ------------------------------------------------------------

  /// Horários de remédio previstos para [agora], seguindo a mesma regra de
  /// frequência dos lembretes. Só lê a coleção `remedios`.
  static Future<List<RemedioHoje>> remediosDeHoje(
    String uid,
    DateTime agora,
  ) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('remedios')
        .where('usuarioId', isEqualTo: uid)
        .get()
        .timeout(const Duration(seconds: 6));

    final resultado = <RemedioHoje>[];
    for (final doc in snapshot.docs) {
      final dados = doc.data();
      if (dados['ativo'] == false) continue;
      final nome = dados['nome'];
      final horario = dados['horario'];
      if (nome is! String || horario is! String) continue;
      resultado.addAll(
        horariosDoRemedioNoDia(
          nome: nome,
          horario: horario,
          frequencia: dados['frequencia']?.toString() ?? 'Diário',
          criadoEm: dados['criadoEm'] is Timestamp
              ? (dados['criadoEm'] as Timestamp).toDate()
              : null,
          dia: agora,
        ),
      );
    }
    resultado.sort(
      (a, b) => (a.horario.hour * 60 + a.horario.minute).compareTo(
        b.horario.hour * 60 + b.horario.minute,
      ),
    );
    return resultado;
  }

  @visibleForTesting
  static List<RemedioHoje> horariosDoRemedioNoDia({
    required String nome,
    required String horario,
    required String frequencia,
    required DateTime? criadoEm,
    required DateTime dia,
  }) {
    if (frequencia == 'Sob demanda') return [];
    final partes = horario.split(':');
    if (partes.length != 2) return [];
    final hora = int.tryParse(partes.first);
    final minuto = int.tryParse(partes.last);
    if (hora == null ||
        minuto == null ||
        hora < 0 ||
        hora > 23 ||
        minuto < 0 ||
        minuto > 59) {
      return [];
    }

    // O lembrete só vale a partir do primeiro horário depois da criação.
    DateTime? primeiroDia;
    if (criadoEm != null) {
      final inicio = criadoEm.toLocal();
      primeiroDia = DateTime(inicio.year, inicio.month, inicio.day, hora, minuto);
      if (primeiroDia.isBefore(inicio)) {
        primeiroDia = DateTime(
          inicio.year,
          inicio.month,
          inicio.day + 1,
          hora,
          minuto,
        );
      }
    }

    final hoje = somenteData(dia);
    if (primeiroDia != null && hoje.isBefore(somenteData(primeiroDia))) {
      return [];
    }

    if (frequencia == 'Semanal') {
      if (primeiroDia != null && primeiroDia.weekday != hoje.weekday) {
        return [];
      }
      return [(nome: nome, horario: TimeOfDay(hour: hora, minute: minuto))];
    }

    final intervalo = switch (frequencia) {
      'A cada 8 horas' => 8,
      'A cada 12 horas' => 12,
      _ => 24,
    };
    return [
      for (var fase = 0; fase < 24 ~/ intervalo; fase++)
        (
          nome: nome,
          horario: TimeOfDay(
            hour: (hora % intervalo) + fase * intervalo,
            minute: minuto,
          ),
        ),
    ];
  }
}
