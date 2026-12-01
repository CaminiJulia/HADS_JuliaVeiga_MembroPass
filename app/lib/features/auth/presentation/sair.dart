import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/rotas.dart';
import '../../../core/tema/paleta.dart';
import '../domain/auth_repositorio.dart';

/// Encerra a sessão e volta às boas-vindas, limpando a pilha de telas
/// para o botão voltar não reabrir uma área logada.
void sairDaConta(BuildContext context) {
  context.read<AuthRepositorio>().sair();
  // A marca da associação vale só dentro da área do membro.
  context.read<MarcaDoApp>().limpar();
  Navigator.of(context).pushNamedAndRemoveUntil(Rotas.boasVindas, (_) => false);
}
