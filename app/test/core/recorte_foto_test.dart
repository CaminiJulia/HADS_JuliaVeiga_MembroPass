import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:membropass/core/widgets/recorte_foto.dart';

/// Foto de teste com o tamanho e a cor pedidos, em PNG.
Uint8List _foto(int largura, int altura) => img.encodePng(
  img.fill(
    img.Image(width: largura, height: altura),
    color: img.ColorRgb8(40, 120, 200),
  ),
);

void main() {
  group('paraJpegQuadrado', () {
    test('reduz fotos grandes para 512 px e converte para JPEG', () {
      final jpeg = paraJpegQuadrado(_foto(1400, 1400))!;
      final lida = img.decodeJpg(jpeg)!;
      expect((lida.width, lida.height), (ladoFotoPerfil, ladoFotoPerfil));
      expect(jpeg.length, lessThan(512 * 1024));
    });

    test('mantém a proporção e não aumenta fotos pequenas', () {
      final larga = img.decodeJpg(paraJpegQuadrado(_foto(1024, 512))!)!;
      expect((larga.width, larga.height), (512, 256));
      final pequena = img.decodeJpg(paraJpegQuadrado(_foto(200, 200))!)!;
      expect((pequena.width, pequena.height), (200, 200));
    });

    test('devolve null para bytes que não são imagem', () {
      expect(paraJpegQuadrado(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  testWidgets('tela de ajuste: cancelar não devolve foto', (tester) async {
    Uint8List? resultado = Uint8List(0);
    final foto = _foto(64, 64);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => resultado = await recortarFoto(context, foto),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    // O editor mostra um indicador girando enquanto lê a foto: avança o
    // tempo em vez de esperar a animação parar.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Ajustar foto'), findsOneWidget);
    expect(find.textContaining('dois dedos para aproximar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(resultado, isNull);
  });
}
