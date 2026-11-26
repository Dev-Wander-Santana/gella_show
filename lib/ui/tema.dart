import 'package:flutter/material.dart';

/// Vermelho da logo Gella Show (contraste 4,6:1 sobre branco — WCAG AA).
const corMarca = Color(0xFFC83E38);
const corFundo = Color(0xFFFBF7F5);
const corSucesso = Color(0xFF2E7D32);
const corAlerta = Color(0xFFB45309);

ThemeData temaGella() {
  final esquema = ColorScheme.fromSeed(seedColor: corMarca).copyWith(
    primary: corMarca,
    onPrimary: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: corFundo,
    // Áreas de toque de no mínimo 48 x 48 (acessibilidade).
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: corMarca,
      elevation: 0,
      scrolledUnderElevation: 1,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      filled: true,
      fillColor: Colors.white,
    ),
  );
}
