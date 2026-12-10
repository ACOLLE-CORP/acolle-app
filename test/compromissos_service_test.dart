import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acolle/services/compromissos_alarmes.dart';
import 'package:acolle/services/compromissos_service.dart';

void main() {
  final hoje = DateTime(2026, 11, 25);

  Compromisso novo(
    TipoCompromisso tipo,
    DateTime data, {
    bool repete = false,
    DateTime? feitoEm,
  }) => Compromisso(
    id: '1',
    tipo: tipo,
    titulo: 'x',
    data: data,
    repete: repete,
    feitoEm: feitoEm,
  );

  group('Compromisso.proxima', () {
    test('consulta única retorna a data e some quando concluída', () {
      final c = novo(TipoCompromisso.consulta, DateTime(2026, 12, 3));
      expect(c.proxima(hoje), DateTime(2026, 12, 3));
      expect(c.comFeitoEm(DateTime(2026, 12, 3)).proxima(hoje), isNull);
    });

    test('aniversário repete todo ano', () {
      final c = novo(TipoCompromisso.aniversario, DateTime(1950, 11, 25));
      expect(c.proxima(hoje), DateTime(2026, 11, 25));
      expect(
        novo(TipoCompromisso.aniversario, DateTime(1950, 3, 10)).proxima(hoje),
        DateTime(2027, 3, 10),
      );
    });

    test('aniversário de 29/02 cai em 28/02 em ano não bissexto', () {
      final c = novo(TipoCompromisso.aniversario, DateTime(2000, 2, 29));
      expect(c.proxima(hoje), DateTime(2027, 2, 28));
    });

    test('conta mensal avança um mês ao ser paga', () {
      final c = novo(
        TipoCompromisso.conta,
        DateTime(2026, 11, 30),
        repete: true,
      );
      expect(c.proxima(hoje), DateTime(2026, 11, 30));
      expect(
        c.comFeitoEm(DateTime(2026, 11, 30)).proxima(hoje),
        DateTime(2026, 12, 30),
      );
    });

    test('conta mensal dia 31 usa o último dia do mês', () {
      final c = novo(
        TipoCompromisso.conta,
        DateTime(2026, 1, 31),
        repete: true,
        feitoEm: DateTime(2026, 1, 31),
      );
      expect(c.proxima(DateTime(2026, 2, 1)), DateTime(2026, 2, 28));
    });

    test('conta vencida e não paga continua pendente (atrasada)', () {
      final c = novo(TipoCompromisso.conta, DateTime(2026, 11, 10));
      expect(c.proxima(hoje), DateTime(2026, 11, 10));
    });
  });

  group('serialização', () {
    test('ida e volta em JSON', () {
      final c = Compromisso(
        id: 'a',
        tipo: TipoCompromisso.consulta,
        titulo: 'Dra. Ana',
        data: DateTime(2026, 12, 1),
        hora: '09:30',
        detalhe: 'Clínica Central',
      );
      final volta = Compromisso.fromJson(c.toJson())!;
      expect(volta.titulo, 'Dra. Ana');
      expect(volta.hora, '09:30');
      expect(volta.tipo, TipoCompromisso.consulta);
      expect(volta.data, DateTime(2026, 12, 1));
    });

    test('dado inválido é ignorado', () {
      expect(Compromisso.fromJson('lixo'), isNull);
      expect(Compromisso.fromJson({'id': 1}), isNull);
    });
  });

  group('rótulos', () {
    test('rotuloRelativo', () {
      expect(CompromissosService.rotuloRelativo(hoje, hoje), 'Hoje');
      expect(
        CompromissosService.rotuloRelativo(DateTime(2026, 11, 26), hoje),
        'Amanhã',
      );
      expect(
        CompromissosService.rotuloRelativo(DateTime(2026, 11, 28), hoje),
        'Em 3 dias',
      );
      expect(
        CompromissosService.rotuloRelativo(DateTime(2026, 11, 23), hoje),
        'Há 2 dias',
      );
    });

    test('dataPorExtenso', () {
      expect(
        CompromissosService.dataPorExtenso(hoje),
        'quarta-feira, 25 de novembro',
      );
    });
  });

  group('remédios de hoje', () {
    List<String> horas(String freq, String h) =>
        CompromissosService.horariosDoRemedioNoDia(
          nome: 'x',
          horario: h,
          frequencia: freq,
          criadoEm: null,
          dia: hoje,
        ).map((r) => CompromissosService.formatarHorario(r.horario)).toList();

    test('frequências', () {
      expect(horas('Diário', '08:00'), ['08:00']);
      expect(horas('A cada 12 horas', '08:00'), ['08:00', '20:00']);
      expect(horas('A cada 8 horas', '06:30'), ['06:30', '14:30', '22:30']);
      expect(horas('Sob demanda', '08:00'), isEmpty);
    });
  });

  group('avisos (alarmes)', () {
    final consulta = Compromisso(
      id: 'c1',
      tipo: TipoCompromisso.consulta,
      titulo: 'Dra. Ana',
      data: DateTime(2026, 11, 27),
      hora: '15:30',
      avisos: const ['vespera', 'duasHoras', 'naHora'],
    );

    test('consulta com horário gera véspera, 2 horas antes e na hora', () {
      final avisos = CompromissosAlarmes.calcular(
        'u1',
        [consulta],
        DateTime(2026, 11, 25, 18),
      );
      expect(avisos.map((a) => a.quando), [
        DateTime(2026, 11, 26, 18),
        DateTime(2026, 11, 27, 13, 30),
        DateTime(2026, 11, 27, 15, 30),
      ]);
      expect(avisos.first.corpo, 'Amanhã: Dra. Ana às 15:30');
      expect(avisos.every((a) => a.chave.startsWith('compromisso:u1:c1:')),
          isTrue);
    });

    test('avisos que já passaram são ignorados', () {
      final avisos = CompromissosAlarmes.calcular(
        'u1',
        [consulta],
        DateTime(2026, 11, 27, 14),
      );
      expect(avisos.map((a) => a.quando), [DateTime(2026, 11, 27, 15, 30)]);
    });

    test('sem horário, o aviso do dia é às 09:00', () {
      final conta = Compromisso(
        id: 'c2',
        tipo: TipoCompromisso.conta,
        titulo: 'Luz',
        data: DateTime(2026, 11, 30),
        avisos: const ['naHora'],
      );
      final avisos = CompromissosAlarmes.calcular(
        'u1',
        [conta],
        DateTime(2026, 11, 25),
      );
      expect(avisos.single.quando, DateTime(2026, 11, 30, 9));
      expect(avisos.single.corpo, 'Hoje: Luz');
    });

    test('compromisso concluído ou sem avisos não gera alarme', () {
      final feito = consulta.comFeitoEm(DateTime(2026, 11, 27));
      final semAviso = consulta.copyWith(avisos: const []);
      expect(
        CompromissosAlarmes.calcular(
          'u1',
          [feito, semAviso],
          DateTime(2026, 11, 25),
        ),
        isEmpty,
      );
    });
  });

  group('resumo do dia', () {
    final agora = DateTime(2026, 11, 25, 15);

    test('dia livre', () {
      final linhas = CompromissosService.montarResumo(
        compromissos: const [],
        remedios: const [],
        agora: agora,
      );
      expect(linhas.map((l) => l.texto), [
        'Nenhum remédio para hoje.',
        'Nenhum compromisso marcado para hoje.',
      ]);
      expect(
        CompromissosService.falaDoResumo(agora, linhas),
        startsWith('Boa tarde! Hoje é quarta-feira, 25 de novembro. '),
      );
    });

    test('remédio, consulta de hoje, conta atrasada e próximo', () {
      final linhas = CompromissosService.montarResumo(
        compromissos: [
          Compromisso(
            id: '1',
            tipo: TipoCompromisso.consulta,
            titulo: 'Dr. João',
            data: DateTime(2026, 11, 25),
            hora: '16:00',
          ),
          Compromisso(
            id: '2',
            tipo: TipoCompromisso.conta,
            titulo: 'Água',
            data: DateTime(2026, 11, 10),
          ),
          Compromisso(
            id: '3',
            tipo: TipoCompromisso.aniversario,
            titulo: 'Maria',
            data: DateTime(1990, 11, 28),
          ),
        ],
        remedios: const [
          (nome: 'Losartana', horario: TimeOfDay(hour: 20, minute: 0)),
        ],
        agora: agora,
      );
      final textos = linhas.map((l) => l.texto).toList();
      expect(textos[0], '1 remédio hoje. Próximo: Losartana, às 20:00.');
      expect(textos[1], 'Consulta hoje: Dr. João, às 16:00.');
      expect(textos[2], 'Conta atrasada: Água.');
      expect(textos[3], 'Próximo: Maria, em 3 dias.');
      expect(linhas[2].alerta, isTrue);
    });

    test('aniversário de hoje não lê o emoji em voz alta', () {
      final linhas = CompromissosService.montarResumo(
        compromissos: [
          Compromisso(
            id: '3',
            tipo: TipoCompromisso.aniversario,
            titulo: 'Maria',
            data: DateTime(1990, 11, 25),
          ),
        ],
        remedios: null,
        agora: agora,
      );
      expect(linhas.single.texto, 'Hoje é aniversário de Maria! 🎂');
      expect(linhas.single.fala, 'Hoje é aniversário de Maria!');
    });
  });

  test('copyWith e JSON preservam os avisos', () {
    final c = Compromisso(
      id: 'x',
      tipo: TipoCompromisso.conta,
      titulo: 'Luz',
      data: DateTime(2026, 12, 5),
      repete: true,
      avisos: const ['vespera', 'naHora'],
    );
    final volta = Compromisso.fromJson(c.toJson())!;
    expect(volta.avisos, ['vespera', 'naHora']);
    expect(volta.repete, isTrue);
    expect(c.copyWith(titulo: 'Água').titulo, 'Água');
    expect(c.copyWith(titulo: 'Água').avisos, ['vespera', 'naHora']);
  });
}
