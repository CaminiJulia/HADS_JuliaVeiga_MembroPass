import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../tema/cores.dart';
import 'componentes.dart';

/// Lado da foto de perfil salva, em pixels: nítida no avatar e na
/// carteirinha, e bem abaixo do limite de 512 KB da API.
const ladoFotoPerfil = 512;

/// Abre a tela de ajuste da foto (enquadrar e aproximar dentro do círculo).
/// Devolve a foto recortada em JPEG quadrado, ou `null` se a pessoa desistiu.
Future<Uint8List?> recortarFoto(BuildContext context, Uint8List original) => Navigator.of(
  context,
).push<Uint8List>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => TelaRecorteFoto(imagem: original)));

/// Editor da foto de perfil: o círculo fica parado e a pessoa arrasta e
/// aproxima (com dois dedos) a foto por baixo dele.
class TelaRecorteFoto extends StatefulWidget {
  const TelaRecorteFoto({super.key, required this.imagem});

  final Uint8List imagem;

  @override
  State<TelaRecorteFoto> createState() => _TelaRecorteFotoState();
}

class _TelaRecorteFotoState extends State<TelaRecorteFoto> {
  final _controle = CropController();
  bool _pronta = false;
  bool _recortando = false;

  void _usar() {
    setState(() => _recortando = true);
    _controle.crop();
  }

  Future<void> _aoRecortar(CropResult resultado) async {
    switch (resultado) {
      case CropSuccess(:final croppedImage):
        // Reduz e converte fora da tela, para não travar a animação.
        final jpeg = await compute(paraJpegQuadrado, croppedImage);
        if (!mounted) return;
        if (jpeg == null) {
          setState(() => _recortando = false);
          avisar(context, 'Não foi possível usar esta foto. Tente outra.');
          return;
        }
        Navigator.of(context).pop(jpeg);
      case CropFailure():
        if (!mounted) return;
        setState(() => _recortando = false);
        avisar(context, 'Não foi possível recortar a foto. Tente de novo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: const Text('Ajustar foto')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Crop(
                key: const Key('editor-recorte'),
                image: widget.imagem,
                controller: _controle,
                onCropped: _aoRecortar,
                onStatusChanged: (status) {
                  if (status == CropStatus.ready && !_pronta) setState(() => _pronta = true);
                },
                withCircleUi: true,
                interactive: true,
                fixCropRect: true,
                initialRectBuilder: InitialRectBuilder.withSizeAndRatio(size: 0.85, aspectRatio: 1),
                baseColor: Colors.black,
                maskColor: Colors.black.withValues(alpha: 0.65),
                // Sem os pontos de canto: o círculo é fixo, quem se move é a foto.
                cornerDotBuilder: (_, _) => const SizedBox.shrink(),
                progressIndicator: const CircularProgressIndicator(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.pinch_outlined, size: 18, color: Colors.white70),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Arraste para enquadrar e use dois dedos para aproximar.',
                      textAlign: TextAlign.center,
                      style: texto.bodySmall?.copyWith(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _recortando ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('botao-usar-foto'),
                      onPressed: _pronta && !_recortando ? _usar : null,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      child: _recortando
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Cores.noPrimaria),
                            )
                          : const Text('Usar foto'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Converte o recorte (quadrado) em JPEG com no máximo [ladoFotoPerfil]
/// pixels no maior lado, mantendo a proporção. Devolve `null` se os bytes
/// não forem uma imagem.
Uint8List? paraJpegQuadrado(Uint8List bytes) {
  final imagem = img.decodeImage(bytes);
  if (imagem == null) return null;
  final maiorLado = imagem.width > imagem.height ? imagem.width : imagem.height;
  final reduzida = maiorLado <= ladoFotoPerfil
      ? imagem
      : imagem.width >= imagem.height
      ? img.copyResize(imagem, width: ladoFotoPerfil, interpolation: img.Interpolation.average)
      : img.copyResize(imagem, height: ladoFotoPerfil, interpolation: img.Interpolation.average);
  return img.encodeJpg(reduzida, quality: 85);
}
