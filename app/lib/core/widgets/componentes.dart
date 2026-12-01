import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/cliente_api.dart';
import '../formatacao/datas.dart';
import '../tema/cores.dart';
import '../tema/paleta.dart';

/// Mensagem centralizada para lista vazia ou erro de carregamento.
class AvisoTela extends StatelessWidget {
  const AvisoTela({super.key, required this.icone, required this.texto, this.aoTentarDeNovo});

  final IconData icone;
  final String texto;
  final VoidCallback? aoTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 56, color: Paleta.of(context).primaria),
            const SizedBox(height: 16),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Paleta.of(context).textoSecundario),
            ),
            if (aoTentarDeNovo != null) ...[
              const SizedBox(height: 16),
              TextButton(onPressed: aoTentarDeNovo, child: const Text('Tentar de novo')),
            ],
          ],
        ),
      ),
    );
  }
}

/// Etiqueta pequena de status ("Inativo", "Vencida"...).
class Selo extends StatelessWidget {
  const Selo(this.texto, {super.key, this.cor = Cores.borda, this.corTexto = Cores.tinta});

  final String texto;
  final Color cor;
  final Color corTexto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(20)),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: corTexto, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Cartão clicável das listas de cadastro.
class CartaoItem extends StatelessWidget {
  const CartaoItem({super.key, required this.child, this.aoTocar, this.esmaecido = false});

  final Widget child;
  final VoidCallback? aoTocar;

  /// Itens inativos aparecem mais apagados.
  final bool esmaecido;

  @override
  Widget build(BuildContext context) {
    final paleta = Paleta.of(context);
    return Material(
      color: paleta.superficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: paleta.borda),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Opacity(opacity: esmaecido ? 0.6 : 1, child: child),
      ),
    );
  }
}

/// Indicador de carregamento do tamanho do texto de um botão.
class CarregandoBotao extends StatelessWidget {
  const CarregandoBotao({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 22,
      child: CircularProgressIndicator(strokeWidth: 2.5, color: Paleta.of(context).noPrimaria),
    );
  }
}

/// Mensagem para mostrar ao usuário a partir de um erro qualquer.
String mensagemDeErro(Object erro) =>
    erro is ErroApi ? erro.mensagem : 'Não foi possível falar com o servidor. Verifique sua conexão.';

/// SnackBar curta, substituindo a anterior.
void avisar(BuildContext context, String mensagem) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(mensagem)));
}

/// Diálogo de confirmação; devolve `true` se o usuário confirmou.
Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensagem,
  required String acao,
}) async {
  final confirmou = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: Text(mensagem),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(acao)),
      ],
    ),
  );
  return confirmou ?? false;
}

/// Campo de data que abre o calendário ao tocar, com botão para limpar.
class CampoData extends StatelessWidget {
  const CampoData({super.key, required this.rotulo, required this.data, this.aoEscolher, this.aoLimpar});

  final String rotulo;
  final DateTime? data;
  final VoidCallback? aoEscolher;
  final VoidCallback? aoLimpar;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: aoEscolher,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        // Sem ícone à esquerda, para a data caber inteira mesmo em meia largura.
        decoration: InputDecoration(
          labelText: rotulo,
          suffixIcon: data == null
              ? const Icon(Icons.event_outlined)
              : IconButton(
                  tooltip: 'Limpar $rotulo',
                  icon: const Icon(Icons.close, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: aoLimpar,
                ),
        ),
        child: Text(
          data == null ? 'Escolher' : Datas.formatar(data!),
          maxLines: 1,
          softWrap: false,
          style: data == null ? TextStyle(color: Paleta.of(context).textoSecundario) : null,
        ),
      ),
    );
  }
}

/// Nota explicativa em destaque discreto, com ícone de informação.
class CaixaInfo extends StatelessWidget {
  const CaixaInfo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final paleta = Paleta.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: paleta.primaria.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: paleta.primaria),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: paleta.tinta, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// Senha provisória recém-gerada para uma conta, com opção de copiar.
/// Ela só aparece aqui: a API não guarda a senha, só o hash.
Future<void> mostrarSenhaProvisoria(
  BuildContext context, {
  required String titulo,
  required String mensagem,
  required String email,
  required String senha,
  bool emailEnviado = false,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.verified_user_outlined, color: Cores.sucesso),
      title: Text(titulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(mensagem),
          const SizedBox(height: 16),
          SelectableText(email, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: Cores.fundo, borderRadius: BorderRadius.circular(12)),
            child: SelectableText(
              senha,
              key: const Key('senha-provisoria'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            key: Key(emailEnviado ? 'senha-enviada-por-email' : 'senha-nao-enviada'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                emailEnviado ? Icons.mark_email_read_outlined : Icons.unsubscribe_outlined,
                size: 18,
                color: emailEnviado ? Cores.sucesso : Cores.alerta,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  emailEnviado
                      ? 'Também enviamos estes dados para o e-mail. No primeiro acesso, o app pede uma senha nova.'
                      : 'Não foi possível enviar por e-mail: repasse a senha você mesmo. '
                            'No primeiro acesso, o app pede uma senha nova.',
                  style: const TextStyle(fontSize: 12, color: Cores.textoSecundario),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Esta senha não será mostrada de novo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Cores.textoSecundario, fontSize: 12),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: senha));
            avisar(context, 'Senha copiada.');
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copiar senha'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Pronto')),
      ],
    ),
  );
}
