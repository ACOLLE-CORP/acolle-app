import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../services/acessibilidade_service.dart';
import '../services/compromissos_service.dart';
import '../shared/acolle_design.dart';

/// Cadastro (ou edição) de um compromisso da Agenda, em etapas simples:
/// uma pergunta por tela, com ditado por voz.
///
/// 1. O que anotar?  2. Nome  3. Quando?  4. Quando avisar?  5. Confira
class AdicionarCompromissoPage extends StatefulWidget {
  const AdicionarCompromissoPage({super.key, this.tipoInicial, this.editar});

  /// Tipo já escolhido (ex.: vindo do filtro da lista).
  final TipoCompromisso? tipoInicial;

  /// Se informado, a tela edita este compromisso.
  final Compromisso? editar;

  @override
  State<AdicionarCompromissoPage> createState() =>
      _AdicionarCompromissoPageState();
}

class _AdicionarCompromissoPageState extends State<AdicionarCompromissoPage> {
  static const _etTipo = 0;
  static const _etNome = 1;
  static const _etQuando = 2;
  static const _etAvisos = 3;
  static const _etResumo = 4;
  static const _totalEtapas = 5;

  final _tituloController = TextEditingController();
  final _detalheController = TextEditingController();

  TipoCompromisso? _tipo;
  DateTime? _data;
  TimeOfDay? _hora;
  bool _repeteMensal = false;
  Set<String> _avisos = {};
  bool _avisosMexidos = false;

  int _etapa = _etTipo;
  bool _veioDoResumo = false;
  bool _salvando = false;

  bool get _editando => widget.editar != null;

  AcessibilidadeService get _acessibilidade => AcessibilidadeService.instance;

  @override
  void initState() {
    super.initState();
    _acessibilidade.addListener(_aoMudarAcessibilidade);

    final c = widget.editar;
    if (c != null) {
      _tipo = c.tipo;
      _tituloController.text = c.titulo;
      _detalheController.text = c.detalhe ?? '';
      _data = CompromissosService.somenteData(c.data);
      if (c.hora != null) {
        final partes = c.hora!.split(':');
        _hora = TimeOfDay(
          hour: int.tryParse(partes.first) ?? 9,
          minute: int.tryParse(partes.last) ?? 0,
        );
      }
      _repeteMensal = c.repete;
      _avisos = c.avisos.toSet();
      _avisosMexidos = true;
      _etapa = _etResumo;
    } else {
      _tipo = widget.tipoInicial;
    }
  }

  @override
  void dispose() {
    _acessibilidade.removeListener(_aoMudarAcessibilidade);
    _tituloController.dispose();
    _detalheController.dispose();
    super.dispose();
  }

  void _aoMudarAcessibilidade() {
    if (mounted) setState(() {});
  }

  // ------------------------------------------------------------
  // REGRAS DO FORMULÁRIO
  // ------------------------------------------------------------

  bool get _usaHora =>
      _tipo == TipoCompromisso.consulta || _tipo == TipoCompromisso.outro;

  bool get _comHora => _usaHora && _hora != null;

  Set<String> _avisosPadrao() => switch (_tipo) {
    TipoCompromisso.consulta => {
      Compromisso.avisoVespera,
      _comHora ? Compromisso.avisoDuasHoras : Compromisso.avisoNaHora,
    },
    TipoCompromisso.conta => {
      Compromisso.avisoVespera,
      Compromisso.avisoNaHora,
    },
    _ => {Compromisso.avisoNaHora},
  };

  void _recalcularAvisos() {
    if (!_avisosMexidos) {
      _avisos = _avisosPadrao();
    } else if (!_comHora) {
      _avisos.remove(Compromisso.avisoDuasHoras);
    }
  }

  String get _perguntaNome => switch (_tipo) {
    TipoCompromisso.consulta => 'Com quem é a consulta?',
    TipoCompromisso.conta => 'Qual é a conta?',
    TipoCompromisso.aniversario => 'De quem é o aniversário?',
    _ => 'O que você quer lembrar?',
  };

  String get _dicaNome => switch (_tipo) {
    TipoCompromisso.consulta => 'Ex.: Dra. Ana, cardiologista',
    TipoCompromisso.conta => 'Ex.: Conta de luz',
    TipoCompromisso.aniversario => 'Ex.: Maria, minha neta',
    _ => 'Ex.: Ligar para o banco',
  };

  String get _rotuloData => switch (_tipo) {
    TipoCompromisso.aniversario => 'Dia do aniversário',
    TipoCompromisso.conta => 'Dia do vencimento',
    _ => 'Dia',
  };

  String _textoData(DateTime d) {
    if (_tipo == TipoCompromisso.aniversario) {
      return CompromissosService.formatarDiaMes(d);
    }
    final extenso = CompromissosService.dataPorExtenso(d);
    return d.year == DateTime.now().year ? extenso : '$extenso de ${d.year}';
  }

  List<({String chave, String rotulo, String apoio})> _opcoesAviso() => [
    (
      chave: Compromisso.avisoVespera,
      rotulo: 'Na véspera',
      apoio: 'Um dia antes, às 18:00',
    ),
    if (_comHora)
      (
        chave: Compromisso.avisoDuasHoras,
        rotulo: '2 horas antes',
        apoio: 'Duas horas antes do horário marcado',
      ),
    (
      chave: Compromisso.avisoNaHora,
      rotulo: _comHora ? 'Na hora marcada' : 'No dia',
      apoio: _comHora
          ? 'Às ${CompromissosService.formatarHorario(_hora!)}'
          : 'De manhã, às 09:00',
    ),
  ];

  String _textoAvisos() {
    final escolhidos = _opcoesAviso()
        .where((o) => _avisos.contains(o.chave))
        .map((o) => o.rotulo.toLowerCase())
        .toList();
    return escolhidos.isEmpty ? 'Sem aviso' : escolhidos.join(', ');
  }

  // ------------------------------------------------------------
  // NAVEGAÇÃO ENTRE ETAPAS
  // ------------------------------------------------------------

  bool _validar() {
    switch (_etapa) {
      case _etTipo:
        if (_tipo == null) {
          AcolleDesign.snackbar(context, 'Escolha uma das opções.');
          return false;
        }
      case _etNome:
        if (_tituloController.text.trim().isEmpty) {
          AcolleDesign.snackbar(context, 'Escreva ou fale o nome.');
          return false;
        }
      case _etQuando:
        if (_data == null) {
          AcolleDesign.snackbar(context, 'Escolha o dia.');
          return false;
        }
    }
    return true;
  }

  void _continuar() {
    if (!_validar()) return;
    FocusScope.of(context).unfocus();
    if (_etapa == _etResumo) {
      _salvar();
      return;
    }
    setState(() {
      if (_veioDoResumo) {
        _etapa = _etResumo;
        _veioDoResumo = false;
      } else {
        _etapa++;
      }
      if (_etapa == _etAvisos) _recalcularAvisos();
    });
  }

  void _voltar() {
    FocusScope.of(context).unfocus();
    if (_veioDoResumo) {
      setState(() {
        _etapa = _etResumo;
        _veioDoResumo = false;
      });
      return;
    }
    if (_etapa == _etTipo || (_editando && _etapa == _etResumo)) {
      Navigator.pop(context);
      return;
    }
    setState(() => _etapa--);
  }

  void _irPara(int etapa) {
    setState(() {
      _veioDoResumo = true;
      _etapa = etapa;
    });
  }

  void _escolherTipo(TipoCompromisso tipo) {
    setState(() {
      final mudou = _tipo != tipo;
      _tipo = tipo;
      if (mudou) {
        // Dia no passado só vale para aniversário; horário só para
        // consulta e outro.
        if (_data != null &&
            tipo != TipoCompromisso.aniversario &&
            _data!.isBefore(CompromissosService.hoje())) {
          _data = null;
        }
        if (!_usaHora) _hora = null;
        if (tipo != TipoCompromisso.conta) _repeteMensal = false;
        _avisosMexidos = false;
        _recalcularAvisos();
      }
      if (_veioDoResumo) {
        _etapa = _etResumo;
        _veioDoResumo = false;
      } else {
        _etapa = _etNome;
      }
    });
  }

  // ------------------------------------------------------------
  // SELETORES
  // ------------------------------------------------------------

  Future<void> _escolherData() async {
    final hoje = CompromissosService.hoje();
    final aniversario = _tipo == TipoCompromisso.aniversario;
    final escolhida = await showDatePicker(
      context: context,
      initialDate: _data ?? hoje,
      firstDate: aniversario ? DateTime(1900) : hoje,
      lastDate: DateTime(2100),
      helpText: aniversario
          ? 'Escolha o dia e o mês (o ano pode ser qualquer um)'
          : 'Escolha o dia',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
    );
    if (escolhida == null || !mounted) return;
    setState(() => _data = escolhida);
  }

  Future<void> _escolherHora() async {
    final escolhida = await showTimePicker(
      context: context,
      initialTime: _hora ?? TimeOfDay.now(),
      initialEntryMode: TimePickerEntryMode.inputOnly,
      helpText: 'Escolha o horário',
      hourLabelText: 'Hora',
      minuteLabelText: 'Minutos',
      errorInvalidText: 'Digite um horário válido',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (escolhida == null || !mounted) return;
    setState(() {
      _hora = escolhida;
      _recalcularAvisos();
    });
  }

  // ------------------------------------------------------------
  // SALVAR
  // ------------------------------------------------------------

  Future<void> _salvar() async {
    final uid = CompromissosService.uidAtual;
    if (uid == null) {
      AcolleDesign.snackbar(
        context,
        'Usuário não encontrado. Faça login novamente.',
      );
      return;
    }

    setState(() => _salvando = true);
    try {
      final anterior = widget.editar;
      final detalhe = _detalheController.text.trim();
      final avisos = _opcoesAviso()
          .where((o) => _avisos.contains(o.chave))
          .map((o) => o.chave)
          .toList();
      final data = CompromissosService.somenteData(_data!);
      // Se mudou o dia ou o tipo, o "feito/pago" anterior não vale mais.
      final manterFeito =
          anterior != null &&
          anterior.tipo == _tipo &&
          CompromissosService.somenteData(anterior.data) == data;

      final compromisso = Compromisso(
        id: anterior?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        tipo: _tipo!,
        titulo: _tituloController.text.trim(),
        data: data,
        hora: _comHora ? CompromissosService.formatarHorario(_hora!) : null,
        detalhe: detalhe.isEmpty ? null : detalhe,
        repete: _tipo == TipoCompromisso.conta && _repeteMensal,
        avisos: avisos,
        feitoEm: manterFeito ? anterior?.feitoEm : null,
      );

      if (anterior == null) {
        await CompromissosService.adicionar(uid, compromisso);
      } else {
        await CompromissosService.atualizar(uid, compromisso);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      AcolleDesign.snackbar(context, 'Não foi possível salvar. Tente de novo.');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  // ------------------------------------------------------------
  // BUILD
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final contraste = _acessibilidade.altoContraste;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _voltar();
      },
      child: Scaffold(
        backgroundColor: AcolleDesign.corFundo(contraste),
        appBar: AcolleDesign.appBarPadrao(
          _editando ? 'Editar compromisso' : 'Novo compromisso',
        ),
        bottomNavigationBar: _etapa == _etTipo ? null : _barraInferior(),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_editando) _progresso(contraste),
                const SizedBox(height: 20),
                switch (_etapa) {
                  _etTipo => _passoTipo(),
                  _etNome => _passoNome(),
                  _etQuando => _passoQuando(),
                  _etAvisos => _passoAvisos(),
                  _ => _passoResumo(),
                },
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _progresso(bool contraste) {
    final cor = AcolleDesign.corIcone(contraste);
    return Semantics(
      label: 'Passo ${_etapa + 1} de $_totalEtapas',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Passo ${_etapa + 1} de $_totalEtapas',
            style: AcolleDesign.texto(
              tamanho: 17,
              peso: FontWeight.w700,
              cor: AcolleDesign.corTextoSecundario(contraste),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_etapa + 1) / _totalEtapas,
              minHeight: 12,
              color: cor,
              backgroundColor: contraste
                  ? Colors.white24
                  : AcolleDesign.roxoSuave,
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraInferior() {
    final ultima = _etapa == _etResumo;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 58,
                child: OutlinedButton(
                  onPressed: _salvando ? null : _voltar,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AcolleDesign.corIcone(
                      AcolleDesign.altoContraste,
                    ),
                    side: BorderSide(
                      color: AcolleDesign.corIcone(AcolleDesign.altoContraste),
                      width: 2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _editando && _etapa == _etResumo ? 'Cancelar' : 'Voltar',
                    style: AcolleDesign.texto(
                      tamanho: 18,
                      peso: FontWeight.bold,
                      cor: AcolleDesign.corIcone(AcolleDesign.altoContraste),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: AcolleDesign.botaoPrimario(
                texto: ultima ? 'Salvar' : 'Continuar',
                icone: ultima
                    ? Icons.check_circle_outline
                    : Icons.arrow_forward_rounded,
                carregando: _salvando,
                onPressed: _continuar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // PASSOS
  // ------------------------------------------------------------

  Widget _titulo(String texto, {String? apoio}) {
    final contraste = AcolleDesign.altoContraste;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          texto,
          style: AcolleDesign.texto(
            tamanho: 27,
            peso: FontWeight.w800,
            cor: AcolleDesign.corTexto(contraste),
            altura: 1.3,
          ),
        ),
        if (apoio != null) ...[
          const SizedBox(height: 8),
          Text(
            apoio,
            style: AcolleDesign.texto(
              tamanho: 18,
              cor: AcolleDesign.corTextoSecundario(contraste),
            ),
          ),
        ],
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _passoTipo() {
    const descricoes = {
      TipoCompromisso.consulta: 'Médico, exame, dentista',
      TipoCompromisso.conta: 'Luz, água, cartão',
      TipoCompromisso.aniversario: 'Família e amigos',
      TipoCompromisso.outro: 'Qualquer lembrete',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(
          'O que você quer anotar?',
          apoio: 'Toque em uma opção para continuar.',
        ),
        LayoutBuilder(
          builder: (context, caixa) {
            final largura = (caixa.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tipo in TipoCompromisso.values)
                  SizedBox(
                    width: largura,
                    child: _TileTipo(
                      tipo: tipo,
                      descricao: descricoes[tipo]!,
                      selecionado: tipo == _tipo,
                      onTap: () => _escolherTipo(tipo),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _passoNome() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(_perguntaNome, apoio: 'Você pode digitar ou falar.'),
        _CampoVoz(
          controller: _tituloController,
          label: 'Nome',
          dica: _dicaNome,
          icone: _tipo?.icone ?? Icons.edit_rounded,
        ),
      ],
    );
  }

  Widget _passoQuando() {
    final contraste = AcolleDesign.altoContraste;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo('Quando?'),
        _CampoToque(
          icone: Icons.calendar_month_rounded,
          rotulo: _rotuloData,
          valor: _data == null ? 'Toque para escolher' : _textoData(_data!),
          preenchido: _data != null,
          onTap: _escolherData,
        ),
        if (_usaHora) ...[
          const SizedBox(height: 14),
          _CampoToque(
            icone: Icons.access_time_rounded,
            rotulo: 'Horário (opcional)',
            valor: _hora == null
                ? 'Toque para escolher'
                : CompromissosService.formatarHorario(_hora!),
            preenchido: _hora != null,
            onTap: _escolherHora,
            acaoFinal: _hora == null
                ? null
                : IconButton(
                    tooltip: 'Tirar horário',
                    constraints: const BoxConstraints(
                      minWidth: 52,
                      minHeight: 52,
                    ),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AcolleDesign.corIcone(contraste),
                      size: 30,
                    ),
                    onPressed: () => setState(() {
                      _hora = null;
                      _recalcularAvisos();
                    }),
                  ),
          ),
        ],
        if (_tipo == TipoCompromisso.conta) ...[
          const SizedBox(height: 14),
          _TileMarcar(
            marcado: _repeteMensal,
            rotulo: 'Repetir todo mês',
            apoio: 'Para contas que vencem todo mês no mesmo dia',
            onTap: () => setState(() => _repeteMensal = !_repeteMensal),
          ),
        ],
        if (_tipo == TipoCompromisso.aniversario) ...[
          const SizedBox(height: 14),
          Text(
            'O aniversário se repete todo ano sozinho.',
            style: AcolleDesign.texto(
              tamanho: 18,
              cor: AcolleDesign.corTextoSecundario(contraste),
            ),
          ),
        ],
      ],
    );
  }

  Widget _passoAvisos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(
          'Quando avisar?',
          apoio: 'O celular vai tocar um alarme. Marque quantos quiser.',
        ),
        for (final opcao in _opcoesAviso()) ...[
          _TileMarcar(
            marcado: _avisos.contains(opcao.chave),
            rotulo: opcao.rotulo,
            apoio: opcao.apoio,
            onTap: () => setState(() {
              _avisosMexidos = true;
              if (!_avisos.remove(opcao.chave)) _avisos.add(opcao.chave);
            }),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _passoResumo() {
    final contraste = AcolleDesign.altoContraste;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(
          _editando ? 'Mude o que precisar' : 'Confira e salve',
          apoio: 'Toque em uma linha para mudar.',
        ),
        _LinhaResumo(
          icone: _tipo!.icone,
          rotulo: 'Tipo',
          valor: _tipo!.nome,
          onTap: () => _irPara(_etTipo),
        ),
        const SizedBox(height: 10),
        _LinhaResumo(
          icone: Icons.edit_rounded,
          rotulo: 'Nome',
          valor: _tituloController.text.trim(),
          onTap: () => _irPara(_etNome),
        ),
        const SizedBox(height: 10),
        _LinhaResumo(
          icone: Icons.calendar_month_rounded,
          rotulo: _rotuloData,
          valor: _data == null ? '-' : _textoData(_data!),
          onTap: () => _irPara(_etQuando),
        ),
        if (_usaHora) ...[
          const SizedBox(height: 10),
          _LinhaResumo(
            icone: Icons.access_time_rounded,
            rotulo: 'Horário',
            valor: _hora == null
                ? 'Sem horário'
                : CompromissosService.formatarHorario(_hora!),
            onTap: () => _irPara(_etQuando),
          ),
        ],
        if (_tipo == TipoCompromisso.conta) ...[
          const SizedBox(height: 10),
          _LinhaResumo(
            icone: Icons.repeat_rounded,
            rotulo: 'Repete',
            valor: _repeteMensal ? 'Todo mês' : 'Não repete',
            onTap: () => _irPara(_etQuando),
          ),
        ],
        const SizedBox(height: 10),
        _LinhaResumo(
          icone: Icons.notifications_active_rounded,
          rotulo: 'Aviso',
          valor: _textoAvisos(),
          onTap: () => _irPara(_etAvisos),
        ),
        const SizedBox(height: 20),
        Text(
          _tipo == TipoCompromisso.consulta
              ? 'Local (opcional)'
              : _tipo == TipoCompromisso.conta
              ? 'Valor ou observação (opcional)'
              : 'Observação (opcional)',
          style: AcolleDesign.texto(
            tamanho: 18,
            peso: FontWeight.w700,
            cor: AcolleDesign.corTexto(contraste),
          ),
        ),
        const SizedBox(height: 8),
        _CampoVoz(
          controller: _detalheController,
          label: 'Escreva ou fale aqui',
          icone: Icons.notes_rounded,
          maxLines: 2,
        ),
      ],
    );
  }
}

// ==============================================================
// COMPONENTES
// ==============================================================

class _TileTipo extends StatelessWidget {
  const _TileTipo({
    required this.tipo,
    required this.descricao,
    required this.selecionado,
    required this.onTap,
  });

  final TipoCompromisso tipo;
  final String descricao;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final cor = contraste ? AcolleDesign.laranja : tipo.cor;

    return Semantics(
      button: true,
      selected: selecionado,
      excludeSemantics: true,
      label: '${tipo.nome}. $descricao',
      onTap: onTap,
      child: Material(
        color: AcolleDesign.corCard(contraste),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(minHeight: 150),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selecionado ? cor : AcolleDesign.corBorda(contraste),
                width: selecionado ? 3 : (contraste ? 2 : 1.5),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: contraste ? 0 : 0.14),
                    shape: BoxShape.circle,
                    border: contraste ? Border.all(color: cor, width: 2) : null,
                  ),
                  child: Icon(tipo.icone, size: 36, color: cor),
                ),
                const SizedBox(height: 10),
                Text(
                  tipo.nome,
                  textAlign: TextAlign.center,
                  style: AcolleDesign.texto(
                    tamanho: 20,
                    peso: FontWeight.w800,
                    cor: AcolleDesign.corTexto(contraste),
                    altura: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  descricao,
                  textAlign: TextAlign.center,
                  style: AcolleDesign.texto(
                    tamanho: 15,
                    cor: AcolleDesign.corTextoSecundario(contraste),
                    altura: 1.25,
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

class _CampoToque extends StatelessWidget {
  const _CampoToque({
    required this.icone,
    required this.rotulo,
    required this.valor,
    required this.preenchido,
    required this.onTap,
    this.acaoFinal,
  });

  final IconData icone;
  final String rotulo;
  final String valor;
  final bool preenchido;
  final VoidCallback onTap;
  final Widget? acaoFinal;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final destaque = AcolleDesign.corIcone(contraste);

    return Semantics(
      button: true,
      label: '$rotulo. $valor',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: AcolleDesign.corCard(contraste),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: preenchido ? destaque : AcolleDesign.corBorda(contraste),
              width: preenchido ? 2.5 : (contraste ? 2 : 1.5),
            ),
          ),
          child: Row(
            children: [
              Icon(icone, color: destaque, size: 34),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rotulo,
                      style: AcolleDesign.texto(
                        tamanho: 16,
                        cor: AcolleDesign.corTextoSecundario(contraste),
                      ),
                    ),
                    Text(
                      valor,
                      style: AcolleDesign.texto(
                        tamanho: 20,
                        peso: FontWeight.w700,
                        cor: AcolleDesign.corTexto(contraste),
                        altura: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              acaoFinal ??
                  Icon(Icons.chevron_right_rounded, color: destaque, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opção que liga/desliga, com caixa grande e texto de apoio.
class _TileMarcar extends StatelessWidget {
  const _TileMarcar({
    required this.marcado,
    required this.rotulo,
    required this.apoio,
    required this.onTap,
  });

  final bool marcado;
  final String rotulo;
  final String apoio;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final destaque = AcolleDesign.corIcone(contraste);

    return Semantics(
      checked: marcado,
      excludeSemantics: true,
      label: '$rotulo. $apoio',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: marcado && !contraste
                ? AcolleDesign.roxoSuave
                : AcolleDesign.corCard(contraste),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: marcado ? destaque : AcolleDesign.corBorda(contraste),
              width: marcado ? 3 : (contraste ? 2 : 1.5),
            ),
          ),
          child: Row(
            children: [
              Icon(
                marcado
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: destaque,
                size: 36,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rotulo,
                      style: AcolleDesign.texto(
                        tamanho: 20,
                        peso: FontWeight.w700,
                        cor: marcado && !contraste
                            ? AcolleDesign.textoBase
                            : AcolleDesign.corTexto(contraste),
                        altura: 1.3,
                      ),
                    ),
                    Text(
                      apoio,
                      style: AcolleDesign.texto(
                        tamanho: 16,
                        cor: marcado && !contraste
                            ? AcolleDesign.textoSecundario
                            : AcolleDesign.corTextoSecundario(contraste),
                        altura: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinhaResumo extends StatelessWidget {
  const _LinhaResumo({
    required this.icone,
    required this.rotulo,
    required this.valor,
    required this.onTap,
  });

  final IconData icone;
  final String rotulo;
  final String valor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final destaque = AcolleDesign.corIcone(contraste);

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '$rotulo: $valor. Toque para mudar.',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          decoration: BoxDecoration(
            color: AcolleDesign.corCard(contraste),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AcolleDesign.corBorda(contraste),
              width: contraste ? 2 : 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(icone, color: destaque, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rotulo,
                      style: AcolleDesign.texto(
                        tamanho: 15,
                        cor: AcolleDesign.corTextoSecundario(contraste),
                        altura: 1.3,
                      ),
                    ),
                    Text(
                      valor,
                      style: AcolleDesign.texto(
                        tamanho: 19,
                        peso: FontWeight.w700,
                        cor: AcolleDesign.corTexto(contraste),
                        altura: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.edit_rounded, color: destaque, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de texto com botão grande de ditado por voz.
class _CampoVoz extends StatefulWidget {
  const _CampoVoz({
    required this.controller,
    required this.label,
    required this.icone,
    this.dica,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String? dica;
  final IconData icone;
  final int maxLines;

  @override
  State<_CampoVoz> createState() => _CampoVozState();
}

class _CampoVozState extends State<_CampoVoz> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _pronto = false;
  bool _ouvindo = false;
  String? _aviso;

  @override
  void dispose() {
    try {
      _speech.cancel();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _alternar() async {
    if (_ouvindo) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (mounted) setState(() => _ouvindo = false);
      return;
    }

    if (!_pronto) {
      try {
        _pronto = await _speech.initialize(
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') && mounted) {
              setState(() => _ouvindo = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _ouvindo = false);
          },
        );
      } catch (_) {
        _pronto = false;
      }
    }
    if (!mounted) return;
    if (!_pronto) {
      setState(() {
        _aviso =
            'Não foi possível usar o microfone agora. Você pode digitar.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    final base = widget.controller.text.trim();
    setState(() {
      _ouvindo = true;
      _aviso = null;
    });
    try {
      await _speech.listen(
        onResult: (resultado) {
          if (!mounted) return;
          final falado = _maiuscula(resultado.recognizedWords);
          final texto = base.isEmpty ? falado : '$base $falado';
          setState(() {
            widget.controller.text = texto;
            widget.controller.selection = TextSelection.collapsed(
              offset: texto.length,
            );
          });
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _ouvindo = false;
          _aviso = 'Não foi possível ouvir agora. Você pode digitar.';
        });
      }
    }
  }

  String _maiuscula(String t) =>
      t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final destaque = AcolleDesign.corIcone(contraste);
    final corTextoBotao = contraste ? Colors.black : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AcolleDesign.campoTexto(
          label: widget.label,
          dica: widget.dica,
          controller: widget.controller,
          icone: widget.icone,
          teclado: TextInputType.text,
          maxLines: widget.maxLines,
        ),
        const SizedBox(height: 12),
        Semantics(
          button: true,
          label: _ouvindo ? 'Parar de ouvir' : 'Falar em vez de digitar',
          excludeSemantics: true,
          onTap: _alternar,
          child: SizedBox(
            height: 62,
            child: ElevatedButton.icon(
              onPressed: _alternar,
              style: ElevatedButton.styleFrom(
                backgroundColor: _ouvindo
                    ? (contraste ? Colors.white : AcolleDesign.vermelho)
                    : destaque,
                foregroundColor: _ouvindo && contraste
                    ? Colors.black
                    : corTextoBotao,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(
                _ouvindo ? Icons.stop_circle_rounded : Icons.mic_rounded,
                size: 32,
              ),
              label: Text(
                _ouvindo ? 'Ouvindo... toque para parar' : 'Falar em vez de digitar',
                style: AcolleDesign.texto(
                  tamanho: 18,
                  peso: FontWeight.bold,
                  cor: _ouvindo && contraste ? Colors.black : corTextoBotao,
                ),
              ),
            ),
          ),
        ),
        if (_aviso != null) ...[
          const SizedBox(height: 8),
          Text(
            _aviso!,
            style: AcolleDesign.texto(
              tamanho: 16,
              cor: contraste ? AcolleDesign.laranja : AcolleDesign.vermelho,
            ),
          ),
        ],
      ],
    );
  }
}
