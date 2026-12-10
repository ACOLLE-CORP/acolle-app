import 'package:flutter/material.dart';

import '../services/acessibilidade_service.dart';
import '../services/agenda_voz_service.dart';
import '../services/compromissos_service.dart';
import '../shared/acolle_design.dart';
import '../shared/acolle_icons.dart';
import 'compromissos_page.dart';
import 'lembretes_remedios_page.dart';

class MinhaRotinaPage extends StatefulWidget {
  const MinhaRotinaPage({super.key});

  @override
  State<MinhaRotinaPage> createState() => _MinhaRotinaPageState();
}

class _MinhaRotinaPageState extends State<MinhaRotinaPage> {
  final String? _uid = CompromissosService.uidAtual;

  bool _carregandoResumo = true;
  List<Compromisso> _compromissos = [];
  List<RemedioHoje>? _remedios; // null = não foi possível ler

  @override
  void initState() {
    super.initState();
    _carregarResumo();
  }

  @override
  void dispose() {
    AgendaVozService.parar();
    super.dispose();
  }

  Future<void> _carregarResumo() async {
    final uid = _uid;
    if (uid == null) {
      if (mounted) setState(() => _carregandoResumo = false);
      return;
    }

    final compromissos = await CompromissosService.carregar(uid);
    List<RemedioHoje>? remedios;
    try {
      remedios = await CompromissosService.remediosDeHoje(
        uid,
        DateTime.now(),
      );
    } catch (_) {
      remedios = null;
    }

    if (!mounted) return;
    setState(() {
      _compromissos = compromissos;
      _remedios = remedios;
      _carregandoResumo = false;
    });
  }

  Future<void> _abrir(Widget pagina) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => pagina),
    );
    // Ao voltar, atualiza o resumo (pode ter mudado algo).
    if (mounted) _carregarResumo();
  }

  @override
  Widget build(BuildContext context) {
    final acessibilidade = AcessibilidadeService.instance;
    final altoContraste = acessibilidade.altoContraste;

    return Scaffold(
      backgroundColor: AcolleDesign.corFundo(
        altoContraste,
      ),
      appBar: AcolleDesign.appBarPadrao(
        'AGENDA',
        centralizado: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            20,
            20,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              Text(
                'Minha rotina',
                style: AcolleDesign.texto(
                  tamanho: 27,
                  peso: FontWeight.bold,
                  cor: AcolleDesign.corTexto(
                    altoContraste,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Organize lembretes importantes para o seu dia.',
                style: AcolleDesign.texto(
                  tamanho: 17,
                  cor: AcolleDesign.corTextoSecundario(
                    altoContraste,
                  ),
                  altura: 1.5,
                ),
              ),

              const SizedBox(height: 24),

              _ResumoHoje(
                carregando: _carregandoResumo,
                compromissos: _compromissos,
                remedios: _remedios,
              ),

              const SizedBox(height: 20),

              _Opcao(
                icone: AcolleIcons.medicamento,
                titulo: 'Lembretes de remédios',
                descricao:
                    'Cadastre medicamentos e acompanhe seus horários.',
                onTap: () => _abrir(const LembretesRemediosPage()),
              ),

              const SizedBox(height: 16),

              _Opcao(
                icone: AcolleIcons.rotina,
                titulo: 'Compromissos',
                descricao:
                    'Consultas, contas, aniversários e outros lembretes.',
                onTap: () => _abrir(const CompromissosPage()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão "Hoje": saudação com o mascote, remédios, compromissos do dia,
/// contas atrasadas, o próximo compromisso e o botão "Ouvir meu dia".
class _ResumoHoje extends StatelessWidget {
  const _ResumoHoje({
    required this.carregando,
    required this.compromissos,
    required this.remedios,
  });

  final bool carregando;
  final List<Compromisso> compromissos;
  final List<RemedioHoje>? remedios;

  static const _vermelhoForte = Color(0xFFC62828);

  Future<void> _alternarVoz(
    BuildContext context,
    DateTime agora,
    List<LinhaResumo> linhas,
  ) async {
    if (AgendaVozService.falando.value) {
      await AgendaVozService.parar();
      return;
    }
    final ok = await AgendaVozService.falar(
      CompromissosService.falaDoResumo(agora, linhas),
    );
    if (!ok && context.mounted) {
      AcolleDesign.snackbar(
        context,
        'Não foi possível ler em voz alta neste aparelho.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final agora = DateTime.now();
    final hoje = CompromissosService.somenteData(agora);
    final destaque = AcolleDesign.corIcone(contraste);
    final linhas = CompromissosService.montarResumo(
      compromissos: compromissos,
      remedios: remedios,
      agora: agora,
    );

    final corTitulo = contraste ? AcolleDesign.laranja : Colors.white;
    final corData = contraste ? Colors.white : Colors.white70;

    return Semantics(
      container: true,
      label: 'Resumo de hoje',
      child: Container(
        decoration: BoxDecoration(
          color: AcolleDesign.corCard(contraste),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: contraste ? AcolleDesign.laranja : AcolleDesign.roxo,
            width: contraste ? 3 : 1.5,
          ),
          boxShadow: contraste
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x1F2A1B5D),
                    blurRadius: 22,
                    offset: Offset(0, 8),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---------- Cabeçalho com mascote ----------
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
              decoration: BoxDecoration(
                color: contraste ? Colors.black : null,
                gradient: contraste
                    ? null
                    : const LinearGradient(
                        colors: [AcolleDesign.roxo, AcolleDesign.roxoEscuro],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          CompromissosService.saudacao(agora),
                          style: AcolleDesign.texto(
                            tamanho: 30,
                            peso: FontWeight.w800,
                            cor: corTitulo,
                            altura: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Hoje é ${CompromissosService.dataPorExtenso(hoje)}',
                          style: AcolleDesign.texto(
                            tamanho: 18,
                            cor: corData,
                            altura: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ExcludeSemantics(
                    child: Image.asset(
                      'assets/images/mascote_home.png',
                      width: 92,
                      height: 92,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 92,
                        height: 92,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ---------- Linhas do dia ----------
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (carregando)
                    Row(
                      children: [
                        SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: destaque,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          'Carregando seu dia...',
                          style: AcolleDesign.texto(tamanho: 19),
                        ),
                      ],
                    )
                  else ...[
                    for (var i = 0; i < linhas.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _Linha(linha: linhas[i]),
                    ],
                    const SizedBox(height: 16),
                    ValueListenableBuilder<bool>(
                      valueListenable: AgendaVozService.falando,
                      builder: (context, falando, _) => SizedBox(
                        height: 62,
                        child: ElevatedButton.icon(
                          onPressed: () => _alternarVoz(context, agora, linhas),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: falando
                                ? (contraste
                                      ? Colors.white
                                      : _vermelhoForte)
                                : destaque,
                            foregroundColor: contraste && falando
                                ? Colors.black
                                : (contraste ? Colors.black : Colors.white),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: Icon(
                            falando
                                ? Icons.stop_circle_rounded
                                : Icons.volume_up_rounded,
                            size: 32,
                          ),
                          label: Text(
                            falando ? 'Parar de ouvir' : 'Ouvir meu dia',
                            style: AcolleDesign.texto(
                              tamanho: 20,
                              peso: FontWeight.w800,
                              cor: contraste ? Colors.black : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({required this.linha});

  final LinhaResumo linha;

  @override
  Widget build(BuildContext context) {
    final contraste = AcolleDesign.altoContraste;
    final Color cor;
    if (contraste) {
      cor = AcolleDesign.laranja;
    } else if (linha.alerta) {
      cor = const Color(0xFFC62828);
    } else {
      cor = linha.tipo?.cor ?? AcolleDesign.roxo;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: contraste ? Colors.black : cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: contraste ? Colors.white : cor.withValues(alpha: 0.35),
          width: contraste ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: contraste ? Colors.transparent : cor,
              shape: BoxShape.circle,
              border: contraste ? Border.all(color: cor, width: 2) : null,
            ),
            child: Icon(
              linha.icone,
              size: 26,
              color: contraste ? cor : Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              linha.texto,
              style: AcolleDesign.texto(
                tamanho: 19,
                peso: FontWeight.w700,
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

class _Opcao extends StatelessWidget {
  const _Opcao({
    required this.icone,
    required this.titulo,
    required this.descricao,
    required this.onTap,
  });

  final IconData icone;
  final String titulo;
  final String descricao;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final altoContraste =
        AcessibilidadeService.instance.altoContraste;

    return Semantics(
      button: true,
      label: '$titulo. $descricao',
      child: Material(
        color: AcolleDesign.corCard(
          altoContraste,
        ),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AcolleDesign.corFundo(
                      altoContraste,
                    ),
                    borderRadius:
                        BorderRadius.circular(16),
                    border: Border.all(
                      color: AcolleDesign.corBorda(
                        altoContraste,
                      ),
                    ),
                  ),
                  child: Icon(
                    icone,
                    size: 32,
                    color: AcolleDesign.corIcone(
                      altoContraste,
                    ),
                  ),
                ),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: AcolleDesign.texto(
                          tamanho: 19,
                          peso: FontWeight.bold,
                          cor:
                              AcolleDesign.corTexto(
                            altoContraste,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        descricao,
                        style: AcolleDesign.texto(
                          tamanho: 16,
                          cor: AcolleDesign
                              .corTextoSecundario(
                            altoContraste,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Icon(
                  AcolleIcons.avancar,
                  size: 30,
                  color: AcolleDesign.corIcone(
                    altoContraste,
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
