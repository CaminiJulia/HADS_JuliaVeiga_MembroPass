import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cores.dart';
import 'paleta.dart';

/// Tema escuro das áreas internas, com a [paleta] da marca (padrão: MembroPass). As telas de entrada (`visual_entrada.dart`)
/// usam a mesma paleta, com fundo em degradê.
ThemeData criarTema({Paleta paleta = Paleta.padrao}) {
  final p = paleta;
  final esquema = ColorScheme.fromSeed(seedColor: p.marca, brightness: Brightness.dark).copyWith(
    primary: p.primaria,
    onPrimary: p.noPrimaria,
    secondary: p.primaria,
    onSecondary: p.noPrimaria,
    surface: p.superficie,
    surfaceContainerHigh: p.superficieElevada,
    onSurface: p.tinta,
    onSurfaceVariant: p.textoSecundario,
    outline: p.borda,
    outlineVariant: p.borda,
    error: Cores.erro,
    onError: p.noPrimaria,
  );

  final raio12 = BorderRadius.circular(12);
  final bordaCampo = OutlineInputBorder(
    borderRadius: raio12,
    borderSide: BorderSide(color: p.borda),
  );

  final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: esquema);
  final texto = base.textTheme
      .apply(bodyColor: p.tinta, displayColor: p.tinta)
      .copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.2),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.1),
        bodySmall: base.textTheme.bodySmall?.copyWith(color: p.textoSecundario),
      );

  return base.copyWith(
    extensions: [paleta],
    scaffoldBackgroundColor: p.fundo,
    textTheme: texto,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: p.fundo,
      foregroundColor: p.tinta,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.5),
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: texto.titleLarge?.copyWith(fontSize: 20),
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.superficie,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: bordaCampo,
      enabledBorder: bordaCampo,
      focusedBorder: bordaCampo.copyWith(borderSide: BorderSide(color: p.primaria, width: 2)),
      errorBorder: bordaCampo.copyWith(borderSide: BorderSide(color: Cores.erro)),
      focusedErrorBorder: bordaCampo.copyWith(borderSide: const BorderSide(color: Cores.erro, width: 2)),
      disabledBorder: bordaCampo.copyWith(borderSide: BorderSide(color: p.borda.withValues(alpha: 0.6))),
      prefixIconColor: p.textoSecundario,
      suffixIconColor: p.textoSecundario,
      labelStyle: TextStyle(color: p.textoSecundario),
      hintStyle: TextStyle(color: p.textoSecundario.withValues(alpha: 0.7)),
      helperStyle: TextStyle(color: p.textoSecundario),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: raio12),
        textStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: p.primaria,
        side: BorderSide(color: p.borda),
        shape: RoundedRectangleBorder(borderRadius: raio12),
        textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primaria,
        shape: RoundedRectangleBorder(borderRadius: raio12),
        textStyle: TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primaria,
      foregroundColor: p.noPrimaria,
      elevation: 2,
      highlightElevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      extendedTextStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.superficie,
      selectedColor: p.primaria.withValues(alpha: 0.2),
      checkmarkColor: p.primaria,
      side: BorderSide(color: p.borda),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: TextStyle(color: p.tinta, fontWeight: FontWeight.w500),
      secondaryLabelStyle: TextStyle(color: p.primaria, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: p.superficie,
        selectedBackgroundColor: p.primaria.withValues(alpha: 0.2),
        selectedForegroundColor: p.primaria,
        side: BorderSide(color: p.borda),
        shape: RoundedRectangleBorder(borderRadius: raio12),
        minimumSize: Size(0, 46),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.superficieElevada,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: p.tinta, height: 1.3),
      contentTextStyle: texto.bodyMedium?.copyWith(color: p.textoSecundario, height: 1.4),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.superficieElevada,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: raio12),
      textStyle: texto.bodyLarge,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.superficieElevada,
      contentTextStyle: TextStyle(color: p.tinta, fontSize: 14, height: 1.3),
      actionTextColor: p.primaria,
      shape: RoundedRectangleBorder(
        borderRadius: raio12,
        side: BorderSide(color: p.borda),
      ),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.superficieElevada,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    // Barra de abas do membro no tom da marca.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.superficie,
      indicatorColor: p.primaria.withValues(alpha: 0.22),
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(color: p.borda, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primaria),
    listTileTheme: ListTileThemeData(iconColor: p.textoSecundario),
  );
}
