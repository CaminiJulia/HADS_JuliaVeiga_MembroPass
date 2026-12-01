import 'package:flutter/material.dart';

import 'cores.dart';

/// Cores do tema escuro que mudam com a marca da associação. Sem marca, são
/// as do MembroPass ([Cores]). Com marca, o app do membro inteiro ganha o tom
/// da cor principal escolhida pelo administrador (RF17).
///
/// As telas leem com `Paleta.of(context)`; as cores de situação (erro,
/// sucesso, alerta) não mudam, para manter o significado.
@immutable
class Paleta extends ThemeExtension<Paleta> {
  const Paleta({
    required this.marca,
    required this.marcaEscura,
    required this.primaria,
    required this.noPrimaria,
    required this.fundo,
    required this.superficie,
    required this.superficieElevada,
    required this.borda,
    required this.tinta,
    required this.textoSecundario,
  });

  /// Paleta do MembroPass.
  static const padrao = Paleta(
    marca: Cores.marca,
    marcaEscura: Cores.marcaEscura,
    primaria: Cores.primaria,
    noPrimaria: Cores.noPrimaria,
    fundo: Cores.fundo,
    superficie: Cores.superficie,
    superficieElevada: Cores.superficieElevada,
    borda: Cores.borda,
    tinta: Cores.tinta,
    textoSecundario: Cores.textoSecundario,
  );

  /// Gera a paleta a partir da cor principal da associação: mantém a
  /// luminosidade de cada papel da paleta padrão e troca o tom pelo da marca.
  /// Cores pouco saturadas (cinza, grafite) geram uma paleta neutra.
  factory Paleta.daMarca(Color marca) {
    final hsl = HSLColor.fromColor(marca);
    // A saturação da marca padrão é ~0,62; marcas mais neutras puxam tudo
    // para o cinza na mesma proporção.
    final fator = (hsl.saturation / 0.62).clamp(0.0, 1.0);
    Color tom(double saturacao, double luz) =>
        HSLColor.fromAHSL(1, hsl.hue, (saturacao * fator).clamp(0.0, 1.0), luz).toColor();
    return Paleta(
      marca: marca,
      marcaEscura: tom(0.53, 0.235),
      primaria: tom(0.79, 0.807),
      noPrimaria: tom(0.49, 0.153),
      fundo: tom(0.55, 0.122),
      superficie: tom(0.48, 0.175),
      superficieElevada: tom(0.42, 0.218),
      borda: tom(0.38, 0.29),
      tinta: tom(1, 0.96),
      textoSecundario: tom(0.30, 0.72),
    );
  }

  static Paleta of(BuildContext context) => Theme.of(context).extension<Paleta>() ?? padrao;

  /// Fundo de cabeçalhos e da carteirinha, sempre com texto branco.
  final Color marca;
  final Color marcaEscura;

  /// Destaque nas áreas escuras: botões, links, ícones e seleção.
  final Color primaria;

  /// Texto e ícones em cima de [primaria].
  final Color noPrimaria;
  final Color fundo;
  final Color superficie;
  final Color superficieElevada;
  final Color borda;
  final Color tinta;
  final Color textoSecundario;

  @override
  Paleta copyWith({
    Color? marca,
    Color? marcaEscura,
    Color? primaria,
    Color? noPrimaria,
    Color? fundo,
    Color? superficie,
    Color? superficieElevada,
    Color? borda,
    Color? tinta,
    Color? textoSecundario,
  }) => Paleta(
    marca: marca ?? this.marca,
    marcaEscura: marcaEscura ?? this.marcaEscura,
    primaria: primaria ?? this.primaria,
    noPrimaria: noPrimaria ?? this.noPrimaria,
    fundo: fundo ?? this.fundo,
    superficie: superficie ?? this.superficie,
    superficieElevada: superficieElevada ?? this.superficieElevada,
    borda: borda ?? this.borda,
    tinta: tinta ?? this.tinta,
    textoSecundario: textoSecundario ?? this.textoSecundario,
  );

  @override
  Paleta lerp(ThemeExtension<Paleta>? other, double t) {
    if (other is! Paleta) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Paleta(
      marca: mix(marca, other.marca),
      marcaEscura: mix(marcaEscura, other.marcaEscura),
      primaria: mix(primaria, other.primaria),
      noPrimaria: mix(noPrimaria, other.noPrimaria),
      fundo: mix(fundo, other.fundo),
      superficie: mix(superficie, other.superficie),
      superficieElevada: mix(superficieElevada, other.superficieElevada),
      borda: mix(borda, other.borda),
      tinta: mix(tinta, other.tinta),
      textoSecundario: mix(textoSecundario, other.textoSecundario),
    );
  }
}

/// Marca aplicada ao app agora: a cor da associação enquanto um membro está
/// logado; `null` (padrão MembroPass) no login, no admin e no operador.
class MarcaDoApp extends ChangeNotifier {
  Color? _cor;
  bool _descartada = false;

  Color? get cor => _cor;

  void aplicar(Color? cor) {
    // Ao fechar o app, a área do membro pode limpar depois do descarte.
    if (_descartada || cor?.toARGB32() == _cor?.toARGB32()) return;
    _cor = cor;
    notifyListeners();
  }

  void limpar() => aplicar(null);

  @override
  void dispose() {
    _descartada = true;
    super.dispose();
  }
}
