import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/formatacao/datas.dart';
import '../../../core/tema/cores.dart';
import '../../../core/widgets/componentes.dart';
import '../../perfil/presentation/avatar_perfil.dart';
import '../../planos/presentation/cor_plano.dart';
import '../domain/checkin.dart';

/// Cor, ícone e título de cada desfecho, iguais na tela de resultado e no histórico.
extension VisualDesfecho on DesfechoCheckin {
  Color get cor => switch (this) {
    DesfechoCheckin.liberado => Cores.sucesso,
    DesfechoCheckin.liberadoComAlerta => Cores.alerta,
    DesfechoCheckin.recusado => Cores.erro,
  };

  Color get fundo => switch (this) {
    DesfechoCheckin.liberado => Cores.sucessoFundo,
    DesfechoCheckin.liberadoComAlerta => Cores.alertaFundo,
    DesfechoCheckin.recusado => Cores.erroFundo,
  };

  IconData get icone => switch (this) {
    DesfechoCheckin.liberado => Icons.check_circle,
    DesfechoCheckin.liberadoComAlerta => Icons.error,
    DesfechoCheckin.recusado => Icons.cancel,
  };

  String get titulo => switch (this) {
    DesfechoCheckin.recusado => 'Entrada recusada',
    _ => 'Entrada liberada',
  };
}

/// Resultado da leitura em tela cheia, para o operador ver de relance.
///
/// Quando o sistema aprova a carteirinha, a tela primeiro pede a conferência:
/// o operador compara o rosto com a foto e toca em "Liberar entrada" ou em
/// "Recusar", com o motivo. Só então a leitura é registrada.
/// Devolve `true` se ele tocar em "Ler próxima".
class TelaResultadoCheckin extends StatefulWidget {
  const TelaResultadoCheckin({super.key, required this.resultado, required this.localNome});

  final ResultadoCheckin resultado;
  final String localNome;

  @override
  State<TelaResultadoCheckin> createState() => _TelaResultadoCheckinState();
}

class _TelaResultadoCheckinState extends State<TelaResultadoCheckin> {
  late ResultadoCheckin _resultado = widget.resultado;
  bool _enviando = false;

  bool get _pendente => _resultado.pendente;

  Future<void> _decidir({required bool liberar, MotivoRecusaOperador? motivo, String? observacao}) async {
    setState(() => _enviando = true);
    try {
      final decidido = await context.read<OperadorRepositorio>().conferir(
        conferencia: _resultado.conferencia!,
        liberar: liberar,
        motivo: motivo,
        observacao: observacao,
      );
      if (mounted) setState(() => _resultado = decidido);
    } catch (e) {
      if (mounted) avisar(context, mensagemDeErro(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _recusar() async {
    final escolha = await pedirMotivoRecusa(context);
    if (escolha == null || !mounted) return;
    await _decidir(liberar: false, motivo: escolha.$1, observacao: escolha.$2);
  }

  /// Fechar sem decidir não registra nada: o operador confirma antes.
  Future<void> _fechar() async {
    if (_pendente) {
      final sair = await confirmar(
        context,
        titulo: 'Sair sem decidir?',
        mensagem: 'Esta leitura não será registrada. Para recusar a entrada, toque em "Recusar".',
        acao: 'Sair',
      );
      if (!sair || !mounted) return;
    }
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final resultado = _resultado;
    final membro = resultado.membro;
    final texto = Theme.of(context).textTheme;
    final anterior = resultado.entradaAnteriorHoje;
    final desfecho = resultado.desfecho;

    final (corTitulo, icone, titulo, fundo) = _pendente
        ? (Cores.primaria, Icons.person_search, 'Confira a pessoa', Cores.fundo)
        : (desfecho.cor, desfecho.icone, desfecho.titulo, desfecho.fundo);

    return PopScope(
      canPop: !_pendente,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu) _fechar();
      },
      child: Scaffold(
        backgroundColor: fundo,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.localNome),
          leading: IconButton(tooltip: 'Voltar', icon: const Icon(Icons.close), onPressed: _fechar),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  children: [
                    Icon(
                      icone,
                      key: Key(_pendente ? 'resultado-pendente' : 'resultado-${desfecho.name}'),
                      size: 88,
                      color: corTitulo,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      titulo,
                      textAlign: TextAlign.center,
                      style: texto.headlineSmall?.copyWith(color: corTitulo, fontWeight: FontWeight.w800),
                    ),
                    if (_pendente) ...[
                      const SizedBox(height: 8),
                      Text(
                        'A carteirinha é válida. Compare o rosto de quem está na sua frente com a foto '
                        'antes de liberar.',
                        textAlign: TextAlign.center,
                        style: texto.bodyLarge?.copyWith(color: Cores.tinta, height: 1.35),
                      ),
                    ] else if (resultado.mensagem != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        resultado.mensagem!,
                        textAlign: TextAlign.center,
                        style: texto.bodyLarge?.copyWith(color: Cores.tinta, height: 1.35),
                      ),
                    ],
                    if (membro != null) ...[const SizedBox(height: 28), _CartaoMembro(membro)],
                    // O número não tem assinatura como o QR: a foto é a garantia.
                    if (resultado.forma == FormaCheckin.numero && membro != null)
                      const _Alerta(
                        icone: Icons.keyboard_outlined,
                        texto: 'Validada pelo número digitado. Confira com atenção se a foto é mesmo da pessoa.',
                      ),
                    if (resultado.vencida && membro != null)
                      _Alerta(
                        icone: Icons.event_busy,
                        texto:
                            'Pagamento vencido desde ${Datas.formatar(membro.dataVencimento)}. '
                            'Lembre o membro de procurar a administração.',
                      ),
                    if (anterior != null)
                      _Alerta(
                        icone: Icons.history,
                        texto: 'Esta carteirinha já entrou hoje neste local, às ${Datas.hora(anterior)}.',
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: _pendente ? _botoesConferencia() : _botaoProxima(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _botaoProxima() => FilledButton.icon(
    key: const Key('botao-ler-proxima'),
    onPressed: () => Navigator.of(context).pop(true),
    icon: const Icon(Icons.qr_code_scanner),
    label: const Text('Ler próxima'),
  );

  Widget _botoesConferencia() => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          key: const Key('botao-recusar-entrada'),
          onPressed: _enviando ? null : _recusar,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: Cores.erro,
            side: const BorderSide(color: Cores.erro),
          ),
          icon: const Icon(Icons.block),
          label: const Text('Recusar'),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 2,
        child: FilledButton.icon(
          key: const Key('botao-liberar-entrada'),
          onPressed: _enviando ? null : () => _decidir(liberar: true),
          style: FilledButton.styleFrom(backgroundColor: Cores.sucesso, foregroundColor: Cores.sucessoFundo),
          icon: _enviando ? const SizedBox.shrink() : const Icon(Icons.check),
          label: _enviando ? const CarregandoBotao() : const Text('Liberar entrada'),
        ),
      ),
    ],
  );
}

/// Pergunta por que o operador recusou. Devolve o motivo e, em "Outro
/// motivo", o texto que ele escreveu; `null` se desistir.
Future<(MotivoRecusaOperador, String?)?> pedirMotivoRecusa(BuildContext context) =>
    showModalBottomSheet<(MotivoRecusaOperador, String?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FolhaMotivoRecusa(),
    );

class _FolhaMotivoRecusa extends StatefulWidget {
  const _FolhaMotivoRecusa();

  @override
  State<_FolhaMotivoRecusa> createState() => _FolhaMotivoRecusaState();
}

class _FolhaMotivoRecusaState extends State<_FolhaMotivoRecusa> {
  MotivoRecusaOperador? _motivo;
  final _observacao = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _observacao.dispose();
    super.dispose();
  }

  void _confirmar() {
    final motivo = _motivo;
    if (motivo == null) {
      setState(() => _erro = 'Escolha o motivo da recusa.');
      return;
    }
    final observacao = _observacao.text.trim();
    if (motivo == MotivoRecusaOperador.outro && observacao.isEmpty) {
      setState(() => _erro = 'Descreva o motivo da recusa.');
      return;
    }
    Navigator.of(context).pop((motivo, motivo == MotivoRecusaOperador.outro ? observacao : null));
  }

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Por que a entrada foi recusada?', style: texto.titleLarge),
              const SizedBox(height: 12),
              RadioGroup<MotivoRecusaOperador>(
                groupValue: _motivo,
                onChanged: (m) => setState(() {
                  _motivo = m;
                  _erro = null;
                }),
                child: Column(
                  children: [
                    for (final m in MotivoRecusaOperador.values)
                      RadioListTile<MotivoRecusaOperador>(
                        key: Key('motivo-${m.name}'),
                        value: m,
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.rotulo),
                        subtitle: Text(m.descricao),
                      ),
                  ],
                ),
              ),
              if (_motivo == MotivoRecusaOperador.outro) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const Key('campo-observacao-recusa'),
                  controller: _observacao,
                  autofocus: true,
                  maxLength: 200,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'O que aconteceu?'),
                ),
              ],
              if (_erro != null) ...[
                const SizedBox(height: 4),
                Text(_erro!, style: texto.bodyMedium?.copyWith(color: Cores.erro)),
              ],
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('botao-confirmar-recusa'),
                onPressed: _confirmar,
                style: FilledButton.styleFrom(backgroundColor: Cores.erro, foregroundColor: Cores.erroFundo),
                child: const Text('Recusar entrada'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Foto grande para o operador conferir o rosto, com nome, plano e número.
class _CartaoMembro extends StatelessWidget {
  const _CartaoMembro(this.membro);

  final MembroLido membro;

  String get _iniciais {
    final partes = membro.nome.trim().split(RegExp(r'\s+'));
    return (partes.first[0] + (partes.length > 1 ? partes.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Cores.fundo.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(20)),
      child: Column(
        children: [
          AvatarPerfil(iniciais: _iniciais, foto: membro.foto, tamanho: 160, borda: true),
          const SizedBox(height: 16),
          Text(
            membro.nome,
            textAlign: TextAlign.center,
            style: texto.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          // Wrap: um nome de plano comprido quebra a linha em vez de estourar.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PontoCorPlano(membro.planoCor, tamanho: 10),
              const SizedBox(width: 6),
              Text('Plano ${membro.planoNome}', style: texto.bodyMedium),
              Text('  ·  Nº ${membro.numero}', style: texto.bodyMedium?.copyWith(color: Cores.textoSecundario)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Alerta extends StatelessWidget {
  const _Alerta({required this.icone, required this.texto});

  final IconData icone;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Cores.alertaFundo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Cores.alerta.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: Cores.alerta, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Cores.tinta, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
