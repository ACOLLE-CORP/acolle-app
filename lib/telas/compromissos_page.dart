import 'package:flutter/material.dart';

import '../services/acessibilidade_service.dart';
import '../services/agenda_voz_service.dart';
import '../services/compromissos_service.dart';
import '../shared/acolle_design.dart';
import 'adicionar_compromisso_page.dart';

/// Lista de compromissos da Agenda: consultas, contas, aniversários e outros.
class CompromissosPage extends StatefulWidget {
  const CompromissosPage({super.key});

  @override
  State<CompromissosPage> createState() => _CompromissosPageState();
}

class _CompromissosPageState extends State<CompromissosPage> {
  final String? _uid = CompromissosService.uidAtual;

  List<Compromisso> _todos = [];
  bool _carregando = true;
  TipoCompromisso? _filtro;

  AcessibilidadeService get _acessibilidade => AcessibilidadeService.instance;

  @override
  void initState() {
    super.initState();
    _acessibilidade.addListener(_aoMudarAcessibilidade);
    _carregar();
  }

  @override
  void dispose() {
    AgendaVozService.parar();
    _acessibilidade.removeListener(_aoMudarAcessibilidade);
    super.dispose();
  }

  void _aoMudarAcessibilidade() {
    if (mounted) setState(() {});
  }

  Future<void> _carregar() async {
    final uid = _uid;
    final lista = uid == null
        ? <Compromisso>[]
        : await CompromissosService.carregar(uid);
    if (!mounted) return;
    setState(() {
      _todos = lista;
      _carregando = false;
    });
  }

  Future<void> _adicionar() async {
    final salvou = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdicionarCompromissoPage(tipoInicial: _filtro),
      ),
    );
    if (!mounted) return;
    if (salvou == true) {
      AcolleDesign.snackbar(
        context,
        'Compromisso salvo!',
        cor: AcolleDesign.verde,
      );
      await _carregar();
    }
  }

  Future<void> _editar(Compromisso c) async {
    final salvou = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AdicionarCompromissoPage(editar: c)),
    );
    if (!mounted) return;
    if (salvou == true) {
      AcolleDesign.snackbar(
        context,
        'Compromisso atualizado!',
        cor: AcolleDesign.verde,
      );
      await _carregar();
    }
  }

  Future<void> _abrirAcoes(Compromisso c, DateTime? proxima) async {
    final contraste = AcolleDesign.altoContraste;
    final conta = c.tipo == TipoCompromisso.conta;
    final podeConcluir = c.podeConcluir && proxima != null;

    final acao = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AcolleDesign.corCard(contraste),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    c.tipo.icone,
                    size: 34,
                    color: contraste ? AcolleDesign.laranja : c.tipo.cor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      c.titulo,
                      style: AcolleDesign.texto(
                        tamanho: 23,
                        peso: FontWeight.w800,
                        altura: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (podeConcluir) ...[
                AcolleDesign.botaoPrimario(
                  texto: conta ? 'Já paguei' : 'Marcar como feito',
                  icone: Icons.check_circle_outline,
                  onPressed: () => Navigator.pop(context, 'concluir'),
                ),
                const SizedBox(height: 12),
              ],
              _BotaoAcao(
                icone: Icons.volume_up_rounded,
                texto: 'Ouvir',
                onPressed: () => Navigator.pop(context, 'ouvir'),
              ),
              const SizedBox(height: 12),
              _BotaoAcao(
                icone: Icons.edit_rounded,
                texto: 'Editar',
                onPressed: () => Navigator.pop(context, 'editar'),
              ),
              const SizedBox(height: 12),
              _BotaoAcao(
                icone: Icons.delete_outline_rounded,
                texto: 'Excluir',
                cor: contraste ? AcolleDesign.laranja : AcolleDesign.vermelho,
                onPressed: () => Navigator.pop(context, 'excluir'),
              ),
              const SizedBox(height: 12),
              AcolleDesign.botaoSecundario(
                texto: 'Fechar',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );

    final uid = _uid;
    if (acao == null || uid == null || !mounted) return;

    switch (acao) {
      case 'concluir':
        if (proxima == null) return;
        await CompromissosService.concluir(uid, c.id, proxima);
        await _carregar();
      case 'ouvir':
        final ok = await AgendaVozService.falar(
          CompromissosService.falaDoCompromisso(
            c,
            proxima,
            CompromissosService.hoje(),
          ),
        );
        if (!ok && mounted) {
          AcolleDesign.snackbar(
            context,
            'Não foi possível ler em voz alta neste aparelho.',
          );
        }
      case 'editar':
        await _editar(c);
      case 'excluir':
        final confirmou = await _confirmarExclusao(c);
        if (confirmou != true) return;
        await CompromissosService.remover(uid, c.id);
        await _carregar();
    }
  }

  Future<bool?> _confirmarExclusao(Compromisso c) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        final contraste = AcolleDesign.altoContraste;
        return AlertDialog(
          backgroundColor: AcolleDesign.corCard(contraste),
          title: Text('Excluir compromisso', style: AcolleDesign.tituloDialogo),
          content: Text(
            'Quer excluir "${c.titulo}"?',
            style: AcolleDesign.textoDialogo,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'Cancelar',
                style: AcolleDesign.texto(
                  tamanho: 18,
                  peso: FontWeight.bold,
                  cor: AcolleDesign.corIcone(contraste),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'Excluir',
                style: AcolleDesign.texto(
                  tamanho: 18,
                  peso: FontWeight.bold,
                  cor: contraste ? Colors.white : AcolleDesign.vermelho,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Separa os compromissos em grupos, do mais urgente ao mais distante.
  List<_Grupo> _agrupar(DateTime hoje) {
    final atrasados = <_Item>[];
    final deHoje = <_Item>[];
    final naSemana = <_Item>[];
    final depois = <_Item>[];
    final anteriores = <_Item>[];

    final visiveis = _filtro == null
        ? _todos
        : _todos.where((c) => c.tipo == _filtro).toList();

    for (final c in visiveis) {
      final proxima = c.proxima(hoje);
      final item = _Item(c, proxima);
      if (proxima == null) {
        anteriores.add(item);
      } else if (proxima.isBefore(hoje)) {
        // Conta que venceu sem pagar fica em destaque; o resto vira histórico.
        if (c.tipo == TipoCompromisso.conta) {
          atrasados.add(item);
        } else {
          anteriores.add(item);
        }
      } else if (proxima == hoje) {
        deHoje.add(item);
      } else if (proxima.difference(hoje).inDays <= 7) {
        naSemana.add(item);
      } else {
        depois.add(item);
      }
    }

    int porData(_Item a, _Item b) {
      final r = (a.proxima ?? a.compromisso.data).compareTo(
        b.proxima ?? b.compromisso.data,
      );
      if (r != 0) return r;
      return (a.compromisso.hora ?? '99:99').compareTo(
        b.compromisso.hora ?? '99:99',
      );
    }

    for (final grupo in [atrasados, deHoje, naSemana, depois]) {
      grupo.sort(porData);
    }
    // Histórico: o mais recente primeiro.
    anteriores.sort((a, b) => porData(b, a));

    return [
      _Grupo('Contas atrasadas', Icons.warning_amber_rounded, atrasados, true),
      _Grupo('Hoje', Icons.today_rounded, deHoje, false),
      _Grupo('Nos próximos 7 dias', Icons.date_range_rounded, naSemana, false),
      _Grupo('Mais adiante', Icons.event_rounded, depois, false),
      _Grupo(
        'Já passaram ou concluídos',
        Icons.history_rounded,
        anteriores,
        false,
      ),
    ].where((g) => g.itens.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final contraste = _acessibilidade.altoContraste;
    final hoje = CompromissosService.hoje();
    final List<_Grupo> grupos = _carregando ? [] : _agrupar(hoje);

    return Scaffold(
      backgroundColor: AcolleDesign.corFundo(contraste),
      appBar: AcolleDesign.appBarPadrao('Compromissos'),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: AcolleDesign.botaoPrimario(
            texto: 'Adicionar compromisso',
            icone: Icons.add_circle_outline_rounded,
            onPressed: _adicionar,
          ),
        ),
      ),
      body: SafeArea(
        child: _carregando
            ? Center(
                child: AcolleDesign.carregandoCentral('Carregando agenda...'),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FiltroChip(
                        rotulo: 'Todos',
                        selecionado: _filtro == null,
                        onTap: () => setState(() => _filtro = null),
                      ),
                      for (final tipo in TipoCompromisso.values)
                        _FiltroChip(
                          rotulo: tipo.nome,
                          icone: tipo.icone,
                          selecionado: _filtro == tipo,
                          onTap: () => setState(() => _filtro = tipo),
                        ),
                    ],
                  ),
                  if (_todos.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Toque em um compromisso para ouvir, editar ou excluir.',
                      style: AcolleDesign.texto(
                        tamanho: 17,
                        cor: AcolleDesign.corTextoSecundario(contraste),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (grupos.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: AcolleDesign.estadoVazio(
                        icone: Icons.event_available_rounded,
                        mensagem: _filtro == null
                            ? 'Você ainda não tem compromissos.\nToque em "Adicionar compromisso" para começar.'
                            : 'Nenhum compromisso desse tipo ainda.',
                      ),
                    ),
                  for (final grupo in grupos) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            grupo.icone,
                            size: 28,
                            color: grupo.alerta
                                ? (contraste
                                      ? AcolleDesign.laranja
                                      : _vermelhoForte)
                                : AcolleDesign.corIcone(contraste),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              grupo.titulo,
                              style: AcolleDesign.texto(
                                tamanho: 22,
                                peso: FontWeight.w800,
                                cor: grupo.alerta
                                    ? (contraste
                                          ? AcolleDesign.laranja
                                          : _vermelhoForte)
                                    : AcolleDesign.corTexto(contraste),
                                altura: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final item in grupo.itens)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _CartaoCompromisso(
                          item: item,
                          hoje: hoje,
                          onTap: () =>
                              _abrirAcoes(item.compromisso, item.proxima),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }
}

const Color _vermelhoForte = Color(0xFFC62828);

class _Item {
  const _Item(this.compromisso, this.proxima);

  final Compromisso compromisso;
  final DateTime? proxima;
}

class _Grupo {
  const _Grupo(this.titulo, this.icone, this.itens, this.alerta);

  final String titulo;
  final IconData icone;
  final List<_Item> itens;
  final bool alerta;
}

class _BotaoAcao extends StatelessWidget {
  const _BotaoAcao({
    required this.icone,
    required this.texto,
    required this.onPressed,
    this.cor,
  });

  final IconData icone;
  final String texto;
  final VoidCallback onPressed;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final cor = this.cor ?? AcolleDesign.corIcone(AcolleDesign.altoContraste);
    return SizedBox(
      height: 58,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icone, size: 28),
        label: Text(
          texto,
          style: AcolleDesign.texto(tamanho: 19, peso: FontWeight.bold, cor: cor),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: cor,
          side: BorderSide(color: cor, width: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

class _FiltroChip extends StatelessWidget {
  const _FiltroChip({
    required this.rotulo,
    required this.selecionado,
    required this.onTap,
    this.icone,
  });

  final String rotulo;
  final IconData? icone;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final cor = AcolleDesign.corIcone(contraste);
    final textoSelecionado = contraste ? Colors.black : Colors.white;

    return Semantics(
      button: true,
      selected: selecionado,
      excludeSemantics: true,
      label: 'Filtrar: $rotulo',
      onTap: onTap,
      child: Material(
        color: selecionado ? cor : AcolleDesign.corCard(contraste),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selecionado ? cor : AcolleDesign.corBorda(contraste),
                width: contraste ? 2 : 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selecionado)
                  Icon(Icons.check_rounded, size: 24, color: textoSelecionado)
                else if (icone != null)
                  Icon(icone, size: 24, color: cor),
                if (selecionado || icone != null) const SizedBox(width: 6),
                Text(
                  rotulo,
                  style: AcolleDesign.texto(
                    tamanho: 18,
                    peso: FontWeight.w700,
                    cor: selecionado
                        ? textoSelecionado
                        : AcolleDesign.corTexto(contraste),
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

/// Selo de situação: sempre tem ícone e palavra, nunca só cor.
class _Selo extends StatelessWidget {
  const _Selo({required this.icone, required this.texto, required this.cor});

  final IconData icone;
  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final fundo = contraste ? Colors.black : cor;
    final frente = Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(20),
        border: contraste
            ? Border.all(color: AcolleDesign.laranja, width: 2)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icone,
            size: 22,
            color: contraste ? AcolleDesign.laranja : frente,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: AcolleDesign.texto(
                tamanho: 16,
                peso: FontWeight.w800,
                cor: frente,
                altura: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartaoCompromisso extends StatelessWidget {
  const _CartaoCompromisso({
    required this.item,
    required this.hoje,
    required this.onTap,
  });

  final _Item item;
  final DateTime hoje;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final c = item.compromisso;
    final proxima = item.proxima;
    final cor = contraste ? AcolleDesign.laranja : c.tipo.cor;
    final concluido = proxima == null;
    final data = proxima ?? CompromissosService.somenteData(c.data);
    final atrasado = !concluido && data.isBefore(hoje);
    final ehHoje = !concluido && data == hoje;
    final dias = data.difference(hoje).inDays;

    // Situação em palavras, com ícone e cor.
    final Widget selo;
    final String situacao;
    if (concluido) {
      situacao = c.tipo == TipoCompromisso.conta ? 'PAGA' : 'CONCLUÍDO';
      selo = _Selo(
        icone: Icons.check_circle_rounded,
        texto: situacao,
        cor: AcolleDesign.verde,
      );
    } else if (atrasado) {
      situacao = c.tipo == TipoCompromisso.conta ? 'ATRASADA' : 'JÁ PASSOU';
      selo = _Selo(
        icone: c.tipo == TipoCompromisso.conta
            ? Icons.warning_amber_rounded
            : Icons.history_rounded,
        texto: situacao,
        cor: c.tipo == TipoCompromisso.conta
            ? _vermelhoForte
            : AcolleDesign.textoSecundario,
      );
    } else if (ehHoje) {
      situacao = 'HOJE';
      selo = _Selo(
        icone: Icons.notifications_active_rounded,
        texto: situacao,
        cor: AcolleDesign.laranjaEscuro,
      );
    } else if (dias == 1) {
      situacao = 'AMANHÃ';
      selo = _Selo(
        icone: Icons.schedule_rounded,
        texto: situacao,
        cor: AcolleDesign.roxo,
      );
    } else {
      situacao = 'EM $dias DIAS';
      selo = _Selo(
        icone: Icons.schedule_rounded,
        texto: situacao,
        cor: AcolleDesign.roxoEscuro,
      );
    }

    final dataTexto = c.tipo == TipoCompromisso.aniversario
        ? CompromissosService.formatarDiaMes(data)
        : '${CompromissosService.nomeDiaSemana(data)}, ${CompromissosService.formatarDiaMes(data)}';
    final repeticao = c.repeteMensal
        ? 'Repete todo mês'
        : c.repeteAnual
        ? 'Repete todo ano'
        : null;

    return Semantics(
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      label:
          '${c.tipo.nome}: ${c.titulo}. $situacao. $dataTexto${c.hora != null ? ', às ${c.hora}' : ''}.'
          '${c.detalhe != null ? ' ${c.detalhe}.' : ''}'
          '${repeticao != null ? ' $repeticao.' : ''} Toque para ver opções.',
      child: Material(
        color: AcolleDesign.corCard(contraste),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: atrasado && !contraste
                    ? _vermelhoForte
                    : AcolleDesign.corBorda(contraste),
                width: atrasado || contraste ? 2 : 1.3,
              ),
              boxShadow: contraste
                  ? null
                  : const [
                      BoxShadow(
                        color: Color(0x0F2A1B5D),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 8, color: cor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: cor.withValues(
                                    alpha: contraste ? 0 : 0.13,
                                  ),
                                  shape: BoxShape.circle,
                                  border: contraste
                                      ? Border.all(color: cor, width: 2)
                                      : null,
                                ),
                                child: Icon(c.tipo.icone, size: 32, color: cor),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.tipo.nome.toUpperCase(),
                                      style: AcolleDesign.texto(
                                        tamanho: 15,
                                        peso: FontWeight.w800,
                                        cor: contraste
                                            ? AcolleDesign.laranja
                                            : c.tipo.cor,
                                        altura: 1.2,
                                      ),
                                    ),
                                    Text(
                                      c.titulo,
                                      style: AcolleDesign.texto(
                                        tamanho: 22,
                                        peso: FontWeight.w800,
                                        cor: AcolleDesign.corTexto(contraste),
                                        altura: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _Detalhe(
                            icone: Icons.calendar_today_rounded,
                            texto: dataTexto,
                          ),
                          if (c.hora != null)
                            _Detalhe(
                              icone: Icons.access_time_rounded,
                              texto: 'Às ${c.hora}',
                            ),
                          if (c.detalhe != null)
                            _Detalhe(
                              icone: Icons.notes_rounded,
                              texto: c.detalhe!,
                            ),
                          if (repeticao != null)
                            _Detalhe(
                              icone: Icons.repeat_rounded,
                              texto: repeticao,
                            ),
                          if (c.avisos.isNotEmpty)
                            const _Detalhe(
                              icone: Icons.notifications_active_rounded,
                              texto: 'Com aviso',
                            ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Flexible(child: selo),
                              const Spacer(),
                              Icon(
                                Icons.touch_app_rounded,
                                size: 26,
                                color: AcolleDesign.corTextoSecundario(
                                  contraste,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Detalhe extends StatelessWidget {
  const _Detalhe({required this.icone, required this.texto});

  final IconData icone;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(
              icone,
              size: 22,
              color: AcolleDesign.corTextoSecundario(contraste),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: AcolleDesign.texto(
                tamanho: 18,
                cor: AcolleDesign.corTexto(contraste),
                altura: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
