import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:membropass/app.dart';
import 'package:membropass/core/tema/paleta.dart';
import 'package:membropass/features/auth/data/auth_repositorio_mock.dart';
import 'package:membropass/features/identidade/data/organizacao_repositorio.dart';
import 'package:membropass/features/identidade/domain/organizacao.dart';
import 'package:membropass/repositorios.dart';

void main() {
  const verde = Color(0xFF0B6E4F);

  Future<void> entrarComoMembro(WidgetTester tester) async {
    final org = OrganizacaoRepositorioMock(
      const Organizacao(id: 'org-1', nome: 'Clube Verde', corPrincipal: '#0B6E4F'),
    );
    await tester.pumpWidget(MembroPassApp(repositorios: Repositorios.simulados(organizacao: org)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('botao-entrar-com-email')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo-email')), 'membro@membropass.dev');
    await tester.enterText(find.byKey(const Key('campo-senha')), AuthRepositorioMock.senhaPadrao);
    await tester.ensureVisible(find.byKey(const Key('botao-entrar')));
    await tester.tap(find.byKey(const Key('botao-entrar')));
    await tester.pumpAndSettle();
  }

  Paleta paletaAtual(WidgetTester tester) => Paleta.of(tester.element(find.byType(Scaffold).first));

  testWidgets('o app do membro usa o nome e a cor da associação', (tester) async {
    await entrarComoMembro(tester);

    expect(find.text('Clube Verde'), findsWidgets);
    final paleta = paletaAtual(tester);
    expect(paleta.marca, verde);
    expect(paleta.fundo, Paleta.daMarca(verde).fundo);
    expect(paleta.fundo, isNot(Paleta.padrao.fundo));
  });

  testWidgets('ao sair, o app volta à marca do MembroPass', (tester) async {
    await entrarComoMembro(tester);
    await tester.tap(find.byTooltip('Sair'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));
    await tester.pumpAndSettle();

    expect(paletaAtual(tester).marca, Paleta.padrao.marca);
  });

  group('Paleta.daMarca', () {
    test('mantém o tom da marca e a luminosidade de cada papel', () {
      final paleta = Paleta.daMarca(verde);
      final tom = HSLColor.fromColor(verde).hue;
      expect(HSLColor.fromColor(paleta.primaria).hue, closeTo(tom, 2));
      expect(HSLColor.fromColor(paleta.fundo).lightness, closeTo(HSLColor.fromColor(Paleta.padrao.fundo).lightness, 0.02));
    });

    test('marca cinza gera paleta neutra', () {
      final paleta = Paleta.daMarca(const Color(0xFF555555));
      expect(HSLColor.fromColor(paleta.primaria).saturation, closeTo(0, 0.01));
    });
  });
}
