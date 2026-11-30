import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/tema/cores.dart';

/// Foto redonda do usuário; sem foto, mostra as iniciais sobre a cor da marca.
class AvatarPerfil extends StatelessWidget {
  const AvatarPerfil({super.key, required this.iniciais, this.foto, this.tamanho = 40, this.borda = false});

  final String iniciais;
  final Uint8List? foto;
  final double tamanho;

  /// Contorno discreto nas iniciais (sem foto), para destacar o avatar
  /// sobre fundos coloridos.
  final bool borda;

  @override
  Widget build(BuildContext context) {
    final textoIniciais = Text(
      iniciais,
      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: tamanho * 0.36, letterSpacing: 0.5),
    );
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Cores.lilas, Cores.marca],
        ),
      ),
      // Com foto, nada em volta: a foto ocupa o círculo inteiro. Sem foto, um
      // contorno discreto separa as iniciais do fundo colorido. Vai por cima
      // (foregroundDecoration) para não empurrar o conteúdo para dentro.
      foregroundDecoration: borda && foto == null
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: foto != null
          ? Image.memory(
              foto!,
              fit: BoxFit.cover,
              width: tamanho,
              height: tamanho,
              gaplessPlayback: true,
              // Arquivo corrompido: volta para as iniciais.
              errorBuilder: (_, _, _) => textoIniciais,
            )
          : textoIniciais,
    );
  }
}
